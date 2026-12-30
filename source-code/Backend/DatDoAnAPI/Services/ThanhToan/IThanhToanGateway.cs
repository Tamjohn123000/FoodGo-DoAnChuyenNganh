
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class TaoThanhToanRequest
{
    public long MaDonHang { get; set; }
    public decimal SoTien { get; set; }
    public string NoiDung { get; set; } = "";
    public string MaYeuCau { get; set; } = "";
    public string DiaChiIp { get; set; } = "";
}

public sealed class TaoThanhToanResult
{
    public bool ThanhCong { get; set; }
    public string? UrlThanhToan { get; set; }
    public string? MaGiaoDich { get; set; }
    public string? ThongBao { get; set; }
}

public sealed class XacMinhThanhToanResult
{
    public bool HopLe { get; set; }
    public bool ThanhCong { get; set; }
    public string? MaGiaoDich { get; set; }
    public string? MaYeuCau { get; set; }
    public decimal SoTien { get; set; }
    public string? ThongBao { get; set; }
}

public interface IThanhToanGateway
{
    string PhuongThuc { get; }

    Task<TaoThanhToanResult> TaoThanhToanAsync(
        TaoThanhToanRequest request,
        CancellationToken cancellationToken = default
    );

    Task<XacMinhThanhToanResult> XacMinhCallbackAsync(
        JsonElement duLieu,
        CancellationToken cancellationToken = default
    );
}
