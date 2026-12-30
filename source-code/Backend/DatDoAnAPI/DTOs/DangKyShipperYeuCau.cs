
using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Http;

namespace DatDoAnAPI.DTOs;

public sealed class DangKyShipperYeuCau
{
    // 1. THONG TIN TAI KHOAN

    [Required]
    public string IdToken { get; set; } = string.Empty;

    [Required]
    [StringLength(100, MinimumLength = 2)]
    public string HoTen { get; set; } = string.Empty;

    [Required]
    [StringLength(128, MinimumLength = 8)]
    public string MatKhau { get; set; } = string.Empty;

    // 2. GIAY TO DINH DANH

    [Required]
    public IFormFile CCCDMatTruoc { get; set; } = null!;

    [Required]
    public IFormFile CCCDMatSau { get; set; } = null!;

    // 3. GIAY TO PHUONG TIEN

    [Required]
    public IFormFile GiayPhepLaiXe { get; set; } = null!;

    [Required]
    public IFormFile GiayDangKyXe { get; set; } = null!;
}
