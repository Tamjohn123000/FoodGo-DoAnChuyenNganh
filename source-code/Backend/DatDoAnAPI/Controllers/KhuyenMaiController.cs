using System.Data;
using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize]
[Route("api/khuyen-mai")]
public sealed class KhuyenMaiController(DatDoAnDbContext db) : ControllerBase
{
    private long Id => long.TryParse(
        User.FindFirst("sub")?.Value ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value,
        out var id) ? id : 0;

    private async Task<bool> CoQuyen(long? cuaHang) =>
        Id > 0 && (User.IsInRole("QUAN_TRI_VIEN")
            ? cuaHang == null
            : cuaHang.HasValue && User.IsInRole("CHU_CUA_HANG") &&
              await db.CuaHangs.AnyAsync(c => c.MaCuaHang == cuaHang && c.MaChuCuaHang == Id));

    private static (bool HopLe, string? GiaTri) ChuanHoaPhuongThucApDung(string? raw)
    {
        if (string.IsNullOrWhiteSpace(raw)) return (true, null);
        var v = raw.Trim().ToUpperInvariant();
        if (v == "TAT_CA") return (true, null);
        if (v is "COD" or "ONLINE" or "MOMO" or "ZALOPAY" or "VNPAY")
            return (true, v);
        return (false, null);
    }

    private static async Task DamBaoBangKhuyenMaiDaLuuAsync(DatDoAnDbContext db)
    {
        const string sql = @"
IF OBJECT_ID(N'dbo.KHUYEN_MAI_DA_LUU', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.KHUYEN_MAI_DA_LUU (
        MaLuu BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        MaNguoiDung BIGINT NOT NULL,
        MaKhuyenMai BIGINT NOT NULL,
        NgayLuu DATETIME2 NOT NULL CONSTRAINT DF_KHUYEN_MAI_DA_LUU_NgayLuu DEFAULT (SYSDATETIME()),
        CONSTRAINT UQ_KHUYEN_MAI_DA_LUU_User_KM UNIQUE (MaNguoiDung, MaKhuyenMai)
    );
    CREATE INDEX IX_KHUYEN_MAI_DA_LUU_NguoiDung ON dbo.KHUYEN_MAI_DA_LUU (MaNguoiDung);
END;";
        await db.Database.ExecuteSqlRawAsync(sql);
    }

    private static async Task<HashSet<long>> LayTapMaDaLuuAsync(DatDoAnDbContext db, long maNguoiDung)
    {
        var tap = new HashSet<long>();
        if (maNguoiDung <= 0) return tap;

        await DamBaoBangKhuyenMaiDaLuuAsync(db);

        var conn = db.Database.GetDbConnection();
        bool tuMo = conn.State != ConnectionState.Open;
        if (tuMo) await conn.OpenAsync();
        try
        {
            using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT MaKhuyenMai FROM dbo.KHUYEN_MAI_DA_LUU WHERE MaNguoiDung = @uid";
            var p = cmd.CreateParameter();
            p.ParameterName = "@uid";
            p.Value = maNguoiDung;
            cmd.Parameters.Add(p);

            using var reader = await cmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                if (!reader.IsDBNull(0))
                    tap.Add(Convert.ToInt64(reader.GetValue(0)));
            }
        }
        finally
        {
            if (tuMo) await conn.CloseAsync();
        }

        return tap;
    }

