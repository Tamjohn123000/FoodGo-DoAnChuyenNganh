
using DatDoAnAPI.Services;
using Microsoft.Extensions.Options;
using System;
using System.Globalization;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class MoMoGateway : IThanhToanGateway
{
    private readonly HttpClient _http;
    private readonly MoMoOptions _options;

    public string PhuongThuc => "MOMO";

    public MoMoGateway(
        HttpClient http,
        IOptions<ThanhToanOptions> options)
    {
        _http = http;
        _options = options.Value.MoMo;
    }

    public async Task<TaoThanhToanResult> TaoThanhToanAsync(
        TaoThanhToanRequest request,
        CancellationToken cancellationToken = default)
    {
        if (string.IsNullOrWhiteSpace(_options.PartnerCode) ||
            string.IsNullOrWhiteSpace(_options.AccessKey) ||
            string.IsNullOrWhiteSpace(_options.SecretKey) ||
            string.IsNullOrWhiteSpace(_options.ReturnUrl) ||
            string.IsNullOrWhiteSpace(_options.NotifyUrl))
        {
            return Loi("Chưa cấu hình đầy đủ thông tin MoMo.");
        }

        if (request.MaDonHang <= 0 ||
            request.SoTien <= 0 ||
            request.SoTien != decimal.Truncate(request.SoTien) ||
            string.IsNullOrWhiteSpace(request.MaYeuCau))
        {
            return Loi("Thông tin giao dịch không hợp lệ.");
        }

        var amount = decimal.ToInt64(request.SoTien);
        var orderId = request.MaYeuCau;
        var requestId = Guid.NewGuid().ToString("N");
        var orderInfo = string.IsNullOrWhiteSpace(request.NoiDung)
            ? $"Thanh toan FoodGo don hang {request.MaDonHang}"
            : request.NoiDung;

        const string requestType = "captureWallet";
        const string extraData = "";

        var rawSignature =
            $"accessKey={_options.AccessKey}" +
            $"&amount={amount}" +
            $"&extraData={extraData}" +
            $"&ipnUrl={_options.NotifyUrl}" +
            $"&orderId={orderId}" +
            $"&orderInfo={orderInfo}" +
            $"&partnerCode={_options.PartnerCode}" +
            $"&redirectUrl={_options.ReturnUrl}" +
            $"&requestId={requestId}" +
            $"&requestType={requestType}";

        var signature = ThanhToanCrypto.HmacSha256(
            _options.SecretKey,
            rawSignature);

        var body = new
        {
            partnerCode = _options.PartnerCode,
            requestId,
            amount,
            orderId,
            orderInfo,
            redirectUrl = _options.ReturnUrl,
            ipnUrl = _options.NotifyUrl,
            extraData,
            requestType,
            lang = "vi",
            signature
        };

        try
        {
            using var response = await _http.PostAsJsonAsync(
                _options.Endpoint,
                body,
                cancellationToken);

            var json = await response.Content.ReadAsStringAsync(
                cancellationToken);

            if (!response.IsSuccessStatusCode)
                return Loi("MoMo không tiếp nhận yêu cầu thanh toán.");

            using var document = JsonDocument.Parse(json);
            var root = document.RootElement;

            var resultCode = LayInt(root, "resultCode");

            var payUrl = LayString(root, "payUrl");

            if (resultCode != 0 ||
                string.IsNullOrWhiteSpace(payUrl) ||
                !Uri.TryCreate(payUrl, UriKind.Absolute, out var uri) ||
                uri.Scheme != Uri.UriSchemeHttps)
            {
                return Loi("Không thể tạo giao dịch MoMo.");
            }

            return new TaoThanhToanResult
            {
                ThanhCong = true,
                UrlThanhToan = payUrl,
                MaGiaoDich = orderId,
                ThongBao = "Đã tạo yêu cầu thanh toán MoMo."
            };
        }
        catch (OperationCanceledException)
        {
            throw;
        }
        catch (Exception)
        {
            return Loi("Không thể kết nối dịch vụ MoMo.");
        }
    }

    public Task<XacMinhThanhToanResult> XacMinhCallbackAsync(
        JsonElement duLieu,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        var partnerCode = LayString(duLieu, "partnerCode");
        var orderId = LayString(duLieu, "orderId");
        var requestId = LayString(duLieu, "requestId");
        var amount = LayString(duLieu, "amount");
        var orderInfo = LayString(duLieu, "orderInfo");
        var orderType = LayString(duLieu, "orderType");
        var transId = LayString(duLieu, "transId");
        var message = LayString(duLieu, "message");
        var payType = LayString(duLieu, "payType");
        var responseTime = LayString(duLieu, "responseTime");
        var extraData = LayString(duLieu, "extraData");
        var resultCode = LayString(duLieu, "resultCode");
        var signature = LayString(duLieu, "signature");

        if (string.IsNullOrWhiteSpace(signature) ||
            string.IsNullOrWhiteSpace(_options.SecretKey) ||
            string.IsNullOrWhiteSpace(_options.AccessKey) ||
            partnerCode != _options.PartnerCode)
        {
            return Task.FromResult(KhongHopLe());
        }

        var rawSignature =
            $"accessKey={_options.AccessKey}" +
            $"&amount={amount}" +
            $"&extraData={extraData}" +
            $"&message={message}" +
            $"&orderId={orderId}" +
            $"&orderInfo={orderInfo}" +
            $"&orderType={orderType}" +
            $"&partnerCode={partnerCode}" +
            $"&payType={payType}" +
            $"&requestId={requestId}" +
            $"&responseTime={responseTime}" +
            $"&resultCode={resultCode}" +
            $"&transId={transId}";

        var expectedSignature = ThanhToanCrypto.HmacSha256(
            _options.SecretKey,
            rawSignature);

        if (!ThanhToanCrypto.SoSanhChuKy(
                expectedSignature,
                signature))
        {
            return Task.FromResult(KhongHopLe());
        }

        if (!long.TryParse(amount, out var amountValue) ||
            !decimal.TryParse(
                amount,
                NumberStyles.Integer,
                CultureInfo.InvariantCulture,
                out var amountDecimal) ||
            !int.TryParse(resultCode, out var code))
        {
            return Task.FromResult(KhongHopLe());
        }

        return Task.FromResult(new XacMinhThanhToanResult
        {
            HopLe = true,
            ThanhCong = code == 0,
            MaGiaoDich = transId,
            MaYeuCau = orderId,
            SoTien = amountDecimal,
            ThongBao = code == 0
                ? "MoMo xác nhận thanh toán thành công."
                : "Giao dịch MoMo không thành công."
        });
    }

    private static string? LayString(
        JsonElement element,
        string name)
    {
        if (!element.TryGetProperty(name, out var value))
            return null;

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
        if (element.TryGetProperty(name, out var value) &&
            value.TryGetInt32(out var result))
        {
            return result;
        }

        return -1;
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
            ThongBao = "Chữ ký hoặc dữ liệu callback MoMo không hợp lệ."
        };
    }
}
