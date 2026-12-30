using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "SHIPPER")]
[Route("api/shipper")]
public sealed class ShipperController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    private readonly DieuPhoiShipperService _dieuPhoi;
    private readonly IConfiguration _cauHinh;

    private static volatile bool _schemaAnhGiaoReady;
    private static readonly SemaphoreSlim _schemaAnhGiaoLock = new(1, 1);

    public ShipperController(DatDoAnDbContext db, DieuPhoiShipperService dieuPhoi, IConfiguration cauHinh)
    {
        _db = db;
        _dieuPhoi = dieuPhoi;
        _cauHinh = cauHinh;
    }

    internal static async Task DamBaoCotAnhXacNhanGiaoAsync(DatDoAnDbContext db)
    {
        if (_schemaAnhGiaoReady) return;
        await _schemaAnhGiaoLock.WaitAsync();
        try
        {
            if (_schemaAnhGiaoReady) return;
            await db.Database.ExecuteSqlRawAsync(@"
IF COL_LENGTH(N'dbo.GIAO_HANG', N'AnhXacNhanGiao') IS NULL
BEGIN
    ALTER TABLE dbo.GIAO_HANG
        ADD AnhXacNhanGiao NVARCHAR(500) NULL;
END;");
            _schemaAnhGiaoReady = true;
        }
        finally
        {
            _schemaAnhGiaoLock.Release();
        }
    }

    private long? ShipperId()
    {
        var sub = User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        return long.TryParse(sub, out var id) && id > 0 ? id : null;
    }

    public sealed class CapNhatViTriYeuCau
    {
        public double? ViDo { get; set; }
        public double? KinhDo { get; set; }
        public bool? DangTrucTuyen { get; set; }
    }

    public sealed class NhanNhomYeuCau
    {
        public List<long> MaDonHangs { get; set; } = new();
    }

    public sealed class HoanThanhYeuCau
    {
        public string? AnhXacNhanGiao { get; set; }
    }

    // 1. Cập nhật GPS & Trạng thái trực tuyến của Shipper
    [HttpPut("vi-tri")]
    public async Task<IActionResult> CapNhatViTri([FromBody] CapNhatViTriYeuCau request)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var vt = await _dieuPhoi.CapNhatViTriAsync(
            shipperId.Value,
            request?.ViDo,
            request?.KinhDo,
            request?.DangTrucTuyen);

        return Ok(new
        {
            thanhCong = true,
            thongBao = vt.DangTrucTuyen
                ? "Đã bật trực tuyến và cập nhật vị trí."
                : "Đã chuyển sang ngoại tuyến.",
            duLieu = new
            {
                maShipper = vt.MaShipper,
                viDo = vt.ViDo,
                kinhDo = vt.KinhDo,
                dangTrucTuyen = vt.DangTrucTuyen,
                capNhatLuc = vt.CapNhatLuc
            }
        });
    }

    // 2. Bảng điều phối đầy đủ: Uy tín tài xế + Đề xuất ưu tiên (có đếm ngược) + Đơn ghép 2-4 đơn + Đơn lẻ xếp hạng
    [HttpGet("don-goi-y")]
    public async Task<IActionResult> DonGoiY([FromQuery] double? viDo = null, [FromQuery] double? kinhDo = null)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var duLieu = await _dieuPhoi.LayBangDieuPhoiChoShipperAsync(shipperId.Value, viDo, kinhDo);
        return Ok(new { thanhCong = true, duLieu });
    }

    // 3. Tương thích ngược với endpoint cũ /don-cho
    [HttpGet("don-cho")]
    public async Task<IActionResult> DonCho([FromQuery] double? viDo = null, [FromQuery] double? kinhDo = null)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var duLieu = await _dieuPhoi.LayBangDieuPhoiChoShipperAsync(shipperId.Value, viDo, kinhDo);
        var prop = duLieu.GetType().GetProperty("goiYDon");
        var ds = prop?.GetValue(duLieu);
        return Ok(new { thanhCong = true, duLieu = ds });
    }

    // 4. Nhận đề xuất ưu tiên được đẩy riêng cho tài xế
    [HttpPost("de-xuat/{maDeXuat:long}/nhan")]
    public async Task<IActionResult> NhanDeXuat(long maDeXuat)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var (ok, status, msg, data) = await _dieuPhoi.NhanDeXuatAsync(shipperId.Value, maDeXuat);
        return StatusCode(status, new { thanhCong = ok, thongBao = msg, duLieu = data });
    }

    // 5. Từ chối đề xuất ưu tiên -> đẩy ngay sang tài xế tiếp theo
    [HttpPost("de-xuat/{maDeXuat:long}/tu-choi")]
    public async Task<IActionResult> TuChoiDeXuat(long maDeXuat)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var (ok, status, msg, data) = await _dieuPhoi.TuChoiDeXuatAsync(shipperId.Value, maDeXuat);
        return StatusCode(status, new { thanhCong = ok, thongBao = msg, duLieu = data });
    }

    // 6. Nhận 1 đơn hàng
    [HttpPost("don-hang/{maDonHang:long}/nhan")]
    public async Task<IActionResult> NhanDon(long maDonHang)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });
        if (maDonHang <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã đơn hàng không hợp lệ." });

        var (ok, status, msg, data) = await _dieuPhoi.NhanMotDonNoiBoAsync(shipperId.Value, maDonHang);
        return StatusCode(status, new { thanhCong = ok, thongBao = msg, duLieu = data });
    }

    // 7. Nhận đơn ghép (2 đến 4 đơn cùng quán hoặc cùng tuyến)
    [HttpPost("don-hang/nhan-nhom")]
    public async Task<IActionResult> NhanNhom([FromBody] NhanNhomYeuCau request)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var (ok, status, msg, data) = await _dieuPhoi.NhanNhomDonAsync(
            shipperId.Value,
            request?.MaDonHangs ?? new List<long>());
        return StatusCode(status, new { thanhCong = ok, thongBao = msg, duLieu = data });
    }

    public sealed class HuyNhanDonYeuCau
    {
        public string? LyDo { get; set; }
        public string? LyDoHuy { get; set; }
    }

    // 8. Hủy nhận đơn (chỉ khi chưa lấy món; bắt buộc có lý do, trừ điểm uy tín và tự chuyển cho tài xế khác)
    [HttpPost("don-hang/{maDonHang:long}/huy-nhan")]
    public async Task<IActionResult> HuyNhanDon(long maDonHang, [FromBody] HuyNhanDonYeuCau? request)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var lyDo = (request?.LyDo ?? request?.LyDoHuy)?.Trim();
        if (string.IsNullOrWhiteSpace(lyDo) || lyDo.Length < 3)
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn hoặc nhập lý do hủy nhận đơn (tối thiểu 3 ký tự)." });
        if (lyDo.Length > 250)
            return BadRequest(new { thanhCong = false, thongBao = "Lý do hủy nhận đơn tối đa 250 ký tự." });

        var (ok, status, msg) = await _dieuPhoi.HuyNhanDonTruocKhiLayAsync(shipperId.Value, maDonHang, lyDo);
        return StatusCode(status, new { thanhCong = ok, thongBao = msg });
    }

    [HttpGet("don-cua-toi")]
    public async Task<IActionResult> DonCuaToi([FromQuery] bool lichSu = false)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await DamBaoCotAnhXacNhanGiaoAsync(_db);

        var query = _db.GiaoHangs.AsNoTracking().Where(g => g.MaShipper == shipperId.Value);
        query = lichSu
            ? query.Where(g => g.TrangThai == "DA_GIAO")
            : query.Where(g => g.TrangThai == "DA_NHAN" || g.TrangThai == "DA_LAY_MON");

        var raw = await query.OrderByDescending(g => lichSu ? (g.ThoiGianHoanThanh ?? g.ThoiGianNhanDon) : g.ThoiGianNhanDon)
            .Take(100)
            .Select(g => new
            {
                g.MaGiaoHang,
                g.MaDonHang,
                g.MaDonHangNavigation.MaDonHienThi,
                TenCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.HinhAnh ?? g.MaDonHangNavigation.MaCuaHangNavigation.MaChuCuaHangNavigation.AnhDaiDien,
                DiaChiCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.DiaChi,
                ViDoCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.ViDo,
                KinhDoCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.KinhDo,
                g.MaDonHangNavigation.TenNguoiNhan,
                AnhDaiDienKhachHang = g.MaDonHangNavigation.MaKhachHangNavigation.AnhDaiDien,
                g.MaDonHangNavigation.DiaChiGiao,
                g.MaDonHangNavigation.ViDoGiao,
                g.MaDonHangNavigation.KinhDoGiao,
                g.MaDonHangNavigation.PhiGiaoHang,
                g.MaDonHangNavigation.TongTienMon,
                g.MaDonHangNavigation.TienGiamGia,
                g.MaDonHangNavigation.TongThanhToan,
                PhuongThucThanhToan = g.MaDonHangNavigation.ThanhToan == null ? "COD" : g.MaDonHangNavigation.ThanhToan.PhuongThuc,
                TrangThaiGiao = g.TrangThai,
                TrangThaiDon = g.MaDonHangNavigation.TrangThai,
                GhiChuGiao = g.GhiChu,
                g.ThoiGianNhanDon,
                g.ThoiGianHoanThanh
            }).ToListAsync();

        Dictionary<long, string?> anhMap;
        try
        {
            anhMap = await _db.GiaoHangs.AsNoTracking()
                .Where(g => g.MaShipper == shipperId.Value)
                .Select(g => new { g.MaDonHang, Anh = EF.Property<string?>(g, "AnhXacNhanGiao") })
                .ToDictionaryAsync(x => x.MaDonHang, x => x.Anh);
        }
        catch
        {
            anhMap = new Dictionary<long, string?>();
        }

        var ds = raw.Select(g => new
        {
            maGiaoHang = g.MaGiaoHang,
            maDonHang = g.MaDonHang,
            maDonHienThi = MaDonHangHelper.DinhDang(g.MaDonHienThi, g.MaDonHang),
            tenCuaHang = g.TenCuaHang,
            hinhAnhCuaHang = g.HinhAnhCuaHang,
            diaChiCuaHang = g.DiaChiCuaHang,
            viDoCuaHang = g.ViDoCuaHang,
            kinhDoCuaHang = g.KinhDoCuaHang,
            tenNguoiNhan = g.TenNguoiNhan,
            anhDaiDienKhachHang = g.AnhDaiDienKhachHang,
            diaChiGiao = g.DiaChiGiao,
            viDoGiao = g.ViDoGiao,
            kinhDoGiao = g.KinhDoGiao,
            phiGiaoHang = g.PhiGiaoHang,
            tongThanhToan = g.TongThanhToan ?? (g.TongTienMon + g.PhiGiaoHang - g.TienGiamGia),
            phuongThucThanhToan = g.PhuongThucThanhToan,
            trangThaiGiao = g.TrangThaiGiao,
            trangThaiDon = g.TrangThaiDon,
            ghiChuGiao = g.GhiChuGiao,
            thoiGianNhanDon = g.ThoiGianNhanDon,
            thoiGianHoanThanh = g.ThoiGianHoanThanh,
            anhXacNhanGiao = anhMap.TryGetValue(g.MaDonHang, out var ag) ? ag : null
        }).ToList();

        return Ok(new { thanhCong = true, duLieu = ds });
    }

    [HttpGet("don-hang/{maDonHang:long}")]
    public async Task<IActionResult> ChiTiet(long maDonHang)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await DamBaoCotAnhXacNhanGiaoAsync(_db);

        try
        {
        var g = await _db.GiaoHangs.AsNoTracking()
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.MaCuaHangNavigation).ThenInclude(c => c.MaChuCuaHangNavigation)
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.MaKhachHangNavigation)
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.ChiTietDonHangs).ThenInclude(c => c.ToppingDaChon)
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.ThanhToan)
            .FirstOrDefaultAsync(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId.Value);
        if (g is null)
            return NotFound(new { thanhCong = false, thongBao = "Đơn không được giao cho bạn." });

        string? anhGiao = null;
        try
        {
            anhGiao = await _db.GiaoHangs.AsNoTracking()
                .Where(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId.Value)
                .Select(x => EF.Property<string?>(x, "AnhXacNhanGiao"))
                .FirstOrDefaultAsync();
        }
        catch
        {
            anhGiao = null;
        }

        var d = g.MaDonHangNavigation;
        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maDonHang = d.MaDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(d.MaDonHienThi, d.MaDonHang),
                maCuaHang = d.MaCuaHang,
                maChuCuaHang = d.MaCuaHangNavigation.MaChuCuaHang,
                maKhachHang = d.MaKhachHang,
                tenCuaHang = d.MaCuaHangNavigation.TenCuaHang,
                hinhAnhCuaHang = d.MaCuaHangNavigation.HinhAnh ?? d.MaCuaHangNavigation.MaChuCuaHangNavigation?.AnhDaiDien,
                diaChiCuaHang = d.MaCuaHangNavigation.DiaChi,
                soDienThoaiCuaHang = d.MaCuaHangNavigation.SoDienThoai,
                viDoCuaHang = d.MaCuaHangNavigation.ViDo,
                kinhDoCuaHang = d.MaCuaHangNavigation.KinhDo,
                tenNguoiNhan = d.TenNguoiNhan,
                anhDaiDienKhachHang = d.MaKhachHangNavigation?.AnhDaiDien,
                soDienThoaiNhan = d.SoDienThoaiNhan,
                diaChiGiao = d.DiaChiGiao,
                viDoGiao = d.ViDoGiao,
                kinhDoGiao = d.KinhDoGiao,
                ghiChu = d.GhiChu,
                ghiChuGiao = g.GhiChu,
                ngayDat = d.NgayDat,
                tongTienMon = d.TongTienMon,
                phiGiaoHang = d.PhiGiaoHang,
                tienGiamGia = d.TienGiamGia,
                maCode = d.MaCodeKhiDat,
                tongThanhToan = d.TongThanhToan,
                trangThaiDon = d.TrangThai,
                trangThaiGiao = g.TrangThai,
                anhXacNhanGiao = anhGiao,
                thoiGianHoanThanh = g.ThoiGianHoanThanh,
                phuongThucThanhToan = d.ThanhToan == null ? null : d.ThanhToan.PhuongThuc,
                trangThaiThanhToan = d.ThanhToan == null ? null : d.ThanhToan.TrangThai,
                chiTiet = d.ChiTietDonHangs.OrderBy(c => c.MaChiTietDon).Select(c => new
                {
                    maMonAn = c.MaMonAn,
                    tenMonAn = c.TenMonKhiDat,
                    soLuong = c.SoLuong,
                    donGia = c.DonGia,
                    thanhTien = c.ThanhTien,
                    tenKhauPhan = c.TenKhauPhanKhiDat,
                    topping = c.ToppingDaChon.Select(t => new { t.MaTopping, tenTopping = t.TenToppingKhiDat, giaThem = t.GiaThemKhiDat, t.SoLuong }),
                    ghiChu = c.GhiChu
                })
            }
        });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi tải chi tiết đơn hàng: {ex.GetBaseException().Message}"
            });
        }
    }

    [HttpPut("don-hang/{maDonHang:long}/lay-mon")]
    public async Task<IActionResult> LayMon(long maDonHang)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var g = await _db.GiaoHangs.Include(x => x.MaDonHangNavigation)
            .FirstOrDefaultAsync(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId.Value);
        if (g is null)
            return NotFound(new { thanhCong = false, thongBao = "Đơn không được giao cho bạn." });
        if (g.TrangThai != "DA_NHAN" || g.MaDonHangNavigation.TrangThai != "DANG_GIAO")
            return Conflict(new { thanhCong = false, thongBao = "Chỉ được xác nhận lấy món sau khi nhận đơn." });

        g.TrangThai = "DA_LAY_MON";
        g.ThoiGianLayMon = DateTime.Now;
        await _db.SaveChangesAsync();
        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã xác nhận lấy món.",
            duLieu = new { maDonHang, trangThaiGiao = g.TrangThai }
        });
    }

    [HttpPost("don-hang/{maDonHang:long}/anh-xac-nhan")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(8 * 1024 * 1024)]
    public async Task<IActionResult> UploadAnhXacNhan(long maDonHang, IFormFile? file)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        if (file == null || file.Length == 0)
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chụp hoặc chọn ảnh xác nhận giao hàng." });

        if (file.Length > 7 * 1024 * 1024)
            return BadRequest(new { thanhCong = false, thongBao = "Ảnh xác nhận không được vượt quá 7 MB." });

        var g = await _db.GiaoHangs.AsNoTracking()
            .Include(x => x.MaDonHangNavigation)
            .FirstOrDefaultAsync(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId.Value);
        if (g is null)
            return NotFound(new { thanhCong = false, thongBao = "Đơn không được giao cho bạn." });
        if (g.TrangThai != "DA_LAY_MON" || g.MaDonHangNavigation.TrangThai != "DANG_GIAO")
            return Conflict(new { thanhCong = false, thongBao = "Chỉ được tải ảnh xác nhận khi đơn đang ở trạng thái đã lấy món." });

        var duoiFile = Path.GetExtension(file.FileName ?? string.Empty).ToLowerInvariant();
        if (string.IsNullOrWhiteSpace(duoiFile))
            duoiFile = ".jpg";

        var dinhDangHopLe = new[] { ".jpg", ".jpeg", ".png", ".webp", ".heic" };
        if (!dinhDangHopLe.Contains(duoiFile))
            return BadRequest(new { thanhCong = false, thongBao = "Định dạng ảnh không hợp lệ (chấp nhận JPG, PNG, WEBP, HEIC)." });

        var tenFile = $"gh_{maDonHang}_{Guid.NewGuid():N}{duoiFile}";
        try
        {
            var ketQuaLuu = await GoogleDriveStorageService.LuuAnhAsync(
                _cauHinh,
                file,
                "giao-hang",
                tenFile,
                Request,
                HttpContext.RequestAborted);

            return Ok(new
            {
                thanhCong = true,
                thongBao = ketQuaLuu.NguonLuuTru == "GOOGLE_DRIVE"
                    ? "Đã lưu ảnh xác nhận giao hàng lên Google Drive."
                    : "Tải ảnh xác nhận giao hàng thành công.",
                duLieu = new
                {
                    tenFile = ketQuaLuu.TenFile,
                    hinhAnh = ketQuaLuu.UrlAnh,
                    nguonLuuTru = ketQuaLuu.NguonLuuTru,
                    googleDriveFileId = ketQuaLuu.GoogleDriveFileId
                }
            });
        }
        catch (Exception ex)
        {
            return StatusCode(502, new
            {
                thanhCong = false,
                thongBao = ex.GetBaseException().Message
            });
        }
    }

    [HttpPut("don-hang/{maDonHang:long}/hoan-thanh")]
    public async Task<IActionResult> HoanThanh(long maDonHang, [FromBody] HoanThanhYeuCau? request)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        var anhUrl = request?.AnhXacNhanGiao?.Trim();
        if (string.IsNullOrWhiteSpace(anhUrl))
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chụp 1 ảnh xác nhận giao hàng trước khi hoàn thành đơn." });

        if (anhUrl.Length > 500)
            return BadRequest(new { thanhCong = false, thongBao = "Đường dẫn ảnh xác nhận không hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await DamBaoCotAnhXacNhanGiaoAsync(_db);

        var g = await _db.GiaoHangs
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.MaCuaHangNavigation)
            .Include(x => x.MaDonHangNavigation).ThenInclude(d => d.ThanhToan)
            .FirstOrDefaultAsync(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId.Value);
        if (g is null)
            return NotFound(new { thanhCong = false, thongBao = "Đơn không được giao cho bạn." });
        if (g.TrangThai != "DA_LAY_MON" || g.MaDonHangNavigation.TrangThai != "DANG_GIAO")
            return Conflict(new { thanhCong = false, thongBao = "Chỉ được hoàn thành đơn sau khi đã lấy món." });

        var now = DateTime.Now;
        g.TrangThai = "DA_GIAO";
        g.ThoiGianHoanThanh = now;
        _db.Entry(g).Property("AnhXacNhanGiao").CurrentValue = anhUrl;
        g.MaDonHangNavigation.TrangThai = "HOAN_THANH";
        await _db.SaveChangesAsync();

        // Tính tổng tiền ship hôm nay của tài xế sau khi hoàn tất đơn này
        var dauNgay = now.Date;
        var homNayList = await _db.GiaoHangs.AsNoTracking()
            .Where(x => x.MaShipper == shipperId.Value &&
                        (x.TrangThai == "DA_GIAO" || x.MaDonHangNavigation.TrangThai == "HOAN_THANH"))
            .Select(x => new
            {
                x.MaDonHangNavigation.PhiGiaoHang,
                Moc = x.ThoiGianHoanThanh ?? x.ThoiGianNhanDon ?? x.MaDonHangNavigation.NgayDat
            })
            .Where(x => x.Moc >= dauNgay)
            .ToListAsync();

        var doanhThuHomNay = homNayList.Sum(x => x.PhiGiaoHang);
        var soDonHomNay = homNayList.Count;

        // Giải phóng slot giao -> tự kiểm tra điều phối tiếp đơn chờ (nếu có)
        await _dieuPhoi.DieuPhoiTatCaDonChoAsync();

        var don = g.MaDonHangNavigation;
        var tongThanhToan = don.TongThanhToan ?? (don.TongTienMon + don.PhiGiaoHang - don.TienGiamGia);
        var tienShip = don.PhiGiaoHang;

        return Ok(new
        {
            thanhCong = true,
            thongBao = $"Giao hàng thành công! Bạn nhận được {tienShip:N0}đ tiền ship.",
            duLieu = new
            {
                maDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(don.MaDonHienThi, don.MaDonHang),
                tenCuaHang = don.MaCuaHangNavigation.TenCuaHang,
                trangThai = "HOAN_THANH",
                trangThaiGiao = "DA_GIAO",
                anhXacNhanGiao = anhUrl,
                tienShipNhanDuoc = tienShip,
                phiGiaoHang = tienShip,
                tongThanhToan,
                phuongThucThanhToan = don.ThanhToan == null ? "COD" : don.ThanhToan.PhuongThuc,
                doanhThuHomNay,
                soDonHomNay,
                thoiGianHoanThanh = g.ThoiGianHoanThanh
            }
        });
    }

    // 9. Thống kê doanh thu tiền ship theo ngày và theo tháng cho Shipper
    [HttpGet("thong-ke")]
    public async Task<IActionResult> ThongKe(
        [FromQuery] string cheDo = "ngay",
        [FromQuery] string? ngay = null,
        [FromQuery] int? thang = null,
        [FromQuery] int? nam = null)
    {
        var shipperId = ShipperId();
        if (!shipperId.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT shipper không hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);

        var mode = (cheDo ?? "ngay").Trim().ToLowerInvariant();
        if (mode != "ngay" && mode != "thang")
            mode = "ngay";

        var now = DateTime.Now;
        var homNay = now.Date;

        DateTime ngayChon = homNay;
        if (!string.IsNullOrWhiteSpace(ngay) && DateTime.TryParse(ngay, out var parsedDate))
            ngayChon = parsedDate.Date;

        int namChon = nam is >= 2020 and <= 2100 ? nam.Value : now.Year;
        int thangChon = thang is >= 1 and <= 12 ? thang.Value : now.Month;

        var rawAll = await _db.GiaoHangs.AsNoTracking()
            .Where(g => g.MaShipper == shipperId.Value &&
                        (g.TrangThai == "DA_GIAO" || g.MaDonHangNavigation.TrangThai == "HOAN_THANH"))
            .Select(g => new
            {
                g.MaDonHang,
                g.MaDonHangNavigation.MaDonHienThi,
                TenCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = g.MaDonHangNavigation.MaCuaHangNavigation.HinhAnh ?? g.MaDonHangNavigation.MaCuaHangNavigation.MaChuCuaHangNavigation.AnhDaiDien,
                g.MaDonHangNavigation.DiaChiGiao,
                g.MaDonHangNavigation.PhiGiaoHang,
                g.MaDonHangNavigation.TongTienMon,
                g.MaDonHangNavigation.TienGiamGia,
                g.MaDonHangNavigation.TongThanhToan,
                PhuongThucThanhToan = g.MaDonHangNavigation.ThanhToan == null ? "COD" : g.MaDonHangNavigation.ThanhToan.PhuongThuc,
                g.ThoiGianHoanThanh,
                g.ThoiGianNhanDon,
                g.MaDonHangNavigation.NgayDat
            })
            .ToListAsync();

        var tatCa = rawAll.Select(x => new
        {
            x.MaDonHang,
            MaDonHienThi = MaDonHangHelper.DinhDang(x.MaDonHienThi, x.MaDonHang),
            x.TenCuaHang,
            x.HinhAnhCuaHang,
            x.DiaChiGiao,
            x.PhiGiaoHang,
            TongThanhToan = x.TongThanhToan ?? (x.TongTienMon + x.PhiGiaoHang - x.TienGiamGia),
            x.PhuongThucThanhToan,
            MocThoiGian = x.ThoiGianHoanThanh ?? x.ThoiGianNhanDon ?? x.NgayDat
        }).ToList();

        // Tổng quan nhanh
        var dsHomNay = tatCa.Where(x => x.MocThoiGian.Date == homNay).ToList();
        var dsThangNay = tatCa.Where(x => x.MocThoiGian.Year == now.Year && x.MocThoiGian.Month == now.Month).ToList();

        decimal doanhThuHomNay = dsHomNay.Sum(x => x.PhiGiaoHang);
        int soDonHomNay = dsHomNay.Count;
        decimal doanhThuThangNay = dsThangNay.Sum(x => x.PhiGiaoHang);
        int soDonThangNay = dsThangNay.Count;
        decimal tongDoanhThuTatCa = tatCa.Sum(x => x.PhiGiaoHang);
        int tongDonHoanThanh = tatCa.Count;

        // Dữ liệu theo kỳ đang chọn (Ngày hoặc Tháng)
        var dsKy = (mode == "ngay"
            ? tatCa.Where(x => x.MocThoiGian.Date == ngayChon)
            : tatCa.Where(x => x.MocThoiGian.Year == namChon && x.MocThoiGian.Month == thangChon))
            .OrderByDescending(x => x.MocThoiGian)
            .ToList();

        decimal doanhThuKy = dsKy.Sum(x => x.PhiGiaoHang);
        int soDonKy = dsKy.Count;
        decimal trungBinhMoiDon = soDonKy > 0 ? Math.Round(doanhThuKy / soDonKy, 0) : 0m;
        decimal tongGiaTriDonKy = dsKy.Sum(x => x.TongThanhToan);

        var bieuDo = new List<object>();
        var chiTietNgayTrongThang = new List<object>();

        if (mode == "ngay")
        {
            // Biểu đồ 7 ngày liên tiếp kết thúc tại ngày đang chọn
            for (int offset = 6; offset >= 0; offset--)
            {
                var d = ngayChon.AddDays(-offset);
                var donNgay = tatCa.Where(x => x.MocThoiGian.Date == d).ToList();
                bieuDo.Add(new
                {
                    nhan = $"{d:dd/MM}",
                    ngay = d.ToString("yyyy-MM-dd"),
                    doanhThu = donNgay.Sum(x => x.PhiGiaoHang),
                    soDon = donNgay.Count,
                    dangChon = d == ngayChon
                });
            }
        }
        else
        {
            // Biểu đồ 6 tháng gần nhất kết thúc tại tháng/năm đang chọn
            var mocThangChon = new DateTime(namChon, thangChon, 1);
            for (int offset = 5; offset >= 0; offset--)
            {
                var m = mocThangChon.AddMonths(-offset);
                var donThang = tatCa.Where(x => x.MocThoiGian.Year == m.Year && x.MocThoiGian.Month == m.Month).ToList();
                bieuDo.Add(new
                {
                    nhan = $"T{m.Month}/{m.Year % 100:D2}",
                    thang = m.Month,
                    nam = m.Year,
                    doanhThu = donThang.Sum(x => x.PhiGiaoHang),
                    soDon = donThang.Count,
                    dangChon = m.Year == namChon && m.Month == thangChon
                });
            }

            // Chi tiết doanh thu từng ngày trong tháng đang chọn
            chiTietNgayTrongThang = dsKy
                .GroupBy(x => x.MocThoiGian.Date)
                .OrderByDescending(g => g.Key)
                .Select(g => (object)new
                {
                    ngay = g.Key.ToString("yyyy-MM-dd"),
                    nhanNgay = g.Key.ToString("dd/MM/yyyy"),
                    soDon = g.Count(),
                    doanhThu = g.Sum(x => x.PhiGiaoHang)
                })
                .ToList();
        }

        var danhSachDon = dsKy.Take(100).Select(x => new
        {
            maDonHang = x.MaDonHang,
            maDonHienThi = x.MaDonHienThi,
            tenCuaHang = x.TenCuaHang,
            hinhAnhCuaHang = x.HinhAnhCuaHang,
            diaChiGiao = x.DiaChiGiao,
            phiGiaoHang = x.PhiGiaoHang,
            tongThanhToan = x.TongThanhToan,
            phuongThucThanhToan = x.PhuongThucThanhToan,
            thoiGianHoanThanh = x.MocThoiGian
        }).ToList();

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                cheDo = mode,
                nhanKy = mode == "ngay" ? ngayChon.ToString("dd/MM/yyyy") : $"Tháng {thangChon:D2}/{namChon}",
                ngay = ngayChon.ToString("yyyy-MM-dd"),
                thang = thangChon,
                nam = namChon,
                doanhThuHomNay,
                soDonHomNay,
                doanhThuThangNay,
                soDonThangNay,
                tongDoanhThuTatCa,
                tongDonHoanThanh,
                doanhThuKy,
                soDonKy,
                trungBinhMoiDon,
                tongGiaTriDonKy,
                bieuDo,
                chiTietNgayTrongThang,
                danhSachDon
            }
        });
    }
}