    private static async Task<Dictionary<long, DateTime>> LayBanDoMaDaLuuAsync(DatDoAnDbContext db, long maNguoiDung)
    {
        var map = new Dictionary<long, DateTime>();
        if (maNguoiDung <= 0) return map;

        await DamBaoBangKhuyenMaiDaLuuAsync(db);

        var conn = db.Database.GetDbConnection();
        bool tuMo = conn.State != ConnectionState.Open;
        if (tuMo) await conn.OpenAsync();
        try
        {
            using var cmd = conn.CreateCommand();
            cmd.CommandText = "SELECT MaKhuyenMai, NgayLuu FROM dbo.KHUYEN_MAI_DA_LUU WHERE MaNguoiDung = @uid ORDER BY NgayLuu DESC";
            var p = cmd.CreateParameter();
            p.ParameterName = "@uid";
            p.Value = maNguoiDung;
            cmd.Parameters.Add(p);

            using var reader = await cmd.ExecuteReaderAsync();
            while (await reader.ReadAsync())
            {
                if (!reader.IsDBNull(0))
                {
                    var kmId = Convert.ToInt64(reader.GetValue(0));
                    var ngay = reader.IsDBNull(1) ? DateTime.Now : Convert.ToDateTime(reader.GetValue(1));
                    map[kmId] = ngay;
                }
            }
        }
        finally
        {
            if (tuMo) await conn.CloseAsync();
        }

        return map;
    }

    // Danh sách voucher đang hoạt động:
    // - baoGomCuaHang = false (mặc định): chỉ voucher toàn sàn (Admin tạo) cho Banner Trang chủ.
    // - baoGomCuaHang = true: gồm cả voucher của quán ăn cho màn hình Kho mã giảm giá để khách lưu.
    [HttpGet("san")]
    [AllowAnonymous]
    public async Task<IActionResult> DanhSachVoucherSan([FromQuery] bool baoGomCuaHang = false)
    {
        try
        {
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);
            await DamBaoBangKhuyenMaiDaLuuAsync(db);

            var maKhach = Id;
            var now = DateTime.Now;

            var tapDaLuu = maKhach > 0
                ? await LayTapMaDaLuuAsync(db, maKhach)
                : new HashSet<long>();

            bool daCoDonHeThong = maKhach > 0 && await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaKhachHang == maKhach && d.TrangThai != "DA_HUY");

            var query = db.KhuyenMais.AsNoTracking()
                .Where(x => x.TrangThai == "HOAT_DONG" &&
                            x.NgayBatDau <= now &&
                            x.NgayKetThuc > now);

            if (!baoGomCuaHang)
            {
                query = query.Where(x => x.MaCuaHang == null);
            }

            var ds = await query
                .OrderBy(x => x.MaCuaHang == null ? 0 : 1)
                .ThenBy(x => x.NgayKetThuc)
                .ThenByDescending(x => x.MaKhuyenMai)
                .ToListAsync();

            var cuaHangIds = ds
                .Where(x => x.MaCuaHang.HasValue)
                .Select(x => x.MaCuaHang!.Value)
                .Distinct()
                .ToList();

            var tenCuaHangs = cuaHangIds.Count > 0
                ? await db.CuaHangs.AsNoTracking()
                    .Where(c => cuaHangIds.Contains(c.MaCuaHang))
                    .ToDictionaryAsync(c => c.MaCuaHang, c => c.TenCuaHang)
                : new Dictionary<long, string>();

