using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG,CHU_CUA_HANG,SHIPPER")]
[Route("api/tin-nhan")]
public sealed class TinNhanController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    public TinNhanController(DatDoAnDbContext db) => _db = db;

    private long? NguoiDungId()
    {
        var value = User.FindFirstValue("sub")
            ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    private string? VaiTroHienTai() =>
        User.FindFirstValue("role") ?? User.FindFirstValue(ClaimTypes.Role);

    private static string TenVaiTroDep(string? code) => code switch
    {
        "KHACH_HANG" => "Khách hàng",
        "CHU_CUA_HANG" => "Chủ cửa hàng",
        "SHIPPER" => "Shipper",
        _ => "Người dùng"
    };

    public sealed class GuiTinNhanYeuCau
    {
        public long MaCuaHang { get; set; }
        public long? MaNguoiNhan { get; set; }
        public long? MaDonHang { get; set; }
        public string NoiDung { get; set; } = string.Empty;
    }

    // 1. Danh sach hoi thoai cua toi (3 chieu: Khach hang <-> Chu cua hang <-> Shipper)
    [HttpGet("hoi-thoai")]
    public async Task<IActionResult> DanhSachHoiThoai()
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var raw = await _db.TinNhans.AsNoTracking()
            .Where(t => t.MaNguoiGui == uid.Value || t.MaNguoiNhan == uid.Value)
            .OrderByDescending(t => t.ThoiGianGui)
            .ThenByDescending(t => t.MaTinNhan)
            .Take(500)
            .Select(t => new
            {
                t.MaTinNhan,
                t.MaCuaHang,
                TenCuaHang = t.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = t.MaCuaHangNavigation.HinhAnh,
                t.MaNguoiGui,
                TenNguoiGui = t.MaNguoiGuiNavigation.HoTen,
                AnhNguoiGui = t.MaNguoiGuiNavigation.AnhDaiDien,
                VaiTroGui = t.MaNguoiGuiNavigation.MaVaiTroNavigation.TenVaiTro,
                t.MaNguoiNhan,
                TenNguoiNhan = t.MaNguoiNhanNavigation.HoTen,
                AnhNguoiNhan = t.MaNguoiNhanNavigation.AnhDaiDien,
                VaiTroNhan = t.MaNguoiNhanNavigation.MaVaiTroNavigation.TenVaiTro,
                t.NoiDung,
                t.ThoiGianGui,
                t.DaXem,
                t.MaDonHang
            })
            .ToListAsync();

        var hoiThoai = raw
            .GroupBy(t => new
            {
                t.MaCuaHang,
                MaDoiTac = t.MaNguoiGui == uid.Value ? t.MaNguoiNhan : t.MaNguoiGui
            })
            .Select(g =>
            {
                var moiNhat = g.First();
                bool toiLaGui = moiNhat.MaNguoiGui == uid.Value;
                var tenDoiTac = toiLaGui ? moiNhat.TenNguoiNhan : moiNhat.TenNguoiGui;
                var vaiTroDoiTac = toiLaGui ? moiNhat.VaiTroNhan : moiNhat.VaiTroGui;
                var anhCaNhanDoiTac = toiLaGui ? moiNhat.AnhNguoiNhan : moiNhat.AnhNguoiGui;
                var anhDoiTac = vaiTroDoiTac == "CHU_CUA_HANG"
                    ? (moiNhat.HinhAnhCuaHang ?? anhCaNhanDoiTac)
                    : anhCaNhanDoiTac;
                var soChuaDoc = g.Count(x => x.MaNguoiNhan == uid.Value && !x.DaXem);
                var maDonGanNhat = g.Select(x => x.MaDonHang).FirstOrDefault(x => x.HasValue);
                return new
                {
                    maCuaHang = g.Key.MaCuaHang,
                    tenCuaHang = moiNhat.TenCuaHang,
                    hinhAnhCuaHang = moiNhat.HinhAnhCuaHang,
                    maDoiTac = g.Key.MaDoiTac,
                    tenDoiTac,
                    anhDoiTac,
                    vaiTroDoiTac,
                    tenVaiTroDoiTac = TenVaiTroDep(vaiTroDoiTac),
                    tinNhanCuoi = moiNhat.NoiDung,
                    thoiGianCuoi = moiNhat.ThoiGianGui,
                    soChuaDoc,
                    maDonHangGanNhat = maDonGanNhat
                };
            })
            .OrderByDescending(x => x.thoiGianCuoi)
            .ToList();

        return Ok(new { thanhCong = true, duLieu = hoiThoai });
    }

    // 2. Lich su tin nhan voi doi tac trong pham vi cua hang / don hang
    [HttpGet("cua-hang/{maCuaHang:long}")]
    public async Task<IActionResult> LichSuTinNhan(
        long maCuaHang,
        [FromQuery] long? maDoiTac,
        [FromQuery] long? maDonHang)
    {
        var uid = NguoiDungId();
        var vaiTro = VaiTroHienTai();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var cuaHang = await _db.CuaHangs.AsNoTracking()
            .Include(c => c.MaChuCuaHangNavigation)
            .FirstOrDefaultAsync(c => c.MaCuaHang == maCuaHang);

        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });

        long doiTacId;
        string tenDoiTac;
        string vaiTroDoiTac;
        string? anhDoiTac;

        if (vaiTro == "KHACH_HANG")
        {
            if (maDoiTac.HasValue && maDoiTac.Value > 0 && maDoiTac.Value != cuaHang.MaChuCuaHang)
            {
                var donHopLe = await _db.DonHangs.AsNoTracking()
                    .Include(d => d.GiaoHang)
                    .AnyAsync(d =>
                        d.MaKhachHang == uid.Value &&
                        d.MaCuaHang == maCuaHang &&
                        (!maDonHang.HasValue || d.MaDonHang == maDonHang.Value) &&
                        d.GiaoHang != null &&
                        d.GiaoHang.MaShipper == maDoiTac.Value);

                if (!donHopLe)
                    return Forbid();

                var shipper = await _db.NguoiDungs.AsNoTracking()
                    .Include(n => n.MaVaiTroNavigation)
                    .FirstOrDefaultAsync(n => n.MaNguoiDung == maDoiTac.Value);
                if (shipper == null)
                    return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy shipper." });

                doiTacId = shipper.MaNguoiDung;
                tenDoiTac = shipper.HoTen;
                vaiTroDoiTac = shipper.MaVaiTroNavigation.TenVaiTro;
                anhDoiTac = shipper.AnhDaiDien;
            }
            else
            {
                doiTacId = cuaHang.MaChuCuaHang;
                if (doiTacId == uid.Value)
                    return BadRequest(new { thanhCong = false, thongBao = "Không thể tự nhắn tin với chính mình." });
                tenDoiTac = cuaHang.TenCuaHang;
                vaiTroDoiTac = "CHU_CUA_HANG";
                anhDoiTac = cuaHang.HinhAnh ?? cuaHang.MaChuCuaHangNavigation?.AnhDaiDien;
            }
        }
        else if (vaiTro == "CHU_CUA_HANG")
        {
            if (cuaHang.MaChuCuaHang != uid.Value)
                return Forbid();
            if (!maDoiTac.HasValue || maDoiTac.Value <= 0 || maDoiTac.Value == uid.Value)
                return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn người nhận tin nhắn." });

            var doiTac = await _db.NguoiDungs.AsNoTracking()
                .Include(n => n.MaVaiTroNavigation)
                .FirstOrDefaultAsync(n => n.MaNguoiDung == maDoiTac.Value);
            if (doiTac == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy người dùng." });

            doiTacId = doiTac.MaNguoiDung;
            tenDoiTac = doiTac.HoTen;
            vaiTroDoiTac = doiTac.MaVaiTroNavigation.TenVaiTro;
            anhDoiTac = doiTac.AnhDaiDien;
        }
        else if (vaiTro == "SHIPPER")
        {
            if (!maDoiTac.HasValue || maDoiTac.Value <= 0 || maDoiTac.Value == uid.Value)
                return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn chủ quán hoặc khách hàng cần nhắn tin." });

            bool hopLe = await _db.GiaoHangs.AsNoTracking()
                .Include(g => g.MaDonHangNavigation)
                    .ThenInclude(d => d.MaCuaHangNavigation)
                .AnyAsync(g =>
                    g.MaShipper == uid.Value &&
                    g.MaDonHangNavigation.MaCuaHang == maCuaHang &&
                    (!maDonHang.HasValue || g.MaDonHang == maDonHang.Value) &&
                    (g.MaDonHangNavigation.MaKhachHang == maDoiTac.Value ||
                     g.MaDonHangNavigation.MaCuaHangNavigation.MaChuCuaHang == maDoiTac.Value));

            if (!hopLe)
                return Forbid();

            var doiTac = await _db.NguoiDungs.AsNoTracking()
                .Include(n => n.MaVaiTroNavigation)
                .FirstOrDefaultAsync(n => n.MaNguoiDung == maDoiTac.Value);
            if (doiTac == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy người nhận." });

            doiTacId = doiTac.MaNguoiDung;
            vaiTroDoiTac = doiTac.MaVaiTroNavigation.TenVaiTro;
            tenDoiTac = vaiTroDoiTac == "CHU_CUA_HANG" ? cuaHang.TenCuaHang : doiTac.HoTen;
            anhDoiTac = vaiTroDoiTac == "CHU_CUA_HANG"
                ? (cuaHang.HinhAnh ?? doiTac.AnhDaiDien)
                : doiTac.AnhDaiDien;
        }
        else
        {
            return Forbid();
        }

        await _db.TinNhans
            .Where(t =>
                t.MaCuaHang == maCuaHang &&
                t.MaNguoiGui == doiTacId &&
                t.MaNguoiNhan == uid.Value &&
                !t.DaXem)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.DaXem, true));

        var ds = await _db.TinNhans.AsNoTracking()
            .Where(t =>
                t.MaCuaHang == maCuaHang &&
                ((t.MaNguoiGui == uid.Value && t.MaNguoiNhan == doiTacId) ||
                 (t.MaNguoiGui == doiTacId && t.MaNguoiNhan == uid.Value)))
            .OrderByDescending(t => t.ThoiGianGui)
            .ThenByDescending(t => t.MaTinNhan)
            .Take(100)
            .Select(t => new
            {
                maTinNhan = t.MaTinNhan,
                maNguoiGui = t.MaNguoiGui,
                tenNguoiGui = t.MaNguoiGuiNavigation.HoTen,
                anhNguoiGui = t.MaNguoiGui == cuaHang.MaChuCuaHang
                    ? (cuaHang.HinhAnh ?? t.MaNguoiGuiNavigation.AnhDaiDien)
                    : t.MaNguoiGuiNavigation.AnhDaiDien,
                maNguoiNhan = t.MaNguoiNhan,
                maCuaHang = t.MaCuaHang,
                maDonHang = t.MaDonHang,
                noiDung = t.NoiDung,
                thoiGianGui = t.ThoiGianGui,
                daXem = t.DaXem,
                laCuaToi = t.MaNguoiGui == uid.Value
            })
            .ToListAsync();

        ds.Reverse();

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maCuaHang = cuaHang.MaCuaHang,
                tenCuaHang = cuaHang.TenCuaHang,
                hinhAnhCuaHang = cuaHang.HinhAnh ?? cuaHang.MaChuCuaHangNavigation?.AnhDaiDien,
                maDoiTac = doiTacId,
                tenDoiTac,
                anhDoiTac,
                vaiTroDoiTac,
                tenVaiTroDoiTac = TenVaiTroDep(vaiTroDoiTac),
                tinNhan = ds
            }
        });
    }

    // 3. Gui tin nhan 3 chieu
    [HttpPost]
    public async Task<IActionResult> GuiTinNhan([FromBody] GuiTinNhanYeuCau request)
    {
        var uid = NguoiDungId();
        var vaiTro = VaiTroHienTai();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var noiDung = request.NoiDung?.Trim();
        if (string.IsNullOrWhiteSpace(noiDung) || noiDung.Length > 1000)
            return BadRequest(new { thanhCong = false, thongBao = "Nội dung tin nhắn phải từ 1 đến 1000 ký tự." });

        var cuaHang = await _db.CuaHangs.AsNoTracking()
            .FirstOrDefaultAsync(c => c.MaCuaHang == request.MaCuaHang);

        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });

        long nguoiNhanId;

        if (vaiTro == "KHACH_HANG")
        {
            if (request.MaNguoiNhan.HasValue && request.MaNguoiNhan.Value > 0 && request.MaNguoiNhan.Value != cuaHang.MaChuCuaHang)
            {
                bool donHopLe = await _db.DonHangs.AsNoTracking()
                    .Include(d => d.GiaoHang)
                    .AnyAsync(d =>
                        d.MaKhachHang == uid.Value &&
                        d.MaCuaHang == cuaHang.MaCuaHang &&
                        (!request.MaDonHang.HasValue || d.MaDonHang == request.MaDonHang.Value) &&
                        d.GiaoHang != null &&
                        d.GiaoHang.MaShipper == request.MaNguoiNhan.Value);

                if (!donHopLe)
                    return Forbid();

                nguoiNhanId = request.MaNguoiNhan.Value;
            }
            else
            {
                nguoiNhanId = cuaHang.MaChuCuaHang;
            }
        }
        else if (vaiTro == "CHU_CUA_HANG")
        {
            if (cuaHang.MaChuCuaHang != uid.Value)
                return Forbid();
            if (!request.MaNguoiNhan.HasValue || request.MaNguoiNhan.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Thiếu mã người nhận." });
            if (!await _db.NguoiDungs.AnyAsync(n => n.MaNguoiDung == request.MaNguoiNhan.Value))
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy người nhận." });
            nguoiNhanId = request.MaNguoiNhan.Value;
        }
        else if (vaiTro == "SHIPPER")
        {
            if (!request.MaNguoiNhan.HasValue || request.MaNguoiNhan.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Thiếu mã người nhận." });

            bool hopLe = await _db.GiaoHangs.AsNoTracking()
                .Include(g => g.MaDonHangNavigation)
                    .ThenInclude(d => d.MaCuaHangNavigation)
                .AnyAsync(g =>
                    g.MaShipper == uid.Value &&
                    g.MaDonHangNavigation.MaCuaHang == cuaHang.MaCuaHang &&
                    (!request.MaDonHang.HasValue || g.MaDonHang == request.MaDonHang.Value) &&
                    (g.MaDonHangNavigation.MaKhachHang == request.MaNguoiNhan.Value ||
                     g.MaDonHangNavigation.MaCuaHangNavigation.MaChuCuaHang == request.MaNguoiNhan.Value));

            if (!hopLe)
                return Forbid();

            nguoiNhanId = request.MaNguoiNhan.Value;
        }
        else
        {
            return Forbid();
        }

        if (nguoiNhanId == uid.Value)
            return BadRequest(new { thanhCong = false, thongBao = "Không thể tự gửi tin nhắn cho chính mình." });

        long? maDonHang = null;
        if (request.MaDonHang.HasValue)
        {
            var don = await _db.DonHangs.AsNoTracking()
                .Include(d => d.GiaoHang)
                .FirstOrDefaultAsync(d =>
                    d.MaDonHang == request.MaDonHang.Value &&
                    d.MaCuaHang == cuaHang.MaCuaHang &&
                    (d.MaKhachHang == uid.Value ||
                     d.MaKhachHang == nguoiNhanId ||
                     (d.GiaoHang != null && (d.GiaoHang.MaShipper == uid.Value || d.GiaoHang.MaShipper == nguoiNhanId))));
            if (don == null)
                return BadRequest(new { thanhCong = false, thongBao = "Đơn hàng đính kèm không hợp lệ." });
            maDonHang = don.MaDonHang;
        }

        var tin = new TinNhan
        {
            MaNguoiGui = uid.Value,
            MaNguoiNhan = nguoiNhanId,
            MaCuaHang = cuaHang.MaCuaHang,
            MaDonHang = maDonHang,
            NoiDung = noiDung,
            ThoiGianGui = DateTime.Now,
            DaXem = false
        };

        _db.TinNhans.Add(tin);
        await _db.SaveChangesAsync();

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Đã gửi tin nhắn.",
            duLieu = new
            {
                maTinNhan = tin.MaTinNhan,
                maNguoiGui = tin.MaNguoiGui,
                maNguoiNhan = tin.MaNguoiNhan,
                maCuaHang = tin.MaCuaHang,
                maDonHang = tin.MaDonHang,
                noiDung = tin.NoiDung,
                thoiGianGui = tin.ThoiGianGui,
                daXem = tin.DaXem,
                laCuaToi = true
            }
        });
    }
}
