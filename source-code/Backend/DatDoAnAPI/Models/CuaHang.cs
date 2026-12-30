using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class CuaHang
{
    public long MaCuaHang { get; set; }

    public long MaChuCuaHang { get; set; }

    public string TenCuaHang { get; set; } = null!;

    public string? MoTa { get; set; }

    public string DiaChi { get; set; } = null!;

    public decimal? ViDo { get; set; }

    public decimal? KinhDo { get; set; }

    public string? SoDienThoai { get; set; }

    public string? HinhAnh { get; set; }

    public TimeOnly? GioMoCua { get; set; }

    public TimeOnly? GioDongCua { get; set; }

    public string TrangThai { get; set; } = null!;

    // Cấu hình phương thức thanh toán
    public bool ChoPhepCOD { get; set; } = true;

    public bool ChoPhepMoMo { get; set; } = false;

    public bool ChoPhepZaloPay { get; set; } = false;

    public bool ChoPhepVNPay { get; set; } = false;

    public virtual ICollection<BaoCao> BaoCaos { get; set; } = new List<BaoCao>();

    public virtual ICollection<DanhGium> DanhGia { get; set; } = new List<DanhGium>();

    public virtual ICollection<DanhMuc> DanhMucs { get; set; } = new List<DanhMuc>();

    public virtual ICollection<DonHang> DonHangs { get; set; } = new List<DonHang>();

    public virtual ICollection<GioHang> GioHangs { get; set; } = new List<GioHang>();

    public virtual NguoiDung MaChuCuaHangNavigation { get; set; } = null!;

    public virtual ICollection<TheoDoiCuaHang> TheoDoiCuaHangs { get; set; } = new List<TheoDoiCuaHang>();

    public virtual ICollection<TinNhan> TinNhans { get; set; } = new List<TinNhan>();
}
