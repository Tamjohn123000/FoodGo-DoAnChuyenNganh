using System.Security.Claims;
using DatDoAnAPI.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using DatDoAnAPI.Models;
using DatDoAnAPI.Services;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "QUAN_TRI_VIEN")]
[Route("api/quan-tri-vien")]
public sealed class QuanTriVienController : ControllerBase
{
    public sealed class DuyetHoSoShipperYeuCau
    {
        public string? TrangThai { get; set; }
        public string? LyDoTuChoi { get; set; }
    }
    private readonly DatDoAnDbContext _db;
    private readonly IConfiguration _cauHinh;

    public QuanTriVienController(
        DatDoAnDbContext db,
        IConfiguration cauHinh)
    {
        _db = db;
        _cauHinh = cauHinh;
    }

    [HttpGet("tong-quan")]
    public async Task<IActionResult> TongQuan()
    {
        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        var homNay = DateTime.Today;
        var nguoiDung = await _db.NguoiDungs.CountAsync();
        var cuaHang = await _db.CuaHangs.CountAsync();
        var cuaHangHoatDong = await _db.CuaHangs.CountAsync(x => x.TrangThai == "HOAT_DONG");
        var donHang = await _db.DonHangs.CountAsync();
        var donHomNay = await _db.DonHangs.CountAsync(x => x.NgayDat >= homNay);
        var donDangXuLy = await _db.DonHangs.CountAsync(x =>
            x.TrangThai == "CHO_XAC_NHAN" || x.TrangThai == "DANG_CHUAN_BI" ||
            x.TrangThai == "CHO_SHIPPER" || x.TrangThai == "DANG_GIAO");
        var donHoanThanh = await _db.DonHangs.CountAsync(x => x.TrangThai == "HOAN_THANH");
        var donDaHuy = await _db.DonHangs.CountAsync(x => x.TrangThai == "DA_HUY");
        var doanhThuHoanThanh = await _db.DonHangs
            .Where(x => x.TrangThai == "HOAN_THANH")
            .SumAsync(x => (decimal?)(x.TongThanhToan ?? (x.TongTienMon + x.PhiGiaoHang - x.TienGiamGia))) ?? 0m;
        var baoCao = await _db.BaoCaos.CountAsync();
        var baoCaoMoi = await _db.BaoCaos.CountAsync(x => x.TrangThai == "MOI");
        var choDuyetShipper = await (
            from nd in _db.NguoiDungs.AsNoTracking()
            join hs in _db.HoSoShippers.AsNoTracking()
                on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
            from hs in hsGroup.DefaultIfEmpty()
            where nd.MaVaiTroNavigation.TenVaiTro == "SHIPPER"
                  && ((hs != null && hs.TrangThai == "CHO_DUYET")
                      || (hs == null && nd.TrangThaiDuyet == "CHO_DUYET"))
            select nd.MaNguoiDung
        ).CountAsync();

        var choDuyetCuaHang = await (
            from nd in _db.NguoiDungs.AsNoTracking()
            join hs in _db.HoSoCuaHangs.AsNoTracking()
                on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
            from hs in hsGroup.DefaultIfEmpty()
            where nd.MaVaiTroNavigation.TenVaiTro == "CHU_CUA_HANG"
                  && ((hs != null && hs.TrangThai == "CHO_DUYET")
                      || (hs == null && nd.TrangThaiDuyet == "CHO_DUYET"))
            select nd.MaNguoiDung
        ).CountAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                nguoiDung,
                cuaHang,
                cuaHangHoatDong,
                donHang,
                donHomNay,
                donDangXuLy,
                donHoanThanh,
                donDaHuy,
                doanhThuHoanThanh,
                baoCao,
                baoCaoMoi,
                choDuyetShipper,
                choDuyetCuaHang
            }
        });
    }

    [HttpGet("nguoi-dung")]
    public async Task<IActionResult> NguoiDung(
        [FromQuery] int page = 1,
        [FromQuery] string? tuKhoa = null,
        [FromQuery] string? vaiTro = null)
    {
        if (page < 1 || page > 100000) return BadRequest(new { thanhCong = false, thongBao = "Trang không hợp lệ." });
        const int size = 50;
        var query = _db.NguoiDungs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(vaiTro))
        {
            var vt = vaiTro.Trim().ToUpperInvariant();
            query = query.Where(x => x.MaVaiTroNavigation.TenVaiTro == vt);
        }
        if (!string.IsNullOrWhiteSpace(tuKhoa))
        {
            var q = tuKhoa.Trim();
            query = query.Where(x =>
                x.HoTen.Contains(q) ||
                (x.Email != null && x.Email.Contains(q)) ||
                (x.SoDienThoai != null && x.SoDienThoai.Contains(q)));
        }

        var data = await query
            .OrderByDescending(x => x.MaNguoiDung)
            .Skip((page - 1) * size).Take(size)
            .Select(x => new {
                maNguoiDung = x.MaNguoiDung,
                hoTen = x.HoTen,
                email = x.Email,
                soDienThoai = x.SoDienThoai,
                anhDaiDien = x.AnhDaiDien ?? x.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.HinhAnh).FirstOrDefault(),
                vaiTro = x.MaVaiTroNavigation.TenVaiTro,
                trangThai = x.TrangThai,
                trangThaiDuyet = x.TrangThaiDuyet,
                ngayTao = x.NgayTao
            }).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = data });
    }

    // Danh sách chủ cửa hàng và shipper đang chờ Admin xét duyệt.
    [HttpGet("tai-khoan-cho-duyet")]
    public async Task<IActionResult> TaiKhoanChoDuyet([FromQuery] int page = 1)
    {
        if (page < 1 || page > 100000)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trang không hợp lệ."
            });

        const int size = 50;

        var data = await _db.NguoiDungs
            .AsNoTracking()
            .Where(x =>
                x.TrangThaiDuyet == "CHO_DUYET" &&
                (x.MaVaiTroNavigation.TenVaiTro == "CHU_CUA_HANG" ||
                 x.MaVaiTroNavigation.TenVaiTro == "SHIPPER"))
            .OrderByDescending(x => x.NgayTao)
            .ThenByDescending(x => x.MaNguoiDung)
            .Skip((page - 1) * size)
            .Take(size)
            .Select(x => new
            {
                maNguoiDung = x.MaNguoiDung,
                hoTen = x.HoTen,
                email = x.Email,
                soDienThoai = x.SoDienThoai,
                vaiTro = x.MaVaiTroNavigation.TenVaiTro,
                trangThai = x.TrangThai,
                trangThaiDuyet = x.TrangThaiDuyet,
                ngayTao = x.NgayTao
            })
            .ToListAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = data
        });
    }

    public sealed class DuyetTaiKhoanYeuCau
    {
        public string? TrangThai { get; set; }
    }

    // Admin chỉ được chuyển tài khoản đang chờ sang ĐÃ DUYỆT hoặc TỪ CHỐI.
    [HttpPut("nguoi-dung/{maNguoiDung:long}/duyet")]
    public async Task<IActionResult> DuyetTaiKhoan(
        long maNguoiDung,
        [FromBody] DuyetTaiKhoanYeuCau req)
    {
        if (req.TrangThai is not ("DA_DUYET" or "TU_CHOI"))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trạng thái duyệt chỉ được là DA_DUYET hoặc TU_CHOI."
            });
        }

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (user is null)
        {
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tài khoản."
            });
        }

        var vaiTro = user.MaVaiTroNavigation.TenVaiTro;

        // Tam chan duyet chu cua hang qua API cu.
        if (vaiTro == "CHU_CUA_HANG")
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Cần xét duyệt hồ sơ pháp lý của chủ cửa hàng."
            });
        }
        // Shipper phải được xét duyệt qua hồ sơ riêng.
        if (vaiTro == "SHIPPER")
        {
            return Conflict(new
            {
                thanhCong = false,
                maLoi = "SU_DUNG_API_DUYET_SHIPPER",
                thongBao =
                    "Shipper phải được xét duyệt thông qua hồ sơ và giấy tờ riêng."
            });
        }
        if (vaiTro is not ("CHU_CUA_HANG" or "SHIPPER"))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Chỉ hỗ trợ xét duyệt tài khoản chủ cửa hàng và shipper."
            });
        }

        if (user.TrangThaiDuyet != "CHO_DUYET")
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Tài khoản không còn ở trạng thái CHO_DUYET nên không thể xử lý lại."
            });
        }

        user.TrangThaiDuyet = req.TrangThai;
        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = req.TrangThai == "DA_DUYET"
                ? "Đã phê duyệt tài khoản."
                : "Đã từ chối tài khoản.",
            duLieu = new
            {
                maNguoiDung = user.MaNguoiDung,
                hoTen = user.HoTen,
                vaiTro,
                trangThaiDuyet = user.TrangThaiDuyet
            }
        });
    }

    [HttpGet("cua-hang")]
    public async Task<IActionResult> CuaHang(
        [FromQuery] int page = 1,
        [FromQuery] string? tuKhoa = null)
    {
        if (page < 1 || page > 100000) return BadRequest(new { thanhCong = false, thongBao = "Trang không hợp lệ." });
        const int size = 50;
        var query = _db.CuaHangs.AsNoTracking().AsQueryable();
        if (!string.IsNullOrWhiteSpace(tuKhoa))
        {
            var q = tuKhoa.Trim();
            query = query.Where(x =>
                x.TenCuaHang.Contains(q) ||
                x.DiaChi.Contains(q) ||
                x.MaChuCuaHangNavigation.HoTen.Contains(q));
        }

        var data = await query
            .OrderByDescending(x => x.MaCuaHang)
            .Skip((page - 1) * size).Take(size)
            .Select(x => new {
                maCuaHang = x.MaCuaHang,
                tenCuaHang = x.TenCuaHang,
                diaChi = x.DiaChi,
                soDienThoai = x.SoDienThoai,
                hinhAnh = x.HinhAnh ?? x.MaChuCuaHangNavigation.AnhDaiDien,
                trangThai = x.TrangThai,
                maChuCuaHang = x.MaChuCuaHang,
                tenChu = x.MaChuCuaHangNavigation.HoTen,
                anhChu = x.MaChuCuaHangNavigation.AnhDaiDien ?? x.HinhAnh
            }).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = data });
    }

    [HttpGet("don-hang")]
    public async Task<IActionResult> DonHang(
        [FromQuery] int page = 1,
        [FromQuery] string? maDon = null,
        [FromQuery] string? tuKhoa = null,
        [FromQuery] string? trangThai = null)
    {
        if (page < 1 || page > 100000) return BadRequest(new { thanhCong = false, thongBao = "Trang không hợp lệ." });
        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        const int size = 50;
        var query = _db.DonHangs.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(trangThai))
        {
            var st = trangThai.Trim().ToUpperInvariant();
            query = query.Where(x => x.TrangThai == st);
        }

        var keyword = (maDon ?? tuKhoa)?.Trim();
        if (!string.IsNullOrWhiteSpace(keyword))
        {
            var khongDauThang = keyword.StartsWith('#') ? keyword[1..].Trim() : keyword;
            bool laSo = long.TryParse(khongDauThang, out var soDon) && soDon > 0;

            query = query.Where(x =>
                (x.MaDonHienThi != null && x.MaDonHienThi.Contains(keyword)) ||
                (laSo && x.MaDonHang == soDon) ||
                x.TenNguoiNhan.Contains(keyword) ||
                x.SoDienThoaiNhan.Contains(keyword) ||
                x.MaCuaHangNavigation.TenCuaHang.Contains(keyword));
        }

        var tongSo = await query.CountAsync();
        var raw = await query
            .OrderByDescending(x => x.NgayDat)
            .ThenByDescending(x => x.MaDonHang)
            .Skip((page - 1) * size).Take(size)
            .Select(x => new
            {
                x.MaDonHang,
                x.MaDonHienThi,
                x.MaCuaHang,
                TenCuaHang = x.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = x.MaCuaHangNavigation.HinhAnh ?? x.MaCuaHangNavigation.MaChuCuaHangNavigation.AnhDaiDien,
                AnhDaiDienKhachHang = x.MaKhachHangNavigation.AnhDaiDien,
                x.TenNguoiNhan,
                x.SoDienThoaiNhan,
                x.DiaChiGiao,
                TenShipper = x.GiaoHang == null ? null : x.GiaoHang.MaShipperNavigation.HoTen,
                AnhDaiDienShipper = x.GiaoHang == null ? null : x.GiaoHang.MaShipperNavigation.AnhDaiDien,
                TrangThaiGiao = x.GiaoHang == null ? null : x.GiaoHang.TrangThai,
                PhuongThucThanhToan = x.ThanhToan == null ? "COD" : x.ThanhToan.PhuongThuc,
                TrangThaiThanhToan = x.ThanhToan == null ? null : x.ThanhToan.TrangThai,
                x.TongTienMon,
                x.PhiGiaoHang,
                x.TienGiamGia,
                TongThanhToan = x.TongThanhToan ?? (x.TongTienMon + x.PhiGiaoHang - x.TienGiamGia),
                x.TrangThai,
                x.LyDoHuy,
                x.NgayDat,
                SoMon = x.ChiTietDonHangs.Sum(c => (int?)c.SoLuong) ?? 0
            })
            .ToListAsync();

        var data = raw.Select(x => new
        {
            maDonHang = x.MaDonHang,
            maDonHienThi = MaDonHangHelper.DinhDang(x.MaDonHienThi, x.MaDonHang),
            maCuaHang = x.MaCuaHang,
            tenCuaHang = x.TenCuaHang,
            hinhAnhCuaHang = x.HinhAnhCuaHang,
            anhDaiDienKhachHang = x.AnhDaiDienKhachHang,
            tenNguoiNhan = x.TenNguoiNhan,
            soDienThoaiNhan = x.SoDienThoaiNhan,
            diaChiGiao = x.DiaChiGiao,
            tenShipper = x.TenShipper,
            anhDaiDienShipper = x.AnhDaiDienShipper,
            trangThaiGiao = x.TrangThaiGiao,
            phuongThucThanhToan = x.PhuongThucThanhToan,
            trangThaiThanhToan = x.TrangThaiThanhToan,
            tongTienMon = x.TongTienMon,
            phiGiaoHang = x.PhiGiaoHang,
            tienGiamGia = x.TienGiamGia,
            tongThanhToan = x.TongThanhToan,
            trangThai = x.TrangThai,
            lyDoHuy = x.LyDoHuy,
            ngayDat = x.NgayDat,
            soMon = x.SoMon
        }).ToList();

        return Ok(new { thanhCong = true, tongSo, duLieu = data });
    }

    [HttpGet("don-hang/{maDonHang:long}")]
    public async Task<IActionResult> ChiTietDonHang(long maDonHang)
    {
        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        var don = await _db.DonHangs.AsNoTracking()
            .Include(d => d.MaCuaHangNavigation).ThenInclude(c => c.MaChuCuaHangNavigation)
            .Include(d => d.MaKhachHangNavigation)
            .Include(d => d.GiaoHang).ThenInclude(g => g!.MaShipperNavigation)
            .Include(d => d.ChiTietDonHangs).ThenInclude(c => c.ToppingDaChon)
            .Include(d => d.ThanhToan)
            .FirstOrDefaultAsync(d => d.MaDonHang == maDonHang);

        if (don is null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng." });

        return Ok(new
        {
            thanhCong = true,
            duLieu = new
            {
                maDonHang = don.MaDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(don.MaDonHienThi, don.MaDonHang),
                maCuaHang = don.MaCuaHang,
                tenCuaHang = don.MaCuaHangNavigation.TenCuaHang,
                hinhAnhCuaHang = don.MaCuaHangNavigation.HinhAnh ?? don.MaCuaHangNavigation.MaChuCuaHangNavigation?.AnhDaiDien,
                diaChiCuaHang = don.MaCuaHangNavigation.DiaChi,
                soDienThoaiCuaHang = don.MaCuaHangNavigation.SoDienThoai,
                tenKhachHang = don.MaKhachHangNavigation.HoTen,
                anhDaiDienKhachHang = don.MaKhachHangNavigation.AnhDaiDien,
                tenNguoiNhan = don.TenNguoiNhan,
                soDienThoaiNhan = don.SoDienThoaiNhan,
                diaChiGiao = don.DiaChiGiao,
                tenShipper = don.GiaoHang?.MaShipperNavigation.HoTen,
                anhDaiDienShipper = don.GiaoHang?.MaShipperNavigation.AnhDaiDien,
                soDienThoaiShipper = don.GiaoHang?.MaShipperNavigation.SoDienThoai,
                trangThaiGiao = don.GiaoHang?.TrangThai,
                ghiChu = don.GhiChu,
                lyDoHuy = don.LyDoHuy,
                ngayDat = don.NgayDat,
                trangThai = don.TrangThai,
                tongTienMon = don.TongTienMon,
                phiGiaoHang = don.PhiGiaoHang,
                tienGiamGia = don.TienGiamGia,
                maCode = don.MaCodeKhiDat,
                tongThanhToan = don.TongThanhToan ?? (don.TongTienMon + don.PhiGiaoHang - don.TienGiamGia),
                phuongThucThanhToan = don.ThanhToan == null ? "COD" : don.ThanhToan.PhuongThuc,
                trangThaiThanhToan = don.ThanhToan == null ? null : don.ThanhToan.TrangThai,
                chiTiet = don.ChiTietDonHangs.OrderBy(c => c.MaChiTietDon).Select(c => new
                {
                    maMonAn = c.MaMonAn,
                    tenMonAn = c.TenMonKhiDat,
                    soLuong = c.SoLuong,
                    donGia = c.DonGia,
                    thanhTien = c.ThanhTien,
                    tenKhauPhan = c.TenKhauPhanKhiDat,
                    topping = c.ToppingDaChon.Select(t => new
                    {
                        t.MaTopping,
                        tenTopping = t.TenToppingKhiDat,
                        giaThem = t.GiaThemKhiDat,
                        t.SoLuong
                    }),
                    ghiChu = c.GhiChu
                })
            }
        });
    }

    [HttpGet("bao-cao")]
    public async Task<IActionResult> BaoCao([FromQuery] int page = 1)
    {
        if (page < 1 || page > 100000) return BadRequest(new { thanhCong = false, thongBao = "Trang không hợp lệ." });
        const int size = 50;
        var data = await _db.BaoCaos.AsNoTracking()
            .OrderByDescending(x => x.MaBaoCao)
            .Skip((page - 1) * size).Take(size)
            .Select(x => new {
                maBaoCao = x.MaBaoCao,
                tieuDe = x.TieuDe,
                noiDung = x.NoiDung,
                loaiBaoCao = x.LoaiBaoCao,
                trangThai = x.TrangThai,
                ngayTao = x.NgayTao,
                maNguoiBaoCao = x.MaNguoiBaoCao,
                tenNguoiBaoCao = x.MaNguoiBaoCaoNavigation.HoTen,
                anhNguoiBaoCao = x.MaNguoiBaoCaoNavigation.AnhDaiDien ?? x.MaNguoiBaoCaoNavigation.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.HinhAnh).FirstOrDefault(),
                noiDungXuLy = x.NoiDungXuLy
            }).ToListAsync();
        return Ok(new { thanhCong = true, duLieu = data });
    }

    public sealed class DoiTrangThaiYeuCau
    {
        public string? TrangThai { get; set; }
    }

    public sealed class XuLyBaoCaoYeuCau
    {
        public string? TrangThai { get; set; }
        public string? NoiDungXuLy { get; set; }
    }

    // Không cho quản trị viên tự khóa tài khoản đang sử dụng.
    [HttpPut("nguoi-dung/{maNguoiDung:long}/trang-thai")]
    public async Task<IActionResult> TrangThaiNguoiDung(long maNguoiDung, [FromBody] DoiTrangThaiYeuCau req)
    {
        if (req.TrangThai is not ("HOAT_DONG" or "TAM_KHOA"))
            return BadRequest(new { thanhCong = false, thongBao = "Trạng thái tài khoản không hợp lệ." });

        var sub = User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (!long.TryParse(sub, out var adminId))
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được quản trị viên." });
        if (maNguoiDung == adminId)
            return BadRequest(new { thanhCong = false, thongBao = "Không thể tự khóa hoặc thay đổi tài khoản của mình." });

        var user = await _db.NguoiDungs.Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);
        if (user is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy tài khoản." });
        if (user.MaVaiTroNavigation.TenVaiTro == "QUAN_TRI_VIEN")
            return BadRequest(new { thanhCong = false, thongBao = "Không hỗ trợ khóa tài khoản quản trị viên khác từ giao diện này." });
        if (user.TrangThai == "DA_KHOA")
            return BadRequest(new { thanhCong = false, thongBao = "Tài khoản đã khóa vĩnh viễn; không được thay đổi bằng thao tác tạm khóa." });
        if (user.TrangThai == req.TrangThai)
            return Ok(new { thanhCong = true, duLieu = new { user.MaNguoiDung, user.TrangThai } });

        // Đang xử lý đơn: không khóa chủ cửa hàng / shipper để tránh kẹt đơn.
        if (req.TrangThai == "TAM_KHOA")
        {
            bool dangXuLy = await _db.DonHangs.AnyAsync(d =>
                (d.MaKhachHang == maNguoiDung || d.MaCuaHangNavigation.MaChuCuaHang == maNguoiDung) &&
                (d.TrangThai == "CHO_XAC_NHAN" || d.TrangThai == "DANG_CHUAN_BI" ||
                 d.TrangThai == "CHO_SHIPPER" || d.TrangThai == "DANG_GIAO"));
            dangXuLy = dangXuLy || await _db.GiaoHangs.AnyAsync(g =>
                g.MaShipper == maNguoiDung &&
                (g.TrangThai == "DA_PHAN_CONG" || g.TrangThai == "DA_NHAN" || g.TrangThai == "DA_LAY_MON"));
            if (dangXuLy)
                return Conflict(new { thanhCong = false, thongBao = "Tài khoản còn đơn đang xử lý, không thể tạm khóa." });
        }
        user.TrangThai = req.TrangThai;
        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, duLieu = new { user.MaNguoiDung, user.TrangThai } });
    }

    [HttpPut("cua-hang/{maCuaHang:long}/trang-thai")]
    public async Task<IActionResult> TrangThaiCuaHang(long maCuaHang, [FromBody] DoiTrangThaiYeuCau req)
    {
        if (req.TrangThai is not ("HOAT_DONG" or "TAM_NGUNG"))
            return BadRequest(new { thanhCong = false, thongBao = "Trạng thái cửa hàng không hợp lệ." });
        var store = await _db.CuaHangs.FirstOrDefaultAsync(x => x.MaCuaHang == maCuaHang);
        if (store is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy cửa hàng." });
        if (store.TrangThai == "BI_KHOA")
            return BadRequest(new { thanhCong = false, thongBao = "Không thể mở cửa hàng bị khóa bằng thao tác tạm ngừng." });
        if (req.TrangThai == "TAM_NGUNG" && await _db.DonHangs.AnyAsync(d =>
            d.MaCuaHang == maCuaHang && (d.TrangThai == "CHO_XAC_NHAN" ||
            d.TrangThai == "DANG_CHUAN_BI" || d.TrangThai == "CHO_SHIPPER" || d.TrangThai == "DANG_GIAO")))
            return Conflict(new { thanhCong = false, thongBao = "Cửa hàng còn đơn chưa hoàn tất, không thể tạm ngừng." });
        store.TrangThai = req.TrangThai;
        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, duLieu = new { store.MaCuaHang, store.TrangThai } });
    }

    [HttpPut("bao-cao/{maBaoCao:long}/xu-ly")]
    public async Task<IActionResult> XuLyBaoCao(long maBaoCao, [FromBody] XuLyBaoCaoYeuCau req)
    {
        if (req.TrangThai is not ("DANG_XU_LY" or "DA_GIAI_QUYET" or "TU_CHOI"))
            return BadRequest(new { thanhCong = false, thongBao = "Trạng thái báo cáo không hợp lệ." });
        var noiDung = req.NoiDungXuLy?.Trim();
        if ((req.TrangThai is "DA_GIAI_QUYET" or "TU_CHOI") && string.IsNullOrWhiteSpace(noiDung))
            return BadRequest(new { thanhCong = false, thongBao = "Phải nhập nội dung xử lý trước khi kết thúc báo cáo." });
        if (noiDung?.Length > 2000)
            return BadRequest(new { thanhCong = false, thongBao = "Nội dung xử lý tối đa 2000 ký tự." });
        var sub = User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (!long.TryParse(sub, out var adminId))
            return Unauthorized(new { thanhCong = false, thongBao = "Không xác định được quản trị viên." });
        var report = await _db.BaoCaos.FirstOrDefaultAsync(x => x.MaBaoCao == maBaoCao);
        if (report is null) return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy báo cáo." });
        if (report.TrangThai is "DA_GIAI_QUYET" or "TU_CHOI")
            return Conflict(new { thanhCong = false, thongBao = "Báo cáo đã kết thúc, không thể thay đổi từ giao diện này." });
        report.TrangThai = req.TrangThai;
        report.MaQuanTriXuLy = adminId;
        report.NoiDungXuLy = noiDung;
        report.NgayXuLy = req.TrangThai is "DA_GIAI_QUYET" or "TU_CHOI" ? DateTime.Now : null;
        await _db.SaveChangesAsync();
        return Ok(new { thanhCong = true, duLieu = new { report.MaBaoCao, report.TrangThai, report.NoiDungXuLy } });
    }
    [HttpGet("shipper/cho-duyet")]
    public async Task<IActionResult> DanhSachShipperChoDuyet(
        [FromQuery] int page = 1,
        [FromQuery] string? trangThai = "CHO_DUYET")
    {
        if (page < 1)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trang không hợp lệ."
            });

        const int size = 20;
        var st = string.IsNullOrWhiteSpace(trangThai)
            ? "CHO_DUYET"
            : trangThai.Trim().ToUpperInvariant();

        var query = from nd in _db.NguoiDungs.AsNoTracking()
                    join hs in _db.HoSoShippers.AsNoTracking()
                        on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
                    from hs in hsGroup.DefaultIfEmpty()
                    where nd.MaVaiTroNavigation.TenVaiTro == "SHIPPER"
                          && (st == "TAT_CA"
                              || (hs != null && hs.TrangThai == st)
                              || (hs == null && nd.TrangThaiDuyet == st))
                    orderby (hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop) descending,
                            nd.MaNguoiDung descending
                    select new
                    {
                        maHoSo = hs == null ? (long?)null : (long?)hs.MaHoSo,
                        coHoSo = hs != null,
                        maNguoiDung = nd.MaNguoiDung,
                        hoTen = nd.HoTen,
                        email = nd.Email,
                        soDienThoai = nd.SoDienThoai,
                        anhDaiDien = nd.AnhDaiDien,
                        ngayNop = hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop,
                        ngayDuyet = hs == null ? (DateTime?)null : hs.NgayDuyet,
                        lyDoTuChoi = hs == null ? null : hs.LyDoTuChoi,
                        trangThai = hs == null ? nd.TrangThaiDuyet : hs.TrangThai
                    };

        var tongSo = await query.CountAsync();

        var data = await query
            .Skip((page - 1) * size)
            .Take(size)
            .ToListAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = data,
            phanTrang = new
            {
                page,
                pageSize = size,
                tongSo
            }
        });
    }
    [HttpGet("shipper/{maNguoiDung:long}")]
    public async Task<IActionResult> ChiTietHoSoShipper(
        long maNguoiDung)
    {
        var data = await (
            from nd in _db.NguoiDungs.AsNoTracking()
            join hs in _db.HoSoShippers.AsNoTracking()
                on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
            from hs in hsGroup.DefaultIfEmpty()
            where nd.MaNguoiDung == maNguoiDung
                  && nd.MaVaiTroNavigation.TenVaiTro == "SHIPPER"
            select new
            {
                maHoSo = hs == null ? (long?)null : (long?)hs.MaHoSo,
                coHoSo = hs != null,
                maNguoiDung = nd.MaNguoiDung,
                hoTen = nd.HoTen,
                email = nd.Email,
                soDienThoai = nd.SoDienThoai,
                anhDaiDien = nd.AnhDaiDien,
                trangThai = hs == null ? nd.TrangThaiDuyet : hs.TrangThai,
                ngayNop = hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop,
                ngayDuyet = hs == null ? (DateTime?)null : hs.NgayDuyet,
                maNguoiDuyet = hs == null ? (long?)null : hs.MaNguoiDuyet,
                lyDoTuChoi = hs == null ? null : hs.LyDoTuChoi,

                coCCCDMatTruoc = hs != null && !string.IsNullOrEmpty(hs.CCCDMatTruoc),
                coCCCDMatSau = hs != null && !string.IsNullOrEmpty(hs.CCCDMatSau),
                coGiayPhepLaiXe = hs != null && !string.IsNullOrEmpty(hs.GiayPhepLaiXe),
                coGiayDangKyXe = hs != null && !string.IsNullOrEmpty(hs.GiayDangKyXe)
            })
            .FirstOrDefaultAsync();

        if (data == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy hồ sơ Shipper."
            });

        return Ok(new
        {
            thanhCong = true,
            duLieu = data
        });
    }

    [HttpGet("shipper/{maNguoiDung:long}/giay-to/{loai}")]
    public async Task<IActionResult> XemGiayToShipper(
        long maNguoiDung,
        string loai)
    {
        var hoSo = await _db.HoSoShippers
            .AsNoTracking()
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (hoSo == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy hồ sơ Shipper."
            });

        string? tenFile = loai switch
        {
            "cccd-mat-truoc" => hoSo.CCCDMatTruoc,
            "cccd-mat-sau" => hoSo.CCCDMatSau,
            "giay-phep-lai-xe" => hoSo.GiayPhepLaiXe,
            "giay-dang-ky-xe" => hoSo.GiayDangKyXe,
            _ => null
        };

        if (string.IsNullOrWhiteSpace(tenFile))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Loại giấy tờ không hợp lệ hoặc chưa nộp."
            });

        string thuMucShipper = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruHoSo:ThuMucShipper"],
            Path.Combine("App_Data", "ho-so-shipper"));

        string? duongDan = LuuTruHoSoService.LayDuongDanFile(thuMucShipper, tenFile);
        if (duongDan == null || !System.IO.File.Exists(duongDan))
        {
            string thuMucDuPhong = LuuTruHoSoService.ChuanHoaThuMuc(
                _cauHinh["LuuTruHoSo:ThuMuc"],
                Path.Combine("App_Data", "ho-so-cua-hang"));
            duongDan = LuuTruHoSoService.LayDuongDanFile(thuMucDuPhong, tenFile);
        }

        if (duongDan == null || !System.IO.File.Exists(duongDan))
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tệp giấy tờ."
            });

        string mime = Path.GetExtension(duongDan).ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => "image/jpeg",
            ".png" => "image/png",
            ".webp" => "image/webp",
            ".pdf" => "application/pdf",
            _ => "application/octet-stream"
        };

        return PhysicalFile(duongDan, mime, enableRangeProcessing: true);
    }
    [HttpPut("shipper/{maNguoiDung:long}/duyet")]
    public async Task<IActionResult> DuyetHoSoShipper(
        long maNguoiDung,
        [FromBody] DuyetHoSoShipperYeuCau req)
    {
        if (req.TrangThai is not ("DA_DUYET" or "TU_CHOI"))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trạng thái chỉ được DA_DUYET hoặc TU_CHOI."
            });

        string? lyDo = req.LyDoTuChoi?.Trim();

        if (req.TrangThai == "TU_CHOI" &&
            string.IsNullOrWhiteSpace(lyDo))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng nhập lý do từ chối."
            });

        if (lyDo?.Length > 1000)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Lý do tối đa 1000 ký tự."
            });

        var sub = User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (!long.TryParse(sub, out var adminId))
            return Unauthorized();

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (user == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tài khoản Shipper."
            });

        if (user.MaVaiTroNavigation.TenVaiTro != "SHIPPER")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Tài khoản không phải Shipper."
            });

        var hoSo = await _db.HoSoShippers
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (hoSo != null && hoSo.TrangThai != "CHO_DUYET")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Hồ sơ đã được xử lý trước đó."
            });

        if (user.TrangThaiDuyet != "CHO_DUYET")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Tài khoản không còn ở trạng thái chờ duyệt."
            });

        await using var tx =
            await _db.Database.BeginTransactionAsync();

        try
        {
            var now = DateTime.Now;

            if (hoSo != null)
            {
                hoSo.TrangThai = req.TrangThai;
                hoSo.NgayDuyet = now;
                hoSo.MaNguoiDuyet = adminId;
                hoSo.LyDoTuChoi =
                    req.TrangThai == "TU_CHOI" ? lyDo : null;
            }

            user.TrangThaiDuyet = req.TrangThai;
            user.TrangThai =
                req.TrangThai == "DA_DUYET"
                    ? "HOAT_DONG"
                    : "TU_CHOI";

            await _db.SaveChangesAsync();
            await tx.CommitAsync();

            return Ok(new
            {
                thanhCong = true,
                thongBao = req.TrangThai == "DA_DUYET"
                    ? "Đã phê duyệt tài khoản Shipper."
                    : "Đã từ chối hồ sơ Shipper.",
                duLieu = new
                {
                    maNguoiDung,
                    trangThai = req.TrangThai,
                    trangThaiDuyet = user.TrangThaiDuyet,
                    ngayDuyet = now,
                    maNguoiDuyet = adminId,
                    lyDoTuChoi = req.TrangThai == "TU_CHOI" ? lyDo : null
                }
            });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    // ==========================================
    // ADMIN - XET DUYET HO SO CHU CUA HANG
    // ==========================================

    // 1. DANH SACH HO SO CHO DUYET
    [HttpGet("cua-hang/cho-duyet")]
    public async Task<IActionResult> DanhSachHoSoCuaHangChoDuyet(
        [FromQuery] int page = 1,
        [FromQuery] string? trangThai = "CHO_DUYET")
    {
        if (page < 1)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trang không hợp lệ."
            });

        const int size = 20;
        var st = string.IsNullOrWhiteSpace(trangThai)
            ? "CHO_DUYET"
            : trangThai.Trim().ToUpperInvariant();

        var query =
            from nd in _db.NguoiDungs.AsNoTracking()
            join hs in _db.HoSoCuaHangs.AsNoTracking()
                on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
            from hs in hsGroup.DefaultIfEmpty()
            where nd.MaVaiTroNavigation.TenVaiTro == "CHU_CUA_HANG"
                  && (st == "TAT_CA"
                      || (hs != null && hs.TrangThai == st)
                      || (hs == null && nd.TrangThaiDuyet == st))
            orderby (hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop) descending,
                    nd.MaNguoiDung descending
            select new
            {
                maHoSo = hs == null ? (long?)null : (long?)hs.MaHoSo,
                coHoSo = hs != null,
                maNguoiDung = nd.MaNguoiDung,
                hoTen = nd.HoTen,
                email = nd.Email,
                soDienThoai = nd.SoDienThoai,
                anhDaiDien = nd.AnhDaiDien ?? nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.HinhAnh).FirstOrDefault(),
                tenCuaHang = hs != null
                    ? hs.TenCuaHang
                    : nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.TenCuaHang).FirstOrDefault(),
                diaChi = hs != null
                    ? hs.DiaChi
                    : nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.DiaChi).FirstOrDefault(),
                maSoThue = hs == null ? null : hs.MaSoThue,
                ngayNop = hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop,
                ngayDuyet = hs == null ? (DateTime?)null : hs.NgayDuyet,
                lyDoTuChoi = hs == null ? null : hs.LyDoTuChoi,
                trangThai = hs == null ? nd.TrangThaiDuyet : hs.TrangThai
            };

        var tongSo = await query.CountAsync();

        var data = await query
            .Skip((page - 1) * size)
            .Take(size)
            .ToListAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = data,
            phanTrang = new
            {
                page,
                pageSize = size,
                tongSo
            }
        });
    }

    // 2. CHI TIET HO SO
    [HttpGet("cua-hang/{maNguoiDung:long}")]
    public async Task<IActionResult> ChiTietHoSoCuaHang(
        long maNguoiDung)
    {
        var data = await (
            from nd in _db.NguoiDungs.AsNoTracking()
            join hs in _db.HoSoCuaHangs.AsNoTracking()
                on nd.MaNguoiDung equals hs.MaNguoiDung into hsGroup
            from hs in hsGroup.DefaultIfEmpty()
            where nd.MaNguoiDung == maNguoiDung
                  && nd.MaVaiTroNavigation.TenVaiTro == "CHU_CUA_HANG"
            select new
            {
                maHoSo = hs == null ? (long?)null : (long?)hs.MaHoSo,
                coHoSo = hs != null,
                maNguoiDung = nd.MaNguoiDung,
                hoTen = nd.HoTen,
                soDienThoai = nd.SoDienThoai,
                email = nd.Email,
                anhDaiDien = nd.AnhDaiDien ?? nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.HinhAnh).FirstOrDefault(),
                tenCuaHang = hs != null
                    ? hs.TenCuaHang
                    : nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.TenCuaHang).FirstOrDefault(),
                diaChi = hs != null
                    ? hs.DiaChi
                    : nd.CuaHangs.OrderBy(c => c.MaCuaHang).Select(c => c.DiaChi).FirstOrDefault(),
                maSoThue = hs == null ? null : hs.MaSoThue,
                trangThai = hs == null ? nd.TrangThaiDuyet : hs.TrangThai,
                ngayNop = hs == null ? (DateTime?)nd.NgayTao : (DateTime?)hs.NgayNop,
                ngayDuyet = hs == null ? (DateTime?)null : hs.NgayDuyet,
                maNguoiDuyet = hs == null ? (long?)null : hs.MaNguoiDuyet,
                lyDoTuChoi = hs == null ? null : hs.LyDoTuChoi,

                coCCCDMatTruoc = hs != null && !string.IsNullOrEmpty(hs.CCCDMatTruoc),
                coCCCDMatSau = hs != null && !string.IsNullOrEmpty(hs.CCCDMatSau),
                coGiayPhepKinhDoanh = hs != null && !string.IsNullOrEmpty(hs.GiayPhepKinhDoanh),
                coGiayATTP = hs != null && !string.IsNullOrEmpty(hs.GiayATTP)
            })
            .FirstOrDefaultAsync();

        if (data == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy hồ sơ cửa hàng."
            });

        return Ok(new
        {
            thanhCong = true,
            duLieu = data
        });
    }

    // 3. XEM GIAY TO RIENG TU
    [HttpGet("cua-hang/{maNguoiDung:long}/giay-to/{loai}")]
    public async Task<IActionResult> XemGiayToCuaHang(
        long maNguoiDung,
        string loai)
    {
        var hoSo = await _db.HoSoCuaHangs
            .AsNoTracking()
            .FirstOrDefaultAsync(
                x => x.MaNguoiDung == maNguoiDung);

        if (hoSo == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy hồ sơ."
            });

        string? tenFile = loai switch
        {
            "cccd-mat-truoc" => hoSo.CCCDMatTruoc,
            "cccd-mat-sau" => hoSo.CCCDMatSau,
            "giay-phep-kinh-doanh" => hoSo.GiayPhepKinhDoanh,
            "giay-attp" => hoSo.GiayATTP,
            _ => null
        };

        if (tenFile == null)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Loại giấy tờ không hợp lệ."
            });

        string thuMuc = LuuTruHoSoService.ChuanHoaThuMuc(
            _cauHinh["LuuTruHoSo:ThuMuc"],
            Path.Combine("App_Data", "ho-so-cua-hang"));

        string? duongDan =
            LuuTruHoSoService.LayDuongDanFile(
                thuMuc,
                tenFile);

        if (duongDan == null || !System.IO.File.Exists(duongDan))
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tệp giấy tờ."
            });

        string mime = Path.GetExtension(duongDan)
            .ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => "image/jpeg",
            ".png" => "image/png",
            ".webp" => "image/webp",
            ".pdf" => "application/pdf",
            _ => "application/octet-stream"
        };

        return PhysicalFile(
            duongDan,
            mime,
            enableRangeProcessing: true);
    }

    // 4. DUYET HOAC TU CHOI HO SO
    [HttpPut("cua-hang/{maNguoiDung:long}/duyet")]
    public async Task<IActionResult> DuyetHoSoCuaHang(
        long maNguoiDung,
        [FromBody] DuyetHoSoShipperYeuCau req)
    {
        if (req.TrangThai is not ("DA_DUYET" or "TU_CHOI"))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Trạng thái chỉ được DA_DUYET hoặc TU_CHOI."
            });

        string? lyDo = req.LyDoTuChoi?.Trim();

        if (req.TrangThai == "TU_CHOI" &&
            string.IsNullOrWhiteSpace(lyDo))
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Vui lòng nhập lý do từ chối."
            });

        if (lyDo?.Length > 1000)
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Lý do tối đa 1000 ký tự."
            });

        var sub = User.FindFirstValue("sub") ?? User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (!long.TryParse(sub, out var adminId))
            return Unauthorized();

        var user = await _db.NguoiDungs
            .Include(x => x.MaVaiTroNavigation)
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (user == null)
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy tài khoản chủ cửa hàng."
            });

        if (user.MaVaiTroNavigation.TenVaiTro != "CHU_CUA_HANG")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Tài khoản không phải chủ cửa hàng."
            });

        var hoSo = await _db.HoSoCuaHangs
            .FirstOrDefaultAsync(x => x.MaNguoiDung == maNguoiDung);

        if (hoSo != null && hoSo.TrangThai != "CHO_DUYET")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Hồ sơ đã được xử lý trước đó."
            });

        if (user.TrangThaiDuyet != "CHO_DUYET")
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Tài khoản không còn ở trạng thái chờ duyệt."
            });

        // Nếu có bộ hồ sơ giấy tờ thì kiểm tra đủ giấy tờ bắt buộc trước khi duyệt.
        if (hoSo != null && req.TrangThai == "DA_DUYET" &&
            (string.IsNullOrWhiteSpace(hoSo.CCCDMatTruoc) ||
             string.IsNullOrWhiteSpace(hoSo.CCCDMatSau) ||
             string.IsNullOrWhiteSpace(hoSo.GiayPhepKinhDoanh) ||
             string.IsNullOrWhiteSpace(hoSo.GiayATTP)))
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Hồ sơ chưa có đủ giấy tờ bắt buộc."
            });

        await using var tx =
            await _db.Database.BeginTransactionAsync();

        try
        {
            var now = DateTime.Now;
            var daTaoCuaHang = false;

            if (req.TrangThai == "DA_DUYET" && hoSo != null)
            {
                bool daCoCuaHang = await _db.CuaHangs
                    .AnyAsync(x => x.MaChuCuaHang == maNguoiDung);

                if (daCoCuaHang)
                {
                    await tx.RollbackAsync();

                    return Conflict(new
                    {
                        thanhCong = false,
                        thongBao = "Mỗi tài khoản chủ cửa hàng chỉ được quản lý duy nhất 1 cửa hàng."
                    });
                }

                // TAO CUA HANG (dùng chung ảnh đại diện với chủ quán nếu đã có)
                var cuaHang = new CuaHang
                {
                    MaChuCuaHang = maNguoiDung,
                    TenCuaHang = hoSo.TenCuaHang,
                    DiaChi = hoSo.DiaChi,
                    SoDienThoai = user.SoDienThoai,
                    HinhAnh = user.AnhDaiDien,
                    TrangThai = "HOAT_DONG"
                };

                _db.CuaHangs.Add(cuaHang);
                daTaoCuaHang = true;
            }

            if (hoSo != null)
            {
                hoSo.TrangThai = req.TrangThai;
                hoSo.NgayDuyet = now;
                hoSo.MaNguoiDuyet = adminId;
                hoSo.LyDoTuChoi =
                    req.TrangThai == "TU_CHOI" ? lyDo : null;
            }

            user.TrangThaiDuyet = req.TrangThai;
            user.TrangThai =
                req.TrangThai == "DA_DUYET"
                    ? "HOAT_DONG"
                    : "TU_CHOI";

            await _db.SaveChangesAsync();
            await tx.CommitAsync();

            return Ok(new
            {
                thanhCong = true,
                thongBao = req.TrangThai == "DA_DUYET"
                    ? (daTaoCuaHang
                        ? "Đã phê duyệt hồ sơ và tạo cửa hàng."
                        : "Đã phê duyệt tài khoản chủ cửa hàng (chủ quán sẽ tự tạo thông tin quán sau khi đăng nhập).")
                    : "Đã từ chối hồ sơ cửa hàng.",

                duLieu = new
                {
                    maNguoiDung,
                    maHoSo = hoSo?.MaHoSo,
                    trangThaiHoSo = hoSo?.TrangThai ?? req.TrangThai,
                    trangThaiDuyet = user.TrangThaiDuyet,
                    trangThaiTaiKhoan = user.TrangThai,
                    ngayDuyet = now,
                    maNguoiDuyet = adminId,
                    lyDoTuChoi = req.TrangThai == "TU_CHOI" ? lyDo : null
                }
            });
        }
        catch (DbUpdateException)
        {
            await tx.RollbackAsync();
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Mỗi tài khoản chủ cửa hàng chỉ được quản lý duy nhất 1 cửa hàng."
            });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }
}
