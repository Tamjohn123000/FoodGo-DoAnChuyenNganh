
using System;

namespace DatDoAnAPI.Models;

public partial class HoSoCuaHang
{
	public long MaHoSo { get; set; }

	public long MaNguoiDung { get; set; }

	public string TenCuaHang { get; set; } = null!;

	public string DiaChi { get; set; } = null!;

	public string MaSoThue { get; set; } = null!;

	public string CCCDMatTruoc { get; set; } = null!;

	public string CCCDMatSau { get; set; } = null!;

	public string GiayPhepKinhDoanh { get; set; } = null!;

	public string GiayATTP { get; set; } = null!;

	public string TrangThai { get; set; } = "CHO_DUYET";

	public string? LyDoTuChoi { get; set; }

	public DateTime NgayNop { get; set; }

	public DateTime? NgayDuyet { get; set; }

	public long? MaNguoiDuyet { get; set; }
}
