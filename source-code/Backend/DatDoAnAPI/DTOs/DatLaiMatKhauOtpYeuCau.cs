using System.ComponentModel.DataAnnotations;
namespace DatDoAnAPI.DTOs;
public class DatLaiMatKhauOtpYeuCau
{
    [Required] public string IdToken { get; set; } = string.Empty;
    [Required, MinLength(8)] public string MatKhauMoi { get; set; } = string.Empty;
}
