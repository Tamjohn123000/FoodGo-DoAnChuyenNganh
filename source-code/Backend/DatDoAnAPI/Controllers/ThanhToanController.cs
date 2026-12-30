
using DatDoAnAPI.Services.ThanhToan;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/thanh-toan")]
public sealed class ThanhToanController : ControllerBase
{
    private readonly IThanhToanService _service;

    public ThanhToanController(IThanhToanService service)
    {
        _service = service;
    }

    private long? KhachHangId()
    {
        var value =
            User.FindFirst("sub")?.Value ??
            User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

        return long.TryParse(value, out var id) && id > 0
            ? id
            : null;
    }

    // ==========================================
    // 1. TAO YEU CAU THANH TOAN
    // ==========================================

    [HttpPost]
    [Authorize(Roles = "KHACH_HANG")]
    public async Task<IActionResult> TaoThanhToan(
        [FromBody] YeuCauThanhToan request,
        CancellationToken cancellationToken)
    {
        var id = KhachHangId();

        if (!id.HasValue)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "JWT không có mã khách hàng."
            });
        }

        var ip = HttpContext.Connection.RemoteIpAddress?
            .MapToIPv4()
            .ToString() ?? "";

        var ketQua = await _service.TaoThanhToanAsync(
            id.Value,
            request,
            ip,
            cancellationToken);

        if (!ketQua.ThanhCong)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = ketQua.ThongBao
            });
        }

        return Ok(new
        {
            thanhCong = true,
            thongBao = ketQua.ThongBao,
            duLieu = new
            {
                maDonHang = ketQua.MaDonHang,
                phuongThuc = ketQua.PhuongThuc,
                trangThai = ketQua.TrangThai,
                soTien = ketQua.SoTien,
                urlThanhToan = ketQua.UrlThanhToan
            }
        });
    }

    // ==========================================
    // 2. MOMO IPN CALLBACK
    // ==========================================

    [HttpPost("momo/callback")]
    [AllowAnonymous]
    public async Task<IActionResult> MoMoCallback(
        [FromBody] JsonElement duLieu,
        CancellationToken cancellationToken)
    {
        var ketQua = await _service.XuLyCallbackAsync(
            "MOMO",
            duLieu,
            cancellationToken);

        if (!ketQua.ThanhCong)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = ketQua.ThongBao
            });
        }

        // MoMo nhận phản hồi HTTP 204 khi xử lý thành công.
        return NoContent();
    }

    // ==========================================
    // 3. ZALOPAY CALLBACK
    // ==========================================

    [HttpPost("zalopay/callback")]
    [AllowAnonymous]
    public async Task<IActionResult> ZaloPayCallback(
        [FromBody] JsonElement duLieu,
        CancellationToken cancellationToken)
    {
        var ketQua = await _service.XuLyCallbackAsync(
            "ZALOPAY",
            duLieu,
            cancellationToken);

        if (!ketQua.ThanhCong)
        {
            return Ok(new
            {
                return_code = 2,
                return_message = "Callback chưa được xử lý thành công."
            });
        }

        return Ok(new
        {
            return_code = 1,
            return_message = "success"
        });
    }

    // ==========================================
    // 4. VNPAY IPN
    // ==========================================

    [HttpGet("vnpay/ipn")]
    [AllowAnonymous]
    public async Task<IActionResult> VNPayIpn(
        CancellationToken cancellationToken)
    {
        var parameters = Request.Query
            .ToDictionary(
                x => x.Key,
                x => (object?)x.Value.ToString()
            );

        var duLieu = JsonSerializer.SerializeToElement(
            parameters);

        var ketQua = await _service.XuLyCallbackAsync(
            "VNPAY",
            duLieu,
            cancellationToken);

        if (!ketQua.ThanhCong)
        {
            return Ok(new
            {
                RspCode = "99",
                Message = "Không thể xử lý giao dịch."
            });
        }

        return Ok(new
        {
            RspCode = "00",
            Message = "Confirm Success"
        });
    }

    // ==========================================
    // 5. VNPAY RETURN
    // ==========================================

    [HttpGet("vnpay/return")]
    [AllowAnonymous]
    public IActionResult VNPayReturn()
    {
        // Không xác nhận thanh toán tại Return.
        // Trạng thái chính thức được cập nhật qua IPN.

        var responseCode =
            Request.Query["vnp_ResponseCode"].ToString();

        return Ok(new
        {
            thanhCong = false,
            choXacMinh = true,
            thongBao =
                "Đã quay về từ VNPay. Vui lòng kiểm tra trạng thái thanh toán.",
            maPhanHoi = responseCode
        });
    }
}
