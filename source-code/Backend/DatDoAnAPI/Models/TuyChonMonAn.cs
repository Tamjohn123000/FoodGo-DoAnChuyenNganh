namespace DatDoAnAPI.Models;

public class KhauPhanMonAn
{
    public long MaKhauPhan { get; set; }
    public long MaMonAn { get; set; }
    public string TenKhauPhan { get; set; } = "";
    public decimal Gia { get; set; }
    public bool MacDinh { get; set; }
    public int ThuTu { get; set; }
    public bool DangBan { get; set; } = true;
}
public class NhomTopping
{
    public long MaNhomTopping { get; set; }
    public long MaMonAn { get; set; }
    public string TenNhom { get; set; } = "";
    public int SoLuongToiThieu { get; set; }
    public int SoLuongToiDa { get; set; } = 1;
    public int ThuTu { get; set; }
    public bool DangHoatDong { get; set; } = true;
}
public class Topping
{
    public long MaTopping { get; set; }
    public long MaNhomTopping { get; set; }
    public string TenTopping { get; set; } = "";
    public decimal GiaThem { get; set; }
    public int ThuTu { get; set; }
    public bool DangBan { get; set; } = true;
}
public partial class CuaHang { public string? AnhBia { get; set; } }
public partial class DanhMuc { public int ThuTu { get; set; } }
