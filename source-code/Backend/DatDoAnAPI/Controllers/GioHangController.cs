using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG")]
[Route("api/gio-hang")]
public class GioHangController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public GioHangController(DatDoAnDbContext db) => _db = db;

    private long? MaKhachHang()
    {
        var claim = User.FindFirst("sub")?.Value
            ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return long.TryParse(claim, out var id) && id > 0 ? id : null;
    }

    public sealed class ToppingYeuCau
    {
        public long MaTopping { get; set; }
        public int SoLuong { get; set; } = 1;
    }
    public sealed class ThemMonYeuCau
    {
        public long MaMonAn { get; set; }
        public long? MaKhauPhan { get; set; }
        public List<long>? MaToppings { get; set; }
        public List<ToppingYeuCau>? Toppings { get; set; }
        public int SoLuong { get; set; } = 1;
        public string? GhiChu { get; set; }
    }
    public sealed class CapNhatSoLuongYeuCau
    {
        public int SoLuong { get; set; }
    }

    [HttpGet]
    public async Task<IActionResult> DanhSach()
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        var gio = await _db.GioHangs.AsNoTracking()
            .Where(g => g.MaKhachHang == maKhach.Value)
            .Include(g => g.MaCuaHangNavigation)
            .Include(g => g.ChiTietGioHangs).ThenInclude(c => c.ToppingDaChon)
            .Include(g => g.ChiTietGioHangs)
                .ThenInclude(c => c.MaMonAnNavigation)
                    .ThenInclude(m => m.MaDanhMucNavigation)
                        .ThenInclude(d => d.MaCuaHangNavigation)
            .OrderBy(g => g.MaGioHang).ToListAsync();
        var result = new List<object>();
        foreach (var g in gio) {
            var lines = new List<object>(); decimal tong = 0;
            foreach (var c in g.ChiTietGioHangs.OrderBy(x => x.MaChiTietGio)) {
                var m = c.MaMonAnNavigation;
                var v = await GiaTuyChonMonAn.KiemTra(_db, c.MaMonAn, m.Gia, c.MaKhauPhan, c.ToppingDaChon.Select(x => (x.MaTopping, x.SoLuong)));
                var conBan = v.Loi == null && m.TrangThai == "DANG_BAN" && m.MaDanhMucNavigation.MaCuaHangNavigation?.TrangThai == "HOAT_DONG";
                var tien = v.Gia * c.SoLuong; tong += tien;
                lines.Add(new { maChiTietGio = c.MaChiTietGio, maMonAn = c.MaMonAn, tenMonAn = m.TenMonAn, hinhAnh = m.HinhAnh, gia = v.Gia, soLuong = c.SoLuong, ghiChu = c.GhiChu, thanhTien = tien, conBan, loiTuyChon = v.Loi, maKhauPhan = c.MaKhauPhan, tenKhauPhan = v.KhauPhan?.TenKhauPhan, maToppings = c.ToppingDaChon.Select(x => x.MaTopping), topping = v.Toppings });
            }
            if (lines.Count > 0) result.Add(new { maGioHang = g.MaGioHang, maCuaHang = g.MaCuaHang, tenCuaHang = g.MaCuaHangNavigation.TenCuaHang, diaChiCuaHang = g.MaCuaHangNavigation.DiaChi, hinhAnhCuaHang = g.MaCuaHangNavigation.HinhAnh, tongSoLuong = g.ChiTietGioHangs.Sum(x => x.SoLuong), ngayCapNhat = g.NgayCapNhat, chiTiet = lines, tongTien = tong });
        }
        return Ok(new { thanhCong = true, duLieu = result });
    }

    [HttpPost("them-mon")]
    public async Task<IActionResult> ThemMon([FromBody] ThemMonYeuCau request)
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        if (request.MaMonAn <= 0 || request.SoLuong is < 1 or > 99 || request.GhiChu?.Length > 255)
            return BadRequest(new { thanhCong = false, thongBao = "Món, số lượng hoặc ghi chú không hợp lệ." });

        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var mon = await _db.MonAns.AsNoTracking().Where(m => m.MaMonAn == request.MaMonAn)
            .Select(m => new { m.MaMonAn, m.TrangThai, m.Gia,
                m.MaDanhMucNavigation.MaCuaHang,
                TrangThaiQuan = m.MaDanhMucNavigation.MaCuaHangNavigation != null
                    ? m.MaDanhMucNavigation.MaCuaHangNavigation.TrangThai
                    : null })
            .FirstOrDefaultAsync();
        if (mon is null || !mon.MaCuaHang.HasValue || mon.TrangThai != "DANG_BAN" || mon.TrangThaiQuan != "HOAT_DONG")
            return NotFound(new { thanhCong = false, thongBao = "Món ăn hiện không bán." });

        var maCuaHang = mon.MaCuaHang.Value;
        var ids = request.Toppings != null
            ? request.Toppings.Select(x => (x.MaTopping, x.SoLuong)).ToList()
            : (request.MaToppings ?? new List<long>()).Select(x => (MaTopping: x, SoLuong: 1)).ToList();
        var v = await GiaTuyChonMonAn.KiemTra(_db, request.MaMonAn, mon.Gia, request.MaKhauPhan, ids);
        if (v.Loi != null) return BadRequest(new { thanhCong = false, thongBao = v.Loi });
        var ghiChu = string.IsNullOrWhiteSpace(request.GhiChu) ? null : request.GhiChu.Trim();
        var gio = await _db.GioHangs.FirstOrDefaultAsync(g =>
            g.MaKhachHang == maKhach.Value && g.MaCuaHang == maCuaHang);
        if (gio is null)
        {
            gio = new GioHang { MaKhachHang = maKhach.Value, MaCuaHang = maCuaHang,
                NgayCapNhat = DateTime.Now };
            _db.GioHangs.Add(gio);
            await _db.SaveChangesAsync();
        }
        var candidates = await _db.ChiTietGioHangs.Include(c => c.ToppingDaChon).Where(c => c.MaGioHang == gio.MaGioHang && c.MaMonAn == request.MaMonAn && c.MaKhauPhan == request.MaKhauPhan).ToListAsync();
        var chiTiet = candidates.FirstOrDefault(c => (string.IsNullOrWhiteSpace(c.GhiChu) ? null : c.GhiChu.Trim()) == ghiChu && c.ToppingDaChon.Select(t => (t.MaTopping, t.SoLuong)).ToHashSet().SetEquals(ids));
        if (chiTiet is null)
        {
            chiTiet = new ChiTietGioHang { MaGioHang = gio.MaGioHang,
                MaMonAn = request.MaMonAn, SoLuong = request.SoLuong,
                GhiChu = ghiChu, MaKhauPhan = request.MaKhauPhan };
            foreach (var t in ids) chiTiet.ToppingDaChon.Add(new ChiTietGioHangTopping { MaTopping = t.MaTopping, SoLuong = t.SoLuong });
            _db.ChiTietGioHangs.Add(chiTiet);
        }
        else
        {
            if (chiTiet.SoLuong > 99 - request.SoLuong)
                return BadRequest(new { thanhCong = false, thongBao = "Tối đa 99 phần cho mỗi món." });
            chiTiet.SoLuong += request.SoLuong;

        }
        gio.NgayCapNhat = DateTime.Now;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã thêm món vào giỏ hàng.",
            duLieu = new { gio.MaGioHang, chiTiet.MaChiTietGio, chiTiet.SoLuong } });
    }

    [HttpPut("chi-tiet/{id:long}")]
    public async Task<IActionResult> CapNhat(long id, [FromBody] CapNhatSoLuongYeuCau request)
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        if (request.SoLuong is < 1 or > 99)
            return BadRequest(new { thanhCong = false, thongBao = "Số lượng phải từ 1 đến 99." });
        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var chiTiet = await _db.ChiTietGioHangs.Include(c => c.MaGioHangNavigation)
            .FirstOrDefaultAsync(c => c.MaChiTietGio == id && c.MaGioHangNavigation.MaKhachHang == maKhach.Value);
        if (chiTiet is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món trong giỏ của bạn." });
        chiTiet.SoLuong = request.SoLuong;
        chiTiet.MaGioHangNavigation.NgayCapNhat = DateTime.Now;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã cập nhật số lượng." });
    }

    public sealed class CapNhatTuyChonYeuCau
    {
        public long? MaKhauPhan { get; set; }
        public List<long>? MaToppings { get; set; }
        public List<ToppingYeuCau>? Toppings { get; set; }
        public string? GhiChu { get; set; }
        public int? SoLuong { get; set; }
    }

    [HttpPut("chi-tiet/{id:long}/tuy-chon")]
    public async Task<IActionResult> CapNhatTuyChon(long id, [FromBody] CapNhatTuyChonYeuCau request)
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        if (request.GhiChu?.Length > 255)
            return BadRequest(new { thanhCong = false, thongBao = "Ghi chú tối đa 255 ký tự." });
        if (request.SoLuong.HasValue && request.SoLuong.Value is < 1 or > 99)
            return BadRequest(new { thanhCong = false, thongBao = "Số lượng phải từ 1 đến 99." });

        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var chiTiet = await _db.ChiTietGioHangs
            .Include(c => c.MaGioHangNavigation)
            .Include(c => c.ToppingDaChon)
            .Include(c => c.MaMonAnNavigation)
                .ThenInclude(m => m.MaDanhMucNavigation)
                    .ThenInclude(d => d.MaCuaHangNavigation)
            .FirstOrDefaultAsync(c => c.MaChiTietGio == id && c.MaGioHangNavigation.MaKhachHang == maKhach.Value);

        if (chiTiet is null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món trong giỏ của bạn." });

        var m = chiTiet.MaMonAnNavigation;
        if (m.TrangThai != "DANG_BAN" || m.MaDanhMucNavigation.MaCuaHangNavigation?.TrangThai != "HOAT_DONG")
            return Conflict(new { thanhCong = false, thongBao = "Món ăn hoặc cửa hàng hiện không bán." });

        var ids = request.Toppings != null
            ? request.Toppings.Select(x => (x.MaTopping, x.SoLuong)).ToList()
            : (request.MaToppings ?? new List<long>()).Select(x => (MaTopping: x, SoLuong: 1)).ToList();

        var v = await GiaTuyChonMonAn.KiemTra(_db, chiTiet.MaMonAn, m.Gia, request.MaKhauPhan, ids);
        if (v.Loi != null)
            return BadRequest(new { thanhCong = false, thongBao = v.Loi });

        chiTiet.MaKhauPhan = request.MaKhauPhan;
        chiTiet.GhiChu = string.IsNullOrWhiteSpace(request.GhiChu) ? null : request.GhiChu.Trim();
        if (request.SoLuong.HasValue)
            chiTiet.SoLuong = request.SoLuong.Value;

        var toppingMap = ids
            .GroupBy(t => t.MaTopping)
            .ToDictionary(g => g.Key, g => g.Sum(x => x.SoLuong));

        var canXoa = chiTiet.ToppingDaChon
            .Where(t => !toppingMap.ContainsKey(t.MaTopping))
            .ToList();
        if (canXoa.Count > 0)
        {
            _db.Set<ChiTietGioHangTopping>().RemoveRange(canXoa);
            foreach (var x in canXoa)
                chiTiet.ToppingDaChon.Remove(x);
        }

        foreach (var kv in toppingMap)
        {
            var daCo = chiTiet.ToppingDaChon.FirstOrDefault(t => t.MaTopping == kv.Key);
            if (daCo != null)
            {
                daCo.SoLuong = kv.Value;
            }
            else
            {
                chiTiet.ToppingDaChon.Add(new ChiTietGioHangTopping
                {
                    MaTopping = kv.Key,
                    SoLuong = kv.Value
                });
            }
        }

        chiTiet.MaGioHangNavigation.NgayCapNhat = DateTime.Now;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã cập nhật tùy chọn món ăn.",
            duLieu = new { chiTiet.MaChiTietGio, chiTiet.SoLuong }
        });
    }

    [HttpDelete("chi-tiet/{id:long}")]
    public async Task<IActionResult> XoaMon(long id)
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var chiTiet = await _db.ChiTietGioHangs.Include(c => c.MaGioHangNavigation)
            .FirstOrDefaultAsync(c => c.MaChiTietGio == id && c.MaGioHangNavigation.MaKhachHang == maKhach.Value);
        if (chiTiet is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món trong giỏ của bạn." });
        chiTiet.MaGioHangNavigation.NgayCapNhat = DateTime.Now;
        _db.ChiTietGioHangs.Remove(chiTiet);
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã xóa món khỏi giỏ hàng." });
    }

    [HttpDelete("{maGioHang:long}")]
    public async Task<IActionResult> XoaGioHang(long maGioHang)
    {
        var maKhach = MaKhachHang();
        if (!maKhach.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "Không đọc được tài khoản từ JWT." });
        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);
        var gio = await _db.GioHangs
            .Include(g => g.ChiTietGioHangs)
            .FirstOrDefaultAsync(g => g.MaGioHang == maGioHang && g.MaKhachHang == maKhach.Value);
        if (gio is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy giỏ hàng của bạn." });
        if (gio.ChiTietGioHangs.Count > 0)
        {
            _db.ChiTietGioHangs.RemoveRange(gio.ChiTietGioHangs);
        }
        gio.NgayCapNhat = DateTime.Now;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã xóa toàn bộ món trong giỏ hàng." });
    }
}
