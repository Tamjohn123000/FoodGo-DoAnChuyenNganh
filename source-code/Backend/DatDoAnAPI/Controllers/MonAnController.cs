using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using DatDoAnAPI.Services;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/mon-an")]
public class MonAnController : ControllerBase
{
    private readonly DatDoAnDbContext _db;
    public MonAnController(DatDoAnDbContext db) => _db = db;

    private IQueryable<MonAn> MonDangBan() => _db.MonAns.AsNoTracking()
        .Where(m => m.TrangThai == "DANG_BAN" && m.MaDanhMucNavigation.MaCuaHangNavigation.TrangThai == "HOAT_DONG");

    [HttpGet]
    public async Task<IActionResult> DanhSach(
        [FromQuery] long? maCuaHang,
        [FromQuery] long? maDanhMuc,
        [FromQuery] string? tuKhoa,
        [FromQuery] decimal? viDo = null,
        [FromQuery] decimal? kinhDo = null,
        [FromQuery] double? banKinhKm = null,
        [FromQuery] int trang = 1,
        [FromQuery] int kichThuocTrang = 20)
    {
        if (trang < 1 || kichThuocTrang < 1 || kichThuocTrang > 50 ||
            (maCuaHang.HasValue && maCuaHang.Value <= 0) || (maDanhMuc.HasValue && maDanhMuc.Value <= 0))
            return BadRequest(new { thanhCong = false, thongBao = "Tham số lọc hoặc phân trang không hợp lệ." });

        bool locTheoViTri = viDo.HasValue || kinhDo.HasValue;
        double banKinh = banKinhKm ?? TinhTienDonHang.BanKinhGiaoHangToiDaKm;

        if (locTheoViTri)
        {
            if (!TinhTienDonHang.ToaDoHopLe(viDo, kinhDo))
                return BadRequest(new { thanhCong = false, thongBao = "Tọa độ vị trí không hợp lệ." });
            if (banKinh <= 0 || banKinh > 50)
                return BadRequest(new { thanhCong = false, thongBao = "Bán kính lọc phải lớn hơn 0 và tối đa 50 km." });
        }

        var query = MonDangBan();
        if (maCuaHang.HasValue) query = query.Where(m => m.MaDanhMucNavigation.MaCuaHang == maCuaHang.Value);
        if (maDanhMuc.HasValue) query = query.Where(m => m.MaDanhMuc == maDanhMuc.Value);
        if (!string.IsNullOrWhiteSpace(tuKhoa))
        {
            var term = tuKhoa.Trim();
            if (term.Length > 100) return BadRequest(new { thanhCong = false, thongBao = "Từ khóa quá dài." });
            query = query.Where(m => m.TenMonAn.Contains(term));
        }

        if (locTheoViTri)
        {
            var raw = await query
                .Where(m =>
                    m.MaDanhMucNavigation.MaCuaHangNavigation.ViDo.HasValue &&
                    m.MaDanhMucNavigation.MaCuaHangNavigation.KinhDo.HasValue)
                .Select(m => new
                {
                    maMonAn = m.MaMonAn,
                    tenMonAn = m.TenMonAn,
                    moTa = m.MoTa,
                    gia = m.Gia,
                    hinhAnh = m.HinhAnh,
                    trangThai = m.TrangThai,
                    maDanhMuc = m.MaDanhMuc,
                    tenDanhMuc = m.MaDanhMucNavigation.TenDanhMuc,
                    maCuaHang = m.MaDanhMucNavigation.MaCuaHang,
                    tenCuaHang = m.MaDanhMucNavigation.MaCuaHangNavigation.TenCuaHang,
                    viDoQuan = m.MaDanhMucNavigation.MaCuaHangNavigation.ViDo,
                    kinhDoQuan = m.MaDanhMucNavigation.MaCuaHangNavigation.KinhDo
                })
                .ToListAsync();

            var dsLoc = raw
                .Where(m => TinhTienDonHang.ToaDoHopLe(m.viDoQuan, m.kinhDoQuan))
                .Select(m => new
                {
                    m.maMonAn,
                    m.tenMonAn,
                    m.moTa,
                    m.gia,
                    m.hinhAnh,
                    m.trangThai,
                    m.maDanhMuc,
                    m.tenDanhMuc,
                    m.maCuaHang,
                    m.tenCuaHang,
                    khoangCachKm = Math.Round(
                        TinhTienDonHang.TinhHaversineKm(
                            viDo!.Value,
                            kinhDo!.Value,
                            m.viDoQuan!.Value,
                            m.kinhDoQuan!.Value),
                        2)
                })
                .Where(m => m.khoangCachKm <= banKinh)
                .OrderBy(m => m.khoangCachKm)
                .ThenBy(m => m.maMonAn)
                .ToList();

            var tongSoLoc = dsLoc.Count;
            var dataLoc = dsLoc
                .Skip((trang - 1) * kichThuocTrang)
                .Take(kichThuocTrang)
                .ToList();

            return Ok(new { thanhCong = true, duLieu = dataLoc, phanTrang = new { trang, kichThuocTrang, tongSo = tongSoLoc } });
        }

        var tongSo = await query.CountAsync();
        var data = await query.OrderBy(m => m.MaMonAn)
            .Skip((trang - 1) * kichThuocTrang).Take(kichThuocTrang)
            .Select(m => new
            {
                maMonAn = m.MaMonAn, tenMonAn = m.TenMonAn, moTa = m.MoTa,
                gia = m.Gia, hinhAnh = m.HinhAnh, trangThai = m.TrangThai,
                maDanhMuc = m.MaDanhMuc,
                tenDanhMuc = m.MaDanhMucNavigation.TenDanhMuc,
                maCuaHang = m.MaDanhMucNavigation.MaCuaHang,
                tenCuaHang = m.MaDanhMucNavigation.MaCuaHangNavigation.TenCuaHang,
                khoangCachKm = (double?)null
            }).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = data, phanTrang = new { trang, kichThuocTrang, tongSo } });
    }

    [HttpGet("tim-kiem")]
    public Task<IActionResult> TimKiem(
        [FromQuery] string? tuKhoa,
        [FromQuery] decimal? viDo = null,
        [FromQuery] decimal? kinhDo = null,
        [FromQuery] double? banKinhKm = null,
        [FromQuery] int trang = 1,
        [FromQuery] int kichThuocTrang = 20)
        => DanhSach(null, null, tuKhoa, viDo, kinhDo, banKinhKm, trang, kichThuocTrang);

    [HttpGet("{id:long}")]
    public async Task<IActionResult> ChiTiet(long id)
    {
        await HinhAnhMonAnHelper.DamBaoBangAsync(_db);

        var mon = await MonDangBan().Where(m => m.MaMonAn == id)
            .Select(m => new
            {
                maMonAn = m.MaMonAn, tenMonAn = m.TenMonAn, moTa = m.MoTa,
                gia = m.Gia, hinhAnh = m.HinhAnh, trangThai = m.TrangThai,
                maDanhMuc = m.MaDanhMuc, tenDanhMuc = m.MaDanhMucNavigation.TenDanhMuc,
                maCuaHang = m.MaDanhMucNavigation.MaCuaHang,
                tenCuaHang = m.MaDanhMucNavigation.MaCuaHangNavigation.TenCuaHang
            }).FirstOrDefaultAsync();
        if (mon is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy món ăn." });

        var dsAnh = await _db.HinhAnhMonAns.AsNoTracking()
            .Where(h => h.MaMonAn == id)
            .OrderByDescending(h => h.LaAnhChinh)
            .ThenBy(h => h.ThuTu)
            .ThenBy(h => h.MaHinhAnh)
            .Select(h => new
            {
                maHinhAnh = h.MaHinhAnh,
                duongDanAnh = h.DuongDanAnh,
                laAnhChinh = h.LaAnhChinh,
                thuTu = h.ThuTu
            })
            .ToListAsync();

        if (dsAnh.Count == 0 && !string.IsNullOrWhiteSpace(mon.hinhAnh))
        {
            dsAnh.Add(new
            {
                maHinhAnh = 0L,
                duongDanAnh = mon.hinhAnh.Trim(),
                laAnhChinh = true,
                thuTu = 0
            });
        }

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                mon.maMonAn,
                mon.tenMonAn,
                mon.moTa,
                mon.gia,
                hinhAnh = dsAnh.FirstOrDefault()?.duongDanAnh ?? mon.hinhAnh,
                danhSachAnh = dsAnh,
                mon.trangThai,
                mon.maDanhMuc,
                mon.tenDanhMuc,
                mon.maCuaHang,
                mon.tenCuaHang
            }
        });
    }
}
