
using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/kiem-tra-phan-quyen")]
public class KiemTraPhanQuyenController : ControllerBase
{
    // API 1: Chi nguoi da dang nhap moi truy cap duoc.
    [Authorize]
    [HttpGet("thong-tin")]
    public IActionResult ThongTin()
    {
        string? maNguoiDung =
            User.FindFirstValue("sub");

        string? vaiTro =
            User.FindFirstValue("role");

        return Ok(new
        {
            thanhCong = true,
            thongBao = "JWT hop le.",
            duLieu = new
            {
                maNguoiDung,
                vaiTro
            }
        });
    }

    // API 2: Chi khach hang.
    [Authorize(Roles = "KHACH_HANG")]
    [HttpGet("khach-hang")]
    public IActionResult KhachHang()
    {
        return Ok(new
        {
            thanhCong = true,
            thongBao = "Ban co quyen KHACH_HANG."
        });
    }

    // API 3: Chi chu cua hang.
    [Authorize(Roles = "CHU_CUA_HANG")]
    [HttpGet("chu-cua-hang")]
    public IActionResult ChuCuaHang()
    {
        return Ok(new
        {
            thanhCong = true,
            thongBao = "Ban co quyen CHU_CUA_HANG."
        });
    }

    // API 4: Chi shipper.
    [Authorize(Roles = "SHIPPER")]
    [HttpGet("shipper")]
    public IActionResult Shipper()
    {
        return Ok(new
        {
            thanhCong = true,
            thongBao = "Ban co quyen SHIPPER."
        });
    }

    // API 5: Chi quan tri vien.
    [Authorize(Roles = "QUAN_TRI_VIEN")]
    [HttpGet("quan-tri-vien")]
    public IActionResult QuanTriVien()
    {
        return Ok(new
        {
            thanhCong = true,
            thongBao = "Ban co quyen QUAN_TRI_VIEN."
        });
    }
}
