using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class TaiKhoanLienKet
{
    public long MaLienKet { get; set; }

    public long MaNguoiDung { get; set; }

    public string NhaCungCap { get; set; } = null!;

    public string MaNguoiDungNgoai { get; set; } = null!;

    public DateTime NgayLienKet { get; set; }

    public virtual NguoiDung MaNguoiDungNavigation { get; set; } = null!;
}
