using System;

namespace DatDoAnAPI.Models;

public sealed class ViTriShipper
{
    public long MaShipper { get; set; }
    public decimal? ViDo { get; set; }
    public decimal? KinhDo { get; set; }
    public bool DangTrucTuyen { get; set; } = true;
    public DateTime CapNhatLuc { get; set; } = DateTime.Now;
}

public sealed class DeXuatDonShipper
{
    public long MaDeXuat { get; set; }
    public long MaDonHang { get; set; }
    public long MaShipper { get; set; }
    public string? MaNhomGhep { get; set; }
    public string TrangThai { get; set; } = "CHO_PHAN_HOI";
    public double? KhoangCachKm { get; set; }
    public double DiemUuTien { get; set; }
    public string? LyDoUuTien { get; set; }
    public DateTime ThoiGianGui { get; set; } = DateTime.Now;
    public DateTime HetHanLuc { get; set; }
    public DateTime? ThoiGianPhanHoi { get; set; }
}

public sealed class TheoDoiChoShipper
{
    public long MaDonHang { get; set; }
    public DateTime BatDauChoLuc { get; set; } = DateTime.Now;
    public DateTime HanHuyLuc { get; set; }
}
