using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class ChiTietGioHang
{
    public long MaChiTietGio { get; set; }

    public long MaGioHang { get; set; }

    public long MaMonAn { get; set; }

    public int SoLuong { get; set; }

    public string? GhiChu { get; set; }
    public long? MaKhauPhan { get; set; }
    public ICollection<ChiTietGioHangTopping> ToppingDaChon { get; set; } = new List<ChiTietGioHangTopping>();

    public virtual GioHang MaGioHangNavigation { get; set; } = null!;

    public virtual MonAn MaMonAnNavigation { get; set; } = null!;
}