            var ketQua = new List<object>();
            foreach (var x in ds)
            {
                int daDung = 0;
                if (x.SoLuotSuDungToiDa.HasValue)
                {
                    daDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                    if (daDung >= x.SoLuotSuDungToiDa.Value) continue;
                }

                int khachDaDung = 0;
                if (maKhach > 0 && x.SoLuotMoiNguoi.HasValue)
                {
                    khachDaDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        d.MaKhachHang == maKhach &&
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                }

                bool duDieuKienDonDau = true;
                if (x.ChiDonDauTien && maKhach > 0)
                {
                    duDieuKienDonDau = x.MaCuaHang == null
                        ? !daCoDonHeThong
                        : !await db.DonHangs.AsNoTracking().AnyAsync(d =>
                            d.MaKhachHang == maKhach &&
                            d.MaCuaHang == x.MaCuaHang &&
                            d.TrangThai != "DA_HUY");
                }

                ketQua.Add(new
                {
                    x.MaKhuyenMai,
                    x.MaCuaHang,
                    tenCuaHang = x.MaCuaHang.HasValue && tenCuaHangs.TryGetValue(x.MaCuaHang.Value, out var tenCh)
                        ? tenCh
                        : null,
                    x.MaCode,
                    x.TenKhuyenMai,
                    x.LoaiGiamGia,
                    x.PhamViApDung,
                    x.ChiDonDauTien,
                    x.GiaTriGiam,
                    x.GiaTriDonToiThieu,
                    x.GiamToiDa,
                    x.NgayBatDau,
                    x.NgayKetThuc,
                    x.SoLuotSuDungToiDa,
                    x.SoLuotMoiNguoi,
                    x.PhuongThucThanhToanApDung,
                    x.DieuKienApDung,
                    soLuotDaDung = daDung,
                    soLuotConLai = x.SoLuotSuDungToiDa.HasValue
                        ? Math.Max(0, x.SoLuotSuDungToiDa.Value - daDung)
                        : (int?)null,
                    khachDaDung,
                    daHetLuotCuaBan = x.SoLuotMoiNguoi.HasValue && khachDaDung >= x.SoLuotMoiNguoi.Value,
                    x.TrangThai,
                    daLuu = tapDaLuu.Contains(x.MaKhuyenMai),
                    duDieuKienDonDau
                });
            }

