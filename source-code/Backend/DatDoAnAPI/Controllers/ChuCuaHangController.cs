using System.ComponentModel.DataAnnotations;
using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using DatDoAnAPI.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "CHU_CUA_HANG")]
[Route("api/chu-cua-hang")]
public sealed class ChuCuaHangController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    private readonly IConfiguration _cauHinh;
    private readonly DieuPhoiShipperService _dieuPhoi;

    public ChuCuaHangController(
        DatDoAnDbContext db,
        IConfiguration cauHinh,
        DieuPhoiShipperService dieuPhoi)
    {
        _db = db;
        _cauHinh = cauHinh;
        _dieuPhoi = dieuPhoi;
    }

    private long? MaChuCuaHang()
    {
        var value = User.FindFirstValue("sub")
            ?? User.FindFirstValue(ClaimTypes.NameIdentifier);

        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    private static string? ChonAnhChung(string? anhDaiDien, string? hinhAnhCuaHang)
    {
        if (!string.IsNullOrWhiteSpace(hinhAnhCuaHang))
            return hinhAnhCuaHang.Trim();
        if (!string.IsNullOrWhiteSpace(anhDaiDien))
            return anhDaiDien.Trim();
        return null;
    }

    private async Task<CuaHang?> TimCuaHangDuyNhatCuaToi(
        long maChu,
        bool asNoTracking = false,
        bool kemChuQuan = false)
    {
        IQueryable<CuaHang> query = asNoTracking
            ? _db.CuaHangs.AsNoTracking()
            : _db.CuaHangs;
        if (kemChuQuan)
            query = query.Include(c => c.MaChuCuaHangNavigation);

        return await query
            .Where(c => c.MaChuCuaHang == maChu)
            .OrderBy(c => c.MaCuaHang)
            .FirstOrDefaultAsync();
    }

    private async Task<CuaHang?> TimCuaHangCuaToi(long maCuaHang, long maChu)
    {
        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu);
        if (cuaHang == null || cuaHang.MaCuaHang != maCuaHang)
            return null;
        return cuaHang;
    }

    private async Task<MonAn?> TimMonAnCuaToi(long maMonAn, long maChu)
    {
        return await _db.MonAns
            .Include(m => m.MaDanhMucNavigation)
            .ThenInclude(d => d.MaCuaHangNavigation)
            .FirstOrDefaultAsync(m =>
                m.MaMonAn == maMonAn &&
                m.MaDanhMucNavigation.MaCuaHangNavigation.MaChuCuaHang == maChu);
    }

    private async Task<DanhMuc?> TimDanhMucCuaToi(long maDanhMuc, long maChu)
    {
        return await _db.DanhMucs
            .Include(d => d.MaCuaHangNavigation)
            .FirstOrDefaultAsync(d =>
                d.MaDanhMuc == maDanhMuc &&
                d.MaCuaHangNavigation.MaChuCuaHang == maChu);
    }

    private async Task<(string? TenFile, string? UrlAnh, IActionResult? Loi)> LuuFileAnhAsync(
        IFormFile? file,
        string tienTo = "")
    {
        if (file == null || file.Length == 0)
            return (null, null, BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng chọn ảnh."
            }));

        if (file.Length > 5 * 1024 * 1024)
            return (null, null, BadRequest(new
            {
                thanhCong = false,
                thongBao = "Ảnh không được vượt quá 5 MB."
            }));

        var duoiFile = Path.GetExtension(file.FileName).ToLowerInvariant();
        var dinhDangHopLe = new[] { ".jpg", ".jpeg", ".png", ".webp" };

        if (!dinhDangHopLe.Contains(duoiFile))
            return (null, null, BadRequest(new
            {
                thanhCong = false,
                thongBao = "Chỉ chấp nhận JPG, JPEG, PNG và WEBP."
            }));

        var thuMuc = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruAnhMonAn:ThuMuc"],
            Path.Combine("uploads", "mon-an"));

        var tenFile = $"{tienTo}{Guid.NewGuid():N}{duoiFile}";
        Directory.CreateDirectory(thuMuc);
        var duongDan = Path.Combine(thuMuc, tenFile);

        await using (var stream = new FileStream(duongDan, FileMode.CreateNew))
        {
            await file.CopyToAsync(stream);
        }

        var urlAnh = $"{Request.Scheme}://{Request.Host}/uploads/mon-an/{tenFile}";
        return (tenFile, urlAnh, null);
    }

    // -------------------- HO SO & ANH DAI DIEN CHU CUA HANG --------------------

    [HttpGet("ho-so")]
    public async Task<IActionResult> LayHoSo()
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var nd = await _db.NguoiDungs.AsNoTracking()
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maChu.Value);
        if (nd == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy thông tin tài khoản." });

        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu.Value, asNoTracking: true);
        var anhChung = ChonAnhChung(nd.AnhDaiDien, cuaHang?.HinhAnh);

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maNguoiDung = nd.MaNguoiDung,
                hoTen = nd.HoTen,
                email = nd.Email,
                soDienThoai = nd.SoDienThoai,
                anhDaiDien = anhChung,
                hinhAnh = anhChung
            }
        });
    }

    [HttpPost("ho-so/anh-dai-dien")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(6 * 1024 * 1024)]
    public async Task<IActionResult> UploadAnhDaiDien(IFormFile? file)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được chủ cửa hàng." });

        var nd = await _db.NguoiDungs.FirstOrDefaultAsync(x => x.MaNguoiDung == maChu.Value);
        if (nd == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy thông tin tài khoản." });

        var (tenFile, urlAnh, loi) = await LuuFileAnhAsync(file, "avatar-");
        if (loi != null) return loi;

        // Đồng bộ 1 ảnh duy nhất cho cả tài khoản chủ quán và cửa hàng.
        nd.AnhDaiDien = urlAnh;
        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu.Value);
        if (cuaHang != null)
        {
            cuaHang.HinhAnh = urlAnh;
        }
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã cập nhật ảnh đại diện dùng chung cho chủ quán và cửa hàng.",
            duLieu = new
            {
                tenFile,
                anhDaiDien = urlAnh,
                hinhAnh = urlAnh
            }
        });
    }

    // -------------------- QUAN LY CUA HANG --------------------

    [HttpGet("cua-hang")]
    public async Task<IActionResult> LayCuaHangCuaToi()
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        // Mỗi tài khoản chủ cửa hàng chỉ quản lý duy nhất 1 cửa hàng (quan hệ 1-1).
        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu.Value, asNoTracking: true, kemChuQuan: true);
        var data = cuaHang == null
            ? Array.Empty<object>()
            : new object[]
            {
                new
                {
                    maCuaHang = cuaHang.MaCuaHang,
                    tenCuaHang = cuaHang.TenCuaHang,
                    moTa = cuaHang.MoTa,
                    diaChi = cuaHang.DiaChi,
                    viDo = cuaHang.ViDo,
                    kinhDo = cuaHang.KinhDo,
                    soDienThoai = cuaHang.SoDienThoai,
                    hinhAnh = ChonAnhChung(cuaHang.MaChuCuaHangNavigation?.AnhDaiDien, cuaHang.HinhAnh),
                    gioMoCua = cuaHang.GioMoCua,
                    gioDongCua = cuaHang.GioDongCua,
                    trangThai = cuaHang.TrangThai
                }
            };

        return Ok(new { thanhCong = true, duLieu = data });
    }

    [HttpGet("cua-hang/cua-toi")]
    public async Task<IActionResult> CuaHangDuyNhatCuaToi()
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu.Value, asNoTracking: true, kemChuQuan: true);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Tài khoản chưa được gắn với cửa hàng nào." });

        var anhChung = ChonAnhChung(cuaHang.MaChuCuaHangNavigation?.AnhDaiDien, cuaHang.HinhAnh);

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maCuaHang = cuaHang.MaCuaHang,
                tenCuaHang = cuaHang.TenCuaHang,
                moTa = cuaHang.MoTa,
                diaChi = cuaHang.DiaChi,
                viDo = cuaHang.ViDo,
                kinhDo = cuaHang.KinhDo,
                soDienThoai = cuaHang.SoDienThoai,
                hinhAnh = anhChung,
                gioMoCua = cuaHang.GioMoCua,
                gioDongCua = cuaHang.GioDongCua,
                trangThai = cuaHang.TrangThai
            }
        });
    }

    [HttpGet("cua-hang/{maCuaHang:long}")]
    public async Task<IActionResult> ChiTietCuaHang(long maCuaHang)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var cuaHang = await TimCuaHangDuyNhatCuaToi(maChu.Value, asNoTracking: true, kemChuQuan: true);
        if (cuaHang == null || cuaHang.MaCuaHang != maCuaHang)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng thuộc tài khoản của bạn." });

        var anhChung = ChonAnhChung(cuaHang.MaChuCuaHangNavigation?.AnhDaiDien, cuaHang.HinhAnh);

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maCuaHang = cuaHang.MaCuaHang,
                tenCuaHang = cuaHang.TenCuaHang,
                moTa = cuaHang.MoTa,
                diaChi = cuaHang.DiaChi,
                viDo = cuaHang.ViDo,
                kinhDo = cuaHang.KinhDo,
                soDienThoai = cuaHang.SoDienThoai,
                hinhAnh = anhChung,
                gioMoCua = cuaHang.GioMoCua,
                gioDongCua = cuaHang.GioDongCua,
                trangThai = cuaHang.TrangThai
            }
        });
    }

    [HttpPost("cua-hang/{maCuaHang:long}/upload-anh")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(6 * 1024 * 1024)]
    public async Task<IActionResult> UploadAnhCuaHang(long maCuaHang, IFormFile? file)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được chủ cửa hàng." });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });

        var (tenFile, urlAnh, loi) = await LuuFileAnhAsync(file, "cua-hang-");
        if (loi != null) return loi;

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Tải ảnh cửa hàng thành công.",
            duLieu = new
            {
                tenFile,
                hinhAnh = urlAnh
            }
        });
    }

    public sealed class CapNhatCuaHangYeuCau
    {
        [Required, StringLength(150, MinimumLength = 2)]
        public string TenCuaHang { get; set; } = "";

        public string? MoTa { get; set; }

        [Required, StringLength(300, MinimumLength = 5)]
        public string DiaChi { get; set; } = "";

        public decimal? ViDo { get; set; }
        public decimal? KinhDo { get; set; }

        [StringLength(15)]
        public string? SoDienThoai { get; set; }

        [StringLength(500)]
        public string? HinhAnh { get; set; }

        public TimeOnly? GioMoCua { get; set; }
        public TimeOnly? GioDongCua { get; set; }
    }

    [HttpPut("cua-hang/{maCuaHang:long}")]
    public async Task<IActionResult> CapNhatCuaHang(long maCuaHang, [FromBody] CapNhatCuaHangYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        if (maCuaHang <= 0 ||
            (request.ViDo.HasValue && (request.ViDo.Value < -90m || request.ViDo.Value > 90m)) ||
            (request.KinhDo.HasValue && (request.KinhDo.Value < -180m || request.KinhDo.Value > 180m)) ||
            (request.MoTa != null && request.MoTa.Length > 4000))
            return BadRequest(new { thanhCong = false, thongBao = "Thông tin cửa hàng hoặc tọa độ không hợp lệ." });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng thuộc tài khoản của bạn." });

        cuaHang.TenCuaHang = request.TenCuaHang.Trim();
        cuaHang.MoTa = string.IsNullOrWhiteSpace(request.MoTa) ? null : request.MoTa.Trim();
        cuaHang.DiaChi = request.DiaChi.Trim();
        cuaHang.ViDo = request.ViDo;
        cuaHang.KinhDo = request.KinhDo;
        var anhChung = string.IsNullOrWhiteSpace(request.HinhAnh) ? null : request.HinhAnh.Trim();
        cuaHang.SoDienThoai = string.IsNullOrWhiteSpace(request.SoDienThoai) ? null : request.SoDienThoai.Trim();
        cuaHang.HinhAnh = anhChung;
        cuaHang.GioMoCua = request.GioMoCua;
        cuaHang.GioDongCua = request.GioDongCua;

        // Đồng bộ 1 ảnh duy nhất với tài khoản chủ quán.
        var chuQuan = await _db.NguoiDungs.FirstOrDefaultAsync(x => x.MaNguoiDung == maChu.Value);
        if (chuQuan != null)
        {
            chuQuan.AnhDaiDien = anhChung;
        }

        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, thongBao = "Cập nhật thông tin cửa hàng thành công." });
    }

    public sealed class DoiTrangThaiCuaHangYeuCau
    {
        public string? TrangThai { get; set; }
        public bool? DangMoCua { get; set; }
        [StringLength(200)]
        public string? LyDo { get; set; }
    }

    // Chủ quán tự bật mở cửa bán hàng (HOAT_DONG) hoặc đóng cửa tạm thời khi quá tải/hết hàng (TAM_NGUNG).
    [HttpPut("cua-hang/{maCuaHang:long}/trang-thai")]
    public async Task<IActionResult> DoiTrangThaiMoDongCua(
        long maCuaHang,
        [FromBody] DoiTrangThaiCuaHangYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        if (maCuaHang <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });

        string? trangThaiMoi = request?.TrangThai?.Trim().ToUpperInvariant();
        if (string.IsNullOrWhiteSpace(trangThaiMoi) && request?.DangMoCua.HasValue == true)
        {
            trangThaiMoi = request.DangMoCua.Value ? "HOAT_DONG" : "TAM_NGUNG";
        }

        if (trangThaiMoi is not ("HOAT_DONG" or "TAM_NGUNG"))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trạng thái cửa hàng chỉ được chuyển giữa HOAT_DONG (mở cửa) và TAM_NGUNG (đóng cửa)."
            });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng thuộc tài khoản của bạn." });

        if (cuaHang.TrangThai == "BI_KHOA")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Cửa hàng đang bị quản trị viên khóa, không thể tự mở cửa."
            });

        cuaHang.TrangThai = trangThaiMoi;
        await _db.SaveChangesAsync();

        var lyDo = request?.LyDo?.Trim();
        var dangMo = cuaHang.TrangThai == "HOAT_DONG";
        var thongBao = dangMo
            ? "Đã mở cửa cửa hàng. Khách hàng có thể đặt món ngay bây giờ."
            : string.IsNullOrWhiteSpace(lyDo)
                ? "Đã đóng cửa cửa hàng tạm thời. Ngừng nhận đơn hàng mới."
                : $"Đã đóng cửa cửa hàng ({lyDo}). Ngừng nhận đơn hàng mới.";

        return Ok(new
        {
            thanhCong = true,
            thongBao,
            duLieu = new
            {
                maCuaHang = cuaHang.MaCuaHang,
                tenCuaHang = cuaHang.TenCuaHang,
                trangThai = cuaHang.TrangThai,
                dangMoCua = dangMo,
                lyDo = dangMo ? null : lyDo
            }
        });
    }

    // -------------------- QUAN LY DANH MUC --------------------

    [HttpGet("danh-muc")]
    public async Task<IActionResult> LayDanhMuc([FromQuery] long? maCuaHang)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var query = _db.DanhMucs.AsNoTracking()
            .Where(d => d.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);

        if (maCuaHang.HasValue)
        {
            if (maCuaHang.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });

            query = query.Where(d => d.MaCuaHang == maCuaHang.Value);
        }

        var data = await query.OrderBy(d => d.MaCuaHang).ThenBy(d => d.TenDanhMuc)
            .Select(d => new
            {
                maDanhMuc = d.MaDanhMuc,
                maCuaHang = d.MaCuaHang,
                tenDanhMuc = d.TenDanhMuc,
                moTa = d.MoTa
            }).ToListAsync();

        return Ok(new { thanhCong = true, duLieu = data });
    }

    public sealed class DanhMucYeuCau
    {
        [Required, StringLength(100, MinimumLength = 1)]
        public string TenDanhMuc { get; set; } = "";

        [StringLength(255)]
        public string? MoTa { get; set; }
    }

    [HttpPost("cua-hang/{maCuaHang:long}/danh-muc")]
    public async Task<IActionResult> ThemDanhMuc(long maCuaHang, [FromBody] DanhMucYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        if (maCuaHang <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng thuộc tài khoản của bạn." });

        var ten = request.TenDanhMuc.Trim();
        var daTonTai = await _db.DanhMucs.AnyAsync(d =>
            d.MaCuaHang == maCuaHang && d.TenDanhMuc == ten);
        if (daTonTai)
            return Conflict(new { thanhCong = false, thongBao = "Tên danh mục đã tồn tại trong cửa hàng." });

        var danhMuc = new DanhMuc
        {
            MaCuaHang = maCuaHang,
            TenDanhMuc = ten,
            MoTa = string.IsNullOrWhiteSpace(request.MoTa) ? null : request.MoTa.Trim()
        };

        _db.DanhMucs.Add(danhMuc);
        await _db.SaveChangesAsync();

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Thêm danh mục thành công.",
            duLieu = new { maDanhMuc = danhMuc.MaDanhMuc }
        });
    }

    [HttpPut("danh-muc/{maDanhMuc:long}")]
    public async Task<IActionResult> CapNhatDanhMuc(long maDanhMuc, [FromBody] DanhMucYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var danhMuc = await TimDanhMucCuaToi(maDanhMuc, maChu.Value);
        if (danhMuc == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy danh mục thuộc cửa hàng của bạn." });

        var ten = request.TenDanhMuc.Trim();
        var trungTen = await _db.DanhMucs.AnyAsync(d =>
            d.MaCuaHang == danhMuc.MaCuaHang &&
            d.MaDanhMuc != maDanhMuc &&
            d.TenDanhMuc == ten);
        if (trungTen)
            return Conflict(new { thanhCong = false, thongBao = "Tên danh mục đã tồn tại trong cửa hàng." });

        danhMuc.TenDanhMuc = ten;
        danhMuc.MoTa = string.IsNullOrWhiteSpace(request.MoTa) ? null : request.MoTa.Trim();
        await _db.SaveChangesAsync();

        return Ok(new { thanhCong = true, thongBao = "Cập nhật danh mục thành công." });
    }

    [HttpDelete("danh-muc/{maDanhMuc:long}")]
    public async Task<IActionResult> XoaDanhMuc(long maDanhMuc)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var danhMuc = await TimDanhMucCuaToi(maDanhMuc, maChu.Value);
        if (danhMuc == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy danh mục thuộc cửa hàng của bạn." });

        var coMonAn = await _db.MonAns.AnyAsync(m => m.MaDanhMuc == maDanhMuc);
        if (coMonAn)
            return Conflict(new { thanhCong = false, thongBao = "Danh mục vẫn còn món ăn. Hãy chuyển hoặc xóa mềm các món trước." });

        _db.DanhMucs.Remove(danhMuc);
        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, thongBao = "Xóa danh mục thành công." });
    }

    [HttpPost("cua-hang/{maCuaHang:long}/mon-an/upload-anh")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(6 * 1024 * 1024)]
    public async Task<IActionResult> UploadAnhMonAn(
        long maCuaHang,
        IFormFile? file)
    {
        var maChu = MaChuCuaHang();

        if (!maChu.HasValue)
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Không xác định được chủ cửa hàng."
            });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });

        var (tenFile, urlAnh, loi) = await LuuFileAnhAsync(file);
        if (loi != null) return loi;

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Tải ảnh món ăn thành công.",
            duLieu = new
            {
                tenFile,
                hinhAnh = urlAnh
            }
        });
    }

    private const int SoAnhMonAnToiDa = 5;

    [HttpPost("cua-hang/{maCuaHang:long}/mon-an/upload-nhieu-anh")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(30 * 1024 * 1024)]
    [RequestFormLimits(MultipartBodyLengthLimit = 30 * 1024 * 1024)]
    public async Task<IActionResult> UploadNhieuAnhMonAn(
        long maCuaHang,
        [FromForm] List<IFormFile>? files)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Không xác định được chủ cửa hàng."
            });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });

        if (files == null || files.Count == 0)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng chọn ít nhất 1 ảnh."
            });

        if (files.Count > SoAnhMonAnToiDa)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = $"Mỗi lần chỉ được tải tối đa {SoAnhMonAnToiDa} ảnh."
            });

        var dinhDangHopLe = new[] { ".jpg", ".jpeg", ".png", ".webp" };
        foreach (var f in files)
        {
            if (f == null || f.Length == 0)
                return BadRequest(new { thanhCong = false, thongBao = "Có tệp ảnh trống." });
            if (f.Length > 5 * 1024 * 1024)
                return BadRequest(new { thanhCong = false, thongBao = "Mỗi ảnh không được vượt quá 5 MB." });
            var duoi = Path.GetExtension(f.FileName).ToLowerInvariant();
            if (!dinhDangHopLe.Contains(duoi))
                return BadRequest(new { thanhCong = false, thongBao = "Chỉ chấp nhận ảnh JPG, JPEG, PNG và WEBP." });
        }

        var dsUrl = new List<string>();
        foreach (var file in files)
        {
            var (_, urlAnh, loi) = await LuuFileAnhAsync(file);
            if (loi != null) return loi;
            if (!string.IsNullOrWhiteSpace(urlAnh))
                dsUrl.Add(urlAnh);
        }

        return Ok(new
        {
            thanhCong = true,
            thongBao = $"Đã tải lên {dsUrl.Count} ảnh món ăn.",
            duLieu = new
            {
                danhSachAnh = dsUrl
            }
        });
    }

    // -------------------- QUAN LY MON AN --------------------

    [HttpGet("mon-an")]
    public async Task<IActionResult> LayMonAn([FromQuery] long? maCuaHang, [FromQuery] long? maDanhMuc)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        await HinhAnhMonAnHelper.DamBaoBangAsync(_db);

        var query = _db.MonAns.AsNoTracking()
            .Where(m => m.MaDanhMucNavigation.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);

        if (maCuaHang.HasValue)
        {
            if (maCuaHang.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });
            query = query.Where(m => m.MaDanhMucNavigation.MaCuaHang == maCuaHang.Value);
        }
        if (maDanhMuc.HasValue)
        {
            if (maDanhMuc.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Mã danh mục không hợp lệ." });
            query = query.Where(m => m.MaDanhMuc == maDanhMuc.Value);
        }

        var dsMon = await query.OrderBy(m => m.MaDanhMuc).ThenBy(m => m.MaMonAn)
            .Select(m => new
            {
                maMonAn = m.MaMonAn,
                maDanhMuc = m.MaDanhMuc,
                maCuaHang = m.MaDanhMucNavigation.MaCuaHang,
                tenDanhMuc = m.MaDanhMucNavigation.TenDanhMuc,
                tenMonAn = m.TenMonAn,
                moTa = m.MoTa,
                gia = m.Gia,
                hinhAnh = m.HinhAnh,
                trangThai = m.TrangThai
            }).ToListAsync();

        var ids = dsMon.Select(x => x.maMonAn).ToList();
        var anhMap = ids.Count == 0
            ? new Dictionary<long, List<HinhAnhMonAn>>()
            : (await _db.HinhAnhMonAns.AsNoTracking()
                .Where(h => ids.Contains(h.MaMonAn))
                .OrderByDescending(h => h.LaAnhChinh)
                .ThenBy(h => h.ThuTu)
                .ThenBy(h => h.MaHinhAnh)
                .ToListAsync())
                .GroupBy(h => h.MaMonAn)
                .ToDictionary(g => g.Key, g => g.ToList());

        var data = dsMon.Select(m =>
        {
            var dsAnh = anhMap.TryGetValue(m.maMonAn, out var list) && list.Count > 0
                ? list.Select(h => new
                {
                    maHinhAnh = h.MaHinhAnh,
                    duongDanAnh = h.DuongDanAnh,
                    laAnhChinh = h.LaAnhChinh,
                    thuTu = h.ThuTu
                }).ToList()
                : new[] { m.hinhAnh }
                    .Where(u => !string.IsNullOrWhiteSpace(u))
                    .Select(u => new
                    {
                        maHinhAnh = 0L,
                        duongDanAnh = u!.Trim(),
                        laAnhChinh = true,
                        thuTu = 0
                    }).ToList();

            return new
            {
                m.maMonAn,
                m.maDanhMuc,
                m.maCuaHang,
                m.tenDanhMuc,
                m.tenMonAn,
                m.moTa,
                m.gia,
                hinhAnh = dsAnh.FirstOrDefault()?.duongDanAnh ?? m.hinhAnh,
                danhSachAnh = dsAnh,
                m.trangThai
            };
        }).ToList();

        return Ok(new { thanhCong = true, duLieu = data });
    }

    public sealed class MonAnYeuCau
    {
        public long MaDanhMuc { get; set; }

        [Required, StringLength(150, MinimumLength = 1)]
        public string TenMonAn { get; set; } = "";

        [StringLength(4000)]
        public string? MoTa { get; set; }

        [Range(typeof(decimal), "0.01", "999999999")]
        public decimal Gia { get; set; }

        [StringLength(500)]
        public string? HinhAnh { get; set; }

        public List<string>? DanhSachAnh { get; set; }

        public string TrangThai { get; set; } = "DANG_BAN";
    }

    private static bool TrangThaiMonHopLe(string? trangThai) =>
        trangThai is "DANG_BAN" or "NGUNG_BAN";

    private static List<string> ChuanHoaDanhSachAnhMon(MonAnYeuCau request)
    {
        var nguon = request.DanhSachAnh != null
            ? request.DanhSachAnh
            : (string.IsNullOrWhiteSpace(request.HinhAnh)
                ? new List<string>()
                : new List<string> { request.HinhAnh });

        return nguon
            .Where(x => !string.IsNullOrWhiteSpace(x))
            .Select(x => x.Trim())
            .Where(x => x.Length <= 500)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .Take(SoAnhMonAnToiDa)
            .ToList();
    }

    private async Task DongBoAnhMonAnAsync(MonAn mon, List<string> dsAnh)
    {
        mon.HinhAnh = dsAnh.FirstOrDefault();

        var anhCu = await _db.HinhAnhMonAns
            .Where(h => h.MaMonAn == mon.MaMonAn)
            .ToListAsync();
        if (anhCu.Count > 0)
            _db.HinhAnhMonAns.RemoveRange(anhCu);

        for (var i = 0; i < dsAnh.Count; i++)
        {
            _db.HinhAnhMonAns.Add(new HinhAnhMonAn
            {
                MaMonAn = mon.MaMonAn,
                DuongDanAnh = dsAnh[i],
                LaAnhChinh = i == 0,
                ThuTu = i
            });
        }
    }

    [HttpPost("cua-hang/{maCuaHang:long}/mon-an")]
    public async Task<IActionResult> ThemMonAn(long maCuaHang, [FromBody] MonAnYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        if (maCuaHang <= 0 || request.MaDanhMuc <= 0 || !TrangThaiMonHopLe(request.TrangThai))
            return BadRequest(new { thanhCong = false, thongBao = "Thông tin món ăn không hợp lệ." });

        await HinhAnhMonAnHelper.DamBaoBangAsync(_db);

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);
        if (cuaHang == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng thuộc tài khoản của bạn." });

        var danhMuc = await _db.DanhMucs.FirstOrDefaultAsync(d =>
            d.MaDanhMuc == request.MaDanhMuc && d.MaCuaHang == maCuaHang);
        if (danhMuc == null)
            return BadRequest(new { thanhCong = false, thongBao = "Danh mục không thuộc cửa hàng này." });

        var dsAnh = ChuanHoaDanhSachAnhMon(request);
        var mon = new MonAn
        {
            MaDanhMuc = request.MaDanhMuc,
            TenMonAn = request.TenMonAn.Trim(),
            MoTa = string.IsNullOrWhiteSpace(request.MoTa) ? null : request.MoTa.Trim(),
            Gia = request.Gia,
            HinhAnh = dsAnh.FirstOrDefault(),
            TrangThai = request.TrangThai
        };

        await using var tx = await _db.Database.BeginTransactionAsync();
        _db.MonAns.Add(mon);
        await _db.SaveChangesAsync();

        if (dsAnh.Count > 0)
        {
            await DongBoAnhMonAnAsync(mon, dsAnh);
            await _db.SaveChangesAsync();
        }
        await tx.CommitAsync();

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Thêm món ăn thành công.",
            duLieu = new { maMonAn = mon.MaMonAn }
        });
    }

    [HttpPut("mon-an/{maMonAn:long}")]
    public async Task<IActionResult> CapNhatMonAn(long maMonAn, [FromBody] MonAnYeuCau request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        if (request.MaDanhMuc <= 0 || !TrangThaiMonHopLe(request.TrangThai))
            return BadRequest(new { thanhCong = false, thongBao = "Thông tin món ăn không hợp lệ." });

        await HinhAnhMonAnHelper.DamBaoBangAsync(_db);

        var mon = await TimMonAnCuaToi(maMonAn, maChu.Value);
        if (mon == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món ăn thuộc cửa hàng của bạn." });

        var danhMuc = await _db.DanhMucs.FirstOrDefaultAsync(d =>
            d.MaDanhMuc == request.MaDanhMuc &&
            d.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);
        if (danhMuc == null)
            return BadRequest(new { thanhCong = false, thongBao = "Danh mục không thuộc cửa hàng của bạn." });

        var dsAnh = ChuanHoaDanhSachAnhMon(request);
        mon.MaDanhMuc = request.MaDanhMuc;
        mon.TenMonAn = request.TenMonAn.Trim();
        mon.MoTa = string.IsNullOrWhiteSpace(request.MoTa) ? null : request.MoTa.Trim();
        mon.Gia = request.Gia;
        mon.TrangThai = request.TrangThai;

        await using var tx = await _db.Database.BeginTransactionAsync();
        await DongBoAnhMonAnAsync(mon, dsAnh);
        await _db.SaveChangesAsync();
        await tx.CommitAsync();

        return Ok(new { thanhCong = true, thongBao = "Cập nhật món ăn thành công." });
    }

    [HttpDelete("mon-an/{maMonAn:long}")]
    public async Task<IActionResult> XoaMonAn(long maMonAn)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var mon = await TimMonAnCuaToi(maMonAn, maChu.Value);
        if (mon == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món ăn thuộc cửa hàng của bạn." });

        // Xoa mem de khong lam mat chi tiet don hang cu va khong gay loi khoa ngoai.
        mon.TrangThai = "NGUNG_BAN";
        await _db.SaveChangesAsync();

        return Ok(new { thanhCong = true, thongBao = "Đã ngừng bán món ăn." });
    }

    // -------------------- QUAN LY DON HANG CUA CUA HANG --------------------

    [HttpGet("don-hang")]
    public async Task<IActionResult> LayDonHang([FromQuery] long? maCuaHang, [FromQuery] string? trangThai)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await _dieuPhoi.HuyDonQuaHanKhongCoShipperAsync();

        var query = _db.DonHangs.AsNoTracking()
            .Where(d => d.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);

        if (maCuaHang.HasValue)
        {
            if (maCuaHang.Value <= 0)
                return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });
            query = query.Where(d => d.MaCuaHang == maCuaHang.Value);
        }
        if (!string.IsNullOrWhiteSpace(trangThai))
        {
            var trangThaiHopLe = new[]
            {
                "CHO_XAC_NHAN", "DANG_CHUAN_BI", "CHO_SHIPPER",
                "DANG_GIAO", "HOAN_THANH", "DA_HUY"
            };
            if (!trangThaiHopLe.Contains(trangThai))
                return BadRequest(new { thanhCong = false, thongBao = "Trạng thái lọc không hợp lệ." });

            query = query.Where(d => d.TrangThai == trangThai);
        }

        var raw = await query.OrderByDescending(d => d.NgayDat)
            .ThenByDescending(d => d.MaDonHang)
            .Take(100)
            .Select(d => new
            {
                d.MaDonHang,
                d.MaDonHienThi,
                d.MaCuaHang,
                TenKhachHang = d.MaKhachHangNavigation.HoTen,
                AnhDaiDienKhachHang = d.MaKhachHangNavigation.AnhDaiDien,
                TenShipper = d.GiaoHang == null ? null : d.GiaoHang.MaShipperNavigation.HoTen,
                AnhDaiDienShipper = d.GiaoHang == null ? null : d.GiaoHang.MaShipperNavigation.AnhDaiDien,
                d.TenNguoiNhan,
                d.SoDienThoaiNhan,
                d.DiaChiGiao,
                d.GhiChu,
                d.LyDoHuy,
                d.NgayDat,
                d.TrangThai,
                d.TongTienMon,
                d.PhiGiaoHang,
                d.TienGiamGia,
                MaCode = d.MaCodeKhiDat,
                d.TongThanhToan,
                PhuongThucThanhToan = d.ThanhToan == null ? null : d.ThanhToan.PhuongThuc
            }).ToListAsync();

        var choShipperIds = raw
            .Where(x => x.TrangThai == "CHO_SHIPPER")
            .Select(x => x.MaDonHang)
            .ToList();

        var tdMap = choShipperIds.Count == 0
            ? new Dictionary<long, TheoDoiChoShipper>()
            : await _db.TheoDoiChoShippers.AsNoTracking()
                .Where(x => choShipperIds.Contains(x.MaDonHang))
                .ToDictionaryAsync(x => x.MaDonHang);

        var now = DateTime.Now;
        var data = raw.Select(d =>
        {
            tdMap.TryGetValue(d.MaDonHang, out var td);
            DateTime? hanHuy = d.TrangThai == "CHO_SHIPPER"
                ? (td?.HanHuyLuc ?? d.NgayDat.AddMinutes(DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut))
                : null;
            int? giayConLai = hanHuy.HasValue
                ? Math.Max(0, (int)Math.Ceiling((hanHuy.Value - now).TotalSeconds))
                : null;

            return new
            {
                maDonHang = d.MaDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(d.MaDonHienThi, d.MaDonHang),
                maCuaHang = d.MaCuaHang,
                tenKhachHang = d.TenKhachHang,
                anhDaiDienKhachHang = d.AnhDaiDienKhachHang,
                tenShipper = d.TenShipper,
                anhDaiDienShipper = d.AnhDaiDienShipper,
                tenNguoiNhan = d.TenNguoiNhan,
                soDienThoaiNhan = d.SoDienThoaiNhan,
                diaChiGiao = d.DiaChiGiao,
                ghiChu = d.GhiChu,
                lyDoHuy = d.LyDoHuy,
                ngayDat = d.NgayDat,
                trangThai = d.TrangThai,
                tongTienMon = d.TongTienMon,
                phiGiaoHang = d.PhiGiaoHang,
                tienGiamGia = d.TienGiamGia,
                maCode = d.MaCode,
                tongThanhToan = d.TongThanhToan,
                phuongThucThanhToan = d.PhuongThucThanhToan,
                batDauChoShipperLuc = d.TrangThai == "CHO_SHIPPER" ? (td?.BatDauChoLuc ?? d.NgayDat) : (DateTime?)null,
                hanHuyKhongCoShipperLuc = hanHuy,
                giayConLaiTimShipper = giayConLai
            };
        }).ToList();

        return Ok(new { thanhCong = true, duLieu = data });
    }

    [HttpGet("don-hang/{maDonHang:long}")]
    public async Task<IActionResult> ChiTietDonHang(long maDonHang)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await _dieuPhoi.HuyDonQuaHanKhongCoShipperAsync();

        var don = await _db.DonHangs.AsNoTracking()
            .Include(d => d.MaKhachHangNavigation)
            .Include(d => d.GiaoHang).ThenInclude(g => g!.MaShipperNavigation)
            .Include(d => d.ChiTietDonHangs).ThenInclude(c => c.ToppingDaChon)
            .Include(d => d.ThanhToan)
            .FirstOrDefaultAsync(d =>
                d.MaDonHang == maDonHang &&
                d.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng thuộc cửa hàng của bạn." });

        TheoDoiChoShipper? tdCho = don.TrangThai == "CHO_SHIPPER"
            ? await _db.TheoDoiChoShippers.AsNoTracking().FirstOrDefaultAsync(x => x.MaDonHang == don.MaDonHang)
            : null;
        DateTime? hanHuyCho = don.TrangThai == "CHO_SHIPPER"
            ? (tdCho?.HanHuyLuc ?? don.NgayDat.AddMinutes(DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut))
            : null;
        int? giayConLaiCho = hanHuyCho.HasValue
            ? Math.Max(0, (int)Math.Ceiling((hanHuyCho.Value - DateTime.Now).TotalSeconds))
            : null;

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maDonHang = don.MaDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(don.MaDonHienThi, don.MaDonHang),
                maCuaHang = don.MaCuaHang,
                maKhachHang = don.MaKhachHang,
                tenKhachHang = don.MaKhachHangNavigation.HoTen,
                anhDaiDienKhachHang = don.MaKhachHangNavigation.AnhDaiDien,
                maShipper = don.GiaoHang?.MaShipper,
                tenShipper = don.GiaoHang?.MaShipperNavigation.HoTen,
                anhDaiDienShipper = don.GiaoHang?.MaShipperNavigation.AnhDaiDien,
                tenNguoiNhan = don.TenNguoiNhan,
                soDienThoaiNhan = don.SoDienThoaiNhan,
                diaChiGiao = don.DiaChiGiao,
                ghiChu = don.GhiChu,
                lyDoHuy = don.LyDoHuy,
                ngayDat = don.NgayDat,
                trangThai = don.TrangThai,
                hanHuyKhongCoShipperLuc = hanHuyCho,
                giayConLaiTimShipper = giayConLaiCho,
                tongTienMon = don.TongTienMon,
                phiGiaoHang = don.PhiGiaoHang,
                tienGiamGia = don.TienGiamGia,
                maCode = don.MaCodeKhiDat,
                tongThanhToan = don.TongThanhToan,
                phuongThucThanhToan = don.ThanhToan == null ? null : don.ThanhToan.PhuongThuc,
                trangThaiThanhToan = don.ThanhToan == null ? null : don.ThanhToan.TrangThai,
                chiTiet = don.ChiTietDonHangs.OrderBy(c => c.MaChiTietDon).Select(c => new
                {
                    maChiTietDon = c.MaChiTietDon,
                    maMonAn = c.MaMonAn,
                    tenMonAn = c.TenMonKhiDat,
                    soLuong = c.SoLuong,
                    donGia = c.DonGia,
                    thanhTien = c.ThanhTien,
                    maKhauPhan = c.MaKhauPhan,
                    tenKhauPhan = c.TenKhauPhanKhiDat,
                    topping = c.ToppingDaChon.Select(t => new { t.MaTopping, tenTopping = t.TenToppingKhiDat, giaThem = t.GiaThemKhiDat, t.SoLuong }),
                    ghiChu = c.GhiChu
                })
            }
        });
    }

    private async Task<IActionResult?> CapNhatTrangThaiDon(long maDonHang, long maChu, string trangThaiHienTai, string trangThaiMoi)
    {
        var don = await _db.DonHangs
            .Include(d => d.GiaoHang)
            .FirstOrDefaultAsync(d =>
                d.MaDonHang == maDonHang &&
                d.MaCuaHangNavigation.MaChuCuaHang == maChu);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng thuộc cửa hàng của bạn." });

        if (don.TrangThai != trangThaiHienTai)
            return Conflict(new
            {
                thanhCong = false,
                thongBao = $"Không thể chuyển đơn từ trạng thái '{don.TrangThai}' sang '{trangThaiMoi}'."
            });

        if (don.GiaoHang != null)
            return Conflict(new { thanhCong = false, thongBao = "Đơn hàng đã được phân công giao, không thể thay đổi trạng thái tại đây." });

        don.TrangThai = trangThaiMoi;
        await _db.SaveChangesAsync();

        return Ok(new { thanhCong = true, thongBao = "Cập nhật trạng thái đơn hàng thành công.", duLieu = new { maDonHang, trangThai = trangThaiMoi } });
    }

    [HttpPut("don-hang/{maDonHang:long}/xac-nhan")]
    public async Task<IActionResult> XacNhanDonHang(long maDonHang)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var kq = await CapNhatTrangThaiDon(maDonHang, maChu.Value, "CHO_XAC_NHAN", "CHO_SHIPPER");
        if (kq is OkObjectResult)
        {
            var td = await _dieuPhoi.BatDauChoShipperAsync(maDonHang);
            await _dieuPhoi.DieuPhoiTatCaDonChoAsync();
            return Ok(new
            {
                thanhCong = true,
                thongBao = $"Đã xác nhận đơn hàng và bắt đầu tìm shipper. Nếu sau {DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut} phút không có shipper nhận, hệ thống sẽ tự động hủy đơn.",
                duLieu = new
                {
                    maDonHang,
                    trangThai = "CHO_SHIPPER",
                    batDauChoShipperLuc = td.BatDauChoLuc,
                    hanHuyKhongCoShipperLuc = td.HanHuyLuc,
                    thoiGianChoToiDaPhut = DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut
                }
            });
        }
        return kq ?? StatusCode(500);
    }

    [HttpPut("don-hang/{maDonHang:long}/san-sang-giao")]
    public async Task<IActionResult> SanSangGiao(long maDonHang)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var kq = await CapNhatTrangThaiDon(maDonHang, maChu.Value, "DANG_CHUAN_BI", "CHO_SHIPPER");
        if (kq is OkObjectResult)
        {
            var td = await _dieuPhoi.BatDauChoShipperAsync(maDonHang);
            await _dieuPhoi.DieuPhoiTatCaDonChoAsync();
            return Ok(new
            {
                thanhCong = true,
                thongBao = $"Đơn đã chuyển sang chờ shipper. Nếu sau {DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut} phút không có shipper nhận, hệ thống sẽ tự động hủy đơn.",
                duLieu = new
                {
                    maDonHang,
                    trangThai = "CHO_SHIPPER",
                    batDauChoShipperLuc = td.BatDauChoLuc,
                    hanHuyKhongCoShipperLuc = td.HanHuyLuc,
                    thoiGianChoToiDaPhut = DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut
                }
            });
        }
        return kq ?? StatusCode(500);
    }

    public sealed class HuyDonCuaHangYeuCau
    {
        public string? LyDo { get; set; }
        public string? LyDoHuy { get; set; }
    }

    [HttpPut("don-hang/{maDonHang:long}/huy")]
    public async Task<IActionResult> HuyDonHang(long maDonHang, [FromBody] HuyDonCuaHangYeuCau? request)
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã chủ cửa hàng hợp lệ." });

        var lyDo = (request?.LyDo ?? request?.LyDoHuy)?.Trim();
        if (string.IsNullOrWhiteSpace(lyDo) || lyDo.Length < 3)
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn hoặc nhập lý do hủy đơn (tối thiểu 3 ký tự)." });
        if (lyDo.Length > 250)
            return BadRequest(new { thanhCong = false, thongBao = "Lý do hủy đơn tối đa 250 ký tự." });

        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);

        var don = await _db.DonHangs
            .Include(d => d.GiaoHang)
            .Include(d => d.ThanhToan)
            .FirstOrDefaultAsync(d =>
                d.MaDonHang == maDonHang &&
                d.MaCuaHangNavigation.MaChuCuaHang == maChu.Value);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng thuộc cửa hàng của bạn." });

        if (don.TrangThai is not ("CHO_XAC_NHAN" or "DANG_CHUAN_BI") || don.GiaoHang != null)
            return Conflict(new { thanhCong = false, thongBao = "Đơn hàng đã qua giai đoạn cửa hàng có thể hủy." });

        don.TrangThai = "DA_HUY";
        var noiDungLyDo = lyDo.StartsWith("Cửa hàng", StringComparison.OrdinalIgnoreCase)
            ? lyDo
            : $"Cửa hàng hủy: {lyDo}";
        don.LyDoHuy = noiDungLyDo.Length <= 300 ? noiDungLyDo : noiDungLyDo[..300];

        if (don.ThanhToan != null &&
            (don.ThanhToan.TrangThai == "CHO_XU_LY" || don.ThanhToan.TrangThai == "CHO_THANH_TOAN"))
        {
            don.ThanhToan.TrangThai = "THAT_BAI";
        }

        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã hủy đơn hàng.",
            duLieu = new { maDonHang, trangThai = don.TrangThai, lyDoHuy = don.LyDoHuy }
        });
    }

    // -------------------- CAU HINH THANH TOAN --------------------

    public sealed class CauHinhThanhToanYeuCau
    {
        public bool ChoPhepCOD { get; set; }
        public bool ChoPhepMoMo { get; set; }
        public bool ChoPhepZaloPay { get; set; }
        public bool ChoPhepVNPay { get; set; }
    }

    [HttpGet("cua-hang/{maCuaHang:long}/thanh-toan")]
    public async Task<IActionResult> LayCauHinhThanhToan(long maCuaHang)
    {
        var maChu = MaChuCuaHang();

        if (!maChu.HasValue)
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Không xác định được chủ cửa hàng."
            });

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);

        if (cuaHang == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maCuaHang = cuaHang.MaCuaHang,
                choPhepCOD = cuaHang.ChoPhepCOD,
                choPhepMoMo = cuaHang.ChoPhepMoMo,
                choPhepZaloPay = cuaHang.ChoPhepZaloPay,
                choPhepVNPay = cuaHang.ChoPhepVNPay
            }
        });
    }

    [HttpPut("cua-hang/{maCuaHang:long}/thanh-toan")]
    public async Task<IActionResult> CapNhatCauHinhThanhToan(
        long maCuaHang,
        [FromBody] CauHinhThanhToanYeuCau request)
    {
        var maChu = MaChuCuaHang();

        if (!maChu.HasValue)
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Không xác định được chủ cửa hàng."
            });

        if (maCuaHang <= 0)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Mã cửa hàng không hợp lệ."
            });

        if (!request.ChoPhepCOD &&
            !request.ChoPhepMoMo &&
            !request.ChoPhepZaloPay &&
            !request.ChoPhepVNPay)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng bật ít nhất một phương thức thanh toán."
            });
        }

        var cuaHang = await TimCuaHangCuaToi(maCuaHang, maChu.Value);

        if (cuaHang == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });

        cuaHang.ChoPhepCOD = request.ChoPhepCOD;
        cuaHang.ChoPhepMoMo = request.ChoPhepMoMo;
        cuaHang.ChoPhepZaloPay = request.ChoPhepZaloPay;
        cuaHang.ChoPhepVNPay = request.ChoPhepVNPay;

        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Cập nhật phương thức thanh toán thành công.",
            duLieu = new
            {
                choPhepCOD = cuaHang.ChoPhepCOD,
                choPhepMoMo = cuaHang.ChoPhepMoMo,
                choPhepZaloPay = cuaHang.ChoPhepZaloPay,
                choPhepVNPay = cuaHang.ChoPhepVNPay
            }
        });
    }

    // ==========================================
    // THONG KE DOANH THU CHU CUA HANG
    // ==========================================

    [HttpGet("thong-ke")]
    public async Task<IActionResult> ThongKeDoanhThu(
        [FromQuery] long? maCuaHang,
        [FromQuery] string? ky = "thang")
    {
        var maChu = MaChuCuaHang();
        if (!maChu.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được chủ cửa hàng." });

        var dsMaQuan = await _db.CuaHangs.AsNoTracking()
            .Where(c => c.MaChuCuaHang == maChu.Value && (!maCuaHang.HasValue || c.MaCuaHang == maCuaHang.Value))
            .OrderBy(c => c.MaCuaHang)
            .Take(1)
            .Select(c => c.MaCuaHang)
            .ToListAsync();

        if (dsMaQuan.Count == 0)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });

        var kyChuan = (ky ?? "thang").Trim().ToLowerInvariant();
        DateTime? tuNgay = kyChuan switch
        {
            "ngay" => DateTime.Today,
            "tuan" => DateTime.Today.AddDays(-6),
            "thang" => DateTime.Today.AddDays(-29),
            "tat_ca" => null,
            _ => DateTime.Today.AddDays(-29)
        };

        var donQuery = _db.DonHangs.AsNoTracking()
            .Where(d => dsMaQuan.Contains(d.MaCuaHang));
        if (tuNgay.HasValue)
            donQuery = donQuery.Where(d => d.NgayDat >= tuNgay.Value);

        var donList = await donQuery
            .Select(d => new
            {
                d.MaDonHang,
                d.NgayDat,
                d.TrangThai,
                d.TongTienMon,
                d.PhiGiaoHang,
                d.TienGiamGia,
                TongThanhToan = d.TongThanhToan ?? (d.TongTienMon + d.PhiGiaoHang - d.TienGiamGia)
            })
            .ToListAsync();

        var donHoanThanh = donList.Where(d => d.TrangThai == "HOAN_THANH").ToList();
        var idsHoanThanh = donHoanThanh.Select(d => d.MaDonHang).ToList();

        var topMon = idsHoanThanh.Count == 0
            ? new List<object>()
            : (await _db.ChiTietDonHangs.AsNoTracking()
                .Where(c => idsHoanThanh.Contains(c.MaDonHang))
                .Select(c => new
                {
                    c.MaMonAn,
                    c.TenMonKhiDat,
                    c.SoLuong,
                    ThanhTien = c.ThanhTien ?? (c.DonGia * c.SoLuong)
                })
                .ToListAsync())
                .GroupBy(c => new { c.MaMonAn, c.TenMonKhiDat })
                .Select(g => new
                {
                    maMonAn = g.Key.MaMonAn,
                    tenMonAn = g.Key.TenMonKhiDat,
                    tongSoLuong = g.Sum(x => x.SoLuong),
                    doanhThuMon = g.Sum(x => x.ThanhTien)
                })
                .OrderByDescending(x => x.tongSoLuong)
                .Take(5)
                .Cast<object>()
                .ToList();

        var theoNgay = donHoanThanh
            .GroupBy(d => d.NgayDat.Date)
            .OrderByDescending(g => g.Key)
            .Take(14)
            .Select(g => new
            {
                ngay = g.Key.ToString("yyyy-MM-dd"),
                soDon = g.Count(),
                doanhThu = g.Sum(x => x.TongThanhToan)
            })
            .ToList();

        var danhGiaSao = await _db.DanhGia.AsNoTracking()
            .Where(dg => dg.LoaiDanhGia == "CUA_HANG" && dg.MaCuaHang.HasValue && dsMaQuan.Contains(dg.MaCuaHang.Value))
            .Select(dg => (int)dg.SoSao)
            .ToListAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                ky = kyChuan,
                tongDon = donList.Count,
                donHoanThanh = donHoanThanh.Count,
                donDangXuLy = donList.Count(d => d.TrangThai is "CHO_XAC_NHAN" or "DANG_CHUAN_BI" or "CHO_SHIPPER" or "DANG_GIAO"),
                donDaHuy = donList.Count(d => d.TrangThai == "DA_HUY"),
                doanhThu = donHoanThanh.Sum(d => d.TongThanhToan),
                tienMonHoanThanh = donHoanThanh.Sum(d => d.TongTienMon),
                tongGiamGia = donHoanThanh.Sum(d => d.TienGiamGia),
                diemDanhGiaTrungBinh = danhGiaSao.Count == 0 ? 0.0 : Math.Round(danhGiaSao.Average(), 1),
                tongDanhGia = danhGiaSao.Count,
                topMonBanChay = topMon,
                doanhThuTheoNgay = theoNgay
            }
        });
    }
}
