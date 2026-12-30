using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class TheoDoiCuaHang
{
    public long MaNguoiDung { get; set; }

    public long MaCuaHang { get; set; }

    public DateTime NgayTheoDoi { get; set; }

    public virtual CuaHang MaCuaHangNavigation { get; set; } = null!;

    public virtual NguoiDung MaNguoiDungNavigation { get; set; } = null!;
}
