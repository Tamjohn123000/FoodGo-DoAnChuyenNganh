using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class DanhGium
{
    public long MaDanhGia { get; set; }

    public long MaNguoiDanhGia { get; set; }

    public long MaDonHang { get; set; }

    public string LoaiDanhGia { get; set; } = null!;

    public long? MaMonAn { get; set; }

    public long? MaCuaHang { get; set; }

    public long? MaShipper { get; set; }

    public byte SoSao { get; set; }

    public string? NoiDung { get; set; }

    public string? PhanHoiCuaQuan { get; set; }

    public DateTime NgayDanhGia { get; set; }

    public DateTime? NgayPhanHoi { get; set; }

    public virtual ICollection<BaoCao> BaoCaos { get; set; } = new List<BaoCao>();

    public virtual CuaHang? MaCuaHangNavigation { get; set; }

    public virtual DonHang MaDonHangNavigation { get; set; } = null!;

    public virtual MonAn? MaMonAnNavigation { get; set; }

    public virtual NguoiDung MaNguoiDanhGiaNavigation { get; set; } = null!;

    public virtual NguoiDung? MaShipperNavigation { get; set; }
}
