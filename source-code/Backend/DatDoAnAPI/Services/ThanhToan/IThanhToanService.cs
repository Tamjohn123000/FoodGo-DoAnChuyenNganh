
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class YeuCauThanhToan
{
    public long MaDonHang { get; set; }
    public string PhuongThuc { get; set; } = "";
}

public sealed class KetQuaThanhToan
{
    public bool ThanhCong { get; set; }
    public string? ThongBao { get; set; }
    public string? UrlThanhToan { get; set; }
    public long? MaDonHang { get; set; }
    public string? PhuongThuc { get; set; }
    public string? TrangThai { get; set; }
    public decimal? SoTien { get; set; }
}

public interface IThanhToanService
{
    Task<KetQuaThanhToan> TaoThanhToanAsync(
        long maKhachHang,
        YeuCauThanhToan request,
        string diaChiIp,
        CancellationToken cancellationToken = default);

    Task<KetQuaThanhToan> XuLyCallbackAsync(
        string phuongThuc,
        JsonElement duLieu,
        CancellationToken cancellationToken = default);
}
