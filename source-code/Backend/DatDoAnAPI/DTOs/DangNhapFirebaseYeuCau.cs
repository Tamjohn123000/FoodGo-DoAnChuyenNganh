
using System.ComponentModel.DataAnnotations;

namespace DatDoAnAPI.DTOs;

public class DangNhapFirebaseYeuCau
{
    [Required]
    public string IdToken { get; set; } = string.Empty;
}
