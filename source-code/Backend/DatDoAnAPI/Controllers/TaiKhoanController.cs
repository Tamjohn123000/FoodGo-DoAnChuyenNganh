using DatDoAnAPI.Data;
using DatDoAnAPI.DTOs;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

using System.Data;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Cryptography;
using System.Security.Claims;
using System.Text;
using Microsoft.IdentityModel.Tokens;


using FirebaseAdmin.Auth;
using System.Text.RegularExpressions;

using DatDoAnAPI.Services;
using Microsoft.AspNetCore.Http;
namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/tai-khoan")]
public class TaiKhoanController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    private readonly PasswordHasher<NguoiDung>
        _boBamMatKhau = new();


    private readonly IConfiguration _cauHinh;

    public TaiKhoanController(
        DatDoAnDbContext db,
        IConfiguration cauHinh)
    {
        _db = db;
        _cauHinh = cauHinh;
    }


    // POST: api/tai-khoan/dang-ky
    [HttpPost("dang-ky")]
    public async Task<IActionResult> DangKy(
        [FromBody] DangKyYeuCau yeuCau)
    {
        // Chuan hoa thong tin
        string hoTen = yeuCau.HoTen.Trim();

        string? email = string.IsNullOrWhiteSpace(yeuCau.Email)
            ? null
            : yeuCau.Email.Trim().ToLowerInvariant();

        string? soDienThoai =
            string.IsNullOrWhiteSpace(yeuCau.SoDienThoai)
                ? null
                : yeuCau.SoDienThoai.Trim();

        // Chặn đăng ký SĐT không OTP bằng API cũ.
        if (soDienThoai != null)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Đăng ký bằng số điện thoại phải xác minh OTP qua /dang-ky-otp."
            });
        }

        // Kiem tra ho ten
        if (hoTen.Length < 2)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng nhập họ tên hợp lệ."
            });
        }

        // Phai co email hoac so dien thoai
        if (email == null && soDienThoai == null)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao =
                    "Vui lòng nhập email hoặc số điện thoại."
            });
        }

        // Kiem tra xac nhan mat khau
        if (yeuCau.MatKhau != yeuCau.XacNhanMatKhau)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Mật khẩu xác nhận không khớp."
            });
        }

        // Kiem tra email da ton tai
        if (email != null)
        {
            bool emailDaTonTai = await _db.NguoiDungs
                .AnyAsync(x => x.Email == email);

            if (emailDaTonTai)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = "Email đã được sử dụng."
                });
            }
        }

        // Kiem tra so dien thoai da ton tai
        if (soDienThoai != null)
        {
            bool sdtDaTonTai = await _db.NguoiDungs
                .AnyAsync(
                    x => x.SoDienThoai == soDienThoai
                );

            if (sdtDaTonTai)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao =
                        "Số điện thoại đã được sử dụng."
                });
            }
        }

        // Lay vai tro KHACH_HANG tu SQL Server
        var vaiTro = await _db.VaiTros
            .AsNoTracking()
            .FirstOrDefaultAsync(
                x => x.TenVaiTro == "KHACH_HANG"
            );

        if (vaiTro == null)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao =
                    "Hệ thống chưa cấu hình vai trò khách hàng."
            });
        }

        // Tao nguoi dung
        var nguoiDung = new NguoiDung
        {
            HoTen = hoTen,
            Email = email,
            SoDienThoai = soDienThoai,
            MaVaiTro = vaiTro.MaVaiTro,
            NgayTao = DateTime.Now,
            TrangThai = "HOAT_DONG",
            TrangThaiDuyet = "DA_DUYET",
            MatKhauHash = ""
        };

        // Bam mat khau, khong luu mat khau goc
        nguoiDung.MatKhauHash =
            _boBamMatKhau.HashPassword(
                nguoiDung,
                yeuCau.MatKhau
            );

        try
        {
            _db.NguoiDungs.Add(nguoiDung);
            await _db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            // Phong truong hop du lieu trung khi
            // hai yeu cau dang ky den cung luc.
            return Conflict(new
            {
                thanhCong = false,
                thongBao =
                    "Không thể tạo tài khoản. Vui lòng kiểm tra lại thông tin đăng ký."
            });
        }

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Đăng ký tài khoản thành công.",
            duLieu = new
            {
                nguoiDung.MaNguoiDung,
                nguoiDung.HoTen,
                nguoiDung.Email,
                nguoiDung.SoDienThoai,
                vaiTro = vaiTro.TenVaiTro
            }
        });
    }

    // POST: api/tai-khoan/dang-nhap
    [HttpPost("dang-nhap")]
    public async Task<IActionResult> DangNhap(
        [FromBody] DangNhapYeuCau yeuCau)
    {
        // Kiem tra thong tin dau vao
        if (string.IsNullOrWhiteSpace(yeuCau.TaiKhoan)
            || string.IsNullOrWhiteSpace(yeuCau.MatKhau))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao =
                    "Vui lòng nhập tài khoản và mật khẩu."
            });
        }

        // Chuan hoa email hoac so dien thoai
        string taiKhoan = yeuCau.TaiKhoan
            .Trim()
            .ToLowerInvariant();

        if (Regex.IsMatch(taiKhoan, @"^\+84[0-9]{9}$"))
            taiKhoan = "0" + taiKhoan[3..];

        // Tim nguoi dung trong SQL Server
        var nguoiDung = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x =>
                x.Email == taiKhoan ||
                x.SoDienThoai == taiKhoan
            );

        // Thong bao chung de tranh tiet lo tai khoan
        if (nguoiDung == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao =
                    "Tài khoản hoặc mật khẩu không chính xác."
            });
        }

        // Tai khoan Google / OTP co the chua co mat khau
        if (string.IsNullOrWhiteSpace(nguoiDung.MatKhauHash))
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Tài khoản hoặc mật khẩu không chính xác."
            });
        }

        // Xac minh mat khau da bam
        var ketQua = _boBamMatKhau.VerifyHashedPassword(
            nguoiDung,
            nguoiDung.MatKhauHash,
            yeuCau.MatKhau
        );

        if (ketQua == PasswordVerificationResult.Failed)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao =
                    "Tài khoản hoặc mật khẩu không chính xác."
            });
        }

        // Kiem tra trang thai tai khoan
        if (nguoiDung.TrangThai != "HOAT_DONG")
        {
            return StatusCode(403, new
            {
                thanhCong = false,
                thongBao =
                    "Tài khoản hiện không được phép đăng nhập."
            });
        }

        // Chi tai khoan da duoc Admin duyet moi duoc dang nhap.
        if (nguoiDung.TrangThaiDuyet != "DA_DUYET")
        {
            string thongBaoDuyet = nguoiDung.TrangThaiDuyet switch
            {
                "CHO_DUYET" => "Tài khoản đang chờ Admin phê duyệt.",
                "TU_CHOI" => "Yêu cầu đăng ký tài khoản đã bị từ chối.",
                _ => "Tài khoản chưa được Admin phê duyệt."
            };

            return StatusCode(403, new
            {
                thanhCong = false,
                maLoi = "TAI_KHOAN_CHUA_DUOC_DUYET",
                trangThaiDuyet = nguoiDung.TrangThaiDuyet,
                thongBao = thongBaoDuyet
            });
        }

        // Cap nhat hash neu thuat toan bam thay doi
        if (ketQua ==
            PasswordVerificationResult.SuccessRehashNeeded)
        {
            nguoiDung.MatKhauHash =
                _boBamMatKhau.HashPassword(
                    nguoiDung,
                    yeuCau.MatKhau
                );

            await _db.SaveChangesAsync();
        }

        // Tra ve thong tin, khong tra mat khau

        var ketQuaJwt = TaoJwt(
            nguoiDung,
            nguoiDung.MaVaiTroNavigation.TenVaiTro
        );

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đăng nhập thành công.",
            duLieu = new
            {
                nguoiDung.MaNguoiDung,
                nguoiDung.HoTen,
                nguoiDung.Email,
                nguoiDung.SoDienThoai,
                nguoiDung.AnhDaiDien,
                vaiTro =
                    nguoiDung.MaVaiTroNavigation.TenVaiTro,
                token = ketQuaJwt.Token,
                hetHan = ketQuaJwt.HetHan
            }
        });

    }

    // POST: api/tai-khoan/dang-nhap-firebase
    [HttpPost("dang-nhap-firebase")]
    public async Task<IActionResult> DangNhapFirebase(
        [FromBody] DangNhapFirebaseYeuCau yeuCau)
    {
        if (string.IsNullOrWhiteSpace(yeuCau.IdToken))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Thiếu thông tin xác thực Firebase."
            });
        }

        FirebaseToken firebaseToken;

        if (FirebaseAuth.DefaultInstance == null)
        {
            return StatusCode(503, new
            {
                thanhCong = false,
                thongBao = "Máy chủ chưa cấu hình tệp khóa Firebase Admin SDK."
            });
        }

        try
        {
            // Xac minh chu ky, han su dung va Firebase project
            firebaseToken = await FirebaseAuth.DefaultInstance
                .VerifyIdTokenAsync(yeuCau.IdToken, true);
        }
        catch (FirebaseAuthException)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Phiên xác thực Firebase không hợp lệ."
            });
        }

        string firebaseUid = firebaseToken.Uid;

        // Chi su dung email da duoc Firebase xac minh
        string? email = null;

        if (firebaseToken.Claims.TryGetValue(
                "email_verified", out var daXacMinhEmail)
            && daXacMinhEmail is bool daXacMinh
            && daXacMinh
            && firebaseToken.Claims.TryGetValue(
                "email", out var emailValue))
        {
            email = emailValue?.ToString()?.Trim()
                .ToLowerInvariant();
        }

        // So dien thoai lay tu token da duoc Firebase xac minh
        string? soDienThoai = null;

        if (firebaseToken.Claims.TryGetValue(
                "phone_number", out var phoneValue))
        {
            soDienThoai = ChuanHoaSoDienThoai(phoneValue?.ToString());
        }

        const string nhaCungCap = "FIREBASE";

        // Tim tai khoan da lien ket theo Firebase UID
        var lienKet = await _db.TaiKhoanLienKets
            .Include(x => x.MaNguoiDungNavigation)
                .ThenInclude(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x =>
                x.NhaCungCap == nhaCungCap
                && x.MaNguoiDungNgoai == firebaseUid);

        NguoiDung nguoiDung;

        if (lienKet != null)
        {
            nguoiDung = lienKet.MaNguoiDungNavigation;
        }
        else
        {
            // Khong tu dong gop voi tai khoan co email/SDT trung
            if (email == null && soDienThoai == null)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao =
                        "Firebase chưa cung cấp email hoặc số điện thoại đã xác minh."
                });
            }

            bool daTonTai = await _db.NguoiDungs
                .AnyAsync(x =>
                    (email != null && x.Email == email)
                    || (soDienThoai != null
                        && x.SoDienThoai == soDienThoai));

            if (daTonTai)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    maLoi = "CAN_LIEN_KET_TAI_KHOAN",
                    thongBao =
                        "Thông tin đã thuộc một tài khoản FoodGo. "
                        + "Vui lòng đăng nhập tài khoản hiện có "
                        + "để thực hiện liên kết an toàn."
                });
            }

            var vaiTro = await _db.VaiTros
                .FirstOrDefaultAsync(
                    x => x.TenVaiTro == "KHACH_HANG");

            if (vaiTro == null)
            {
                return StatusCode(500, new
                {
                    thanhCong = false,
                    thongBao = "Chưa cấu hình vai trò khách hàng."
                });
            }

            string hoTen = "Khách hàng FoodGo";

            if (firebaseToken.Claims.TryGetValue(
                    "name", out var tenValue)
                && !string.IsNullOrWhiteSpace(
                    tenValue?.ToString()))
            {
                hoTen = tenValue!.ToString()!.Trim();
            }

            // Gioi han do dai ten khi luu du lieu
            if (hoTen.Length > 80)
            {
                hoTen = hoTen[..80];
            }

            nguoiDung = new NguoiDung
            {
                HoTen = hoTen,
                Email = email,
                SoDienThoai = soDienThoai,
                MatKhauHash = null,
                MaVaiTro = vaiTro.MaVaiTro,
                MaVaiTroNavigation = vaiTro,
                TrangThai = "HOAT_DONG",
                TrangThaiDuyet = "DA_DUYET",
                NgayTao = DateTime.Now
            };

            // Tao nguoi dung va lien ket trong cung giao dich
            await using var giaoDich =
                await _db.Database.BeginTransactionAsync();

            try
            {
                _db.NguoiDungs.Add(nguoiDung);
                await _db.SaveChangesAsync();

                _db.TaiKhoanLienKets.Add(
                    new TaiKhoanLienKet
                    {
                        MaNguoiDung = nguoiDung.MaNguoiDung,
                        NhaCungCap = nhaCungCap,
                        MaNguoiDungNgoai = firebaseUid,
                        NgayLienKet = DateTime.Now
                    });

                await _db.SaveChangesAsync();
                await giaoDich.CommitAsync();
            }
            catch (DbUpdateException ex)
            {
                await giaoDich.RollbackAsync();

                // Chi ghi ma loi SQL de chan doan, khong tra chi tiet ve client.
                var loiSql = ex.InnerException
                    as Microsoft.Data.SqlClient.SqlException;

                Console.WriteLine(
                    $"[FoodGo] SQL Error Number: {loiSql?.Number}"
                );

                return Conflict(new
                {
                    thanhCong = false,
                    thongBao =
                        "Không thể tạo tài khoản. "
                        + "Vui lòng thử lại."
                });
            }
        }

        if (nguoiDung.TrangThai != "HOAT_DONG")
        {
            return StatusCode(403, new
            {
                thanhCong = false,
                thongBao =
                    "Tài khoản hiện không được phép đăng nhập."
            });
        }

        if (nguoiDung.TrangThaiDuyet != "DA_DUYET")
        {
            string thongBaoDuyet = nguoiDung.TrangThaiDuyet switch
            {
                "CHO_DUYET" => "Tài khoản đang chờ Admin phê duyệt.",
                "TU_CHOI" => "Yêu cầu đăng ký tài khoản đã bị từ chối.",
                _ => "Tài khoản chưa được Admin phê duyệt."
            };

            return StatusCode(403, new
            {
                thanhCong = false,
                maLoi = "TAI_KHOAN_CHUA_DUOC_DUYET",
                trangThaiDuyet = nguoiDung.TrangThaiDuyet,
                thongBao = thongBaoDuyet
            });
        }

        var ketQuaJwt = TaoJwt(
            nguoiDung,
            nguoiDung.MaVaiTroNavigation.TenVaiTro);

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đăng nhập FoodGo thành công.",
            duLieu = new
            {
                nguoiDung.MaNguoiDung,
                nguoiDung.HoTen,
                nguoiDung.Email,
                nguoiDung.SoDienThoai,
                nguoiDung.AnhDaiDien,
                vaiTro =
                    nguoiDung.MaVaiTroNavigation.TenVaiTro,
                token = ketQuaJwt.Token,
                hetHan = ketQuaJwt.HetHan
            }
        });
    }

    private static string? ChuanHoaSoDienThoai(string? input)
    {
        if (string.IsNullOrWhiteSpace(input)) return null;
        string value = Regex.Replace(input.Trim(), @"[\s-]", "");
        if (Regex.IsMatch(value, @"^0[0-9]{9}$")) return value;
        if (Regex.IsMatch(value, @"^\+84[0-9]{9}$")) return "0" + value[3..];
        return null;
    }

    private static bool XacThucMoi(FirebaseToken token, out string lyDo)
    {
        lyDo = string.Empty;

        if (!token.Claims.TryGetValue("auth_time", out var value) || value == null)
        {
            lyDo = "Token thiếu auth_time.";
            return false;
        }

        if (!long.TryParse(value.ToString(), out var epoch))
        {
            lyDo = "auth_time không đúng định dạng.";
            return false;
        }

        DateTimeOffset thoiDiemXacThuc;
        try
        {
            thoiDiemXacThuc = DateTimeOffset.FromUnixTimeSeconds(epoch);
        }
        catch (ArgumentOutOfRangeException)
        {
            lyDo = "auth_time nằm ngoài phạm vi hợp lệ.";
            return false;
        }

        var tuoiPhien = DateTimeOffset.UtcNow - thoiDiemXacThuc;

        // Cho phép sai lệch đồng hồ tối đa 2 phút và phiên OTP mới trong 15 phút.
        // Vẫn bắt buộc đăng nhập Phone Auth gần đây, không chấp nhận token cũ.
        if (tuoiPhien < TimeSpan.FromMinutes(-2))
        {
            lyDo = "auth_time nằm trong tương lai so với đồng hồ Backend.";
            return false;
        }

        if (tuoiPhien > TimeSpan.FromMinutes(15))
        {
            lyDo = "Phiên xác minh OTP đã quá 15 phút.";
            return false;
        }

        return true;
    }


    private static string? DocSignInProvider(FirebaseToken token)
    {
        // 1. Kiem tra claim dang phang
        if (token.Claims.TryGetValue(
            "firebase.sign_in_provider", out var providerPhang))
        {
            return providerPhang?.ToString();
        }

        // 2. Doc claim firebase
        if (!token.Claims.TryGetValue("firebase", out var firebaseData)
            || firebaseData == null)
        {
            return null;
        }

        // 3. Xu ly dung kieu Newtonsoft JObject
        if (firebaseData is Newtonsoft.Json.Linq.JObject jObject)
        {
            var provider = jObject["sign_in_provider"];

            if (provider != null &&
    provider.Type == Newtonsoft.Json.Linq.JTokenType.String)
            {
                return provider.ToObject<string>();
            }
        }

        // 4. Ho tro IDictionary
        if (firebaseData is System.Collections.IDictionary dictionary)
        {
            foreach (System.Collections.DictionaryEntry entry in dictionary)
            {
                if (string.Equals(
                    entry.Key?.ToString(),
                    "sign_in_provider",
                    StringComparison.Ordinal))
                {
                    return entry.Value?.ToString();
                }
            }
        }

        // 5. Du phong cho JsonElement va cac kieu object khac
        try
        {
            string json = firebaseData is System.Text.Json.JsonElement element
                ? element.GetRawText()
                : System.Text.Json.JsonSerializer.Serialize(firebaseData);

            using var document = System.Text.Json.JsonDocument.Parse(json);

            if (document.RootElement.ValueKind ==
                    System.Text.Json.JsonValueKind.Object &&
                document.RootElement.TryGetProperty(
                    "sign_in_provider", out var value) &&
                value.ValueKind ==
                    System.Text.Json.JsonValueKind.String)
            {
                return value.GetString();
            }
        }
        catch (System.Text.Json.JsonException)
        {
            return null;
        }
        catch (NotSupportedException)
        {
            return null;
        }

        return null;
    }


    private static async Task<FirebaseToken?> DocTokenOtp(string? idToken)
    {
        if (string.IsNullOrWhiteSpace(idToken))
        {
            Console.WriteLine("[FoodGo OTP] Từ chối: thiếu Firebase ID Token.");
            return null;
        }

        if (FirebaseAuth.DefaultInstance == null)
        {
            Console.WriteLine("[FoodGo OTP] Bỏ qua xác minh Firebase vì chưa cấu hình Firebase Admin SDK.");
            return null;
        }

        try
        {
            // Xác minh chữ ký, issuer, audience, thời hạn và trạng thái thu hồi.
            var token = await FirebaseAuth.DefaultInstance.VerifyIdTokenAsync(idToken, true);
            // DEBUG: Chi ghi ten claim va kieu du lieu, khong ghi token.
            Console.WriteLine(
                "[FoodGo OTP DEBUG] Claim keys: " +
                string.Join(", ", token.Claims.Keys)
            );

            if (token.Claims.TryGetValue("firebase", out var firebaseData))
            {
                Console.WriteLine(
                    "[FoodGo OTP DEBUG] firebase type: " +
                    (firebaseData?.GetType().FullName ?? "null")
                );

                if (firebaseData is System.Collections.IDictionary dictionary)
                {
                    foreach (System.Collections.DictionaryEntry entry in dictionary)
                    {
                        Console.WriteLine(
                            $"[FoodGo OTP DEBUG] firebase key: {entry.Key}, " +
                            $"value type: {entry.Value?.GetType().FullName ?? "null"}"
                        );
                    }
                }
            }
            else
            {
                Console.WriteLine(
                    "[FoodGo OTP DEBUG] Khong tim thay claim firebase."
                );
            }

            string? signInProvider = DocSignInProvider(token);
            if (!string.Equals(signInProvider, "phone", StringComparison.Ordinal))
            {
                Console.WriteLine($"[FoodGo OTP] Từ chối: sign_in_provider không phải phone (giá trị: {signInProvider ?? "null"}).");
                return null;
            }

            if (!token.Claims.TryGetValue("phone_number", out var phoneValue) ||
                string.IsNullOrWhiteSpace(phoneValue?.ToString()))
            {
                Console.WriteLine("[FoodGo OTP] Từ chối: token Phone Auth không có phone_number.");
                return null;
            }

            if (!XacThucMoi(token, out var lyDo))
            {
                Console.WriteLine($"[FoodGo OTP] Từ chối: {lyDo}");
                return null;
            }

            Console.WriteLine("[FoodGo OTP] Firebase Phone ID Token hợp lệ.");
            return token;
        }
        catch (FirebaseAuthException ex)
        {
            // Không ghi ID Token hoặc thông tin bí mật vào log.
            Console.WriteLine($"[FoodGo OTP] Firebase từ chối ID Token: {ex.ErrorCode}");
            return null;
        }
        catch (Exception ex)
        {
            Console.WriteLine($"[FoodGo OTP] Lỗi kiểm tra ID Token: {ex.GetType().Name}");
            return null;
        }
    }

    private const int ThoiGianHieuLucOtpGiay = 300;
    private const int ThoiGianChoGuiLaiOtpGiay = 30;
    private const int SoLanNhapSaiOtpToiDa = 5;

    private static readonly HashSet<string> MucDichOtpHopLe = new(StringComparer.Ordinal)
    {
        "DANG_KY",
        "DANG_NHAP",
        "QUEN_MAT_KHAU",
        "DOI_SDT"
    };

    private sealed record KetQuaXacMinhOtp(
        string SoDienThoai,
        string? FirebaseUid,
        bool LaOtpGiaLap);

    public sealed class GuiOtpYeuCau
    {
        public string SoDienThoai { get; set; } = "";
        public string MucDich { get; set; } = "";
    }

    public sealed class XacMinhOtpYeuCau
    {
        public string SoDienThoai { get; set; } = "";
        public string MaOtp { get; set; } = "";
        public string MucDich { get; set; } = "";
    }

    public sealed class DangNhapOtpYeuCau
    {
        public string IdToken { get; set; } = "";
    }

    private async Task DamBaoBangMaOtpAsync()
    {
        const string sql = @"
IF OBJECT_ID(N'dbo.MA_OTP', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.MA_OTP (
        MaOtpId BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        SoDienThoai VARCHAR(15) NOT NULL,
        MucDich VARCHAR(20) NOT NULL,
        MaOtpHash VARCHAR(128) NOT NULL,
        NgayTao DATETIME2 NOT NULL CONSTRAINT DF_MA_OTP_NgayTao DEFAULT (SYSDATETIME()),
        HetHanLuc DATETIME2 NOT NULL,
        SoLanThu INT NOT NULL CONSTRAINT DF_MA_OTP_SoLanThu DEFAULT (0),
        DaSuDung BIT NOT NULL CONSTRAINT DF_MA_OTP_DaSuDung DEFAULT (0)
    );
    CREATE INDEX IX_MA_OTP_Sdt_MucDich ON dbo.MA_OTP (SoDienThoai, MucDich, NgayTao DESC);
END;";
        await _db.Database.ExecuteSqlRawAsync(sql);
    }

    private string BamMaOtp(string soDienThoai, string mucDich, string maOtp)
    {
        string salt = _cauHinh["Jwt:Key"] ?? "FoodGoOtpSalt";
        byte[] bytes = SHA256.HashData(
            Encoding.UTF8.GetBytes($"{soDienThoai}|{mucDich}|{maOtp}|{salt}"));
        return Convert.ToHexString(bytes);
    }

    private (string Token, DateTime HetHan) TaoTokenXacMinhOtp(
        string soDienThoai,
        string mucDich)
    {
        string khoa = _cauHinh["Jwt:Key"]
            ?? throw new InvalidOperationException("Chua cau hinh Jwt:Key.");
        string issuer = _cauHinh["Jwt:Issuer"]
            ?? throw new InvalidOperationException("Chua cau hinh Jwt:Issuer.");

        var signingKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(khoa));
        var creds = new SigningCredentials(signingKey, SecurityAlgorithms.HmacSha256);

        var claims = new List<Claim>
        {
            new Claim("typ", "OTP_VERIFIED"),
            new Claim("phone", soDienThoai),
            new Claim("mucDich", mucDich),
            new Claim(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString())
        };

        DateTime hetHan = DateTime.UtcNow.AddMinutes(15);
        var jwt = new JwtSecurityToken(
            issuer: issuer,
            audience: "FoodGoOtp",
            claims: claims,
            notBefore: DateTime.UtcNow,
            expires: hetHan,
            signingCredentials: creds);

        return (new JwtSecurityTokenHandler().WriteToken(jwt), hetHan);
    }

    private KetQuaXacMinhOtp? DocTokenOtpGiaLap(string? rawToken, string? mucDichYeuCau)
    {
        if (string.IsNullOrWhiteSpace(rawToken)) return null;

        string? khoa = _cauHinh["Jwt:Key"];
        string? issuer = _cauHinh["Jwt:Issuer"];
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

            string? typ = principal.FindFirst("typ")?.Value;
            if (!string.Equals(typ, "OTP_VERIFIED", StringComparison.Ordinal))
                return null;

            string? mucDich = principal.FindFirst("mucDich")?.Value;
            if (!string.IsNullOrWhiteSpace(mucDichYeuCau) &&
                !string.Equals(mucDich, mucDichYeuCau, StringComparison.Ordinal))
            {
                return null;
            }

            string? phone = ChuanHoaSoDienThoai(principal.FindFirst("phone")?.Value);
            if (phone == null) return null;

            return new KetQuaXacMinhOtp(phone, FirebaseUid: null, LaOtpGiaLap: true);
        }
        catch
        {
            return null;
        }
    }

    private async Task<KetQuaXacMinhOtp?> DocXacMinhOtpAsync(
        string? idToken,
        string? mucDichYeuCau = null)
    {
        var giaLap = DocTokenOtpGiaLap(idToken, mucDichYeuCau);
        if (giaLap != null) return giaLap;

        var fbToken = await DocTokenOtp(idToken);
        if (fbToken == null) return null;

        string? phone = ChuanHoaSoDienThoai(
            fbToken.Claims.TryGetValue("phone_number", out var claim)
                ? claim?.ToString()
                : null);
        if (phone == null) return null;

        return new KetQuaXacMinhOtp(phone, fbToken.Uid, LaOtpGiaLap: false);
    }

    // POST api/tai-khoan/otp/gui
    [HttpPost("otp/gui")]
    public async Task<IActionResult> GuiOtp([FromBody] GuiOtpYeuCau request)
    {
        string? phone = ChuanHoaSoDienThoai(request.SoDienThoai);
        if (phone == null)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng nhập số điện thoại Việt Nam gồm 10 chữ số bắt đầu bằng 0."
            });
        }

        string mucDich = (request.MucDich ?? "").Trim().ToUpperInvariant();
        if (!MucDichOtpHopLe.Contains(mucDich))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Mục đích gửi mã OTP không hợp lệ."
            });
        }

        if (mucDich == "DANG_KY" || mucDich == "DOI_SDT")
        {
            bool daTonTai = await _db.NguoiDungs.AsNoTracking()
                .AnyAsync(x => x.SoDienThoai == phone);
            if (daTonTai)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = mucDich == "DOI_SDT"
                        ? "Số điện thoại mới đã được sử dụng bởi tài khoản khác."
                        : "Số điện thoại đã có tài khoản FoodGo. Hãy đăng nhập hoặc chọn Quên mật khẩu."
                });
            }
        }
        else
        {
            var user = await _db.NguoiDungs.AsNoTracking()
                .FirstOrDefaultAsync(x => x.SoDienThoai == phone);
            if (user == null)
            {
                return NotFound(new
                {
                    thanhCong = false,
                    thongBao = "Số điện thoại này chưa được đăng ký tài khoản FoodGo."
                });
            }

            if (user.TrangThai != "HOAT_DONG")
            {
                return StatusCode(403, new
                {
                    thanhCong = false,
                    thongBao = "Tài khoản hiện đang bị khóa hoặc tạm ngừng hoạt động."
                });
            }

            if (mucDich == "DANG_NHAP" && user.TrangThaiDuyet != "DA_DUYET")
            {
                string thongBaoDuyet = user.TrangThaiDuyet switch
                {
                    "CHO_DUYET" => "Tài khoản đang chờ Admin phê duyệt.",
                    "TU_CHOI" => "Yêu cầu đăng ký tài khoản đã bị từ chối.",
                    _ => "Tài khoản chưa được Admin phê duyệt."
                };

                return StatusCode(403, new
                {
                    thanhCong = false,
                    maLoi = "TAI_KHOAN_CHUA_DUOC_DUYET",
                    trangThaiDuyet = user.TrangThaiDuyet,
                    thongBao = thongBaoDuyet
                });
            }
        }

        try
        {
            await DamBaoBangMaOtpAsync();

            DateTime? lanGuiGanNhat = null;
            var conn = _db.Database.GetDbConnection();
            bool tuMo = conn.State != ConnectionState.Open;
            if (tuMo) await conn.OpenAsync();
            try
            {
                using (var cmdCheck = conn.CreateCommand())
                {
                    cmdCheck.CommandText = @"
SELECT TOP 1 NgayTao
FROM dbo.MA_OTP
WHERE SoDienThoai = @sdt AND MucDich = @md
ORDER BY MaOtpId DESC;";
                    var p1 = cmdCheck.CreateParameter();
                    p1.ParameterName = "@sdt";
                    p1.Value = phone;
                    cmdCheck.Parameters.Add(p1);

                    var p2 = cmdCheck.CreateParameter();
                    p2.ParameterName = "@md";
                    p2.Value = mucDich;
                    cmdCheck.Parameters.Add(p2);

                    var scalar = await cmdCheck.ExecuteScalarAsync();
                    if (scalar != null && scalar != DBNull.Value)
                        lanGuiGanNhat = Convert.ToDateTime(scalar);
                }

                var now = DateTime.Now;
                if (lanGuiGanNhat.HasValue)
                {
                    double daQuaGiay = (now - lanGuiGanNhat.Value).TotalSeconds;
                    if (daQuaGiay >= 0 && daQuaGiay < ThoiGianChoGuiLaiOtpGiay)
                    {
                        int conLai = (int)Math.Ceiling(ThoiGianChoGuiLaiOtpGiay - daQuaGiay);
                        return StatusCode(429, new
                        {
                            thanhCong = false,
                            thongBao = $"Vui lòng đợi {conLai} giây trước khi yêu cầu gửi lại mã OTP.",
                            duLieu = new { choGuiLaiGiay = conLai }
                        });
                    }
                }

                using (var cmdInvalidate = conn.CreateCommand())
                {
                    cmdInvalidate.CommandText = @"
UPDATE dbo.MA_OTP
SET DaSuDung = 1
WHERE SoDienThoai = @sdt AND MucDich = @md AND DaSuDung = 0;";
                    var p1 = cmdInvalidate.CreateParameter();
                    p1.ParameterName = "@sdt";
                    p1.Value = phone;
                    cmdInvalidate.Parameters.Add(p1);

                    var p2 = cmdInvalidate.CreateParameter();
                    p2.ParameterName = "@md";
                    p2.Value = mucDich;
                    cmdInvalidate.Parameters.Add(p2);

                    await cmdInvalidate.ExecuteNonQueryAsync();
                }

                string maOtp = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();
                string maHash = BamMaOtp(phone, mucDich, maOtp);
                DateTime hetHan = now.AddSeconds(ThoiGianHieuLucOtpGiay);

                using (var cmdInsert = conn.CreateCommand())
                {
                    cmdInsert.CommandText = @"
INSERT INTO dbo.MA_OTP (SoDienThoai, MucDich, MaOtpHash, NgayTao, HetHanLuc, SoLanThu, DaSuDung)
VALUES (@sdt, @md, @hash, @ngayTao, @hetHan, 0, 0);";

                    void AddP(string name, object val)
                    {
                        var p = cmdInsert.CreateParameter();
                        p.ParameterName = name;
                        p.Value = val;
                        cmdInsert.Parameters.Add(p);
                    }

                    AddP("@sdt", phone);
                    AddP("@md", mucDich);
                    AddP("@hash", maHash);
                    AddP("@ngayTao", now);
                    AddP("@hetHan", hetHan);

                    await cmdInsert.ExecuteNonQueryAsync();
                }

                Console.WriteLine(
                    $"[FoodGo OTP GIA LAP] SDT: {phone} | MucDich: {mucDich} | Ma OTP: {maOtp} | Het han: {hetHan:HH:mm:ss}");

                return Ok(new
                {
                    thanhCong = true,
                    thongBao = $"Đã gửi mã OTP 6 chữ số (giả lập) tới số {phone}.",
                    duLieu = new
                    {
                        soDienThoai = phone,
                        mucDich,
                        hieuLucGiay = ThoiGianHieuLucOtpGiay,
                        choGuiLaiGiay = ThoiGianChoGuiLaiOtpGiay,
                        cheDoGiaLap = true,
                        maOtpGiaLap = maOtp
                    }
                });
            }
            finally
            {
                if (tuMo) await conn.CloseAsync();
            }
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Không thể tạo mã OTP: {ex.GetBaseException().Message}"
            });
        }
    }

    // POST api/tai-khoan/otp/xac-minh
    [HttpPost("otp/xac-minh")]
    public async Task<IActionResult> XacMinhOtp([FromBody] XacMinhOtpYeuCau request)
    {
        string? phone = ChuanHoaSoDienThoai(request.SoDienThoai);
        string maOtp = (request.MaOtp ?? "").Trim();
        string mucDich = (request.MucDich ?? "").Trim().ToUpperInvariant();

        if (phone == null ||
            !Regex.IsMatch(maOtp, @"^[0-9]{6}$") ||
            !MucDichOtpHopLe.Contains(mucDich))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Số điện thoại hoặc mã OTP 6 chữ số không hợp lệ."
            });
        }

        try
        {
            await DamBaoBangMaOtpAsync();

            long? maOtpId = null;
            string? storedHash = null;
            DateTime hetHanLuc = DateTime.MinValue;
            int soLanThu = 0;

            var conn = _db.Database.GetDbConnection();
            bool tuMo = conn.State != ConnectionState.Open;
            if (tuMo) await conn.OpenAsync();
            try
            {
                using (var cmdRead = conn.CreateCommand())
                {
                    cmdRead.CommandText = @"
SELECT TOP 1 MaOtpId, MaOtpHash, HetHanLuc, SoLanThu
FROM dbo.MA_OTP
WHERE SoDienThoai = @sdt AND MucDich = @md AND DaSuDung = 0
ORDER BY MaOtpId DESC;";
                    var p1 = cmdRead.CreateParameter();
                    p1.ParameterName = "@sdt";
                    p1.Value = phone;
                    cmdRead.Parameters.Add(p1);

                    var p2 = cmdRead.CreateParameter();
                    p2.ParameterName = "@md";
                    p2.Value = mucDich;
                    cmdRead.Parameters.Add(p2);

                    using var reader = await cmdRead.ExecuteReaderAsync();
                    if (await reader.ReadAsync())
                    {
                        maOtpId = reader.GetInt64(0);
                        storedHash = reader.GetString(1);
                        hetHanLuc = reader.GetDateTime(2);
                        soLanThu = reader.GetInt32(3);
                    }
                }

                if (!maOtpId.HasValue || string.IsNullOrEmpty(storedHash))
                {
                    return BadRequest(new
                    {
                        thanhCong = false,
                        thongBao = "Chưa có mã OTP hợp lệ. Vui lòng bấm Gửi mã OTP."
                    });
                }

                if (hetHanLuc <= DateTime.Now)
                {
                    using var cmdExpire = conn.CreateCommand();
                    cmdExpire.CommandText = "UPDATE dbo.MA_OTP SET DaSuDung = 1 WHERE MaOtpId = @id;";
                    var p = cmdExpire.CreateParameter();
                    p.ParameterName = "@id";
                    p.Value = maOtpId.Value;
                    cmdExpire.Parameters.Add(p);
                    await cmdExpire.ExecuteNonQueryAsync();

                    return BadRequest(new
                    {
                        thanhCong = false,
                        thongBao = "Mã OTP đã hết hạn. Vui lòng gửi lại mã mới."
                    });
                }

                if (soLanThu >= SoLanNhapSaiOtpToiDa)
                {
                    using var cmdLock = conn.CreateCommand();
                    cmdLock.CommandText = "UPDATE dbo.MA_OTP SET DaSuDung = 1 WHERE MaOtpId = @id;";
                    var p = cmdLock.CreateParameter();
                    p.ParameterName = "@id";
                    p.Value = maOtpId.Value;
                    cmdLock.Parameters.Add(p);
                    await cmdLock.ExecuteNonQueryAsync();

                    return BadRequest(new
                    {
                        thanhCong = false,
                        thongBao = "Bạn đã nhập sai quá 5 lần. Vui lòng gửi lại mã OTP mới."
                    });
                }

                string inputHash = BamMaOtp(phone, mucDich, maOtp);
                bool khop = CryptographicOperations.FixedTimeEquals(
                    Encoding.UTF8.GetBytes(storedHash),
                    Encoding.UTF8.GetBytes(inputHash));

                if (!khop)
                {
                    int soLanMoi = soLanThu + 1;
                    bool khoaMa = soLanMoi >= SoLanNhapSaiOtpToiDa;
                    using var cmdFail = conn.CreateCommand();
                    cmdFail.CommandText = @"
UPDATE dbo.MA_OTP
SET SoLanThu = @lan, DaSuDung = @khoa
WHERE MaOtpId = @id;";
                    var p1 = cmdFail.CreateParameter();
                    p1.ParameterName = "@lan";
                    p1.Value = soLanMoi;
                    cmdFail.Parameters.Add(p1);

                    var p2 = cmdFail.CreateParameter();
                    p2.ParameterName = "@khoa";
                    p2.Value = khoaMa;
                    cmdFail.Parameters.Add(p2);

                    var p3 = cmdFail.CreateParameter();
                    p3.ParameterName = "@id";
                    p3.Value = maOtpId.Value;
                    cmdFail.Parameters.Add(p3);

                    await cmdFail.ExecuteNonQueryAsync();

                    int conLai = Math.Max(0, SoLanNhapSaiOtpToiDa - soLanMoi);
                    return BadRequest(new
                    {
                        thanhCong = false,
                        thongBao = conLai > 0
                            ? $"Mã OTP không chính xác. Bạn còn {conLai} lần thử."
                            : "Bạn đã nhập sai quá 5 lần. Vui lòng gửi lại mã OTP mới."
                    });
                }

                using (var cmdDone = conn.CreateCommand())
                {
                    cmdDone.CommandText = "UPDATE dbo.MA_OTP SET DaSuDung = 1 WHERE MaOtpId = @id;";
                    var p = cmdDone.CreateParameter();
                    p.ParameterName = "@id";
                    p.Value = maOtpId.Value;
                    cmdDone.Parameters.Add(p);
                    await cmdDone.ExecuteNonQueryAsync();
                }

                var otpToken = TaoTokenXacMinhOtp(phone, mucDich);
                return Ok(new
                {
                    thanhCong = true,
                    thongBao = "Xác minh mã OTP thành công.",
                    duLieu = new
                    {
                        idToken = otpToken.Token,
                        soDienThoai = phone,
                        mucDich,
                        hetHan = otpToken.HetHan
                    }
                });
            }
            finally
            {
                if (tuMo) await conn.CloseAsync();
            }
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi xác minh OTP: {ex.GetBaseException().Message}"
            });
        }
    }

    // POST api/tai-khoan/dang-nhap-otp
    [HttpPost("dang-nhap-otp")]
    public async Task<IActionResult> DangNhapOtp([FromBody] DangNhapOtpYeuCau request)
    {
        var xacMinh = await DocXacMinhOtpAsync(request.IdToken, "DANG_NHAP");
        if (xacMinh == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Phiên xác minh OTP không hợp lệ hoặc đã hết hạn. Vui lòng gửi lại mã OTP."
            });
        }

        var nguoiDung = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.SoDienThoai == xacMinh.SoDienThoai);

        if (nguoiDung == null)
        {
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tài khoản FoodGo ứng với số điện thoại này."
            });
        }

        if (nguoiDung.TrangThai != "HOAT_DONG")
        {
            return StatusCode(403, new
            {
                thanhCong = false,
                thongBao = "Tài khoản hiện không được phép đăng nhập."
            });
        }

        if (nguoiDung.TrangThaiDuyet != "DA_DUYET")
        {
            string thongBaoDuyet = nguoiDung.TrangThaiDuyet switch
            {
                "CHO_DUYET" => "Tài khoản đang chờ Admin phê duyệt.",
                "TU_CHOI" => "Yêu cầu đăng ký tài khoản đã bị từ chối.",
                _ => "Tài khoản chưa được Admin phê duyệt."
            };

            return StatusCode(403, new
            {
                thanhCong = false,
                maLoi = "TAI_KHOAN_CHUA_DUOC_DUYET",
                trangThaiDuyet = nguoiDung.TrangThaiDuyet,
                thongBao = thongBaoDuyet
            });
        }

        var ketQuaJwt = TaoJwt(
            nguoiDung,
            nguoiDung.MaVaiTroNavigation.TenVaiTro);

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đăng nhập bằng mã OTP thành công.",
            duLieu = new
            {
                nguoiDung.MaNguoiDung,
                nguoiDung.HoTen,
                nguoiDung.Email,
                nguoiDung.SoDienThoai,
                nguoiDung.AnhDaiDien,
                vaiTro = nguoiDung.MaVaiTroNavigation.TenVaiTro,
                token = ketQuaJwt.Token,
                hetHan = ketQuaJwt.HetHan
            }
        });
    }

    // POST api/tai-khoan/dang-ky-otp
    [HttpPost("dang-ky-otp")]
    public async Task<IActionResult> DangKyOtp([FromBody] DangKyOtpYeuCau request)
    {
        var xacMinh = await DocXacMinhOtpAsync(request.IdToken, "DANG_KY");
        if (xacMinh == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Cần xác minh OTP mới để đăng ký."
            });
        }

        string phone = xacMinh.SoDienThoai;

        string name = request.HoTen.Trim();
        if (name.Length < 2 || name.Length > 100 || request.MatKhau.Length < 8)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Họ tên hoặc mật khẩu không hợp lệ."
            });
        }

        // Moi tai khoan chi co mot vai tro; khong cho phep tu dang ky QUAN_TRI_VIEN.
        string roleName = (request.VaiTro ?? "KHACH_HANG")
            .Trim()
            .ToUpperInvariant();
        if (roleName == "CHU_CUA_HANG")
        {
            return BadRequest(new
            {
                thanhCong = false,
                maLoi = "BAT_BUOC_HO_SO_CUA_HANG",
                thongBao =
                    "Chủ cửa hàng phải đăng ký kèm hồ sơ pháp lý."
            });
        }
        if (roleName == "SHIPPER")
        {
            return BadRequest(new
            {
                thanhCong = false,
                maLoi = "BAT_BUOC_HO_SO_SHIPPER",
                thongBao =
                    "Shipper phải đăng ký kèm hồ sơ và giấy tờ bắt buộc."
            });
        }
        if (roleName is not ("KHACH_HANG" or "CHU_CUA_HANG" or "SHIPPER"))
        {
            return BadRequest(new
            {
                thanhCong = false,
                maLoi = "VAI_TRO_KHONG_HOP_LE",
                thongBao = "Vai trò đăng ký không hợp lệ."
            });
        }

        if (await _db.NguoiDungs.AnyAsync(x => x.SoDienThoai == phone) ||
            (xacMinh.FirebaseUid != null &&
             await _db.TaiKhoanLienKets.AnyAsync(x =>
                x.NhaCungCap == "FIREBASE" &&
                x.MaNguoiDungNgoai == xacMinh.FirebaseUid)))
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Số điện thoại đã có tài khoản FoodGo. Hãy đăng nhập hoặc quên mật khẩu."
            });
        }

        var role = await _db.VaiTros
            .AsNoTracking()
            .FirstOrDefaultAsync(x => x.TenVaiTro == roleName);

        if (role == null)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = "Hệ thống chưa cấu hình vai trò đăng ký."
            });
        }

        bool laKhachHang = roleName == "KHACH_HANG";
        string trangThaiDuyet = laKhachHang ? "DA_DUYET" : "CHO_DUYET";

        var user = new NguoiDung
        {
            HoTen = name,
            SoDienThoai = phone,
            Email = null,
            MatKhauHash = "",
            MaVaiTro = role.MaVaiTro,
            TrangThai = "HOAT_DONG",
            TrangThaiDuyet = trangThaiDuyet,
            NgayTao = DateTime.Now
        };

        user.MatKhauHash = _boBamMatKhau.HashPassword(user, request.MatKhau);

        await using var tx = await _db.Database.BeginTransactionAsync();
        try
        {
            _db.NguoiDungs.Add(user);
            await _db.SaveChangesAsync();

            if (xacMinh.FirebaseUid != null)
            {
                _db.TaiKhoanLienKets.Add(new TaiKhoanLienKet
                {
                    MaNguoiDung = user.MaNguoiDung,
                    NhaCungCap = "FIREBASE",
                    MaNguoiDungNgoai = xacMinh.FirebaseUid,
                    NgayLienKet = DateTime.Now
                });
                await _db.SaveChangesAsync();
            }
            await tx.CommitAsync();
        }
        catch (DbUpdateException)
        {
            await tx.RollbackAsync();
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Không thể tạo tài khoản. Số điện thoại có thể đã được sử dụng."
            });
        }

        // Chu cua hang va shipper chi duoc tao tai khoan cho duyet, khong cap JWT.
        if (!laKhachHang)
        {
            return StatusCode(202, new
            {
                thanhCong = true,
                choDuyet = true,
                thongBao = roleName == "CHU_CUA_HANG"
                    ? "Đăng ký thành công. Tài khoản chủ cửa hàng đang chờ Admin phê duyệt."
                    : "Đăng ký thành công. Tài khoản shipper đang chờ Admin phê duyệt.",
                duLieu = new
                {
                    user.MaNguoiDung,
                    user.HoTen,
                    user.SoDienThoai,
                    vaiTro = role.TenVaiTro,
                    trangThaiDuyet = user.TrangThaiDuyet
                }
            });
        }

        // Khach hang duoc hoat dong ngay sau khi xac minh OTP.
        var jwt = TaoJwt(user, role.TenVaiTro);
        return StatusCode(201, new
        {
            thanhCong = true,
            choDuyet = false,
            thongBao = "Đăng ký khách hàng thành công.",
            duLieu = new
            {
                user.MaNguoiDung,
                user.HoTen,
                user.SoDienThoai,
                vaiTro = role.TenVaiTro,
                trangThaiDuyet = user.TrangThaiDuyet,
                token = jwt.Token,
                hetHan = jwt.HetHan
            }
        });
    }

    // POST api/tai-khoan/dat-lai-mat-khau-otp

    // POST api/tai-khoan/dang-ky-chu-cua-hang
    [HttpPost("dang-ky-chu-cua-hang")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(22 * 1024 * 1024)]
    [RequestFormLimits(
        MultipartBodyLengthLimit = 22 * 1024 * 1024)]
    public async Task<IActionResult> DangKyChuCuaHang(
        [FromForm] DangKyChuCuaHangYeuCau request)
    {
        // 1. XAC MINH OTP
        var xacMinh = await DocXacMinhOtpAsync(request.IdToken, "DANG_KY");

        if (xacMinh == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Cần xác minh OTP mới để đăng ký."
            });
        }

        string phone = xacMinh.SoDienThoai;

        // 2. CHUAN HOA THONG TIN
        string hoTen = request.HoTen.Trim();
        string tenCuaHang = request.TenCuaHang.Trim();
        string diaChi = request.DiaChi.Trim();
        string maSoThue = request.MaSoThue.Trim();

        if (hoTen.Length < 2 ||
            tenCuaHang.Length < 2 ||
            diaChi.Length < 5 ||
            request.MatKhau.Length < 8)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Thông tin đăng ký không hợp lệ."
            });
        }

        if (!Regex.IsMatch(
            maSoThue,
            @"\A(?:[0-9]{10}|[0-9]{12}|[0-9]{10}-[0-9]{3})\z"))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Định dạng mã số thuế không hợp lệ."
            });
        }

        // 3. KIEM TRA TAI KHOAN TON TAI
        bool daTonTai =
            await _db.NguoiDungs.AnyAsync(
                x => x.SoDienThoai == phone)
            ||
            (xacMinh.FirebaseUid != null &&
             await _db.TaiKhoanLienKets.AnyAsync(x =>
                x.NhaCungCap == "FIREBASE" &&
                x.MaNguoiDungNgoai == xacMinh.FirebaseUid));

        if (daTonTai)
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao =
                    "Số điện thoại đã có tài khoản FoodGo."
            });
        }

        // 4. TIM VAI TRO CHU CUA HANG
        var role = await _db.VaiTros
            .AsNoTracking()
            .FirstOrDefaultAsync(x =>
                x.TenVaiTro == "CHU_CUA_HANG");

        if (role == null)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao =
                    "Hệ thống chưa cấu hình vai trò chủ cửa hàng."
            });
        }

        // 5. KIEM TRA GIAY TO
        var danhSachFile = new[]
        {
            (
                File: request.CCCDMatTruoc,
                Ten: "CCCD mặt trước",
                Loai: "cccd-mat-truoc",
                ChoPhepPdf: false
            ),
            (
                File: request.CCCDMatSau,
                Ten: "CCCD mặt sau",
                Loai: "cccd-mat-sau",
                ChoPhepPdf: false
            ),
            (
                File: request.GiayPhepKinhDoanh,
                Ten: "Giấy phép kinh doanh",
                Loai: "giay-phep-kinh-doanh",
                ChoPhepPdf: true
            ),
            (
                File: request.GiayATTP,
                Ten: "Giấy chứng nhận ATTP",
                Loai: "giay-attp",
                ChoPhepPdf: true
            )
        };

        foreach (var item in danhSachFile)
        {
            string? loi =
                await LuuTruHoSoService.KiemTraFileAsync(
                    item.File,
                    item.Ten,
                    item.ChoPhepPdf);

            if (loi != null)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = loi
                });
            }
        }

        // 6. KIEM TRA THU MUC LUU TRU
        string thuMuc = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruHoSo:ThuMuc"],
            Path.Combine("App_Data", "ho-so-cua-hang"));

        var fileDaLuu = new List<string>();

        bool daBatDauCommit = false;
        bool daCommit = false;

        try
        {
            // 7. LUU BON FILE GIAY TO
            foreach (var item in danhSachFile)
            {
                string tenFile =
                    await LuuTruHoSoService.LuuFileAsync(
                        item.File,
                        thuMuc,
                        item.Loai);

                fileDaLuu.Add(tenFile);
            }

            // 8. TAO GIAO DICH DATABASE
            await using var tx =
                await _db.Database.BeginTransactionAsync();

            // 9. TAO TAI KHOAN
            var user = new NguoiDung
            {
                HoTen = hoTen,
                SoDienThoai = phone,

                // Email chua xac minh nen khong dung
                // lam dinh danh dang nhap.
                Email = null,

                MatKhauHash = "",
                MaVaiTro = role.MaVaiTro,
                TrangThai = "HOAT_DONG",
                TrangThaiDuyet = "CHO_DUYET",
                NgayTao = DateTime.Now
            };

            user.MatKhauHash =
                _boBamMatKhau.HashPassword(
                    user,
                    request.MatKhau);

            _db.NguoiDungs.Add(user);

            await _db.SaveChangesAsync();

            // 10. LIEN KET FIREBASE (chi khi xac minh qua Firebase Phone Auth)
            if (xacMinh.FirebaseUid != null)
            {
                _db.TaiKhoanLienKets.Add(
                    new TaiKhoanLienKet
                    {
                        MaNguoiDung = user.MaNguoiDung,
                        NhaCungCap = "FIREBASE",
                        MaNguoiDungNgoai = xacMinh.FirebaseUid,
                        NgayLienKet = DateTime.Now
                    });
            }

            // 11. TAO HO SO CUA HANG
            var hoSo = new HoSoCuaHang
            {
                MaNguoiDung = user.MaNguoiDung,
                TenCuaHang = tenCuaHang,
                DiaChi = diaChi,
                MaSoThue = maSoThue,

                CCCDMatTruoc = fileDaLuu[0],
                CCCDMatSau = fileDaLuu[1],
                GiayPhepKinhDoanh = fileDaLuu[2],
                GiayATTP = fileDaLuu[3],

                TrangThai = "CHO_DUYET",
                NgayNop = DateTime.Now,
                NgayDuyet = null,
                MaNguoiDuyet = null,
                LyDoTuChoi = null
            };

            _db.HoSoCuaHangs.Add(hoSo);

            await _db.SaveChangesAsync();

            daBatDauCommit = true;

            await tx.CommitAsync();

            daCommit = true;

            // 12. TRA KET QUA - KHONG CAP JWT
            return StatusCode(202, new
            {
                thanhCong = true,
                choDuyet = true,

                thongBao =
                    "Đăng ký thành công. Hồ sơ cửa hàng đang chờ quản trị viên xét duyệt.",

                duLieu = new
                {
                    maNguoiDung = user.MaNguoiDung,
                    maHoSo = hoSo.MaHoSo,
                    hoTen = user.HoTen,
                    soDienThoai = user.SoDienThoai,
                    tenCuaHang = hoSo.TenCuaHang,
                    vaiTro = "CHU_CUA_HANG",
                    trangThaiDuyet = "CHO_DUYET"
                }
            });
        }
        catch (DbUpdateException)
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao =
                    "Không thể lưu hồ sơ. Vui lòng kiểm tra thông tin hoặc thử lại."
            });
        }
        catch (Exception ex)
        {
            Console.WriteLine(
                "[FoodGo HoSo] Loi: " +
                ex.GetType().Name);

            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao =
                    "Hệ thống không thể tiếp nhận hồ sơ."
            });
        }
        finally
        {
            // Chi xoa file khi giao dich chua bat dau commit.
            // Neu ket qua commit khong ro rang, giu file
            // de tranh mat tai lieu da duoc ghi vao DB.
            if (!daCommit && !daBatDauCommit)
            {
                foreach (string tenFile in fileDaLuu)
                {
                    if (!LuuTruHoSoService.XoaFile(
                        thuMuc, tenFile))
                    {
                        Console.WriteLine(
                            "[FoodGo HoSo] Can don dep file loi.");
                    }
                }
            }
        }
    }


    // POST api/tai-khoan/dang-ky-shipper
    [HttpPost("dang-ky-shipper")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(22 * 1024 * 1024)]
    [RequestFormLimits(
        MultipartBodyLengthLimit = 22 * 1024 * 1024)]
    public async Task<IActionResult> DangKyShipper(
        [FromForm] DangKyShipperYeuCau request)
    {
        // 1. XAC MINH OTP
        var xacMinh = await DocXacMinhOtpAsync(request.IdToken, "DANG_KY");

        if (xacMinh == null)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "Cần xác minh OTP mới để đăng ký."
            });
        }

        string phone = xacMinh.SoDienThoai;

        // 2. KIEM TRA THONG TIN
        string hoTen = request.HoTen.Trim();

        if (hoTen.Length < 2 ||
            hoTen.Length > 100 ||
            request.MatKhau.Length < 8 ||
            request.MatKhau.Length > 128)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Họ tên hoặc mật khẩu không hợp lệ."
            });
        }

        // 3. KIEM TRA TAI KHOAN TRUNG
        bool daTonTai =
            await _db.NguoiDungs.AnyAsync(
                x => x.SoDienThoai == phone)
            ||
            (xacMinh.FirebaseUid != null &&
             await _db.TaiKhoanLienKets.AnyAsync(x =>
                x.NhaCungCap == "FIREBASE" &&
                x.MaNguoiDungNgoai == xacMinh.FirebaseUid));

        if (daTonTai)
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao =
                    "Số điện thoại đã có tài khoản FoodGo."
            });
        }

        // 4. TIM VAI TRO SHIPPER
        var role = await _db.VaiTros
            .AsNoTracking()
            .FirstOrDefaultAsync(x =>
                x.TenVaiTro == "SHIPPER");

        if (role == null)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao =
                    "Hệ thống chưa cấu hình vai trò Shipper."
            });
        }

        // 5. KIEM TRA BON GIAY TO
        var danhSachFile = new[]
        {
            (
                File: request.CCCDMatTruoc,
                Ten: "CCCD mặt trước",
                Loai: "cccd-mat-truoc",
                ChoPhepPdf: false
            ),
            (
                File: request.CCCDMatSau,
                Ten: "CCCD mặt sau",
                Loai: "cccd-mat-sau",
                ChoPhepPdf: false
            ),
            (
                File: request.GiayPhepLaiXe,
                Ten: "Giấy phép lái xe",
                Loai: "giay-phep-lai-xe",
                ChoPhepPdf: true
            ),
            (
                File: request.GiayDangKyXe,
                Ten: "Giấy đăng ký xe",
                Loai: "giay-dang-ky-xe",
                ChoPhepPdf: true
            )
        };

        foreach (var item in danhSachFile)
        {
            string? loi =
                await LuuTruHoSoService.KiemTraFileAsync(
                    item.File,
                    item.Ten,
                    item.ChoPhepPdf);

            if (loi != null)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = loi
                });
            }
        }

        // 6. KIEM TRA THU MUC LUU TRU
        string thuMuc = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruHoSo:ThuMucShipper"],
            Path.Combine("App_Data", "ho-so-shipper"));

        var fileDaLuu = new List<string>();

        bool daBatDauCommit = false;
        bool daCommit = false;

        try
        {
            // 7. LUU BON FILE
            foreach (var item in danhSachFile)
            {
                string tenFile =
                    await LuuTruHoSoService.LuuFileAsync(
                        item.File,
                        thuMuc,
                        item.Loai);

                fileDaLuu.Add(tenFile);
            }

            // 8. TAO GIAO DICH SQL
            await using var tx =
                await _db.Database.BeginTransactionAsync();

            // 9. TAO TAI KHOAN SHIPPER
            var user = new NguoiDung
            {
                HoTen = hoTen,
                SoDienThoai = phone,
                Email = null,
                MatKhauHash = "",
                MaVaiTro = role.MaVaiTro,
                TrangThai = "HOAT_DONG",
                TrangThaiDuyet = "CHO_DUYET",
                NgayTao = DateTime.Now
            };

            user.MatKhauHash =
                _boBamMatKhau.HashPassword(
                    user,
                    request.MatKhau);

            _db.NguoiDungs.Add(user);

            await _db.SaveChangesAsync();

            // 10. LIEN KET FIREBASE (chi khi xac minh qua Firebase Phone Auth)
            if (xacMinh.FirebaseUid != null)
            {
                _db.TaiKhoanLienKets.Add(
                    new TaiKhoanLienKet
                    {
                        MaNguoiDung = user.MaNguoiDung,
                        NhaCungCap = "FIREBASE",
                        MaNguoiDungNgoai = xacMinh.FirebaseUid,
                        NgayLienKet = DateTime.Now
                    });
            }

            // 11. TAO HO SO SHIPPER
            var hoSo = new HoSoShipper
            {
                MaNguoiDung = user.MaNguoiDung,

                CCCDMatTruoc = fileDaLuu[0],
                CCCDMatSau = fileDaLuu[1],

                GiayPhepLaiXe = fileDaLuu[2],
                GiayDangKyXe = fileDaLuu[3],

                TrangThai = "CHO_DUYET",
                NgayNop = DateTime.Now,
                NgayDuyet = null,
                MaNguoiDuyet = null,
                LyDoTuChoi = null
            };

            _db.HoSoShippers.Add(hoSo);

            await _db.SaveChangesAsync();

            daBatDauCommit = true;

            await tx.CommitAsync();

            daCommit = true;

            // 12. TRA KET QUA
            // KHONG CAP JWT KHI CHUA DUOC DUYET
            return StatusCode(202, new
            {
                thanhCong = true,
                choDuyet = true,

                thongBao =
                    "Đăng ký thành công. Hồ sơ Shipper đang chờ quản trị viên xét duyệt.",

                duLieu = new
                {
                    maNguoiDung = user.MaNguoiDung,
                    maHoSo = hoSo.MaHoSo,
                    hoTen = user.HoTen,
                    soDienThoai = user.SoDienThoai,
                    vaiTro = "SHIPPER",
                    trangThaiDuyet = "CHO_DUYET"
                }
            });
        }
        catch (DbUpdateException)
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao =
                    "Không thể lưu hồ sơ Shipper. Vui lòng kiểm tra dữ liệu."
            });
        }
        catch (Exception ex)
        {
            Console.WriteLine(
                "[FoodGo Shipper] Loi: " +
                ex.GetType().Name);

            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao =
                    "Hệ thống không thể tiếp nhận hồ sơ Shipper."
            });
        }
        finally
        {
            if (!daCommit && !daBatDauCommit)
            {
                foreach (string tenFile in fileDaLuu)
                {
                    if (!LuuTruHoSoService.XoaFile(
                        thuMuc, tenFile))
                    {
                        Console.WriteLine(
                            "[FoodGo Shipper] Can don dep file loi.");
                    }
                }
            }
        }
    }

    [HttpPost("dat-lai-mat-khau-otp")]
    public async Task<IActionResult> DatLaiMatKhauOtp([FromBody] DatLaiMatKhauOtpYeuCau request)
    {
        var xacMinh = await DocXacMinhOtpAsync(request.IdToken, "QUEN_MAT_KHAU");
        if (xacMinh == null) return Unauthorized(new
        {
            thanhCong = false,
            thongBao = "Cần xác minh OTP mới để đổi mật khẩu."
        });
        var phone = xacMinh.SoDienThoai;
        if (string.IsNullOrWhiteSpace(request.MatKhauMoi) || request.MatKhauMoi.Length < 8)
            return BadRequest(new { thanhCong = false, thongBao = "Mật khẩu mới cần ít nhất 8 ký tự." });
        var user = await _db.NguoiDungs.FirstOrDefaultAsync(x => x.SoDienThoai == phone);
        if (user == null) return BadRequest(new
        {
            thanhCong = false,
            thongBao = "Không thể đổi mật khẩu cho số điện thoại này."
        });
        if (user.TrangThai != "HOAT_DONG") return StatusCode(403,
            new { thanhCong = false, thongBao = "Tài khoản không được phép đăng nhập." });
        user.MatKhauHash = _boBamMatKhau.HashPassword(user, request.MatKhauMoi);
        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, thongBao = "Đổi mật khẩu thành công." });
    }

    private (string Token, DateTime HetHan) TaoJwt(
        NguoiDung nguoiDung,
        string tenVaiTro)
    {
        string khoa = _cauHinh["Jwt:Key"]
            ?? throw new InvalidOperationException(
                "Chua cau hinh Jwt:Key."
            );

        string issuer = _cauHinh["Jwt:Issuer"]
            ?? throw new InvalidOperationException(
                "Chua cau hinh Jwt:Issuer."
            );

        string audience = _cauHinh["Jwt:Audience"]
            ?? throw new InvalidOperationException(
                "Chua cau hinh Jwt:Audience."
            );

        var khoaBaoMat = new SymmetricSecurityKey(
            Encoding.UTF8.GetBytes(khoa)
        );

        var thongTinKy = new SigningCredentials(
            khoaBaoMat,
            SecurityAlgorithms.HmacSha256
        );

        var claims = new List<Claim>
    {
        new Claim(
            JwtRegisteredClaimNames.Sub,
            nguoiDung.MaNguoiDung.ToString()
        ),
        new Claim("role", tenVaiTro),
        new Claim(
            JwtRegisteredClaimNames.Jti,
            Guid.NewGuid().ToString()
        )
    };

        DateTime hetHan = DateTime.UtcNow.AddHours(1);

        var jwt = new JwtSecurityToken(
            issuer: issuer,
            audience: audience,
            claims: claims,
            notBefore: DateTime.UtcNow,
            expires: hetHan,
            signingCredentials: thongTinKy
        );

        string token = new JwtSecurityTokenHandler()
            .WriteToken(jwt);

        return (token, hetHan);
    }

}
