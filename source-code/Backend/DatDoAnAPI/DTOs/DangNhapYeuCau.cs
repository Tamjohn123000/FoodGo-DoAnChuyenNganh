
using System.ComponentModel.DataAnnotations;

namespace DatDoAnAPI.DTOs;

public class DangNhapYeuCau
{
    [Required(
        ErrorMessage = "Vui lòng nhập email hoặc số điện thoại."
    )]
    public string TaiKhoan { get; set; } = string.Empty;

    [Required(
        ErrorMessage = "Vui lòng nhập mật khẩu."
    )]
    public string MatKhau { get; set; } = string.Empty;
}
