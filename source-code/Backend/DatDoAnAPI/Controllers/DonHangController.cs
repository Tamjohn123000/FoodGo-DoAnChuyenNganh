using System.Security.Claims;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using DatDoAnAPI.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Authorize(Roles = "KHACH_HANG")]
[Route("api/don-hang")]
public sealed class DonHangController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    public DonHangController(DatDoAnDbContext db)
    {
        _db = db;
    }

    private long? KhachHangId()
    {
        var value = User.FindFirst("sub")?.Value
            ?? User.FindFirst(ClaimTypes.NameIdentifier)?.Value;

        return long.TryParse(value, out var id) && id > 0
            ? id
            : null;
    }

    public sealed class DatHangYeuCau
    {
        public string? MaCode { get; set; }
        public string? MaCodeSanPham { get; set; }
        public string? MaCodeVanChuyen { get; set; }
        public decimal? TongThanhToanDuKien { get; set; }
        public long MaGioHang { get; set; }

        public long MaDiaChi { get; set; }

        public string? GhiChu { get; set; }

        public string PhuongThucThanhToan { get; set; } = "COD";
    }

    // ==========================================
    // 1. TAO DON HANG
    // ==========================================

    [HttpPost("xem-truoc")]
    public Task<IActionResult> XemTruoc([FromBody] DatHangYeuCau request) => XuLy(request, true);

    [HttpPost]
    public Task<IActionResult> Tao([FromBody] DatHangYeuCau request) => XuLy(request, false);

    private async Task<IActionResult> XuLy(DatHangYeuCau request, bool xemTruoc)
    {
        var id = KhachHangId();

        if (!id.HasValue)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "JWT không có mã khách hàng."
            });
        }

        var phuongThuc = (request.PhuongThucThanhToan ?? "COD")
            .Trim()
            .ToUpperInvariant();

        var cacPhuongThucHopLe = new[]
        {
            "COD",
            "MOMO",
            "ZALOPAY",
            "VNPAY"
        };

        if (request.MaGioHang <= 0 ||
            request.MaDiaChi <= 0 ||
            request.GhiChu?.Length > 500 ||
            !cacPhuongThucHopLe.Contains(phuongThuc))
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Thông tin đặt hàng hoặc phương thức thanh toán không hợp lệ."
            });
        }

        try
        {
            await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
            await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);

            // Làm ấm cache khoảng cách đường đi thực tế (OSRM) trước khi mở giao dịch Serializable để không giữ khóa DB khi gọi mạng
            var toaDoDiaChiPre = await _db.DiaChis.AsNoTracking()
                .Where(d => d.MaDiaChi == request.MaDiaChi && d.MaNguoiDung == id.Value)
                .Select(d => new { d.ViDo, d.KinhDo })
                .FirstOrDefaultAsync();
            var toaDoQuanPre = await _db.GioHangs.AsNoTracking()
                .Where(g => g.MaGioHang == request.MaGioHang && g.MaKhachHang == id.Value)
                .Select(g => new { g.MaCuaHangNavigation.ViDo, g.MaCuaHangNavigation.KinhDo })
                .FirstOrDefaultAsync();
            if (toaDoDiaChiPre != null && toaDoQuanPre != null)
            {
                await TinhTienDonHang.TinhKhoangCachThucTeAsync(
                    toaDoQuanPre.ViDo,
                    toaDoQuanPre.KinhDo,
                    toaDoDiaChiPre.ViDo,
                    toaDoDiaChiPre.KinhDo,
                    HttpContext.RequestAborted);
            }

            await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);

            var diaChi = await _db.DiaChis
                .AsNoTracking()
                .FirstOrDefaultAsync(d =>
                    d.MaDiaChi == request.MaDiaChi &&
                    d.MaNguoiDung == id.Value);

            if (diaChi == null)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = "Địa chỉ giao hàng không thuộc tài khoản của bạn."
                });
            }

            var gio = await _db.GioHangs
                .Include(g => g.MaCuaHangNavigation)
                .Include(g => g.ChiTietGioHangs).ThenInclude(c => c.ToppingDaChon)
                .Include(g => g.ChiTietGioHangs)
                    .ThenInclude(c => c.MaMonAnNavigation)
                        .ThenInclude(m => m.MaDanhMucNavigation)
                .FirstOrDefaultAsync(g =>
                    g.MaGioHang == request.MaGioHang &&
                    g.MaKhachHang == id.Value);

            if (gio == null || gio.ChiTietGioHangs.Count == 0)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = "Giỏ hàng trống hoặc không thuộc tài khoản của bạn."
                });
            }

            if (gio.MaCuaHangNavigation.TrangThai != "HOAT_DONG")
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = "Cửa hàng hiện không nhận đơn."
                });
            }

            var q = gio.MaCuaHangNavigation;
            if (!(phuongThuc switch { "COD" => q.ChoPhepCOD, "MOMO" => q.ChoPhepMoMo, "ZALOPAY" => q.ChoPhepZaloPay, "VNPAY" => q.ChoPhepVNPay, _ => false }))
                return BadRequest(new { thanhCong = false, thongBao = "Cửa hàng không hỗ trợ phương thức thanh toán này." });

            foreach (var ct in gio.ChiTietGioHangs)
            {
                if (ct.SoLuong is < 1 or > 99 ||
                    ct.MaMonAnNavigation.TrangThai != "DANG_BAN" ||
                    ct.MaMonAnNavigation.MaDanhMucNavigation.MaCuaHang != gio.MaCuaHang)
                {
                    return Conflict(new
                    {
                        thanhCong = false,
                        thongBao = "Giỏ hàng có món ngừng bán hoặc không hợp lệ. Vui lòng kiểm tra lại."
                    });
                }
            }

            var giaTheoDong = new Dictionary<long, GiaTuyChonMonAn.KetQua>();
            foreach (var ct in gio.ChiTietGioHangs)
            {
                var v = await GiaTuyChonMonAn.KiemTra(_db, ct.MaMonAn, ct.MaMonAnNavigation.Gia, ct.MaKhauPhan, ct.ToppingDaChon.Select(t => (t.MaTopping, t.SoLuong)));
                if (v.Loi != null) return Conflict(new { thanhCong = false, thongBao = v.Loi });
                giaTheoDong[ct.MaChiTietGio] = v;
            }
            var tongTienMon = gio.ChiTietGioHangs.Sum(c => giaTheoDong[c.MaChiTietGio].Gia * c.SoLuong);

            if (tongTienMon <= 0)
            {
                return Conflict(new
                {
                    thanhCong = false,
                    thongBao = "Giá trị giỏ hàng không hợp lệ."
                });
            }

            if (tongTienMon > 9999999999.99m)
                return BadRequest(new { thanhCong = false, thongBao = "Tổng tiền vượt giới hạn." });

            var (phiGiaoHang, km, laDuongDiThucTe) = await TinhTienDonHang.PhiGiaoAsync(
                q,
                diaChi,
                HttpContext.RequestAborted);
            var (trongPhamVi, loiPhamVi) = TinhTienDonHang.KiemTraPhamViGiaoHang(km);

            if (!trongPhamVi)
            {
                var baoGiaNgoaiPhamVi = new
                {
                    tongTienMon,
                    phiGiaoHang = 0m,
                    tienGiamSanPham = 0m,
                    tienGiamVanChuyen = 0m,
                    tienGiamGia = 0m,
                    tongThanhToan = tongTienMon,
                    maCodeSanPham = (string?)null,
                    maCodeVanChuyen = (string?)null,
                    maCode = (string?)null,
                    khoangCachKm = km,
                    laDuongDiThucTe,
                    banKinhGiaoHangToiDaKm = TinhTienDonHang.BanKinhGiaoHangToiDaKm,
                    soPhutGiaoDuKien = (int?)null,
                    thoiGianGiaoDuKien = (DateTime?)null,
                    coTheGiaoHang = false,
                    thongBaoPhamVi = loiPhamVi,
                    phiGiaoHangUocTinh = !laDuongDiThucTe,
                    thongBaoPhi = loiPhamVi
                };

                if (xemTruoc)
                    return Ok(new { thanhCong = true, duLieu = baoGiaNgoaiPhamVi });

                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = loiPhamVi,
                    duLieu = baoGiaNgoaiPhamVi
                });
            }

            var (kmSanPham, tienGiamSanPham, kmVanChuyen, tienGiamVanChuyen, loiKm) =
                await TinhTienDonHang.ApDungHaiLoaiMaAsync(
                    _db,
                    id.Value,
                    gio.MaCuaHang,
                    tongTienMon,
                    phiGiaoHang,
                    request.MaCodeSanPham,
                    request.MaCodeVanChuyen,
                    request.MaCode,
                    phuongThuc);
            if (loiKm != null) return BadRequest(new { thanhCong = false, thongBao = loiKm });
            var tienGiamGia = tienGiamSanPham + tienGiamVanChuyen;
            var tongThanhToan = tongTienMon + phiGiaoHang - tienGiamGia;
            if (tongThanhToan > 9999999999.99m)
                return BadRequest(new { thanhCong = false, thongBao = "Tổng thanh toán vượt giới hạn." });

            var ngayDatNow = TinhTienDonHang.GioVietNam();
            var tongSoLuongMon = gio.ChiTietGioHangs.Sum(c => c.SoLuong);
            var soPhutGiaoDuKien = TinhTienDonHang.TinhSoPhutGiaoDuKien(km ?? 0, tongSoLuongMon);
            var thoiGianGiaoDuKien = ngayDatNow.AddMinutes(soPhutGiaoDuKien);

            var baoGia = new
            {
                tongTienMon,
                phiGiaoHang,
                tienGiamSanPham,
                tienGiamVanChuyen,
                tienGiamGia,
                tongThanhToan,
                maCodeSanPham = kmSanPham?.MaCode,
                maCodeVanChuyen = kmVanChuyen?.MaCode,
                maCode = kmSanPham?.MaCode ?? kmVanChuyen?.MaCode,
                khoangCachKm = km,
                laDuongDiThucTe,
                banKinhGiaoHangToiDaKm = TinhTienDonHang.BanKinhGiaoHangToiDaKm,
                soPhutGiaoDuKien,
                thoiGianGiaoDuKien,
                coTheGiaoHang = true,
                thongBaoPhamVi = (string?)null,
                phiGiaoHangUocTinh = !laDuongDiThucTe,
                thongBaoPhi = laDuongDiThucTe
                    ? $"Tính theo đường đi thực tế · Nhận ship trong {TinhTienDonHang.BanKinhGiaoHangToiDaKm:0} km."
                    : $"Phí ước tính theo tọa độ · Nhận ship trong {TinhTienDonHang.BanKinhGiaoHangToiDaKm:0} km."
            };

            if (xemTruoc) return Ok(new { thanhCong = true, duLieu = baoGia });
            if (request.TongThanhToanDuKien != tongThanhToan)
                return Conflict(new { thanhCong = false, thongBao = "Vui lòng xem trước và xác nhận tổng tiền mới.", duLieu = baoGia });

            var maDonHienThi = await MaDonHangHelper.TaoMaDonMoiAsync(_db, ngayDatNow);
            var don = new DonHang
            {
                MaDonHienThi = maDonHienThi,
                MaKhachHang = id.Value,
                MaCuaHang = gio.MaCuaHang,
                MaDiaChi = diaChi.MaDiaChi,

                TenNguoiNhan = diaChi.TenNguoiNhan,
                SoDienThoaiNhan = diaChi.SoDienThoaiNhan,
                DiaChiGiao = diaChi.DiaChiChiTiet,

                ViDoGiao = diaChi.ViDo,
                KinhDoGiao = diaChi.KinhDo,

                NgayDat = ngayDatNow,
                SoPhutGiaoDuKien = soPhutGiaoDuKien,
                ThoiGianGiaoDuKien = thoiGianGiaoDuKien,

                TongTienMon = tongTienMon,
                PhiGiaoHang = phiGiaoHang,
                MaKhuyenMai = kmSanPham?.MaKhuyenMai,
                MaCodeKhiDat = kmSanPham?.MaCode,
                MaKhuyenMaiVanChuyen = kmVanChuyen?.MaKhuyenMai,
                MaCodeVanChuyenKhiDat = kmVanChuyen?.MaCode,
                TienGiamSanPham = tienGiamSanPham,
                TienGiamVanChuyen = tienGiamVanChuyen,
                TienGiamGia = tienGiamGia,

                TrangThai = "CHO_XAC_NHAN",

                GhiChu = request.GhiChu?.Trim()
            };

            foreach (var ct in gio.ChiTietGioHangs)
            {
                var v = giaTheoDong[ct.MaChiTietGio];
                don.ChiTietDonHangs.Add(new ChiTietDonHang
                {
                    MaMonAn = ct.MaMonAn,
                    TenMonKhiDat = ct.MaMonAnNavigation.TenMonAn,
                    SoLuong = ct.SoLuong,
                    DonGia = v.Gia,
                    MaKhauPhan = ct.MaKhauPhan,
                    TenKhauPhanKhiDat = v.KhauPhan?.TenKhauPhan,
                    ToppingDaChon = v.Toppings.Select(t => new ChiTietDonHangTopping { MaTopping = t.MaTopping, TenToppingKhiDat = t.TenTopping, GiaThemKhiDat = t.GiaThem, SoLuong = t.SoLuong }).ToList(),
                    GhiChu = ct.GhiChu
                });
            }

            don.ThanhToan = new ThanhToan
            {
                PhuongThuc = phuongThuc,
                SoTien = tongThanhToan,
                TrangThai = phuongThuc == "COD"
                    ? "CHO_XU_LY"
                    : "CHO_THANH_TOAN",
                MaGiaoDich = null,
                NgayThanhToan = null
            };

            try
            {
                _db.DonHangs.Add(don);
                await _db.SaveChangesAsync();

                _db.ChiTietGioHangs.RemoveRange(gio.ChiTietGioHangs);
                await _db.SaveChangesAsync();

                await tx.CommitAsync();
            }
            catch
            {
                await tx.RollbackAsync();
                throw;
            }

            return StatusCode(201, new
            {
                thanhCong = true,
                thongBao = phuongThuc == "COD"
                    ? "Đặt hàng thành công. Thanh toán khi nhận hàng."
                    : "Đặt hàng thành công. Đơn hàng đang chờ thanh toán.",
                duLieu = new
                {
                    maDonHang = don.MaDonHang,
                    maDonHienThi = MaDonHangHelper.DinhDang(don.MaDonHienThi, don.MaDonHang),
                    trangThai = don.TrangThai,
                    ngayDat = don.NgayDat,
                    soPhutGiaoDuKien = don.SoPhutGiaoDuKien,
                    thoiGianGiaoDuKien = don.ThoiGianGiaoDuKien,
                    tongTienMon,
                    phiGiaoHang,
                    tienGiamSanPham,
                    tienGiamVanChuyen,
                    tienGiamGia,
                    maCodeSanPham = kmSanPham?.MaCode,
                    maCodeVanChuyen = kmVanChuyen?.MaCode,
                    maCode = kmSanPham?.MaCode ?? kmVanChuyen?.MaCode,
                    tongThanhToan,
                    phuongThucThanhToan = phuongThuc,
                    trangThaiThanhToan = don.ThanhToan.TrangThai,
                    canThanhToan = phuongThuc != "COD"
                }
            });
        }
        catch (Exception ex)
        {
            return StatusCode(500, new
            {
                thanhCong = false,
                thongBao = $"Lỗi xử lý đơn hàng: {ex.GetBaseException().Message}"
            });
        }
    }

    // ==========================================
    // 2. DANH SACH DON HANG
    // ==========================================

    [HttpGet]
    public async Task<IActionResult> DanhSach()
    {
        var id = KhachHangId();

        if (!id.HasValue)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "JWT không có mã khách hàng."
            });
        }

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        var now = TinhTienDonHang.GioVietNam();
        var rawDs = await _db.DonHangs
            .AsNoTracking()
            .Where(o => o.MaKhachHang == id.Value)
            .OrderByDescending(o => o.NgayDat)
            .ThenByDescending(o => o.MaDonHang)
            .Take(100)
            .Select(o => new
            {
                o.MaDonHang,
                o.MaDonHienThi,
                o.MaCuaHang,
                TenCuaHang = o.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = o.MaCuaHangNavigation.HinhAnh ?? o.MaCuaHangNavigation.MaChuCuaHangNavigation.AnhDaiDien,
                DiaChiCuaHang = o.MaCuaHangNavigation.DiaChi,
                o.NgayDat,
                o.SoPhutGiaoDuKien,
                o.ThoiGianGiaoDuKien,
                o.TrangThai,
                o.LyDoHuy,
                o.TongTienMon,
                o.PhiGiaoHang,
                o.TienGiamSanPham,
                o.TienGiamVanChuyen,
                o.TienGiamGia,
                MaCodeSanPham = o.MaCodeKhiDat,
                MaCodeVanChuyen = o.MaCodeVanChuyenKhiDat,
                MaCode = o.MaCodeKhiDat ?? o.MaCodeVanChuyenKhiDat,
                o.TongThanhToan,
                PhuongThucThanhToan = o.ThanhToan == null ? "COD" : o.ThanhToan.PhuongThuc,
                TrangThaiThanhToan = o.ThanhToan == null ? null : o.ThanhToan.TrangThai,
                TrangThaiGiao = o.GiaoHang == null ? null : o.GiaoHang.TrangThai,
                TenShipper = o.GiaoHang == null ? null : o.GiaoHang.MaShipperNavigation.HoTen,
                AnhDaiDienShipper = o.GiaoHang == null ? null : o.GiaoHang.MaShipperNavigation.AnhDaiDien,
                SoMon = o.ChiTietDonHangs.Count,
                TongSoLuong = o.ChiTietDonHangs.Sum(c => (int?)c.SoLuong) ?? 0,
                MonDau = o.ChiTietDonHangs
                    .OrderBy(c => c.MaChiTietDon)
                    .Select(c => new { c.MaMonAn, c.TenMonKhiDat })
                    .FirstOrDefault()
            })
            .ToListAsync();

        var firstMonIds = rawDs
            .Where(x => x.MonDau != null)
            .Select(x => x.MonDau!.MaMonAn)
            .Distinct()
            .ToList();

        var anhMonMap = firstMonIds.Count == 0
            ? new Dictionary<long, string?>()
            : await _db.MonAns.AsNoTracking()
                .Where(m => firstMonIds.Contains(m.MaMonAn))
                .ToDictionaryAsync(m => m.MaMonAn, m => m.HinhAnh);

        var ds = rawDs.Select(o =>
        {
            var (dangGiaoTre, soPhutConLai, soPhutTre) = TinhTienDonHang.TinhTrangThaiThoiGianGiao(
                o.TrangThai, o.TrangThaiGiao, o.ThoiGianGiaoDuKien, now);

            return new
            {
                maDonHang = o.MaDonHang,
                maDonHienThi = MaDonHangHelper.DinhDang(o.MaDonHienThi, o.MaDonHang),
                maCuaHang = o.MaCuaHang,
                tenCuaHang = o.TenCuaHang,
                hinhAnhCuaHang = o.HinhAnhCuaHang,
                diaChiCuaHang = o.DiaChiCuaHang,
                ngayDat = o.NgayDat,
                soPhutGiaoDuKien = o.SoPhutGiaoDuKien,
                thoiGianGiaoDuKien = o.ThoiGianGiaoDuKien,
                dangGiaoTre,
                soPhutConLai,
                soPhutTre,
                trangThai = o.TrangThai,
                lyDoHuy = o.LyDoHuy,
                tongTienMon = o.TongTienMon,
                phiGiaoHang = o.PhiGiaoHang,
                tienGiamSanPham = o.TienGiamSanPham,
                tienGiamVanChuyen = o.TienGiamVanChuyen,
                tienGiamGia = o.TienGiamGia,
                maCodeSanPham = o.MaCodeSanPham,
                maCodeVanChuyen = o.MaCodeVanChuyen,
                maCode = o.MaCode,
                tongThanhToan = o.TongThanhToan,
                phuongThucThanhToan = o.PhuongThucThanhToan,
                trangThaiThanhToan = o.TrangThaiThanhToan,
                trangThaiGiao = o.TrangThaiGiao,
                tenShipper = o.TenShipper,
                anhDaiDienShipper = o.AnhDaiDienShipper,
                soMon = o.SoMon,
                tongSoLuong = o.TongSoLuong,
                monDauTien = o.MonDau?.TenMonKhiDat,
                hinhAnhMonDauTien = o.MonDau != null && anhMonMap.TryGetValue(o.MonDau.MaMonAn, out var anh) ? anh : null
            };
        }).ToList();

        return Ok(new
        {
            thanhCong = true,
            duLieu = ds
        });
    }

    // ==========================================
    // 3. CHI TIET DON HANG
    // ==========================================

    [HttpGet("{maDonHang:long}")]
    public async Task<IActionResult> ChiTiet(long maDonHang)
    {
        var id = KhachHangId();

        if (!id.HasValue)
        {
            return Unauthorized(new
            {
                thanhCong = false,
                thongBao = "JWT không có mã khách hàng."
            });
        }

        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await ShipperController.DamBaoCotAnhXacNhanGiaoAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        var don = await _db.DonHangs
            .AsNoTracking()
            .Include(o => o.MaCuaHangNavigation).ThenInclude(c => c.MaChuCuaHangNavigation)
            .Include(o => o.GiaoHang).ThenInclude(g => g!.MaShipperNavigation)
            .Include(o => o.ChiTietDonHangs).ThenInclude(c => c.ToppingDaChon)
            .Include(o => o.ThanhToan)
            .FirstOrDefaultAsync(o =>
                o.MaDonHang == maDonHang &&
                o.MaKhachHang == id.Value);

        if (don == null)
        {
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy đơn hàng của bạn."
            });
        }

        var now = TinhTienDonHang.GioVietNam();
        var (dangGiaoTre, soPhutConLai, soPhutTre) = TinhTienDonHang.TinhTrangThaiThoiGianGiao(
            don.TrangThai, don.GiaoHang?.TrangThai, don.ThoiGianGiaoDuKien, now);

        var monIds = don.ChiTietDonHangs.Select(c => c.MaMonAn).Distinct().ToList();
        var anhMonMap = monIds.Count == 0
            ? new Dictionary<long, string?>()
            : await _db.MonAns.AsNoTracking()
                .Where(m => monIds.Contains(m.MaMonAn))
                .ToDictionaryAsync(m => m.MaMonAn, m => m.HinhAnh);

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
                maShipper = don.GiaoHang?.MaShipper,
                tenShipper = don.GiaoHang?.MaShipperNavigation.HoTen,
                anhDaiDienShipper = don.GiaoHang?.MaShipperNavigation.AnhDaiDien,
                trangThaiGiao = don.GiaoHang?.TrangThai,
                anhXacNhanGiao = don.GiaoHang == null ? null : EF.Property<string?>(don.GiaoHang, "AnhXacNhanGiao"),
                thoiGianNhanDon = don.GiaoHang?.ThoiGianNhanDon,
                thoiGianLayMon = don.GiaoHang?.ThoiGianLayMon,
                thoiGianHoanThanh = don.GiaoHang?.ThoiGianHoanThanh,
                tenNguoiNhan = don.TenNguoiNhan,
                soDienThoaiNhan = don.SoDienThoaiNhan,
                diaChiGiao = don.DiaChiGiao,
                ghiChu = don.GhiChu,
                lyDoHuy = don.LyDoHuy,
                ngayDat = don.NgayDat,
                soPhutGiaoDuKien = don.SoPhutGiaoDuKien,
                thoiGianGiaoDuKien = don.ThoiGianGiaoDuKien,
                dangGiaoTre,
                soPhutConLai,
                soPhutTre,
                trangThai = don.TrangThai,
                tongTienMon = don.TongTienMon,
                phiGiaoHang = don.PhiGiaoHang,
                tienGiamSanPham = don.TienGiamSanPham,
                tienGiamVanChuyen = don.TienGiamVanChuyen,
                tienGiamGia = don.TienGiamGia,
                maCodeSanPham = don.MaCodeKhiDat,
                maCodeVanChuyen = don.MaCodeVanChuyenKhiDat,
                maCode = don.MaCodeKhiDat ?? don.MaCodeVanChuyenKhiDat,
                tongThanhToan = don.TongThanhToan,
                thanhToan = don.ThanhToan == null
                    ? null
                    : new
                    {
                        phuongThuc = don.ThanhToan.PhuongThuc,
                        trangThai = don.ThanhToan.TrangThai,
                        soTien = don.ThanhToan.SoTien
                    },
                chiTiet = don.ChiTietDonHangs
                    .OrderBy(c => c.MaChiTietDon)
                    .Select(c => new
                    {
                        maMonAn = c.MaMonAn,
                        tenMonAn = c.TenMonKhiDat,
                        hinhAnh = anhMonMap.TryGetValue(c.MaMonAn, out var anh) ? anh : null,
                        soLuong = c.SoLuong,
                        donGia = c.DonGia,
                        thanhTien = c.ThanhTien,
                        maKhauPhan = c.MaKhauPhan,
                        tenKhauPhan = c.TenKhauPhanKhiDat,
                        topping = c.ToppingDaChon.Select(t => new { t.MaTopping, tenTopping = t.TenToppingKhiDat, giaThem = t.GiaThemKhiDat, t.SoLuong }),
                        ghiChu = c.GhiChu
                    })
            }
        });
    }

    // ==========================================
    // 4. KHACH HANG HUY DON (KHI CON CHO XAC NHAN)
    // ==========================================

    public sealed class HuyDonYeuCau
    {
        public string? LyDo { get; set; }
        public string? LyDoHuy { get; set; }
    }

    [HttpPut("{maDonHang:long}/huy")]
    public async Task<IActionResult> HuyDon(long maDonHang, [FromBody] HuyDonYeuCau? request)
    {
        var id = KhachHangId();
        if (!id.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });

        var lyDo = (request?.LyDo ?? request?.LyDoHuy)?.Trim();
        if (string.IsNullOrWhiteSpace(lyDo) || lyDo.Length < 3)
            return BadRequest(new { thanhCong = false, thongBao = "Vui lòng chọn hoặc nhập lý do hủy đơn (tối thiểu 3 ký tự)." });
        if (lyDo.Length > 250)
            return BadRequest(new { thanhCong = false, thongBao = "Lý do hủy đơn tối đa 250 ký tự." });

        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        await DieuPhoiShipperService.HuyDonQuaHanKhongCoShipperAsync(_db);

        var don = await _db.DonHangs
            .Include(o => o.ThanhToan)
            .FirstOrDefaultAsync(o => o.MaDonHang == maDonHang && o.MaKhachHang == id.Value);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng của bạn." });

        if (don.TrangThai != "CHO_XAC_NHAN")
        {
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Chỉ có thể hủy đơn khi cửa hàng chưa xác nhận."
            });
        }

        don.TrangThai = "DA_HUY";
        var noiDungLyDo = lyDo.StartsWith("Khách hàng", StringComparison.OrdinalIgnoreCase)
            ? lyDo
            : $"Khách hàng hủy: {lyDo}";
        don.LyDoHuy = noiDungLyDo.Length <= 300 ? noiDungLyDo : noiDungLyDo[..300];
        if (don.ThanhToan != null &&
            (don.ThanhToan.TrangThai == "CHO_XU_LY" || don.ThanhToan.TrangThai == "CHO_THANH_TOAN"))
        {
            don.ThanhToan.TrangThai = "THAT_BAI";
        }

        await _db.SaveChangesAsync();

        return Ok(new
        {
            thanhCong = true,
            thongBao = "Đã hủy đơn hàng thành công.",
            duLieu = new { maDonHang = don.MaDonHang, trangThai = don.TrangThai, lyDoHuy = don.LyDoHuy }
        });
    }

    // ==========================================
    // 5. DAT LAI DON HANG VAO GIO
    // ==========================================

    [HttpPost("{maDonHang:long}/dat-lai")]
    public async Task<IActionResult> DatLai(long maDonHang)
    {
        var id = KhachHangId();
        if (!id.HasValue)
            return Unauthorized(new { thanhCong = false, thongBao = "JWT không có mã khách hàng." });

        var don = await _db.DonHangs.AsNoTracking()
            .Include(o => o.MaCuaHangNavigation)
            .Include(o => o.ChiTietDonHangs).ThenInclude(c => c.ToppingDaChon)
            .FirstOrDefaultAsync(o => o.MaDonHang == maDonHang && o.MaKhachHang == id.Value);

        if (don == null)
            return NotFound(new { thanhCong = false, thongBao = "Không tìm thấy đơn hàng của bạn." });

        if (don.MaCuaHangNavigation.TrangThai != "HOAT_DONG")
            return Conflict(new { thanhCong = false, thongBao = "Cửa hàng hiện tạm ngừng hoạt động." });

        await using var tx = await _db.Database.BeginTransactionAsync(System.Data.IsolationLevel.Serializable);

        var gio = await _db.GioHangs.FirstOrDefaultAsync(g =>
            g.MaKhachHang == id.Value && g.MaCuaHang == don.MaCuaHang);
        if (gio == null)
        {
            gio = new GioHang
            {
                MaKhachHang = id.Value,
                MaCuaHang = don.MaCuaHang,
                NgayCapNhat = TinhTienDonHang.GioVietNam()
            };
            _db.GioHangs.Add(gio);
            await _db.SaveChangesAsync();
        }

        int soMonDaThem = 0;
        int soMonBoQua = 0;

        foreach (var item in don.ChiTietDonHangs)
        {
            var mon = await _db.MonAns.AsNoTracking()
                .FirstOrDefaultAsync(m => m.MaMonAn == item.MaMonAn && m.TrangThai == "DANG_BAN");
            if (mon == null)
            {
                soMonBoQua++;
                continue;
            }

            var tops = item.ToppingDaChon.Select(t => (t.MaTopping, t.SoLuong)).ToList();
            var check = await GiaTuyChonMonAn.KiemTra(_db, mon.MaMonAn, mon.Gia, item.MaKhauPhan, tops);
            if (check.Loi != null)
            {
                soMonBoQua++;
                continue;
            }

            var ghiChu = string.IsNullOrWhiteSpace(item.GhiChu) ? null : item.GhiChu.Trim();
            var candidates = await _db.ChiTietGioHangs
                .Include(c => c.ToppingDaChon)
                .Where(c => c.MaGioHang == gio.MaGioHang &&
                            c.MaMonAn == mon.MaMonAn &&
                            c.MaKhauPhan == item.MaKhauPhan)
                .ToListAsync();

            var existing = candidates.FirstOrDefault(c =>
                (string.IsNullOrWhiteSpace(c.GhiChu) ? null : c.GhiChu.Trim()) == ghiChu &&
                c.ToppingDaChon.Select(t => (t.MaTopping, t.SoLuong)).ToHashSet().SetEquals(tops));

            if (existing == null)
            {
                var ctMoi = new ChiTietGioHang
                {
                    MaGioHang = gio.MaGioHang,
                    MaMonAn = mon.MaMonAn,
                    SoLuong = Math.Clamp(item.SoLuong, 1, 99),
                    GhiChu = ghiChu,
                    MaKhauPhan = item.MaKhauPhan
                };
                foreach (var t in tops)
                    ctMoi.ToppingDaChon.Add(new ChiTietGioHangTopping { MaTopping = t.MaTopping, SoLuong = t.SoLuong });
                _db.ChiTietGioHangs.Add(ctMoi);
            }
            else
            {
                existing.SoLuong = Math.Min(99, existing.SoLuong + item.SoLuong);
            }

            soMonDaThem++;
        }

        if (soMonDaThem == 0)
        {
            await tx.RollbackAsync();
            return Conflict(new
            {
                thanhCong = false,
                thongBao = "Các món trong đơn cũ hiện không còn bán hoặc đã thay đổi tùy chọn."
            });
        }

        gio.NgayCapNhat = TinhTienDonHang.GioVietNam();
        await _db.SaveChangesAsync();
        await tx.CommitAsync();

        var thongBao = soMonBoQua == 0
            ? $"Đã thêm {soMonDaThem} món vào giỏ hàng."
            : $"Đã thêm {soMonDaThem} món vào giỏ hàng ({soMonBoQua} món không còn bán đã được bỏ qua).";

        return Ok(new
        {
            thanhCong = true,
            thongBao,
            duLieu = new { maGioHang = gio.MaGioHang, soMonDaThem, soMonBoQua }
        });
    }
}
