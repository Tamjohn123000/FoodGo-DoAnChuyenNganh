using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class DiaChi
{
    public long MaDiaChi { get; set; }

    public long MaNguoiDung { get; set; }

    public string TenNguoiNhan { get; set; } = null!;

    public string SoDienThoaiNhan { get; set; } = null!;

    public string DiaChiChiTiet { get; set; } = null!;

    public decimal? ViDo { get; set; }

    public decimal? KinhDo { get; set; }

    public bool MacDinh { get; set; }

    public virtual ICollection<DonHang> DonHangs { get; set; } = new List<DonHang>();

    public virtual NguoiDung MaNguoiDungNavigation { get; set; } = null!;
}
