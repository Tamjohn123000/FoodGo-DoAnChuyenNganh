using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class TinNhan
{
    public long MaTinNhan { get; set; }

    public long MaNguoiGui { get; set; }

    public long MaNguoiNhan { get; set; }

    public long MaCuaHang { get; set; }

    public long? MaDonHang { get; set; }

    public string NoiDung { get; set; } = null!;

    public DateTime ThoiGianGui { get; set; }

    public bool DaXem { get; set; }

    public virtual CuaHang MaCuaHangNavigation { get; set; } = null!;

    public virtual DonHang? MaDonHangNavigation { get; set; }

    public virtual NguoiDung MaNguoiGuiNavigation { get; set; } = null!;

    public virtual NguoiDung MaNguoiNhanNavigation { get; set; } = null!;
}