            return Ok(new { thanhCong = true, duLieu = ketQua });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi tải danh sách voucher sàn: {ex.GetBaseException().Message}"
            });
        }
    }

    // Kho voucher đã lưu của khách hàng.
    [HttpGet("da-luu")]
    [Authorize(Roles = "KHACH_HANG")]
    public async Task<IActionResult> DanhSachDaLuu()
    {
        try
        {
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);
            var maKhach = Id;
            var mapDaLuu = await LayBanDoMaDaLuuAsync(db, maKhach);
            if (mapDaLuu.Count == 0)
            {
                return Ok(new { thanhCong = true, duLieu = Array.Empty<object>() });
            }

            var ids = mapDaLuu.Keys.ToList();
            var now = DateTime.Now;
            bool daCoDonHeThong = await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaKhachHang == maKhach && d.TrangThai != "DA_HUY");

            var ds = await db.KhuyenMais.AsNoTracking()
                .Where(x => ids.Contains(x.MaKhuyenMai))
                .ToListAsync();

            var cuaHangIds = ds
                .Where(x => x.MaCuaHang.HasValue)
                .Select(x => x.MaCuaHang!.Value)
                .Distinct()
                .ToList();

            var tenCuaHangs = cuaHangIds.Count > 0
                ? await db.CuaHangs.AsNoTracking()
                    .Where(c => cuaHangIds.Contains(c.MaCuaHang))
                    .ToDictionaryAsync(c => c.MaCuaHang, c => c.TenCuaHang)
                : new Dictionary<long, string>();

            var ketQua = new List<object>();
            foreach (var x in ds.OrderByDescending(k => mapDaLuu[k.MaKhuyenMai]))
            {
                int daDung = 0;
                if (x.SoLuotSuDungToiDa.HasValue)
                {
                    daDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                }

                int khachDaDung = 0;
                if (x.SoLuotMoiNguoi.HasValue)
                {
                    khachDaDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        d.MaKhachHang == maKhach &&
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                }

                bool daHetLuotCuaBan = x.SoLuotMoiNguoi.HasValue && khachDaDung >= x.SoLuotMoiNguoi.Value;
                bool conLuot = !x.SoLuotSuDungToiDa.HasValue || daDung < x.SoLuotSuDungToiDa.Value;
                bool conHieuLuc = x.TrangThai == "HOAT_DONG" &&
                                  x.NgayBatDau <= now &&
                                  x.NgayKetThuc > now &&
                                  conLuot &&
                                  !daHetLuotCuaBan;

                bool duDieuKienDonDau = true;
                if (x.ChiDonDauTien)
                {
                    duDieuKienDonDau = x.MaCuaHang == null
                        ? !daCoDonHeThong
                        : !await db.DonHangs.AsNoTracking().AnyAsync(d =>
                            d.MaKhachHang == maKhach &&
                            d.MaCuaHang == x.MaCuaHang &&
                            d.TrangThai != "DA_HUY");
                }

                ketQua.Add(new
                {
                    x.MaKhuyenMai,
                    x.MaCuaHang,
                    tenCuaHang = x.MaCuaHang.HasValue && tenCuaHangs.TryGetValue(x.MaCuaHang.Value, out var tenCh)
                        ? tenCh
                        : null,
                    x.MaCode,
                    x.TenKhuyenMai,
                    x.LoaiGiamGia,
                    x.PhamViApDung,
                    x.ChiDonDauTien,
                    x.GiaTriGiam,
                    x.GiaTriDonToiThieu,
                    x.GiamToiDa,
                    x.NgayBatDau,
                    x.NgayKetThuc,
                    x.SoLuotSuDungToiDa,
                    x.SoLuotMoiNguoi,
                    x.PhuongThucThanhToanApDung,
                    x.DieuKienApDung,
                    soLuotDaDung = daDung,
                    soLuotConLai = x.SoLuotSuDungToiDa.HasValue
                        ? Math.Max(0, x.SoLuotSuDungToiDa.Value - daDung)
                        : (int?)null,
                    khachDaDung,
                    daHetLuotCuaBan,
                    x.TrangThai,
                    daLuu = true,
                    ngayLuu = mapDaLuu[x.MaKhuyenMai],
                    conHieuLuc,
                    duDieuKienDonDau
                });
            }

            return Ok(new { thanhCong = true, duLieu = ketQua });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi tải kho mã giảm giá: {ex.GetBaseException().Message}"
            });
        }
    }

    // Lưu mã giảm giá vào kho voucher của khách hàng.
    [HttpPost("{maKhuyenMai:long}/luu")]
    [Authorize(Roles = "KHACH_HANG")]
    public async Task<IActionResult> LuuMaGiamGia(long maKhuyenMai)
    {
        try
        {
            var maKhach = Id;
            if (maKhach <= 0) return Unauthorized();

            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);
            await DamBaoBangKhuyenMaiDaLuuAsync(db);

            var km = await db.KhuyenMais.AsNoTracking()
                .FirstOrDefaultAsync(x => x.MaKhuyenMai == maKhuyenMai);

            if (km == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy mã giảm giá." });

            var now = DateTime.Now;
            if (km.TrangThai != "HOAT_DONG" || km.NgayKetThuc <= now)
                return BadRequest(new { thanhCong = false, thongBao = "Mã giảm giá đã hết hạn hoặc tạm dừng." });

            if (km.SoLuotSuDungToiDa.HasValue)
            {
                int daDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                    (d.MaKhuyenMai == km.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == km.MaKhuyenMai) &&
                    d.TrangThai != "DA_HUY");
                if (daDung >= km.SoLuotSuDungToiDa.Value)
                    return BadRequest(new { thanhCong = false, thongBao = "Mã giảm giá đã hết lượt sử dụng." });
            }

            const string sql = @"
IF NOT EXISTS (
    SELECT 1 FROM dbo.KHUYEN_MAI_DA_LUU
    WHERE MaNguoiDung = {0} AND MaKhuyenMai = {1}
)
BEGIN
    INSERT INTO dbo.KHUYEN_MAI_DA_LUU (MaNguoiDung, MaKhuyenMai, NgayLuu)
    VALUES ({0}, {1}, SYSDATETIME());
END;";
            await db.Database.ExecuteSqlRawAsync(sql, maKhach, maKhuyenMai);

            return Ok(new
            {
                thanhCong = true,
                thongBao = $"Đã lưu mã {km.MaCode} vào kho voucher.",
                duLieu = new { maKhuyenMai, maCode = km.MaCode, daLuu = true }
            });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Không thể lưu mã giảm giá: {ex.GetBaseException().Message}"
            });
        }
    }

    // Bỏ lưu mã giảm giá.
    [HttpDelete("{maKhuyenMai:long}/luu")]
    [Authorize(Roles = "KHACH_HANG")]
    public async Task<IActionResult> BoLuuMaGiamGia(long maKhuyenMai)
    {
        try
        {
            var maKhach = Id;
            if (maKhach <= 0) return Unauthorized();

            await DamBaoBangKhuyenMaiDaLuuAsync(db);
            await db.Database.ExecuteSqlRawAsync(
                "DELETE FROM dbo.KHUYEN_MAI_DA_LUU WHERE MaNguoiDung = {0} AND MaKhuyenMai = {1}",
                maKhach,
                maKhuyenMai);

            return Ok(new
            {
                thanhCong = true,
                thongBao = "Đã bỏ lưu mã giảm giá.",
                duLieu = new { maKhuyenMai, daLuu = false }
            });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Không thể bỏ lưu mã giảm giá: {ex.GetBaseException().Message}"
            });
        }
    }

    // Danh sách mã hiển thị trong popup "Chọn mã" lúc đặt hàng:
    // CHỈ trả về các mã khách đã lưu vào kho voucher.
    // (Khách vẫn có thể nhập tay trực tiếp mã chưa lưu ở ô nhập mã để sử dụng ngay.)
    [HttpGet("cua-hang/{id:long}")]
    [Authorize(Roles = "KHACH_HANG")]
    public async Task<IActionResult> KhaDung(long id)
    {
        try
        {
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);

            var maKhach = Id;
            var now = DateTime.Now;
            var tapDaLuu = await LayTapMaDaLuuAsync(db, maKhach);
            if (tapDaLuu.Count == 0)
            {
                return Ok(new { thanhCong = true, duLieu = Array.Empty<object>() });
            }

            bool daCoDonHeThong = maKhach > 0 && await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaKhachHang == maKhach && d.TrangThai != "DA_HUY");

            bool daCoDonTaiQuan = maKhach > 0 && await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaKhachHang == maKhach && d.MaCuaHang == id && d.TrangThai != "DA_HUY");

            var savedIds = tapDaLuu.ToList();
            var ds = await db.KhuyenMais.AsNoTracking()
                .Where(x => savedIds.Contains(x.MaKhuyenMai) &&
                            (x.MaCuaHang == null || x.MaCuaHang == id) &&
                            x.TrangThai == "HOAT_DONG" &&
                            x.NgayBatDau <= now &&
                            x.NgayKetThuc > now)
                .OrderBy(x => x.NgayKetThuc)
                .ToListAsync();

            var hopLe = new List<KhuyenMai>();
            foreach (var x in ds)
            {
                if (x.ChiDonDauTien)
                {
                    bool daCoDon = x.MaCuaHang == null ? daCoDonHeThong : daCoDonTaiQuan;
                    if (daCoDon) continue;
                }

                if (x.SoLuotSuDungToiDa.HasValue)
                {
                    int daDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                    if (daDung >= x.SoLuotSuDungToiDa.Value) continue;
                }

                if (x.SoLuotMoiNguoi.HasValue && maKhach > 0)
                {
                    int khachDaDung = await db.DonHangs.AsNoTracking().CountAsync(d =>
                        d.MaKhachHang == maKhach &&
                        (d.MaKhuyenMai == x.MaKhuyenMai || d.MaKhuyenMaiVanChuyen == x.MaKhuyenMai) &&
                        d.TrangThai != "DA_HUY");
                    if (khachDaDung >= x.SoLuotMoiNguoi.Value) continue;
                }

                hopLe.Add(x);
            }

            var ketQua = hopLe
                .OrderBy(x => x.NgayKetThuc)
                .Select(x => new
                {
                    x.MaKhuyenMai,
                    x.MaCuaHang,
                    x.MaCode,
                    x.TenKhuyenMai,
                    x.LoaiGiamGia,
                    x.PhamViApDung,
                    x.ChiDonDauTien,
                    x.GiaTriGiam,
                    x.GiaTriDonToiThieu,
                    x.GiamToiDa,
                    x.NgayBatDau,
                    x.NgayKetThuc,
                    x.SoLuotSuDungToiDa,
                    x.SoLuotMoiNguoi,
                    x.PhuongThucThanhToanApDung,
                    x.DieuKienApDung,
                    x.TrangThai,
                    daLuu = true
                })
                .ToList();

            return Ok(new { thanhCong = true, duLieu = ketQua });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi tải danh sách khuyến mãi: {ex.GetBaseException().Message}"
            });
        }
    }

    [HttpGet("quan-ly")]
    [Authorize(Roles = "CHU_CUA_HANG,QUAN_TRI_VIEN")]
    public async Task<IActionResult> QuanLy(
        [FromQuery] long? maCuaHang,
        [FromQuery] string? phamViApDung = null)
    {
        try
        {
            if (!await CoQuyen(maCuaHang)) return Forbid();
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);

            var query = db.KhuyenMais.AsNoTracking().Where(x => x.MaCuaHang == maCuaHang);
            if (!string.IsNullOrWhiteSpace(phamViApDung))
            {
                var pv = phamViApDung.Trim().ToUpperInvariant();
                if (pv is "SAN_PHAM" or "PHI_GIAO_HANG")
                {
                    query = query.Where(x => x.PhamViApDung == pv);
                }
            }

            var ds = await query.OrderByDescending(x => x.MaKhuyenMai).ToListAsync();
            var kmIds = ds.Select(x => x.MaKhuyenMai).ToList();
            var daGanDonIds = new HashSet<long>();
            if (kmIds.Count > 0)
            {
                var spIds = await db.DonHangs.AsNoTracking()
                    .Where(d => d.MaKhuyenMai.HasValue && kmIds.Contains(d.MaKhuyenMai.Value))
                    .Select(d => d.MaKhuyenMai!.Value)
                    .Distinct()
                    .ToListAsync();
                var vcIds = await db.DonHangs.AsNoTracking()
                    .Where(d => d.MaKhuyenMaiVanChuyen.HasValue && kmIds.Contains(d.MaKhuyenMaiVanChuyen.Value))
                    .Select(d => d.MaKhuyenMaiVanChuyen!.Value)
                    .Distinct()
                    .ToListAsync();
                daGanDonIds.UnionWith(spIds);
                daGanDonIds.UnionWith(vcIds);
            }

            var ketQua = ds.Select(x => new
            {
                x.MaKhuyenMai,
                x.MaCuaHang,
                x.MaCode,
                x.TenKhuyenMai,
                x.LoaiGiamGia,
                x.PhamViApDung,
                x.ChiDonDauTien,
                x.GiaTriGiam,
                x.GiaTriDonToiThieu,
                x.GiamToiDa,
                x.NgayBatDau,
                x.NgayKetThuc,
                x.SoLuotSuDungToiDa,
                x.SoLuotMoiNguoi,
                x.PhuongThucThanhToanApDung,
                x.DieuKienApDung,
                x.TrangThai,
                daGanDon = daGanDonIds.Contains(x.MaKhuyenMai)
            }).ToList();

            return Ok(new { thanhCong = true, duLieu = ketQua });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi tải khuyến mãi: {ex.GetBaseException().Message}"
            });
        }
    }

    public sealed class YeuCau
    {
        public long? MaCuaHang { get; set; }
        public string MaCode { get; set; } = "";
        public string TenKhuyenMai { get; set; } = "";
        public string LoaiGiamGia { get; set; } = "SO_TIEN";
        public string? PhamViApDung { get; set; } = "SAN_PHAM";
        public bool ChiDonDauTien { get; set; } = false;
        public decimal GiaTriGiam { get; set; }
        public decimal GiaTriDonToiThieu { get; set; }
        public decimal? GiamToiDa { get; set; }
        public DateTime NgayBatDau { get; set; }
        public DateTime NgayKetThuc { get; set; }
        public int? SoLuotSuDungToiDa { get; set; }
        public int? SoLuotMoiNguoi { get; set; }
        public string? PhuongThucThanhToanApDung { get; set; }
        public string? DieuKienApDung { get; set; }
        public string TrangThai { get; set; } = "HOAT_DONG";
    }

    [HttpPost("quan-ly")]
    [Authorize(Roles = "CHU_CUA_HANG,QUAN_TRI_VIEN")]
    public Task<IActionResult> Tao(YeuCau r) => Luu(null, r);

    [HttpPut("quan-ly/{id:long}")]
    [Authorize(Roles = "CHU_CUA_HANG,QUAN_TRI_VIEN")]
    public Task<IActionResult> Sua(long id, YeuCau r) => Luu(id, r);

    // Xóa an toàn mã khuyến mãi: chỉ cho xóa khi chưa từng gắn với đơn hàng nào (kể cả đơn đã hủy),
    // đồng thời dọn sạch các bản ghi khách hàng đã lưu trong dbo.KHUYEN_MAI_DA_LUU.
    [HttpDelete("quan-ly/{id:long}")]
    [Authorize(Roles = "CHU_CUA_HANG,QUAN_TRI_VIEN")]
    public async Task<IActionResult> Xoa(long id, [FromQuery] long? maCuaHang = null)
    {
        try
        {
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);
            await DamBaoBangKhuyenMaiDaLuuAsync(db);

            var k = await db.KhuyenMais.FirstOrDefaultAsync(x => x.MaKhuyenMai == id);
            if (k == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy mã khuyến mãi." });

            if (!await CoQuyen(k.MaCuaHang)) return Forbid();
            if (maCuaHang.HasValue && k.MaCuaHang != maCuaHang) return Forbid();

            bool daGanDon = await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaKhuyenMai == id || d.MaKhuyenMaiVanChuyen == id);
            if (daGanDon)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = $"Mã {k.MaCode} đã gắn với đơn hàng nên không thể xóa. Hãy đổi trạng thái sang Tạm dừng hoặc Hết hạn để ẩn khỏi khách hàng."
                });
            }

            await using var tx = await db.Database.BeginTransactionAsync();
            try
            {
                await db.Database.ExecuteSqlRawAsync(
                    "DELETE FROM dbo.KHUYEN_MAI_DA_LUU WHERE MaKhuyenMai = {0}",
                    id);

                db.KhuyenMais.Remove(k);
                await db.SaveChangesAsync();
                await tx.CommitAsync();
            }
            catch (DbUpdateException)
            {
                await tx.RollbackAsync();
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = $"Không thể xóa mã {k.MaCode} vì đang được tham chiếu bởi dữ liệu đơn hàng. Hãy đổi trạng thái sang Tạm dừng hoặc Hết hạn."
                });
            }
            catch
            {
                await tx.RollbackAsync();
                throw;
            }

            return Ok(new
            {
                thanhCong = true,
                thongBao = $"Đã xóa mã khuyến mãi {k.MaCode}.",
                duLieu = new { maKhuyenMai = id, maCode = k.MaCode }
            });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi xóa khuyến mãi: {ex.GetBaseException().Message}"
            });
        }
    }

    private async Task<IActionResult> Luu(long? id, YeuCau r)
    {
        try
        {
            if (!await CoQuyen(r.MaCuaHang)) return Forbid();
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);

            var code = (r.MaCode ?? "").Trim().ToUpperInvariant();
            var ten = (r.TenKhuyenMai ?? "").Trim();
            var phamVi = string.IsNullOrWhiteSpace(r.PhamViApDung)
                ? "SAN_PHAM"
                : r.PhamViApDung.Trim().ToUpperInvariant();
            var dieuKien = string.IsNullOrWhiteSpace(r.DieuKienApDung)
                ? null
                : r.DieuKienApDung.Trim();
            var (ptttHopLe, ptttApDung) = ChuanHoaPhuongThucApDung(r.PhuongThucThanhToanApDung);

            if (code.Length is < 1 or > 50 ||
                !code.All(c => char.IsAsciiLetterOrDigit(c) || c == '_' || c == '-') ||
                ten.Length is < 1 or > 200 ||
                r.LoaiGiamGia is not ("SO_TIEN" or "PHAN_TRAM") ||
                phamVi is not ("SAN_PHAM" or "PHI_GIAO_HANG") ||
                !ptttHopLe ||
                r.GiaTriGiam <= 0 ||
                r.GiaTriGiam > 9999999999.99m ||
                (r.LoaiGiamGia == "PHAN_TRAM" && r.GiaTriGiam > 100) ||
                r.GiaTriDonToiThieu < 0 ||
                r.GiaTriDonToiThieu > 9999999999.99m ||
                r.GiamToiDa is <= 0 or > 9999999999.99m ||
                r.SoLuotSuDungToiDa is <= 0 ||
                r.SoLuotMoiNguoi is <= 0 ||
                (dieuKien != null && dieuKien.Length > 500) ||
                r.NgayKetThuc <= r.NgayBatDau ||
                r.TrangThai is not ("HOAT_DONG" or "TAM_DUNG" or "HET_HAN"))
            {
                return BadRequest(new { thanhCong = false, thongBao = "Thông tin khuyến mãi hoặc điều kiện áp dụng không hợp lệ." });
            }

            var k = id.HasValue
                ? await db.KhuyenMais.FirstOrDefaultAsync(x => x.MaKhuyenMai == id && x.MaCuaHang == r.MaCuaHang)
                : new KhuyenMai { MaCuaHang = r.MaCuaHang };

            if (k == null) return NotFound();

            if (await db.KhuyenMais.AnyAsync(x => x.MaCode == code && x.MaKhuyenMai != k.MaKhuyenMai))
                return Conflict(new { thanhCong = false, thongBao = "Mã đã tồn tại." });

            k.MaCode = code;
            k.TenKhuyenMai = ten;
            k.LoaiGiamGia = r.LoaiGiamGia;
            k.PhamViApDung = phamVi;
            k.ChiDonDauTien = r.ChiDonDauTien;
            k.GiaTriGiam = r.GiaTriGiam;
            k.GiaTriDonToiThieu = r.GiaTriDonToiThieu;
            k.GiamToiDa = r.GiamToiDa;
            k.NgayBatDau = r.NgayBatDau;
            k.NgayKetThuc = r.NgayKetThuc;
            k.SoLuotSuDungToiDa = r.SoLuotSuDungToiDa;
            k.SoLuotMoiNguoi = r.SoLuotMoiNguoi;
            k.PhuongThucThanhToanApDung = ptttApDung;
            k.DieuKienApDung = dieuKien;
            k.TrangThai = r.TrangThai;

            if (!id.HasValue) db.KhuyenMais.Add(k);

            try
            {
                await db.SaveChangesAsync();
            }
            catch (DbUpdateException)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = "Không lưu được mã; kiểm tra mã trùng và ràng buộc dữ liệu."
                });
            }

            return Ok(new { thanhCong = true, duLieu = k });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi lưu khuyến mãi: {ex.GetBaseException().Message}"
            });
        }
    }
}
