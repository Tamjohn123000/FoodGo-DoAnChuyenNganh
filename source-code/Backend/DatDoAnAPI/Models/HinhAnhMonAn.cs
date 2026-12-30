using System;

namespace DatDoAnAPI.Models;

public sealed class HinhAnhMonAn
{
    public long MaHinhAnh { get; set; }

    public long MaMonAn { get; set; }

    public string DuongDanAnh { get; set; } = null!;

    public bool LaAnhChinh { get; set; }

    public int ThuTu { get; set; }

    public DateTime NgayTao { get; set; }
}
