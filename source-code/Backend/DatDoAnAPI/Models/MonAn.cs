using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class MonAn
{
    public long MaMonAn { get; set; }

    public long MaDanhMuc { get; set; }

    public string TenMonAn { get; set; } = null!;

    public string? MoTa { get; set; }

    public decimal Gia { get; set; }

    public string? HinhAnh { get; set; }

    public string TrangThai { get; set; } = null!;

    public virtual ICollection<ChiTietDonHang> ChiTietDonHangs { get; set; } = new List<ChiTietDonHang>();

    public virtual ICollection<ChiTietGioHang> ChiTietGioHangs { get; set; } = new List<ChiTietGioHang>();

    public virtual ICollection<DanhGium> DanhGia { get; set; } = new List<DanhGium>();

    public virtual DanhMuc MaDanhMucNavigation { get; set; } = null!;
}
