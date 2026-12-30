
using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Http;

namespace DatDoAnAPI.DTOs;

public sealed class DangKyChuCuaHangYeuCau
{
    // ==========================================
    // 1. THONG TIN TAI KHOAN
    // ==========================================

    [Required]
    public string IdToken { get; set; } = string.Empty;

    [Required]
    [StringLength(100, MinimumLength = 2)]
    public string HoTen { get; set; } = string.Empty;

    [EmailAddress]
    [StringLength(150)]
    public string? Email { get; set; }

    [Required]
    [StringLength(128, MinimumLength = 8)]
    public string MatKhau { get; set; } = string.Empty;

    // ==========================================
    // 2. THONG TIN CUA HANG
    // ==========================================

    [Required]
    [StringLength(150, MinimumLength = 2)]
    public string TenCuaHang { get; set; } = string.Empty;

    [Required]
    [StringLength(300, MinimumLength = 5)]
    public string DiaChi { get; set; } = string.Empty;

    [Required]
    [StringLength(20)]
    public string MaSoThue { get; set; } = string.Empty;

    // ==========================================
    // 3. GIAY TO DINH DANH
    // ==========================================

    [Required]
    public IFormFile CCCDMatTruoc { get; set; } = null!;

    [Required]
    public IFormFile CCCDMatSau { get; set; } = null!;

    // ==========================================
    // 4. GIAY TO KINH DOANH
    // ==========================================

    [Required]
    public IFormFile GiayPhepKinhDoanh { get; set; } = null!;

    [Required]
    public IFormFile GiayATTP { get; set; } = null!;
}
