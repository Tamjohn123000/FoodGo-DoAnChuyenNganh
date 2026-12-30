using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using System.Text.RegularExpressions;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using DatDoAnAPI.Services;
using FirebaseAdmin.Auth;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG,CHU_CUA_HANG,SHIPPER,QUAN_TRI_VIEN")]
[Route("api/ho-so-ca-nhan")]
public sealed class HoSoCaNhanController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    private readonly IConfiguration _cauHinh;
    private readonly PasswordHasher<NguoiDung> _boBamMatKhau = new();

    public HoSoCaNhanController(DatDoAnDbContext db, IConfiguration cauHinh)
    {
        _db = db;
        _cauHinh = cauHinh;
    }

    private long? NguoiDungId()
    {
        var value = User.FindFirst("sub")?.Value ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    private static string? ChonAnhChung(string? uuTien, string? duPhong)
    {
        if (!string.IsNullOrWhiteSpace(uuTien))
            return uuTien.Trim();
        if (!string.IsNullOrWhiteSpace(duPhong))
            return duPhong.Trim();
        return null;
    }

    private static string? ChuanHoaSoDienThoai(string? input)
    {
        if (string.IsNullOrWhiteSpace(input)) return null;
        var value = Regex.Replace(input.Trim(), @"[\s-]", "");
        if (Regex.IsMatch(value, @"^0[0-9]{9}$")) return value;
        if (Regex.IsMatch(value, @"^\+84[0-9]{9}$")) return "0" + value[3..];
        return null;
    }

    private string? DocSdtTuTokenOtp(string? rawToken, string mucDichYeuCau)
    {
        if (string.IsNullOrWhiteSpace(rawToken)) return null;

        var khoa = _cauHinh["Jwt:Key"];
        var issuer = _cauHinh["Jwt:Issuer"];
        if (string.IsNullOrWhiteSpace(khoa) || string.IsNullOrWhiteSpace(issuer))
            return null;

        try
        {
            var handler = new JwtSecurityTokenHandler { MapInboundClaims = false };
            var principal = handler.ValidateToken(
                rawToken.Trim(),
                new TokenValidationParameters
                {
                    ValidateIssuer = true,
                    ValidIssuer = issuer,
                    ValidateAudience = true,
                    ValidAudience = "FoodGoOtp",
                    ValidateLifetime = true,
                    ValidateIssuerSigningKey = true,
                    IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(khoa)),
                    ClockSkew = TimeSpan.FromMinutes(1)
                },
                out _);

            if (!string.Equals(principal.FindFirst("typ")?.Value, "OTP_VERIFIED", StringComparison.Ordinal))
                return null;

            if (!string.Equals(principal.FindFirst("mucDich")?.Value, mucDichYeuCau, StringComparison.Ordinal))
                return null;

            return ChuanHoaSoDienThoai(principal.FindFirst("phone")?.Value);
        }
        catch
        {
            return null;
        }
    }

    private bool XacMinhMatKhau(NguoiDung user, string? matKhau)
    {
        if (string.IsNullOrWhiteSpace(user.MatKhauHash) || string.IsNullOrWhiteSpace(matKhau))
            return false;
        var res = _boBamMatKhau.VerifyHashedPassword(user, user.MatKhauHash, matKhau);
        return res != PasswordVerificationResult.Failed;
    }

    public sealed class CapNhatYeuCau
    {
        public string? HoTen { get; set; }
    }

    public sealed class DoiMatKhauYeuCau
    {
        public string? MatKhauHienTai { get; set; }
        public string MatKhauMoi { get; set; } = string.Empty;
    }

    public sealed class DoiSoDienThoaiYeuCau
    {
        public string IdToken { get; set; } = string.Empty;
        public string? MatKhauHienTai { get; set; }
        public bool DongBoCuaHang { get; set; } = false;
    }

    public sealed class LienKetGoogleYeuCau
    {
        public string IdToken { get; set; } = string.Empty;
        public string? MatKhauHienTai { get; set; }
    }

    public sealed class GoLienKetGoogleYeuCau
    {
        public string? MatKhauHienTai { get; set; }
    }

    [HttpGet]
    public async Task<IActionResult> LayHoSo()
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        var user = await _db.NguoiDungs.AsNoTracking()
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);

        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        var vaiTro = user.MaVaiTroNavigation.TenVaiTro;
        var anhDaiDien = user.AnhDaiDien;

        if (vaiTro == "CHU_CUA_HANG")
        {
            var anhQuan = await _db.CuaHangs.AsNoTracking()
                .Where(c => c.MaChuCuaHang == uid.Value)
                .OrderBy(c => c.MaCuaHang)
                .Select(c => c.HinhAnh)
                .FirstOrDefaultAsync();
            anhDaiDien = ChonAnhChung(anhQuan, user.AnhDaiDien);
        }

        var lienKetGoogle = await _db.TaiKhoanLienKets.AsNoTracking()
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value && x.NhaCungCap == "FIREBASE");

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maNguoiDung = user.MaNguoiDung,
                hoTen = user.HoTen,
                email = user.Email,
                soDienThoai = user.SoDienThoai,
                anhDaiDien,
                vaiTro,
                ngayTao = user.NgayTao,
                trangThai = user.TrangThai,
                coMatKhau = !string.IsNullOrWhiteSpace(user.MatKhauHash),
                daLienKetGoogle = lienKetGoogle != null,
                ngayLienKetGoogle = lienKetGoogle?.NgayLienKet
            }
        });
    }

    [HttpPut]
    public async Task<IActionResult> CapNhat([FromBody] CapNhatYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        var hoTen = request.HoTen?.Trim();
        if (string.IsNullOrWhiteSpace(hoTen) || hoTen.Length < 2 || hoTen.Length > 100)
            return BadRequest(new { thanhCong = false, thongBao = "Họ tên phải có từ 2 đến 100 ký tự." });

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        user.HoTen = hoTen;
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã cập nhật hồ sơ.",
            duLieu = new
            {
                maNguoiDung = user.MaNguoiDung,
                hoTen = user.HoTen,
                email = user.Email,
                soDienThoai = user.SoDienThoai,
                anhDaiDien = user.AnhDaiDien,
                vaiTro = user.MaVaiTroNavigation.TenVaiTro
            }
        });
    }

    [HttpPost("anh-dai-dien")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(6 * 1024 * 1024)]
    public async Task<IActionResult> UploadAnhDaiDien(IFormFile? file)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được tài khoản." });

        if (file == null || file.Length == 0)
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn ảnh." });

        if (file.Length > 5 * 1024 * 1024)
            return BadRequest(new { thanhCong = false, thongBao = "Ảnh không được vượt quá 5 MB." });

        var duoiFile = Path.GetExtension(file.FileName).ToLowerInvariant();
        var dinhDangHopLe = new[] { ".jpg", ".jpeg", ".png", ".webp" };
        if (!dinhDangHopLe.Contains(duoiFile))
            return BadRequest(new { thanhCong = false, thongBao = "Chỉ chấp nhận ảnh JPG, JPEG, PNG và WEBP." });

        var thuMuc = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruAnhMonAn:ThuMuc"],
            Path.Combine("uploads", "mon-an"));

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        var tenFile = $"avatar-{Guid.NewGuid():N}{duoiFile}";
        Directory.CreateDirectory(thuMuc);
        var duongDan = Path.Combine(thuMuc, tenFile);

        await using (var stream = new FileStream(duongDan, FileMode.CreateNew))
        {
            await file.CopyToAsync(stream);
        }

        var urlAnh = $"{Request.Scheme}://{Request.Host}/uploads/mon-an/{tenFile}";
        user.AnhDaiDien = urlAnh;

        if (user.MaVaiTroNavigation.TenVaiTro == "CHU_CUA_HANG")
        {
            var cuaHang = await _db.CuaHangs
                .Where(c => c.MaChuCuaHang == uid.Value)
                .OrderBy(c => c.MaCuaHang)
                .FirstOrDefaultAsync();
            if (cuaHang != null)
            {
                cuaHang.HinhAnh = urlAnh;
            }
        }

        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Cập nhật ảnh đại diện thành công.",
            duLieu = new
            {
                tenFile,
                anhDaiDien = urlAnh,
                hinhAnh = urlAnh
            }
        });
    }

    // -------------------- BAO MAT TAI KHOAN (CA 4 VAI TRO) --------------------

    [HttpPut("doi-mat-khau")]
    public async Task<IActionResult> DoiMatKhau([FromBody] DoiMatKhauYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        var mkMoi = request.MatKhauMoi ?? string.Empty;
        if (mkMoi.Length < 8 || mkMoi.Length > 128)
            return BadRequest(new { thanhCong = false, thongBao = "Mật khẩu mới phải từ 8 đến 128 ký tự." });

        var user = await _db.NguoiDungs.FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        var daCoMatKhau = !string.IsNullOrWhiteSpace(user.MatKhauHash);
        if (daCoMatKhau && !XacMinhMatKhau(user, request.MatKhauHienTai))
            return BadRequest(new { thanhCong = false, thongBao = "Mật khẩu hiện tại không chính xác." });

        user.MatKhauHash = _boBamMatKhau.HashPassword(user, mkMoi);
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = daCoMatKhau ? "Đổi mật khẩu thành công." : "Đã thiết lập mật khẩu đăng nhập thành công.",
            duLieu = new { coMatKhau = true }
        });
    }

    [HttpPut("doi-so-dien-thoai")]
    public async Task<IActionResult> DoiSoDienThoai([FromBody] DoiSoDienThoaiYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        var sdtMoi = DocSdtTuTokenOtp(request.IdToken, "DOI_SDT");
        if (sdtMoi == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Phiên xác minh OTP số điện thoại mới không hợp lệ hoặc đã hết hạn."
            });
        }

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        if (!string.IsNullOrWhiteSpace(user.MatKhauHash) &&
            !XacMinhMatKhau(user, request.MatKhauHienTai))
        {
            return BadRequest(new { thanhCong = false, thongBao = "Mật khẩu hiện tại không chính xác." });
        }

        var vaiTro = user.MaVaiTroNavigation.TenVaiTro;

        // Shipper đang giữ đơn giao không được đổi SĐT để tránh mất liên lạc giữa chừng.
        if (vaiTro == "SHIPPER")
        {
            bool dangGiaoDon = await _db.GiaoHangs.AsNoTracking().AnyAsync(g =>
                g.MaShipper == uid.Value &&
                (g.TrangThai == "DA_PHAN_CONG" || g.TrangThai == "DA_NHAN" || g.TrangThai == "DA_LAY_MON"));
            if (dangGiaoDon)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = "Bạn đang có đơn hàng đang giao. Hãy hoàn thành đơn trước khi đổi số điện thoại."
                });
            }
        }

        if (string.Equals(user.SoDienThoai, sdtMoi, StringComparison.Ordinal))
            return BadRequest(new { thanhCong = false, thongBao = "Số điện thoại mới trùng với số điện thoại hiện tại." });

        bool daTonTai = await _db.NguoiDungs.AsNoTracking()
            .AnyAsync(x => x.SoDienThoai == sdtMoi && x.MaNguoiDung != uid.Value);
        if (daTonTai)
            return Conflict(new { thanhCong = false, thongBao = "Số điện thoại này đã được sử dụng bởi tài khoản khác." });

        user.SoDienThoai = sdtMoi;

        if (vaiTro == "CHU_CUA_HANG" && request.DongBoCuaHang)
        {
            var cuaHang = await _db.CuaHangs
                .Where(c => c.MaChuCuaHang == uid.Value)
                .OrderBy(c => c.MaCuaHang)
                .FirstOrDefaultAsync();
            if (cuaHang != null)
            {
                cuaHang.SoDienThoai = sdtMoi;
            }
        }

        try
        {
            await _db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict(new { thanhCong = false, thongBao = "Không thể cập nhật số điện thoại (có thể đã bị trùng)." });
        }

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã đổi số điện thoại đăng nhập thành công.",
            duLieu = new { soDienThoai = user.SoDienThoai }
        });
    }

    [HttpPut("lien-ket-google")]
    public async Task<IActionResult> LienKetHoacDoiGoogle([FromBody] LienKetGoogleYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        if (string.IsNullOrWhiteSpace(request.IdToken))
            return BadRequest(new { thanhCong = false, thongBao = "Thiếu mã xác thực Google (Firebase ID Token)." });

        if (FirebaseAuth.DefaultInstance == null)
            return StatusCode(503, new { thanhCong = false, thongBao = "Máy chủ chưa cấu hình Firebase Admin SDK." });

        FirebaseToken fbToken;
        try
        {
            fbToken = await FirebaseAuth.DefaultInstance.VerifyIdTokenAsync(request.IdToken.Trim(), true);
        }
        catch (FirebaseAuthException)
        {
            return Unauthorized(new { thanhCong = false, thongBao = "Phiên xác thực Google không hợp lệ hoặc đã hết hạn." });
        }

        var firebaseUid = fbToken.Uid;
        string? emailMoi = null;
        if (fbToken.Claims.TryGetValue("email_verified", out var verifiedObj) &&
            verifiedObj is bool daXacMinh && daXacMinh &&
            fbToken.Claims.TryGetValue("email", out var emailObj))
        {
            emailMoi = emailObj?.ToString()?.Trim().ToLowerInvariant();
        }

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        var lienKetHienTai = await _db.TaiKhoanLienKets
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value && x.NhaCungCap == "FIREBASE");

        // Khi đổi sang Google khác hoặc admin liên kết: yêu cầu mật khẩu nếu tài khoản đã đặt mật khẩu.
        bool canXacMinhMatKhau = (lienKetHienTai != null || user.MaVaiTroNavigation.TenVaiTro == "QUAN_TRI_VIEN")
            && !string.IsNullOrWhiteSpace(user.MatKhauHash);
        if (canXacMinhMatKhau && !XacMinhMatKhau(user, request.MatKhauHienTai))
        {
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng nhập đúng mật khẩu hiện tại để xác nhận." });
        }

        bool uidThuocNguoiKhac = await _db.TaiKhoanLienKets.AsNoTracking()
            .AnyAsync(x => x.NhaCungCap == "FIREBASE" && x.MaNguoiDungNgoai == firebaseUid && x.MaNguoiDung != uid.Value);
        if (uidThuocNguoiKhac)
            return Conflict(new { thanhCong = false, thongBao = "Tài khoản Google này đã được liên kết với một tài khoản FoodGo khác." });

        if (!string.IsNullOrWhiteSpace(emailMoi))
        {
            bool emailTrung = await _db.NguoiDungs.AsNoTracking()
                .AnyAsync(x => x.Email == emailMoi && x.MaNguoiDung != uid.Value);
            if (emailTrung)
                return Conflict(new { thanhCong = false, thongBao = $"Email {emailMoi} đã được sử dụng bởi tài khoản FoodGo khác." });
        }

        if (lienKetHienTai == null)
        {
            _db.TaiKhoanLienKets.Add(new TaiKhoanLienKet
            {
                MaNguoiDung = uid.Value,
                NhaCungCap = "FIREBASE",
                MaNguoiDungNgoai = firebaseUid,
                NgayLienKet = DateTime.Now
            });
        }
        else
        {
            lienKetHienTai.MaNguoiDungNgoai = firebaseUid;
            lienKetHienTai.NgayLienKet = DateTime.Now;
        }

        if (!string.IsNullOrWhiteSpace(emailMoi))
        {
            user.Email = emailMoi;
        }

        try
        {
            await _db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict(new { thanhCong = false, thongBao = "Không thể cập nhật liên kết Google. Vui lòng thử lại." });
        }

        return Ok(new
        {
            thanhCong = true,
            thongBao = lienKetHienTai == null
                ? "Đã liên kết tài khoản Google thành công."
                : "Đã đổi tài khoản Google đăng nhập thành công.",
            duLieu = new
            {
                email = user.Email,
                daLienKetGoogle = true
            }
        });
    }

    [HttpPost("go-lien-ket-google")]
    public async Task<IActionResult> GoLienKetGoogle([FromBody] GoLienKetGoogleYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();

        var user = await _db.NguoiDungs.FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value);
        if (user == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });

        var lienKet = await _db.TaiKhoanLienKets
            .FirstOrDefaultAsync(x => x.MaNguoiDung == uid.Value && x.NhaCungCap == "FIREBASE");
        if (lienKet == null)
            return BadRequest(new { thanhCong = false, thongBao = "Tài khoản hiện chưa liên kết Google." });

        // Chống khóa tài khoản: chỉ cho gỡ khi đã có mật khẩu và có SĐT hoặc Email đăng nhập.
        bool coPhuongThucDuPhong = !string.IsNullOrWhiteSpace(user.MatKhauHash) &&
            (!string.IsNullOrWhiteSpace(user.SoDienThoai) || !string.IsNullOrWhiteSpace(user.Email));
        if (!coPhuongThucDuPhong)
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Bạn cần đặt mật khẩu và có số điện thoại trước khi gỡ liên kết Google để tránh mất quyền đăng nhập."
            });
        }

        if (!XacMinhMatKhau(user, request.MatKhauHienTai))
            return BadRequest(new { thanhCong = false, thongBao = "Mật khẩu hiện tại không chính xác." });

        _db.TaiKhoanLienKets.Remove(lienKet);
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã gỡ liên kết tài khoản Google.",
            duLieu = new { daLienKetGoogle = false }
        });
    }
}
