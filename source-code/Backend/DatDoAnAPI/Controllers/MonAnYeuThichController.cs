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
[Route("api/mon-an-yeu-thich")]
public sealed class MonAnYeuThichController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public MonAnYeuThichController(DatDoAnDbContext db) => _db = db;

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
        var data = await _db.MonAnYeuThichs.AsNoTracking()
            .Where(x => x.MaNguoiDung == uid.Value)
            .OrderByDescending(x => x.NgayYeuThich)
            .Select(x => new {
                maMonAn = x.MaMonAn, tenMonAn = x.MaMonAnNavigation.TenMonAn,
                moTa = x.MaMonAnNavigation.MoTa, gia = x.MaMonAnNavigation.Gia,
                hinhAnh = x.MaMonAnNavigation.HinhAnh, trangThai = x.MaMonAnNavigation.TrangThai,
                maDanhMuc = x.MaMonAnNavigation.MaDanhMuc,
                tenDanhMuc = x.MaMonAnNavigation.MaDanhMucNavigation.TenDanhMuc,
                maCuaHang = x.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang,
                tenCuaHang = x.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHangNavigation.TenCuaHang,
                ngayYeuThich = x.NgayYeuThich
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
        if (await _db.MonAnYeuThichs.AnyAsync(x => x.MaNguoiDung == uid.Value && x.MaMonAn == id))
            return Ok(new { thanhCong = true, thongBao = "Đã lưu trước đó." });
        if (!await _db.MonAns.AnyAsync(x => x.MaMonAn == id && x.TrangThai == "DANG_BAN" && x.MaDanhMucNavigation.MaCuaHangNavigation.TrangThai == "HOAT_DONG"))
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy mục đang hoạt động." });
        _db.MonAnYeuThichs.Add(new MonAnYeuThich { MaNguoiDung = uid.Value, MaMonAn = id });
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã lưu." });
    }

    [HttpDelete("{id:long}")]
    public async Task<IActionResult> Xoa(long id)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue) return Unauthorized();
        await _db.MonAnYeuThichs.Where(x => x.MaNguoiDung == uid.Value && x.MaMonAn == id).ExecuteDeleteAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã bỏ lưu." });
    }
}
