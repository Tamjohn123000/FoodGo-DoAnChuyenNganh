using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class NguoiDung
{
    public long MaNguoiDung { get; set; }

    public int MaVaiTro { get; set; }

    public string HoTen { get; set; } = null!;

    public string? Email { get; set; }

    public string? SoDienThoai { get; set; }

    public string? MatKhauHash { get; set; }

    public string? AnhDaiDien { get; set; }

    public DateTime NgayTao { get; set; }

    public string TrangThai { get; set; } = null!;

    public string TrangThaiDuyet { get; set; } = "DA_DUYET";

    public virtual ICollection<BaoCao> BaoCaoMaNguoiBaoCaoNavigations { get; set; } = new List<BaoCao>();

    public virtual ICollection<BaoCao> BaoCaoMaNguoiBiBaoCaoNavigations { get; set; } = new List<BaoCao>();

    public virtual ICollection<BaoCao> BaoCaoMaQuanTriXuLyNavigations { get; set; } = new List<BaoCao>();

    public virtual ICollection<CuaHang> CuaHangs { get; set; } = new List<CuaHang>();

    public virtual ICollection<DanhGium> DanhGiumMaNguoiDanhGiaNavigations { get; set; } = new List<DanhGium>();

    public virtual ICollection<DanhGium> DanhGiumMaShipperNavigations { get; set; } = new List<DanhGium>();

    public virtual ICollection<DiaChi> DiaChis { get; set; } = new List<DiaChi>();

    public virtual ICollection<DonHang> DonHangs { get; set; } = new List<DonHang>();

    public virtual ICollection<GiaoHang> GiaoHangs { get; set; } = new List<GiaoHang>();

    public virtual ICollection<GioHang> GioHangs { get; set; } = new List<GioHang>();

    public virtual VaiTro MaVaiTroNavigation { get; set; } = null!;

    public virtual ICollection<TaiKhoanLienKet> TaiKhoanLienKets { get; set; } = new List<TaiKhoanLienKet>();

    public virtual ICollection<TheoDoiCuaHang> TheoDoiCuaHangs { get; set; } = new List<TheoDoiCuaHang>();

    public virtual ICollection<TinNhan> TinNhanMaNguoiGuiNavigations { get; set; } = new List<TinNhan>();

    public virtual ICollection<TinNhan> TinNhanMaNguoiNhanNavigations { get; set; } = new List<TinNhan>();
}
