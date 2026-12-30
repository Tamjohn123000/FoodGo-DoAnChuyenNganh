
using DatDoAnAPI.Services;
using Microsoft.Extensions.Options;
using System;
using System.Globalization;
using System.Net.Http.Json;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class ZaloPayGateway : IThanhToanGateway
{
    private readonly HttpClient _http;
    private readonly ZaloPayOptions _options;

    public string PhuongThuc => "ZALOPAY";

    public ZaloPayGateway(
        HttpClient http,
        IOptions<ThanhToanOptions> options)
    {
        _http = http;
        _options = options.Value.ZaloPay;
    }

    public async Task<TaoThanhToanResult> TaoThanhToanAsync(
        TaoThanhToanRequest request,
        CancellationToken cancellationToken = default)
    {
        if (!int.TryParse(_options.AppId, out var appId) ||
            string.IsNullOrWhiteSpace(_options.Key1) ||
            string.IsNullOrWhiteSpace(_options.CallbackUrl) ||
            string.IsNullOrWhiteSpace(_options.RedirectUrl))
        {
            return Loi("Chưa cấu hình đầy đủ ZaloPay.");
        }

        if (request.MaDonHang <= 0 ||
            request.SoTien <= 0 ||
            request.SoTien != decimal.Truncate(request.SoTien) ||
            string.IsNullOrWhiteSpace(request.MaYeuCau))
        {
            return Loi("Thông tin giao dịch không hợp lệ.");
        }

        var amount = decimal.ToInt64(request.SoTien);
        var appTime = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();

        // Định dạng bắt buộc: yymmdd_orderReference.
        var appTransId =
            $"{DateTime.Now:yyMMdd}_{request.MaYeuCau}";

        const string appUser = "FoodGo";

        var embedData = JsonSerializer.Serialize(new
        {
            redirecturl = _options.RedirectUrl
        });

        const string item = "[]";

        var rawSignature =
            $"{appId}|{appTransId}|{appUser}|{amount}|" +
            $"{appTime}|{embedData}|{item}";

        var mac = ThanhToanCrypto.HmacSha256(
            _options.Key1,
            rawSignature);

        var body = new
        {
            app_id = appId,
            app_user = appUser,
            app_trans_id = appTransId,
            app_time = appTime,
            expire_duration_seconds = 900,
            amount,
            description = $"FoodGo - Don hang {request.MaDonHang}",
            callback_url = _options.CallbackUrl,
            item,
            embed_data = embedData,
            mac,
            bank_code = ""
        };

        try
        {
            using var response = await _http.PostAsJsonAsync(
                _options.CreateOrderUrl,
                body,
                cancellationToken);

            if (!response.IsSuccessStatusCode)
                return Loi("ZaloPay không tiếp nhận yêu cầu.");

            using var document = JsonDocument.Parse(
                await response.Content.ReadAsStringAsync(
                    cancellationToken));

            var root = document.RootElement;

            var returnCode = LayInt(root, "return_code");
            var orderUrl = LayString(root, "order_url");

            if (returnCode != 1 ||
                string.IsNullOrWhiteSpace(orderUrl) ||
                !Uri.TryCreate(
                    orderUrl,
                    UriKind.Absolute,
                    out var uri) ||
                uri.Scheme != Uri.UriSchemeHttps)
            {
                return Loi("Không thể tạo giao dịch ZaloPay.");
            }

            return new TaoThanhToanResult
            {
                ThanhCong = true,
                UrlThanhToan = orderUrl,
                MaGiaoDich = appTransId,
                ThongBao = "Đã tạo yêu cầu thanh toán ZaloPay."
            };
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch
        {
            return Loi("Không thể kết nối ZaloPay.");
        }
    }

    public Task<XacMinhThanhToanResult> XacMinhCallbackAsync(
        JsonElement duLieu,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        if (string.IsNullOrWhiteSpace(_options.Key2))
            return Task.FromResult(KhongHopLe());

        // Callback ZaloPay gồm data và mac.
        var data = LayString(duLieu, "data");
        var mac = LayString(duLieu, "mac");

        if (string.IsNullOrWhiteSpace(data) ||
            string.IsNullOrWhiteSpace(mac))
        {
            return Task.FromResult(KhongHopLe());
        }

        // Xác minh MAC trên nguyên chuỗi data nhận được.
        var expectedMac = ThanhToanCrypto.HmacSha256(
            _options.Key2,
            data);

        if (!ThanhToanCrypto.SoSanhChuKy(
            expectedMac,
            mac))
        {
            return Task.FromResult(KhongHopLe());
        }

        try
        {
            using var document = JsonDocument.Parse(data);
            var root = document.RootElement;

            var appId = LayString(root, "app_id");
            var amount = LayString(root, "amount");
            var appTransId = LayString(root, "app_trans_id");
            var transactionId = LayString(root, "zp_trans_id");

            // Kiểm tra mã ứng dụng.
            if (!int.TryParse(
                    _options.AppId,
                    out var configuredAppId) ||
                !int.TryParse(
                    appId,
                    out var receivedAppId) ||
                receivedAppId != configuredAppId)
            {
                return Task.FromResult(KhongHopLe());
            }

            // Kiểm tra định dạng yymmdd_orderReference.
            if (string.IsNullOrWhiteSpace(appTransId) ||
                appTransId.Length <= 7 ||
                appTransId[6] != '_' ||
                !KiemTraSauKyTuNgay(appTransId))
            {
                return Task.FromResult(KhongHopLe());
            }

            // Tách mã yêu cầu nội bộ của FoodGo.
            var maYeuCauNoiBo = appTransId[7..];

            if (string.IsNullOrWhiteSpace(maYeuCauNoiBo))
                return Task.FromResult(KhongHopLe());

            // Kiểm tra số tiền.
            if (!decimal.TryParse(
                    amount,
                    NumberStyles.Integer,
                    CultureInfo.InvariantCulture,
                    out var amountValue) ||
                amountValue <= 0 ||
                amountValue != decimal.Truncate(amountValue))
            {
                return Task.FromResult(KhongHopLe());
            }

            // Callback thanh toán thành công phải có mã giao dịch.
            if (string.IsNullOrWhiteSpace(transactionId))
                return Task.FromResult(KhongHopLe());

            return Task.FromResult(
                new XacMinhThanhToanResult
                {
                    HopLe = true,
                    ThanhCong = true,
                    MaGiaoDich = transactionId,
                    MaYeuCau = maYeuCauNoiBo,
                    SoTien = amountValue,
                    ThongBao =
                        "Callback ZaloPay đã được xác minh."
                });
        }
        catch (JsonException)
        {
            return Task.FromResult(KhongHopLe());
        }
        catch (InvalidOperationException)
        {
            return Task.FromResult(KhongHopLe());
        }
    }

    private static bool KiemTraSauKyTuNgay(string appTransId)
    {
        // Sáu ký tự đầu phải là chữ số.
        for (var i = 0; i < 6; i++)
        {
            if (!char.IsAsciiDigit(appTransId[i]))
                return false;
        }

        // Phần mã nội bộ không được chứa khoảng trắng.
        return !string.IsNullOrWhiteSpace(appTransId[7..]) &&
               appTransId[7..] == appTransId[7..].Trim();
    }

    private static string? LayString(
        JsonElement element,
        string name)
    {
        if (element.ValueKind != JsonValueKind.Object ||
            !element.TryGetProperty(name, out var value))
        {
            return null;
        }

        return value.ValueKind switch
        {
            JsonValueKind.String => value.GetString(),
            JsonValueKind.Number => value.ToString(),
            _ => null
        };
    }

    private static int LayInt(
        JsonElement element,
        string name)
    {
        return element.ValueKind == JsonValueKind.Object &&
               element.TryGetProperty(name, out var value) &&
               value.TryGetInt32(out var result)
            ? result
            : -1;
    }

    private static TaoThanhToanResult Loi(string message)
    {
        return new TaoThanhToanResult
        {
            ThanhCong = false,
            ThongBao = message
        };
    }

    private static XacMinhThanhToanResult KhongHopLe()
    {
        return new XacMinhThanhToanResult
        {
            HopLe = false,
            ThanhCong = false,
            ThongBao = "Callback ZaloPay không hợp lệ."
        };
    }
}
