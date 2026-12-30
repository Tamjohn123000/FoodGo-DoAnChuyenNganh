using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class ChiTietDonHang
{
    public long MaChiTietDon { get; set; }

    public long MaDonHang { get; set; }

    public long MaMonAn { get; set; }

    public string TenMonKhiDat { get; set; } = null!;

    public int SoLuong { get; set; }

    public decimal DonGia { get; set; }

    public decimal? ThanhTien { get; set; }

    public string? GhiChu { get; set; }
    public long? MaKhauPhan { get; set; }
    public string? TenKhauPhanKhiDat { get; set; }
    public ICollection<ChiTietDonHangTopping> ToppingDaChon { get; set; } = new List<ChiTietDonHangTopping>();

    public virtual DonHang MaDonHangNavigation { get; set; } = null!;

    public virtual MonAn MaMonAnNavigation { get; set; } = null!;
}
