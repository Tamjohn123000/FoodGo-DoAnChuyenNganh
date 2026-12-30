using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/tuy-chon-mon-an")]
public class TuyChonMonAnController : ControllerBase
{
    private readonly DatDoAnDbContext db;
    public TuyChonMonAnController(DatDoAnDbContext context) => db = context;
    private long Chu => long.TryParse(User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;
    private Task<bool> SoHuu(long mon) => db.MonAns.AnyAsync(x => x.MaMonAn == mon && x.MaDanhMucNavigation.MaCuaHangNavigation.MaChuCuaHang == Chu);
    private IActionResult Loi(string s) => BadRequest(new { thanhCong = false, thongBao = s });
    private IActionResult Xong(object data) => Ok(new { thanhCong = true, duLieu = data });
    private async Task<object> DuLieu(long mon, bool congKhai)
    {
        var kp = await db.KhauPhanMonAns.AsNoTracking().Where(x => x.MaMonAn == mon && (!congKhai || x.DangBan)).OrderBy(x => x.ThuTu).ThenBy(x => x.MaKhauPhan).ToListAsync();
        var nhom = await db.NhomToppings.AsNoTracking().Where(x => x.MaMonAn == mon && (!congKhai || x.DangHoatDong)).OrderBy(x => x.ThuTu).ThenBy(x => x.MaNhomTopping).ToListAsync();
        var ids = nhom.Select(x => x.MaNhomTopping).ToList();
        var tp = await db.Toppings.AsNoTracking().Where(x => ids.Contains(x.MaNhomTopping) && (!congKhai || x.DangBan)).OrderBy(x => x.ThuTu).ThenBy(x => x.MaTopping).ToListAsync();
        return new { khauPhan = kp, nhomTopping = nhom.Select(n => new { n.MaNhomTopping, n.TenNhom, n.SoLuongToiThieu, n.SoLuongToiDa, n.ThuTu, n.DangHoatDong, topping = tp.Where(t => t.MaNhomTopping == n.MaNhomTopping).ToList() }) };
    }
    [HttpGet("{mon:long}")]
    public async Task<IActionResult> CongKhai(long mon)
    {
        if (!await db.MonAns.AnyAsync(x => x.MaMonAn == mon && x.TrangThai == "DANG_BAN" && x.MaDanhMucNavigation.MaCuaHangNavigation.TrangThai == "HOAT_DONG")) return NotFound();
        return Xong(await DuLieu(mon, true));
    }
    [Authorize(Roles="CHU_CUA_HANG")]
    [HttpGet("quan-ly/{mon:long}")]
    public async Task<IActionResult> QuanLy(long mon) => await SoHuu(mon) ? Xong(await DuLieu(mon, false)) : NotFound();
    public record KhauPhanInput(long? MaKhauPhan, string TenKhauPhan, decimal Gia, bool MacDinh, int ThuTu, bool DangBan);
    public record NhomInput(long? MaNhomTopping, string TenNhom, int SoLuongToiThieu, int SoLuongToiDa, int ThuTu, bool DangHoatDong);
    public record ToppingInput(long? MaTopping, string TenTopping, decimal GiaThem, int ThuTu, bool DangBan);
    [Authorize(Roles="CHU_CUA_HANG")]
    [HttpPut("quan-ly/{mon:long}/khau-phan")]
    public async Task<IActionResult> LuuKhauPhan(long mon, KhauPhanInput p)
    {
        if (!await SoHuu(mon)) return NotFound();
        if (string.IsNullOrWhiteSpace(p.TenKhauPhan) || p.TenKhauPhan.Trim().Length > 100 || p.Gia < 0 || p.Gia > 9999999999999999m || p.ThuTu < 0 || (p.MacDinh && !p.DangBan)) return Loi("Khẩu phần không hợp lệ.");
        await using var tx = await db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var x = p.MaKhauPhan.HasValue ? await db.KhauPhanMonAns.FirstOrDefaultAsync(k => k.MaMonAn == mon && k.MaKhauPhan == p.MaKhauPhan) : new KhauPhanMonAn { MaMonAn = mon };
        if (x == null) return NotFound();
        if (p.MacDinh) { await db.KhauPhanMonAns.Where(k => k.MaMonAn == mon && k.MacDinh && k.MaKhauPhan != x.MaKhauPhan).ExecuteUpdateAsync(s => s.SetProperty(k => k.MacDinh, false)); }
        x.TenKhauPhan = p.TenKhauPhan.Trim(); x.Gia = p.Gia; x.MacDinh = p.MacDinh; x.ThuTu = p.ThuTu; x.DangBan = p.DangBan;
        if (!p.MaKhauPhan.HasValue) db.KhauPhanMonAns.Add(x);
        try { await db.SaveChangesAsync(); await tx.CommitAsync(); } catch (DbUpdateException) { return Loi("Không lưu được khẩu phần. Kiểm tra tên trùng."); }
        return Xong(x);
    }
    [Authorize(Roles="CHU_CUA_HANG")]
    [HttpPut("quan-ly/{mon:long}/nhom-topping")]
    public async Task<IActionResult> LuuNhom(long mon, NhomInput p)
    {
        if (!await SoHuu(mon)) return NotFound();
        if (string.IsNullOrWhiteSpace(p.TenNhom) || p.TenNhom.Trim().Length > 100 || p.SoLuongToiThieu < 0 || p.SoLuongToiDa < 1 || p.SoLuongToiDa < p.SoLuongToiThieu || p.ThuTu < 0) return Loi("Nhóm topping không hợp lệ.");
        var x = p.MaNhomTopping.HasValue ? await db.NhomToppings.FirstOrDefaultAsync(k => k.MaMonAn == mon && k.MaNhomTopping == p.MaNhomTopping) : new NhomTopping { MaMonAn = mon };
        if (x == null) return NotFound();
        x.TenNhom = p.TenNhom.Trim(); x.SoLuongToiThieu = p.SoLuongToiThieu; x.SoLuongToiDa = p.SoLuongToiDa; x.ThuTu = p.ThuTu; x.DangHoatDong = p.DangHoatDong;
        if (!p.MaNhomTopping.HasValue) db.NhomToppings.Add(x);
        try { await db.SaveChangesAsync(); } catch (DbUpdateException) { return Loi("Không lưu được nhóm topping. Kiểm tra tên trùng."); }
        return Xong(x);
    }
    [Authorize(Roles="CHU_CUA_HANG")]
    [HttpPut("quan-ly/{mon:long}/nhom-topping/{nhom:long}/topping")]
    public async Task<IActionResult> LuuTopping(long mon, long nhom, ToppingInput p)
    {
        if (!await SoHuu(mon) || !await db.NhomToppings.AnyAsync(n => n.MaMonAn == mon && n.MaNhomTopping == nhom)) return NotFound();
        if (string.IsNullOrWhiteSpace(p.TenTopping) || p.TenTopping.Trim().Length > 150 || p.GiaThem < 0 || p.GiaThem > 9999999999999999m || p.ThuTu < 0) return Loi("Topping không hợp lệ.");
        var x = p.MaTopping.HasValue ? await db.Toppings.FirstOrDefaultAsync(k => k.MaNhomTopping == nhom && k.MaTopping == p.MaTopping) : new Topping { MaNhomTopping = nhom };
        if (x == null) return NotFound();
        x.TenTopping = p.TenTopping.Trim(); x.GiaThem = p.GiaThem; x.ThuTu = p.ThuTu; x.DangBan = p.DangBan;
        if (!p.MaTopping.HasValue) db.Toppings.Add(x);
        try { await db.SaveChangesAsync(); } catch (DbUpdateException) { return Loi("Không lưu được topping. Kiểm tra tên trùng."); }
        return Xong(x);
    }
}
