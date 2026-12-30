using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class GioHang
{
    public long MaGioHang { get; set; }

    public long MaKhachHang { get; set; }

    public long MaCuaHang { get; set; }

    public DateTime NgayCapNhat { get; set; }

    public virtual ICollection<ChiTietGioHang> ChiTietGioHangs { get; set; } = new List<ChiTietGioHang>();

    public virtual CuaHang MaCuaHangNavigation { get; set; } = null!;

    public virtual NguoiDung MaKhachHangNavigation { get; set; } = null!;
}
