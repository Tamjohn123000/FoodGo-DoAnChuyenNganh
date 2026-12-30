namespace DatDoAnAPI.Models;
public class ChiTietGioHangTopping
{
    public long MaChiTietGio { get; set; }
    public long MaTopping { get; set; }
    public int SoLuong { get; set; } = 1;
}
public class ChiTietDonHangTopping
{
    public long MaChiTietDon { get; set; }
    public long MaTopping { get; set; }
    public int SoLuong { get; set; } = 1;
    public string TenToppingKhiDat { get; set; } = "";
    public decimal GiaThemKhiDat { get; set; }
}
