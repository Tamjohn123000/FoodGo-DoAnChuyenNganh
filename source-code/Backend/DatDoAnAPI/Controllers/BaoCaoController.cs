using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG,CHU_CUA_HANG,SHIPPER")]
[Route("api/bao-cao")]
public sealed class BaoCaoController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    public BaoCaoController(DatDoAnDbContext db) => _db = db;

    private long? NguoiDungId()
    {
        var value = User.FindFirstValue("sub")
            ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    public sealed class TaoBaoCaoYeuCau
    {
        public string LoaiBaoCao { get; set; } = "KHAC";
        public string TieuDe { get; set; } = string.Empty;
        public string NoiDung { get; set; } = string.Empty;
        public long? MaCuaHang { get; set; }
        public long? MaDonHang { get; set; }
        public long? MaDanhGia { get; set; }
        public long? MaBaoCaoGoc { get; set; }
    }

    // 1. Danh sach bao cao / khieu nai toi da gui
    [HttpGet("cua-toi")]
    public async Task<IActionResult> BaoCaoCuaToi()
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var ds = await _db.BaoCaos.AsNoTracking()
            .Where(b => b.MaNguoiBaoCao == uid.Value)
            .OrderByDescending(b => b.NgayTao)
            .ThenByDescending(b => b.MaBaoCao)
            .Take(100)
            .Select(b => new
            {
                maBaoCao = b.MaBaoCao,
                loaiBaoCao = b.LoaiBaoCao,
                tieuDe = b.TieuDe,
                noiDung = b.NoiDung,
                trangThai = b.TrangThai,
                noiDungXuLy = b.NoiDungXuLy,
                ngayTao = b.NgayTao,
                ngayXuLy = b.NgayXuLy,
                maCuaHang = b.MaCuaHang,
                tenCuaHang = b.MaCuaHangNavigation == null ? null : b.MaCuaHangNavigation.TenCuaHang,
                maDonHang = b.MaDonHang,
                maDanhGia = b.MaDanhGia,
                maBaoCaoGoc = b.MaBaoCaoGoc
            })
            .ToListAsync();

        return Ok(new { thanhCong = true, duLieu = ds });
    }

    // 2. Chu cua hang xem bao cao lien quan den cua hang cua minh (de khieu nai neu can)
    [HttpGet("lien-quan")]
    [Authorize(Roles = "CHU_CUA_HANG")]
    public async Task<IActionResult> BaoCaoLienQuan()
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var ds = await _db.BaoCaos.AsNoTracking()
            .Where(b =>
                b.MaNguoiBiBaoCao == uid.Value ||
                (b.MaCuaHangNavigation != null && b.MaCuaHangNavigation.MaChuCuaHang == uid.Value))
            .OrderByDescending(b => b.NgayTao)
            .ThenByDescending(b => b.MaBaoCao)
            .Take(100)
            .Select(b => new
            {
                maBaoCao = b.MaBaoCao,
                loaiBaoCao = b.LoaiBaoCao,
                tieuDe = b.TieuDe,
                noiDung = b.NoiDung,
                trangThai = b.TrangThai,
                noiDungXuLy = b.NoiDungXuLy,
                ngayTao = b.NgayTao,
                ngayXuLy = b.NgayXuLy,
                maCuaHang = b.MaCuaHang,
                tenCuaHang = b.MaCuaHangNavigation == null ? null : b.MaCuaHangNavigation.TenCuaHang,
                maDonHang = b.MaDonHang,
                tenNguoiBaoCao = b.MaNguoiBaoCaoNavigation.HoTen
            })
            .ToListAsync();

        return Ok(new { thanhCong = true, duLieu = ds });
    }

    // 3. Gui bao cao / khieu nai den Quan tri vien
    [HttpPost]
    public async Task<IActionResult> TaoBaoCao([FromBody] TaoBaoCaoYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var loai = (request.LoaiBaoCao ?? "KHAC").Trim().ToUpperInvariant();
        if (loai is not ("BAO_CAO_QUAN" or "SU_CO_DON" or "BAO_CAO_DANH_GIA" or "KHIEU_NAI" or "KHAC"))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Loại báo cáo phải thuộc: BAO_CAO_QUAN, SU_CO_DON, BAO_CAO_DANH_GIA, KHIEU_NAI hoặc KHAC."
            });
        }

        var tieuDe = request.TieuDe?.Trim();
        var noiDung = request.NoiDung?.Trim();
        if (string.IsNullOrWhiteSpace(tieuDe) || tieuDe.Length < 3 || tieuDe.Length > 200)
            return BadRequest(new { thanhCong = false, thongBao = "Tiêu đề báo cáo phải từ 3 đến 200 ký tự." });
        if (string.IsNullOrWhiteSpace(noiDung) || noiDung.Length < 5 || noiDung.Length > 2000)
            return BadRequest(new { thanhCong = false, thongBao = "Nội dung báo cáo phải từ 5 đến 2000 ký tự." });

        // Rang buoc CK_BAO_CAO_KhieuNai: MaBaoCaoGoc chi duoc dung khi LoaiBaoCao = 'KHIEU_NAI'
        if (request.MaBaoCaoGoc.HasValue)
        {
            if (loai != "KHIEU_NAI")
                return BadRequest(new { thanhCong = false, thongBao = "Chỉ loại KHIEU_NAI mới được gắn mã báo cáo gốc." });
            if (!await _db.BaoCaos.AnyAsync(b => b.MaBaoCao == request.MaBaoCaoGoc.Value))
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy báo cáo gốc để khiếu nại." });
        }

        long? maCuaHang = request.MaCuaHang;
        long? maNguoiBiBaoCao = null;

        if (request.MaDonHang.HasValue)
        {
            var don = await _db.DonHangs.AsNoTracking()
                .Include(d => d.MaCuaHangNavigation)
                .Include(d => d.GiaoHang)
                .FirstOrDefaultAsync(d => d.MaDonHang == request.MaDonHang.Value);

            if (don == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng liên quan." });

            bool lienQuan = don.MaKhachHang == uid.Value ||
                            don.MaCuaHangNavigation.MaChuCuaHang == uid.Value ||
                            (don.GiaoHang != null && don.GiaoHang.MaShipper == uid.Value);
            if (!lienQuan)
                return Forbid();

            maCuaHang ??= don.MaCuaHang;
        }

        if (maCuaHang.HasValue)
        {
            var quan = await _db.CuaHangs.AsNoTracking()
                .FirstOrDefaultAsync(c => c.MaCuaHang == maCuaHang.Value);
            if (quan == null)
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });
            if (quan.MaChuCuaHang != uid.Value)
                maNguoiBiBaoCao = quan.MaChuCuaHang;
        }

        if (request.MaDanhGia.HasValue)
        {
            if (!await _db.DanhGia.AnyAsync(d => d.MaDanhGia == request.MaDanhGia.Value))
                return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đánh giá liên quan." });
        }

        var baoCao = new BaoCao
        {
            MaNguoiBaoCao = uid.Value,
            MaNguoiBiBaoCao = maNguoiBiBaoCao,
            MaCuaHang = maCuaHang,
            MaDonHang = request.MaDonHang,
            MaDanhGia = request.MaDanhGia,
            MaBaoCaoGoc = request.MaBaoCaoGoc,
            LoaiBaoCao = loai,
            TieuDe = tieuDe,
            NoiDung = noiDung,
            TrangThai = "MOI",
            NgayTao = DateTime.Now
        };

        _db.BaoCaos.Add(baoCao);
        await _db.SaveChangesAsync();

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Đã gửi báo cáo đến quản trị viên.",
            duLieu = new
            {
                maBaoCao = baoCao.MaBaoCao,
                loaiBaoCao = baoCao.LoaiBaoCao,
                tieuDe = baoCao.TieuDe,
                trangThai = baoCao.TrangThai,
                ngayTao = baoCao.NgayTao
            }
        });
    }
}
