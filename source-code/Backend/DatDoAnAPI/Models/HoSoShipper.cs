
using System;

namespace DatDoAnAPI.Models;

public partial class HoSoShipper
{
    public long MaHoSo { get; set; }

    public long MaNguoiDung { get; set; }

    public string CCCDMatTruoc { get; set; } = null!;

    public string CCCDMatSau { get; set; } = null!;

    public string GiayPhepLaiXe { get; set; } = null!;

    public string GiayDangKyXe { get; set; } = null!;

    public string TrangThai { get; set; } = "CHO_DUYET";

    public string? LyDoTuChoi { get; set; }

    public DateTime NgayNop { get; set; }

    public DateTime? NgayDuyet { get; set; }

    public long? MaNguoiDuyet { get; set; }
}
