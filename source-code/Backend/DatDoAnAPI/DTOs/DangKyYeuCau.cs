
using System.ComponentModel.DataAnnotations;

namespace DatDoAnAPI.DTOs;

public class DangKyYeuCau
{
    [Required(ErrorMessage = "Vui long nhap ho ten.")]
    [StringLength(100, MinimumLength = 2)]
    public string HoTen { get; set; } = string.Empty;

    [EmailAddress(ErrorMessage = "Email khong hop le.")]
    [StringLength(150)]
    public string? Email { get; set; }

    [RegularExpression(
        @"^0[0-9]{9}$",
        ErrorMessage = "So dien thoai phai gom 10 chu so va bat dau bang 0."
    )]
    public string? SoDienThoai { get; set; }

    [Required(ErrorMessage = "Vui long nhap mat khau.")]
    [MinLength(8, ErrorMessage = "Mat khau phai co it nhat 8 ky tu.")]
    public string MatKhau { get; set; } = string.Empty;

    [Required(ErrorMessage = "Vui long xac nhan mat khau.")]
    public string XacNhanMatKhau { get; set; } = string.Empty;
}
