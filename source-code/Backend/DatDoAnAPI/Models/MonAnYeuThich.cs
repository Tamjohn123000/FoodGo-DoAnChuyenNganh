
using System;

namespace DatDoAnAPI.Models;

public partial class MonAnYeuThich
{
	public long MaNguoiDung { get; set; }

	public long MaMonAn { get; set; }

	public DateTime NgayYeuThich { get; set; }

	public virtual NguoiDung MaNguoiDungNavigation { get; set; } = null!;

	public virtual MonAn MaMonAnNavigation { get; set; } = null!;
}
