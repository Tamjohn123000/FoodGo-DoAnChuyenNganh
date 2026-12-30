using System.ComponentModel.DataAnnotations;

namespace DatDoAnAPI.DTOs;

public class DangKyOtpYeuCau
{
    [Required]
    public string IdToken { get; set; } = string.Empty;

    [Required]
    [StringLength(100, MinimumLength = 2)]
    public string HoTen { get; set; } = string.Empty;

    [Required]
    [MinLength(8)]
    public string MatKhau { get; set; } = string.Empty;

    // Mac dinh la khach hang de tuong thich voi client cu.
    // Backend van whitelist vai tro, khong cho dang ky QUAN_TRI_VIEN.
    [StringLength(30)]
    public string VaiTro { get; set; } = "KHACH_HANG";
}
