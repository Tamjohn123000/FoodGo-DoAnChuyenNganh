using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/danh-gia")]
public sealed class DanhGiaController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    public DanhGiaController(DatDoAnDbContext db) => _db = db;

    private long? NguoiDungId()
    {
        var value = User.FindFirstValue("sub")
            ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        return long.TryParse(value, out var id) && id > 0 ? id : null;
    }

    private string? VaiTroHienTai() =>
        User.FindFirstValue("role") ?? User.FindFirstValue(ClaimTypes.Role);

    public sealed class TaoDanhGiaYeuCau
    {
        public long MaDonHang { get; set; }
        public string LoaiDanhGia { get; set; } = string.Empty;
        public long? MaMonAn { get; set; }
        public int SoSao { get; set; }
        public string? NoiDung { get; set; }
    }

    public sealed class PhanHoiDanhGiaYeuCau
    {
        public string PhanHoi { get; set; } = string.Empty;
    }

    // 1. Cong khai: Xem danh gia cua cua hang (co the kem danh gia mon)
    [HttpGet("cua-hang/{maCuaHang:long}")]
    public async Task<IActionResult> DanhGiaCuaHang(
        long maCuaHang,
        [FromQuery] bool baoGomMon = true)
    {
        if (maCuaHang <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã cửa hàng không hợp lệ." });

        var query = _db.DanhGia.AsNoTracking()
            .Where(d =>
                (d.LoaiDanhGia == "CUA_HANG" && d.MaCuaHang == maCuaHang) ||
                (baoGomMon && d.LoaiDanhGia == "MON_AN" &&
                 d.MaMonAnNavigation != null &&
                 d.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang == maCuaHang));

        var ds = await query
            .OrderByDescending(d => d.NgayDanhGia)
            .ThenByDescending(d => d.MaDanhGia)
            .Take(100)
            .Select(d => new
            {
                maDanhGia = d.MaDanhGia,
                loaiDanhGia = d.LoaiDanhGia,
                maDonHang = d.MaDonHang,
                maMonAn = d.MaMonAn,
                tenMonAn = d.MaMonAnNavigation == null ? null : d.MaMonAnNavigation.TenMonAn,
                maCuaHang = d.MaCuaHang,
                tenNguoiDanhGia = d.MaNguoiDanhGiaNavigation.HoTen,
                anhNguoiDanhGia = d.MaNguoiDanhGiaNavigation.AnhDaiDien,
                vaiTroNguoiDanhGia = d.MaNguoiDanhGiaNavigation.MaVaiTroNavigation.TenVaiTro,
                soSao = (int)d.SoSao,
                noiDung = d.NoiDung,
                phanHoiCuaQuan = d.PhanHoiCuaQuan,
                ngayDanhGia = d.NgayDanhGia,
                ngayPhanHoi = d.NgayPhanHoi
            })
            .ToListAsync();

        var diemTb = ds.Count == 0
            ? 0.0
            : Math.Round(ds.Average(x => x.soSao), 1);

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                diemTrungBinh = diemTb,
                tongDanhGia = ds.Count,
                danhSach = ds
            }
        });
    }

    // 2. Cong khai: Xem danh gia cua mot mon an
    [HttpGet("mon-an/{maMonAn:long}")]
    public async Task<IActionResult> DanhGiaMonAn(long maMonAn)
    {
        if (maMonAn <= 0)
            return BadRequest(new { thanhCong = false, thongBao = "Mã món ăn không hợp lệ." });

        var ds = await _db.DanhGia.AsNoTracking()
            .Where(d => d.LoaiDanhGia == "MON_AN" && d.MaMonAn == maMonAn)
            .OrderByDescending(d => d.NgayDanhGia)
            .ThenByDescending(d => d.MaDanhGia)
            .Take(100)
            .Select(d => new
            {
                maDanhGia = d.MaDanhGia,
                loaiDanhGia = d.LoaiDanhGia,
                maDonHang = d.MaDonHang,
                maMonAn = d.MaMonAn,
                tenNguoiDanhGia = d.MaNguoiDanhGiaNavigation.HoTen,
                anhNguoiDanhGia = d.MaNguoiDanhGiaNavigation.AnhDaiDien,
                soSao = (int)d.SoSao,
                noiDung = d.NoiDung,
                phanHoiCuaQuan = d.PhanHoiCuaQuan,
                ngayDanhGia = d.NgayDanhGia,
                ngayPhanHoi = d.NgayPhanHoi
            })
            .ToListAsync();

        var diemTb = ds.Count == 0
            ? 0.0
            : Math.Round(ds.Average(x => x.soSao), 1);

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                diemTrungBinh = diemTb,
                tongDanhGia = ds.Count,
                danhSach = ds
            }
        });
    }

    // 3. Khach hang / Shipper xem cac muc da danh gia trong mot don hang
    [HttpGet("don-hang/{maDonHang:long}")]
    [Authorize(Roles = "KHACH_HANG,SHIPPER")]
    public async Task<IActionResult> TrangThaiDanhGiaDon(long maDonHang)
    {
        var uid = NguoiDungId();
        var vaiTro = VaiTroHienTai();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var don = await _db.DonHangs.AsNoTracking()
            .Include(d => d.MaCuaHangNavigation).ThenInclude(c => c.MaChuCuaHangNavigation)
            .Include(d => d.GiaoHang)
                .ThenInclude(g => g!.MaShipperNavigation)
            .Include(d => d.ChiTietDonHangs)
            .FirstOrDefaultAsync(d => d.MaDonHang == maDonHang);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng." });

        bool hopLe = (vaiTro == "KHACH_HANG" && don.MaKhachHang == uid.Value) ||
                     (vaiTro == "SHIPPER" && don.GiaoHang != null && don.GiaoHang.MaShipper == uid.Value);

        if (!hopLe)
            return Forbid();

        var daDanhGia = await _db.DanhGia.AsNoTracking()
            .Where(d => d.MaDonHang == maDonHang && d.MaNguoiDanhGia == uid.Value)
            .Select(d => new
            {
                maDanhGia = d.MaDanhGia,
                loaiDanhGia = d.LoaiDanhGia,
                maMonAn = d.MaMonAn,
                maCuaHang = d.MaCuaHang,
                maShipper = d.MaShipper,
                soSao = (int)d.SoSao,
                noiDung = d.NoiDung,
                phanHoiCuaQuan = d.PhanHoiCuaQuan,
                ngayDanhGia = d.NgayDanhGia
            })
            .ToListAsync();

        var monTrongDon = don.ChiTietDonHangs
            .GroupBy(c => c.MaMonAn)
            .Select(g => new
            {
                maMonAn = g.Key,
                tenMonAn = g.First().TenMonKhiDat
            })
            .ToList();

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maDonHang = don.MaDonHang,
                trangThai = don.TrangThai,
                coTheDanhGia = don.TrangThai == "HOAN_THANH",
                maCuaHang = don.MaCuaHang,
                tenCuaHang = don.MaCuaHangNavigation.TenCuaHang,
                hinhAnhCuaHang = don.MaCuaHangNavigation.HinhAnh ?? don.MaCuaHangNavigation.MaChuCuaHangNavigation?.AnhDaiDien,
                maShipper = don.GiaoHang?.MaShipper,
                tenShipper = don.GiaoHang?.MaShipperNavigation.HoTen,
                anhDaiDienShipper = don.GiaoHang?.MaShipperNavigation.AnhDaiDien,
                monAn = monTrongDon,
                daDanhGia
            }
        });
    }

    // 4. Khach hang danh gia MON_AN / CUA_HANG / SHIPPER; Shipper danh gia CUA_HANG
    [HttpPost]
    [Authorize(Roles = "KHACH_HANG,SHIPPER")]
    public async Task<IActionResult> TaoDanhGia([FromBody] TaoDanhGiaYeuCau request)
    {
        var uid = NguoiDungId();
        var vaiTro = VaiTroHienTai();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        if (request.MaDonHang <= 0 || request.SoSao is < 1 or > 5)
            return BadRequest(new { thanhCong = false, thongBao = "Đơn hàng hoặc số sao (1-5) không hợp lệ." });

        var loai = (request.LoaiDanhGia ?? string.Empty).Trim().ToUpperInvariant();
        var noiDung = string.IsNullOrWhiteSpace(request.NoiDung) ? null : request.NoiDung.Trim();
        if (noiDung?.Length > 1000)
            return BadRequest(new { thanhCong = false, thongBao = "Nội dung đánh giá tối đa 1000 ký tự." });

        var don = await _db.DonHangs.AsNoTracking()
            .Include(d => d.GiaoHang)
            .Include(d => d.ChiTietDonHangs)
            .FirstOrDefaultAsync(d => d.MaDonHang == request.MaDonHang);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng." });

        if (don.TrangThai != "HOAN_THANH")
            return Conflict(new { thanhCong = false, thongBao = "Chỉ được đánh giá sau khi đơn hàng đã hoàn thành." });

        long? maMonAn = null;
        long? maCuaHang = null;
        long? maShipper = null;

        if (vaiTro == "KHACH_HANG")
        {
            if (don.MaKhachHang != uid.Value)
                return Forbid();

            switch (loai)
            {
                case "CUA_HANG":
                    maCuaHang = don.MaCuaHang;
                    break;
                case "MON_AN":
                    if (!request.MaMonAn.HasValue ||
                        !don.ChiTietDonHangs.Any(c => c.MaMonAn == request.MaMonAn.Value))
                    {
                        return BadRequest(new { thanhCong = false, thongBao = "Món ăn không thuộc đơn hàng này." });
                    }
                    maMonAn = request.MaMonAn.Value;
                    break;
                case "SHIPPER":
                    if (don.GiaoHang == null)
                        return BadRequest(new { thanhCong = false, thongBao = "Đơn hàng chưa có thông tin shipper." });
                    maShipper = don.GiaoHang.MaShipper;
                    break;
                default:
                    return BadRequest(new { thanhCong = false, thongBao = "Loại đánh giá phải là MON_AN, CUA_HANG hoặc SHIPPER." });
            }
        }
        else if (vaiTro == "SHIPPER")
        {
            if (don.GiaoHang == null || don.GiaoHang.MaShipper != uid.Value)
                return Forbid();
            if (loai != "CUA_HANG")
                return BadRequest(new { thanhCong = false, thongBao = "Shipper chỉ đánh giá thái độ cửa hàng (CUA_HANG)." });
            maCuaHang = don.MaCuaHang;
        }
        else
        {
            return Forbid();
        }

        bool daTonTai = await _db.DanhGia.AnyAsync(d =>
            d.MaNguoiDanhGia == uid.Value &&
            d.MaDonHang == don.MaDonHang &&
            d.LoaiDanhGia == loai &&
            d.MaMonAn == maMonAn &&
            d.MaCuaHang == maCuaHang &&
            d.MaShipper == maShipper);

        if (daTonTai)
            return Conflict(new { thanhCong = false, thongBao = "Bạn đã đánh giá mục này cho đơn hàng này rồi." });

        var entity = new DanhGium
        {
            MaNguoiDanhGia = uid.Value,
            MaDonHang = don.MaDonHang,
            LoaiDanhGia = loai,
            MaMonAn = maMonAn,
            MaCuaHang = maCuaHang,
            MaShipper = maShipper,
            SoSao = (byte)request.SoSao,
            NoiDung = noiDung,
            NgayDanhGia = DateTime.Now
        };

        try
        {
            _db.DanhGia.Add(entity);
            await _db.SaveChangesAsync();
        }
        catch (DbUpdateException)
        {
            return Conflict(new { thanhCong = false, thongBao = "Không thể lưu đánh giá. Có thể bạn đã đánh giá mục này trước đó." });
        }

        return StatusCode(201, new
        {
            thanhCong = true,
            thongBao = "Gửi đánh giá thành công.",
            duLieu = new
            {
                maDanhGia = entity.MaDanhGia,
                loaiDanhGia = entity.LoaiDanhGia,
                soSao = (int)entity.SoSao,
                noiDung = entity.NoiDung,
                ngayDanhGia = entity.NgayDanhGia
            }
        });
    }

    // 5. Chu cua hang xem tat ca danh gia cua quan va mon an cua minh
    [HttpGet("chu-cua-hang")]
    [Authorize(Roles = "CHU_CUA_HANG")]
    public async Task<IActionResult> DanhGiaCuaQuanToi([FromQuery] long? maCuaHang)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var dsMaQuan = await _db.CuaHangs.AsNoTracking()
            .Where(c => c.MaChuCuaHang == uid.Value && (!maCuaHang.HasValue || c.MaCuaHang == maCuaHang.Value))
            .Select(c => c.MaCuaHang)
            .ToListAsync();

        if (dsMaQuan.Count == 0)
            return Ok(new { thanhCong = true, duLieu = new List<object>() });

        var ds = await _db.DanhGia.AsNoTracking()
            .Where(d =>
                (d.LoaiDanhGia == "CUA_HANG" && d.MaCuaHang.HasValue && dsMaQuan.Contains(d.MaCuaHang.Value)) ||
                (d.LoaiDanhGia == "MON_AN" && d.MaMonAnNavigation != null &&
                 d.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang.HasValue &&
                 dsMaQuan.Contains(d.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang.Value)))
            .OrderByDescending(d => d.NgayDanhGia)
            .ThenByDescending(d => d.MaDanhGia)
            .Take(100)
            .Select(d => new
            {
                maDanhGia = d.MaDanhGia,
                loaiDanhGia = d.LoaiDanhGia,
                maDonHang = d.MaDonHang,
                maMonAn = d.MaMonAn,
                tenMonAn = d.MaMonAnNavigation == null ? null : d.MaMonAnNavigation.TenMonAn,
                maCuaHang = d.MaCuaHang ?? (d.MaMonAnNavigation == null ? null : d.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang),
                tenNguoiDanhGia = d.MaNguoiDanhGiaNavigation.HoTen,
                anhNguoiDanhGia = d.MaNguoiDanhGiaNavigation.AnhDaiDien,
                vaiTroNguoiDanhGia = d.MaNguoiDanhGiaNavigation.MaVaiTroNavigation.TenVaiTro,
                soSao = (int)d.SoSao,
                noiDung = d.NoiDung,
                phanHoiCuaQuan = d.PhanHoiCuaQuan,
                ngayDanhGia = d.NgayDanhGia,
                ngayPhanHoi = d.NgayPhanHoi
            })
            .ToListAsync();

        return Ok(new { thanhCong = true, duLieu = ds });
    }

    // 6. Chu cua hang phan hoi danh gia (CUA_HANG hoac MON_AN thuoc quan minh)
    [HttpPut("{maDanhGia:long}/phan-hoi")]
    [Authorize(Roles = "CHU_CUA_HANG")]
    public async Task<IActionResult> PhanHoi(long maDanhGia, [FromBody] PhanHoiDanhGiaYeuCau request)
    {
        var uid = NguoiDungId();
        if (!uid.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không hợp lệ." });

        var phanHoi = request.PhanHoi?.Trim();
        if (string.IsNullOrWhiteSpace(phanHoi) || phanHoi.Length > 1000)
            return BadRequest(new { thanhCong = false, thongBao = "Nội dung phản hồi phải từ 1 đến 1000 ký tự." });

        var dg = await _db.DanhGia
            .Include(d => d.MaCuaHangNavigation)
            .Include(d => d.MaMonAnNavigation)
                .ThenInclude(m => m!.MaDanhMucNavigation)
                    .ThenInclude(dm => dm.MaCuaHangNavigation)
            .FirstOrDefaultAsync(d => d.MaDanhGia == maDanhGia);

        if (dg == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đánh giá." });

        if (dg.LoaiDanhGia is not ("CUA_HANG" or "MON_AN"))
            return BadRequest(new { thanhCong = false, thongBao = "Chỉ có thể phản hồi đánh giá cửa hàng hoặc món ăn." });

        var maChuQuan = dg.LoaiDanhGia == "CUA_HANG"
            ? dg.MaCuaHangNavigation?.MaChuCuaHang
            : dg.MaMonAnNavigation?.MaDanhMucNavigation.MaCuaHangNavigation?.MaChuCuaHang;

        if (maChuQuan != uid.Value)
            return Forbid();

        dg.PhanHoiCuaQuan = phanHoi;
        dg.NgayPhanHoi = DateTime.Now;
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã gửi phản hồi đánh giá.",
            duLieu = new
            {
                maDanhGia = dg.MaDanhGia,
                phanHoiCuaQuan = dg.PhanHoiCuaQuan,
                ngayPhanHoi = dg.NgayPhanHoi
            }
        });
    }
}
