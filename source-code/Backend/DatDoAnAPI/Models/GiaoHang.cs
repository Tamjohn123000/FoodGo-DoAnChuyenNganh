using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class GiaoHang
{
    public long MaGiaoHang { get; set; }

    public long MaDonHang { get; set; }

    public long MaShipper { get; set; }

    public string TrangThai { get; set; } = null!;

    public DateTime? ThoiGianNhanDon { get; set; }

    public DateTime? ThoiGianLayMon { get; set; }

    public DateTime? ThoiGianHoanThanh { get; set; }

    public string? GhiChu { get; set; }

    public virtual DonHang MaDonHangNavigation { get; set; } = null!;

    public virtual NguoiDung MaShipperNavigation { get; set; } = null!;
}
