using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class DonHang
{
    public long MaDonHang { get; set; }

    public string? MaDonHienThi { get; set; }

    public long MaKhachHang { get; set; }

    public long MaCuaHang { get; set; }

    public long? MaDiaChi { get; set; }

    public string TenNguoiNhan { get; set; } = null!;

    public string SoDienThoaiNhan { get; set; } = null!;

    public string DiaChiGiao { get; set; } = null!;

    public decimal? ViDoGiao { get; set; }

    public decimal? KinhDoGiao { get; set; }

    public DateTime NgayDat { get; set; }

    public int? SoPhutGiaoDuKien { get; set; }

    public DateTime? ThoiGianGiaoDuKien { get; set; }

    public decimal TongTienMon { get; set; }

    public decimal PhiGiaoHang { get; set; }

    public long? MaKhuyenMai { get; set; }
    public string? MaCodeKhiDat { get; set; }
    public long? MaKhuyenMaiVanChuyen { get; set; }
    public string? MaCodeVanChuyenKhiDat { get; set; }
    public decimal TienGiamSanPham { get; set; }
    public decimal TienGiamVanChuyen { get; set; }
    public decimal TienGiamGia { get; set; }

    public decimal? TongThanhToan { get; set; }

    public string TrangThai { get; set; } = null!;

    public string? GhiChu { get; set; }

    public string? LyDoHuy { get; set; }

    public virtual ICollection<BaoCao> BaoCaos { get; set; } = new List<BaoCao>();

    public virtual ICollection<ChiTietDonHang> ChiTietDonHangs { get; set; } = new List<ChiTietDonHang>();

    public virtual ICollection<DanhGium> DanhGia { get; set; } = new List<DanhGium>();

    public virtual GiaoHang? GiaoHang { get; set; }

    public virtual CuaHang MaCuaHangNavigation { get; set; } = null!;

    public virtual DiaChi? MaDiaChiNavigation { get; set; }

    public virtual NguoiDung MaKhachHangNavigation { get; set; } = null!;

    public virtual ThanhToan? ThanhToan { get; set; }

    public virtual ICollection<TinNhan> TinNhans { get; set; } = new List<TinNhan>();
}
