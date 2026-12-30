using System.Security.Claims;
using System.Data;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG")]
[Route("api/theo-doi-cua-hang")]
public sealed class TheoDoiCuaHangController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public TheoDoiCuaHangController(DatDoAnDbContext db) => _db = db;

    private long? NguoiDungId()
    {
        var value = User.FindFirst("sub")?.Value ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    [HttpGet]
    public async Task<IActionResult> DanhSach()
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();
        var data = await _db.TheoDoiCuaHangs.AsNoTracking()
            .Where(x => x.MaNguoiDung == uid.Value)
            .OrderByDescending(x => x.NgayTheoDoi)
            .Select(x => new {
                maCuaHang = x.MaCuaHang, tenCuaHang = x.MaCuaHangNavigation.TenCuaHang,
                moTa = x.MaCuaHangNavigation.MoTa, diaChi = x.MaCuaHangNavigation.DiaChi,
                hinhAnh = x.MaCuaHangNavigation.HinhAnh, trangThai = x.MaCuaHangNavigation.TrangThai,
                gioMoCua = x.MaCuaHangNavigation.GioMoCua, gioDongCua = x.MaCuaHangNavigation.GioDongCua,
                viDo = x.MaCuaHangNavigation.ViDo, kinhDo = x.MaCuaHangNavigation.KinhDo,
                ngayTheoDoi = x.NgayTheoDoi
            }).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = data });
    }

    [HttpPut("{id:long}")]
    public async Task<IActionResult> Them(long id)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();
        if (id <= 0) return BadRequest(new { thanhCong = false, thongBao = "Mã không hợp lệ." });
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable);
        if (await _db.TheoDoiCuaHangs.AnyAsync(x => x.MaNguoiDung == uid.Value && x.MaCuaHang == id))
            return Ok(new { thanhCong = true, thongBao = "Đã lưu trước đó." });
        if (!await _db.CuaHangs.AnyAsync(x => x.MaCuaHang == id && x.TrangThai == "HOAT_DONG"))
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy mục đang hoạt động." });
        _db.TheoDoiCuaHangs.Add(new TheoDoiCuaHang { MaNguoiDung = uid.Value, MaCuaHang = id });
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã lưu." });
    }

    [HttpDelete("{id:long}")]
    public async Task<IActionResult> Xoa(long id)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();
        await _db.TheoDoiCuaHangs.Where(x => x.MaNguoiDung == uid.Value && x.MaCuaHang == id).ExecuteDeleteAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã bỏ lưu." });
    }
}
