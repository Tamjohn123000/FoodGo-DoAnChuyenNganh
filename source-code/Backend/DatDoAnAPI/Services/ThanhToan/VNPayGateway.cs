
using DatDoAnAPI.Services;
using Microsoft.Extensions.Options;
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class VNPayGateway : IThanhToanGateway
{
    private readonly VNPayOptions _options;

    public string PhuongThuc => "VNPAY";

    public VNPayGateway(IOptions<ThanhToanOptions> options)
    {
        _options = options.Value.VNPay;
    }

    public Task<TaoThanhToanResult> TaoThanhToanAsync(
        TaoThanhToanRequest request,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        if (string.IsNullOrWhiteSpace(_options.TmnCode) ||
            string.IsNullOrWhiteSpace(_options.HashSecret) ||
            string.IsNullOrWhiteSpace(_options.ReturnUrl))
        {
            return Task.FromResult(Loi("Chưa cấu hình đầy đủ VNPay."));
        }

        if (request.MaDonHang <= 0 ||
            request.SoTien <= 0 ||
            request.SoTien != decimal.Truncate(request.SoTien) ||
            string.IsNullOrWhiteSpace(request.MaYeuCau))
        {
            return Task.FromResult(Loi("Thông tin giao dịch không hợp lệ."));
        }

        var amount = decimal.ToInt64(request.SoTien);

        if (amount > long.MaxValue / 100)
            return Task.FromResult(Loi("Số tiền vượt giới hạn VNPay."));

        var parameters = new SortedDictionary<string, string>(
            StringComparer.Ordinal)
        {
            ["vnp_Version"] = "2.1.0",
            ["vnp_Command"] = "pay",
            ["vnp_TmnCode"] = _options.TmnCode,
            ["vnp_Amount"] = (amount * 100).ToString(
                CultureInfo.InvariantCulture),
            ["vnp_CurrCode"] = "VND",
            ["vnp_TxnRef"] = request.MaYeuCau,
            ["vnp_OrderInfo"] =
                $"FoodGo thanh toan don hang {request.MaDonHang}",
            ["vnp_OrderType"] = "other",
            ["vnp_Locale"] = "vn",
            ["vnp_ReturnUrl"] = _options.ReturnUrl,
            ["vnp_IpAddr"] = DiaChiIpHopLe(request.DiaChiIp),
            ["vnp_CreateDate"] = DateTime.Now.ToString(
                "yyyyMMddHHmmss",
                CultureInfo.InvariantCulture),
            ["vnp_ExpireDate"] = DateTime.Now.AddMinutes(15).ToString(
                "yyyyMMddHHmmss",
                CultureInfo.InvariantCulture)
        };

        var signData = TaoChuoiKy(parameters);
        var secureHash = HmacSha512(
            _options.HashSecret,
            signData);

        var query = TaoChuoiQuery(parameters);

        var paymentUrl =
            $"{_options.PaymentUrl}?{query}" +
            $"&vnp_SecureHash={secureHash}";

        return Task.FromResult(new TaoThanhToanResult
        {
            ThanhCong = true,
            UrlThanhToan = paymentUrl,
            MaGiaoDich = request.MaYeuCau,
            ThongBao = "Đã tạo yêu cầu thanh toán VNPay."
        });
    }

    public Task<XacMinhThanhToanResult> XacMinhCallbackAsync(
        JsonElement duLieu,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        if (string.IsNullOrWhiteSpace(_options.HashSecret))
            return Task.FromResult(KhongHopLe());

        var parameters = new SortedDictionary<string, string>(
            StringComparer.Ordinal);

        foreach (var property in duLieu.EnumerateObject())
        {
            if (!property.Name.StartsWith(
                    "vnp_",
                    StringComparison.Ordinal))
                continue;

            if (property.Name is "vnp_SecureHash" or
                "vnp_SecureHashType")
                continue;

            var value = property.Value.ValueKind switch
            {
                JsonValueKind.String => property.Value.GetString(),
                JsonValueKind.Number => property.Value.ToString(),
                _ => null
            };

            if (value != null)
                parameters[property.Name] = value;
        }

        var signature = LayString(duLieu, "vnp_SecureHash");

        if (string.IsNullOrWhiteSpace(signature))
            return Task.FromResult(KhongHopLe());

        var expectedSignature = HmacSha512(
            _options.HashSecret,
            TaoChuoiKy(parameters));

        if (!ThanhToanCrypto.SoSanhChuKy(
                expectedSignature,
                signature))
        {
            return Task.FromResult(KhongHopLe());
        }

        var tmnCode = LayString(duLieu, "vnp_TmnCode");
        var txnRef = LayString(duLieu, "vnp_TxnRef");
        var transactionNo = LayString(duLieu, "vnp_TransactionNo");
        var responseCode = LayString(duLieu, "vnp_ResponseCode");
        var transactionStatus = LayString(
            duLieu,
            "vnp_TransactionStatus");

        var amountText = LayString(duLieu, "vnp_Amount");

        if (tmnCode != _options.TmnCode ||
            string.IsNullOrWhiteSpace(txnRef) ||
            !long.TryParse(amountText, out var rawAmount) ||
            rawAmount <= 0 ||
            rawAmount % 100 != 0)
        {
            return Task.FromResult(KhongHopLe());
        }

        var thanhCong =
            responseCode == "00" &&
            transactionStatus == "00";

        return Task.FromResult(new XacMinhThanhToanResult
        {
            HopLe = true,
            ThanhCong = thanhCong,
            MaGiaoDich = transactionNo,
            MaYeuCau = txnRef,
            SoTien = rawAmount / 100m,
            ThongBao = thanhCong
                ? "VNPay xác nhận thanh toán thành công."
                : "Giao dịch VNPay không thành công."
        });
    }

    private static string TaoChuoiKy(
        SortedDictionary<string, string> parameters)
    {
        return string.Join("&", parameters.Select(
            p => $"{Uri.EscapeDataString(p.Key)}=" +
                 $"{Uri.EscapeDataString(p.Value)}"));
    }

    private static string TaoChuoiQuery(
        SortedDictionary<string, string> parameters)
    {
        return string.Join("&", parameters.Select(
            p => $"{Uri.EscapeDataString(p.Key)}=" +
                 $"{Uri.EscapeDataString(p.Value)}"));
    }

    private static string HmacSha512(string key, string data)
    {
        using var hmac = new HMACSHA512(
            Encoding.UTF8.GetBytes(key));

        var hash = hmac.ComputeHash(
            Encoding.UTF8.GetBytes(data));

        return Convert.ToHexString(hash).ToLowerInvariant();
    }

    private static string DiaChiIpHopLe(string? ip)
    {
        if (string.IsNullOrWhiteSpace(ip))
            return "127.0.0.1";

        return System.Net.IPAddress.TryParse(ip, out _)
            ? ip
            : "127.0.0.1";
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

    private static TaoThanhToanResult Loi(string message) =>
        new() { ThanhCong = false, ThongBao = message };

    private static XacMinhThanhToanResult KhongHopLe() =>
        new()
        {
            HopLe = false,
            ThanhCong = false,
            ThongBao = "Callback VNPay không hợp lệ."
        };
}
