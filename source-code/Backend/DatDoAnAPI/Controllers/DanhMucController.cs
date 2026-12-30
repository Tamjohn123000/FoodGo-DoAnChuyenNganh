using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/danh-muc")]
public class DanhMucController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public DanhMucController(DatDoAnDbContext db) => _db = db;

    public class DanhMucHeThongRequest
    {
        public string? TenDanhMuc { get; set; }
        public string? MoTa { get; set; }
        public int? ThuTu { get; set; }
    }

    [HttpGet]
    public async Task<IActionResult> LayDanhMuc([FromQuery] long? maCuaHang)
    {
        if (maCuaHang.HasValue && maCuaHang.Value <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });

        IQueryable<DanhMuc> query = _db.DanhMucs.AsNoTracking();

        if (maCuaHang.HasValue)
        {
            // Khi khách vào xem 1 quán cụ thể -> chỉ lấy danh mục của quán đó (nếu quán đang hoạt động)
            query = query.Where(d => d.MaCuaHang == maCuaHang.Value
                                  && d.MaCuaHangNavigation != null
                                  && d.MaCuaHangNavigation.TrangThai == "HOAT_DONG");
        }
        else
        {
            // Khi ở trang chủ khách hàng (không truyền maCuaHang) -> chỉ lấy danh mục chung của Admin
            query = query.Where(d => d.MaCuaHang == null);
        }

        var data = await query
            .OrderBy(d => d.ThuTu)
            .ThenBy(d => d.TenDanhMuc)
            .Select(d => new
            {
                maDanhMuc = d.MaDanhMuc,
                maCuaHang = d.MaCuaHang,
                tenDanhMuc = d.TenDanhMuc,
                moTa = d.MoTa,
                thuTu = d.ThuTu,
                tenCuaHang = d.MaCuaHangNavigation != null ? d.MaCuaHangNavigation.TenCuaHang : null
            }).ToListAsync();

        return Ok(new { thanhCong = true, duLieu = data });
    }

    // =========================================================================
    // QUAN TRI VIEN: QUAN LY DANH MUC HE THONG (MaCuaHang = NULL)
    // =========================================================================

    [Authorize(Roles = "QUAN_TRI_VIEN")]
    [HttpGet("/api/quan-tri-vien/danh-muc")]
    public async Task<IActionResult> LayDanhMucHeThongAdmin()
    {
        var data = await _db.DanhMucs.AsNoTracking()
            .Where(d => d.MaCuaHang == null)
            .OrderBy(d => d.ThuTu)
            .ThenBy(d => d.TenDanhMuc)
            .Select(d => new
            {
                maDanhMuc = d.MaDanhMuc,
                tenDanhMuc = d.TenDanhMuc,
                moTa = d.MoTa,
                thuTu = d.ThuTu,
                soMonAn = d.MonAns.Count()
            })
            .ToListAsync();

        return Ok(new { thanhCong = true, duLieu = data });
    }

    [Authorize(Roles = "QUAN_TRI_VIEN")]
    [HttpPost("/api/quan-tri-vien/danh-muc")]
    public async Task<IActionResult> ThemDanhMucHeThong([FromBody] DanhMucHeThongRequest req)
    {
        var ten = req.TenDanhMuc?.Trim();
        if (string.IsNullOrWhiteSpace(ten))
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng nhập tên danh mục." });
        if (ten.Length > 100)
            return BadRequest(new { thanhCong = false, thongBao = "Tên danh mục không được vượt quá 100 ký tự." });

        var moTa = string.IsNullOrWhiteSpace(req.MoTa) ? null : req.MoTa.Trim();
        if (moTa != null && moTa.Length > 255)
            return BadRequest(new { thanhCong = false, thongBao = "Mô tả không được vượt quá 255 ký tự." });

        var tenLower = ten.ToLower();
        var daTonTai = await _db.DanhMucs.AsNoTracking()
            .AnyAsync(d => d.MaCuaHang == null && d.TenDanhMuc.ToLower() == tenLower);
        if (daTonTai)
            return Conflict(new { thanhCong = false, thongBao = "Tên danh mục hệ thống đã tồn tại." });

        int thuTu;
        if (req.ThuTu.HasValue)
        {
            thuTu = req.ThuTu.Value < 0 ? 0 : req.ThuTu.Value;
        }
        else
        {
            var maxThuTu = await _db.DanhMucs.AsNoTracking()
                .Where(d => d.MaCuaHang == null)
                .Select(d => (int?)d.ThuTu)
                .MaxAsync();
            thuTu = (maxThuTu ?? 0) + 1;
        }

        var dm = new DanhMuc
        {
            MaCuaHang = null,
            TenDanhMuc = ten,
            MoTa = moTa,
            ThuTu = thuTu
        };

        _db.DanhMucs.Add(dm);
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã thêm danh mục hệ thống.",
            duLieu = new
            {
                maDanhMuc = dm.MaDanhMuc,
                tenDanhMuc = dm.TenDanhMuc,
                moTa = dm.MoTa,
                thuTu = dm.ThuTu,
                soMonAn = 0
            }
        });
    }

    [Authorize(Roles = "QUAN_TRI_VIEN")]
    [HttpPut("/api/quan-tri-vien/danh-muc/{maDanhMuc:long}")]
    public async Task<IActionResult> SuaDanhMucHeThong(long maDanhMuc, [FromBody] DanhMucHeThongRequest req)
    {
        var dm = await _db.DanhMucs
            .FirstOrDefaultAsync(d => d.MaDanhMuc == maDanhMuc && d.MaCuaHang == null);
        if (dm == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy danh mục hệ thống." });

        var ten = req.TenDanhMuc?.Trim();
        if (string.IsNullOrWhiteSpace(ten))
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng nhập tên danh mục." });
        if (ten.Length > 100)
            return BadRequest(new { thanhCong = false, thongBao = "Tên danh mục không được vượt quá 100 ký tự." });

        var moTa = string.IsNullOrWhiteSpace(req.MoTa) ? null : req.MoTa.Trim();
        if (moTa != null && moTa.Length > 255)
            return BadRequest(new { thanhCong = false, thongBao = "Mô tả không được vượt quá 255 ký tự." });

        var tenLower = ten.ToLower();
        var daTonTai = await _db.DanhMucs.AsNoTracking()
            .AnyAsync(d => d.MaCuaHang == null && d.MaDanhMuc != maDanhMuc && d.TenDanhMuc.ToLower() == tenLower);
        if (daTonTai)
            return Conflict(new { thanhCong = false, thongBao = "Tên danh mục hệ thống đã tồn tại." });

        dm.TenDanhMuc = ten;
        dm.MoTa = moTa;
        if (req.ThuTu.HasValue)
            dm.ThuTu = req.ThuTu.Value < 0 ? 0 : req.ThuTu.Value;

        await _db.SaveChangesAsync();

        var soMonAn = await _db.DanhMucs.AsNoTracking()
            .Where(d => d.MaDanhMuc == maDanhMuc)
            .Select(d => d.MonAns.Count())
            .FirstOrDefaultAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã cập nhật danh mục hệ thống.",
            duLieu = new
            {
                maDanhMuc = dm.MaDanhMuc,
                tenDanhMuc = dm.TenDanhMuc,
                moTa = dm.MoTa,
                thuTu = dm.ThuTu,
                soMonAn
            }
        });
    }

    [Authorize(Roles = "QUAN_TRI_VIEN")]
    [HttpDelete("/api/quan-tri-vien/danh-muc/{maDanhMuc:long}")]
    public async Task<IActionResult> XoaDanhMucHeThong(long maDanhMuc)
    {
        var dm = await _db.DanhMucs
            .FirstOrDefaultAsync(d => d.MaDanhMuc == maDanhMuc && d.MaCuaHang == null);
        if (dm == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy danh mục hệ thống." });

        var soMon = await _db.DanhMucs.AsNoTracking()
            .Where(d => d.MaDanhMuc == maDanhMuc)
            .Select(d => d.MonAns.Count())
            .FirstOrDefaultAsync();
        if (soMon > 0)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = $"Không thể xóa vì đang có {soMon} món ăn thuộc danh mục này."
            });

        _db.DanhMucs.Remove(dm);
        await _db.SaveChangesAsync();

        return Ok(new { thanhCong = true, thongBao = "Đã xóa danh mục hệ thống." });
    }
}
