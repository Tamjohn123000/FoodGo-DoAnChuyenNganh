using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG")]
[Route("api/dia-chi")]
public sealed class DiaChiController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public DiaChiController(DatDoAnDbContext db) => _db = db;

    private long? KhachHangId()
    {
        var value = User.FindFirst("sub")?.Value ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value;
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    public sealed class DiaChiYeuCau
    {
        public string? TenNguoiNhan { get; set; }
        public string? SoDienThoaiNhan { get; set; }
        public string? DiaChiChiTiet { get; set; }
        public decimal? ViDo { get; set; }
        public decimal? KinhDo { get; set; }
        public bool MacDinh { get; set; }
    }

    private static string? KiemTraHopLe(DiaChiYeuCau r)
    {
        if (string.IsNullOrWhiteSpace(r.TenNguoiNhan) || r.TenNguoiNhan.Trim().Length > 100)
            return "Tên người nhận không hợp lệ.";
        if (string.IsNullOrWhiteSpace(r.SoDienThoaiNhan) ||
            !System.Text.RegularExpressions.Regex.IsMatch(r.SoDienThoaiNhan.Trim(), @"^\+?[0-9]{9,15}$"))
            return "Số điện thoại người nhận không hợp lệ.";
        if (string.IsNullOrWhiteSpace(r.DiaChiChiTiet) || r.DiaChiChiTiet.Trim().Length > 300)
            return "Địa chỉ chi tiết không hợp lệ.";
        if (!TinhTienDonHang.ToaDoHopLe(r.ViDo, r.KinhDo))
            return "Chưa xác định được tọa độ địa chỉ. Vui lòng bấm 'Lấy vị trí GPS' hoặc chọn lại Tỉnh/Xã.";
        return null;
    }

    private static object Chuyen(DiaChi d) => new
    {
        maDiaChi = d.MaDiaChi,
        tenNguoiNhan = d.TenNguoiNhan,
        soDienThoaiNhan = d.SoDienThoaiNhan,
        diaChiChiTiet = d.DiaChiChiTiet,
        viDo = d.ViDo, kinhDo = d.KinhDo, macDinh = d.MacDinh
    };

    [HttpGet]
    public async Task<IActionResult> DanhSach()
    {
        var id = KhachHangId();
        if (!id.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });
        var ds = await _db.DiaChis.AsNoTracking().Where(d => d.MaNguoiDung == id.Value)
            .OrderByDescending(d => d.MacDinh).ThenByDescending(d => d.MaDiaChi).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = ds.Select(Chuyen) });
    }

    [HttpPost]
    public async Task<IActionResult> Tao([FromBody] DiaChiYeuCau request)
    {
        var id = KhachHangId();
        if (!id.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });
        var loiHopLe = KiemTraHopLe(request); if (loiHopLe != null) return BadRequest(new { thanhCong = false, thongBao = loiHopLe });
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable);
        var daCo = await _db.DiaChis.AnyAsync(d => d.MaNguoiDung == id.Value);
        var laMacDinh = request.MacDinh || !daCo;
        if (laMacDinh)
            await _db.DiaChis.Where(d => d.MaNguoiDung == id.Value && d.MacDinh)
                .ExecuteUpdateAsync(s => s.SetProperty(d => d.MacDinh, false));
        var diaChi = new DiaChi
        {
            MaNguoiDung = id.Value,
            TenNguoiNhan = request.TenNguoiNhan!.Trim(),
            SoDienThoaiNhan = request.SoDienThoaiNhan!.Trim(),
            DiaChiChiTiet = request.DiaChiChiTiet!.Trim(),
            ViDo = request.ViDo, KinhDo = request.KinhDo, MacDinh = laMacDinh
        };
        _db.DiaChis.Add(diaChi);
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return StatusCode(201, new { thanhCong = true, thongBao = "Đã lưu địa chỉ.", duLieu = Chuyen(diaChi) });
    }

    [HttpPut("{maDiaChi:long}")]
    public async Task<IActionResult> Sua(long maDiaChi, [FromBody] DiaChiYeuCau request)
    {
        var id = KhachHangId();
        if (!id.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });
        var loiHopLe = KiemTraHopLe(request); if (loiHopLe != null) return BadRequest(new { thanhCong = false, thongBao = loiHopLe });
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable);
        var d = await _db.DiaChis.FirstOrDefaultAsync(x => x.MaDiaChi == maDiaChi && x.MaNguoiDung == id.Value);
        if (d == null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy địa chỉ của bạn." });
        if (request.MacDinh && !d.MacDinh)
        {
            await _db.DiaChis.Where(x => x.MaNguoiDung == id.Value && x.MacDinh)
                .ExecuteUpdateAsync(s => s.SetProperty(x => x.MacDinh, false));
        }
        d.TenNguoiNhan = request.TenNguoiNhan!.Trim();
        d.SoDienThoaiNhan = request.SoDienThoaiNhan!.Trim();
        d.DiaChiChiTiet = request.DiaChiChiTiet!.Trim();
        d.ViDo = request.ViDo; d.KinhDo = request.KinhDo;
        // Khong huy dia chi mac dinh ngam khi chinh sua thong tin.
        d.MacDinh = d.MacDinh || request.MacDinh;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, duLieu = Chuyen(d) });
    }

    [HttpPut("{maDiaChi:long}/mac-dinh")]
    public async Task<IActionResult> DatMacDinh(long maDiaChi)
    {
        var id = KhachHangId();
        if (!id.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable);
        var d = await _db.DiaChis.FirstOrDefaultAsync(x => x.MaDiaChi == maDiaChi && x.MaNguoiDung == id.Value);
        if (d == null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy địa chỉ của bạn." });
        if (d.MacDinh) return Ok(new { thanhCong = true, thongBao = "Địa chỉ này đã là mặc định." });
        await _db.DiaChis.Where(x => x.MaNguoiDung == id.Value && x.MacDinh)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.MacDinh, false));
        d.MacDinh = true;
        await _db.SaveChangesAsync();
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã đặt địa chỉ mặc định." });
    }

    [HttpDelete("{maDiaChi:long}")]
    public async Task<IActionResult> Xoa(long maDiaChi)
    {
        var id = KhachHangId();
        if (!id.HasValue) return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.Serializable);
        var d = await _db.DiaChis.FirstOrDefaultAsync(x => x.MaDiaChi == maDiaChi && x.MaNguoiDung == id.Value);
        if (d == null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy địa chỉ của bạn." });
        if (await _db.DonHangs.AnyAsync(o => o.MaDiaChi == d.MaDiaChi))
            return Conflict(new { thanhCong = false, thongBao = "Địa chỉ đã được dùng trong đơn hàng. Hãy sửa địa chỉ thay vì xóa." });
        var macDinh = d.MacDinh;
        _db.DiaChis.Remove(d);
        await _db.SaveChangesAsync();
        if (macDinh)
        {
            var khac = await _db.DiaChis.Where(x => x.MaNguoiDung == id.Value).OrderBy(x => x.MaDiaChi).FirstOrDefaultAsync();
            if (khac != null) { khac.MacDinh = true; await _db.SaveChangesAsync(); }
        }
        await tx.CommitAsync();
        return Ok(new { thanhCong = true, thongBao = "Đã xóa địa chỉ." });
    }
}
