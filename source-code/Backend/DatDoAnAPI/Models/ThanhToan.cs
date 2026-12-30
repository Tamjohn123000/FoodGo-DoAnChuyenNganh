
using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class ThanhToan
{
    public long MaThanhToan { get; set; }

    public long MaDonHang { get; set; }

    public string PhuongThuc { get; set; } = null!;

    public decimal SoTien { get; set; }

    public string TrangThai { get; set; } = null!;

    // Mã yêu cầu thanh toán nội bộ của FoodGo.
    public string? MaGiaoDich { get; set; }

    // Mã giao dịch do MoMo, ZaloPay hoặc VNPay cung cấp.
    public string? MaGiaoDichNhaCungCap { get; set; }

    public DateTime? NgayThanhToan { get; set; }

    public virtual DonHang MaDonHangNavigation { get; set; } = null!;
}
