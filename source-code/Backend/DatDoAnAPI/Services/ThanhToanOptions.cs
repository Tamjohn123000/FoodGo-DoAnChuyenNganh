
namespace DatDoAnAPI.Services;

public sealed class ThanhToanOptions
{
    public const string SectionName = "ThanhToan";

    public string MoiTruong { get; set; } = "Sandbox";

    public MoMoOptions MoMo { get; set; } = new();

    public ZaloPayOptions ZaloPay { get; set; } = new();

    public VNPayOptions VNPay { get; set; } = new();
}

public sealed class MoMoOptions
{
    public string PartnerCode { get; set; } = "";
    public string AccessKey { get; set; } = "";
    public string SecretKey { get; set; } = "";

    public string Endpoint { get; set; } =
        "https://test-payment.momo.vn/v2/gateway/api/create";

    public string ReturnUrl { get; set; } = "";
    public string NotifyUrl { get; set; } = "";
}

public sealed class ZaloPayOptions
{
    public string AppId { get; set; } = "";
    public string Key1 { get; set; } = "";
    public string Key2 { get; set; } = "";

    public string CreateOrderUrl { get; set; } =
        "https://sb-openapi.zalopay.vn/v2/create";

    public string CallbackUrl { get; set; } = "";
    public string RedirectUrl { get; set; } = "";
}

public sealed class VNPayOptions
{
    public string TmnCode { get; set; } = "";
    public string HashSecret { get; set; } = "";

    public string PaymentUrl { get; set; } =
        "https://sandbox.vnpayment.vn/paymentv2/vpcpay.html";

    public string ReturnUrl { get; set; } = "";
    public string IpnUrl { get; set; } = "";
}
