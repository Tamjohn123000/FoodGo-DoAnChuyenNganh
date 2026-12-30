using DatDoAnAPI.Data;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace DatDoAnAPI.Services;

/// <summary>
/// Dịch vụ chạy nền mỗi 30 giây:
/// 1) Tự động hủy các đơn ở trạng thái CHO_SHIPPER đã quá 30 phút mà không có shipper nhận.
/// 2) Chuyển tiếp các đề xuất shipper đã hết 45 giây sang tài xế ưu tiên tiếp theo.
/// </summary>
public sealed class TuDongHuyDonQuaHanService : BackgroundService
{
    private readonly IServiceScopeFactory _scopeFactory;
    private readonly ILogger<TuDongHuyDonQuaHanService> _logger;

    public TuDongHuyDonQuaHanService(
        IServiceScopeFactory scopeFactory,
        ILogger<TuDongHuyDonQuaHanService> logger)
    {
        _scopeFactory = scopeFactory;
        _logger = logger;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Đợi ứng dụng khởi động xong
        try
        {
            await Task.Delay(TimeSpan.FromSeconds(5), stoppingToken);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = _scopeFactory.CreateScope();
                var db = scope.ServiceProvider.GetRequiredService<DatDoAnDbContext>();
                var dieuPhoi = scope.ServiceProvider.GetRequiredService<DieuPhoiShipperService>();

                int soDonDaHuy = await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(db);
                if (soDonDaHuy > 0)
                {
                    _logger.LogInformation(
                        "TuDongHuyDonQuaHanService: Đã tự động hủy {Count} đơn hàng do quá {Phut} phút không có shipper nhận.",
                        soDonDaHuy,
                        DieuPhoiShipperService.ThoiGianChoShipperToiDaPhut);
                }

                await dieuPhoi.DieuPhoiTatCaDonChoAsync();
            }
            catch (OperationCanceledException)
            {
                break;
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Lỗi khi kiểm tra tự động hủy đơn quá hạn chờ shipper.");
            }

            try
            {
                await Task.Delay(TimeSpan.FromSeconds(30), stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }
    }
}
