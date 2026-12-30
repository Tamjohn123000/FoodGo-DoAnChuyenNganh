using System.Collections.Concurrent;
using System.Globalization;
using System.Text.Json;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

internal static class TinhTienDonHang
{
    internal const double BanKinhGiaoHangToiDaKm = 10.0;
    internal const int ThoiGianChuanBiPhut = 15;
    internal const int PhutThemMoiPhan = 2;
    internal const int PhutThemToiDaTheoMon = 25;
    internal const double PhutDiChuyenMoiKm = 3.0;
    private const double HeSoDuongDiDuPhong = 1.15;

    private static volatile bool _schemaKhuyenMaiReady;
    private static readonly SemaphoreSlim _schemaLock = new(1, 1);

    private static readonly HttpClient _osrmClient = TaoOsrmHttpClient();
    private static readonly ConcurrentDictionary<string, (double Km, bool ThucTe, DateTime HetHanUtc)> _cacheKhoangCach = new();

    private static HttpClient TaoOsrmHttpClient()
    {
        var client = new HttpClient
        {
            Timeout = TimeSpan.FromMilliseconds(2500)
        };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("FoodGoBackend/1.0");
        return client;
    }

    internal static async Task DamBaoCotPhamViKhuyenMaiAsync(DatDoAnDbContext db)
    {
        if (_schemaKhuyenMaiReady) return;
        await _schemaLock.WaitAsync();
        try
        {
            if (_schemaKhuyenMaiReady) return;

            const string ddlSql = @"
IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'PhamViApDung') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI
        ADD PhamViApDung VARCHAR(20) NOT NULL
            CONSTRAINT DF_KHUYEN_MAI_PhamViApDung DEFAULT ('SAN_PHAM');
END;

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'ChiDonDauTien') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI
        ADD ChiDonDauTien BIT NOT NULL
            CONSTRAINT DF_KHUYEN_MAI_ChiDonDauTien DEFAULT (0);
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'MaKhuyenMaiVanChuyen') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD MaKhuyenMaiVanChuyen BIGINT NULL;
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'MaCodeVanChuyenKhiDat') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD MaCodeVanChuyenKhiDat VARCHAR(50) NULL;
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'TienGiamSanPham') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD TienGiamSanPham DECIMAL(12, 2) NOT NULL
            CONSTRAINT DF_DON_HANG_TienGiamSanPham DEFAULT (0);
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'TienGiamVanChuyen') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD TienGiamVanChuyen DECIMAL(12, 2) NOT NULL
            CONSTRAINT DF_DON_HANG_TienGiamVanChuyen DEFAULT (0);
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'SoPhutGiaoDuKien') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD SoPhutGiaoDuKien INT NULL;
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'ThoiGianGiaoDuKien') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD ThoiGianGiaoDuKien DATETIME2(0) NULL;
END;

IF COL_LENGTH(N'dbo.DON_HANG', N'LyDoHuy') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD LyDoHuy NVARCHAR(300) NULL;
END;

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'SoLuotMoiNguoi') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI ADD SoLuotMoiNguoi INT NULL;
END;

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'PhuongThucThanhToanApDung') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI ADD PhuongThucThanhToanApDung VARCHAR(30) NULL;
END;

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'DieuKienApDung') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI ADD DieuKienApDung NVARCHAR(500) NULL;
END;";
            await db.Database.ExecuteSqlRawAsync(ddlSql);
            _schemaKhuyenMaiReady = true;
        }
        finally
        {
            _schemaLock.Release();
        }
    }

    internal static bool ToaDoHopLe(decimal? viDo, decimal? kinhDo)
    {
        if (!viDo.HasValue || !kinhDo.HasValue) return false;
        var lat = (double)viDo.Value;
        var lon = (double)kinhDo.Value;
        if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return false;
        if (Math.Abs(lat) < 0.0001 && Math.Abs(lon) < 0.0001) return false;
        return true;
    }

    internal static double TinhHaversineKm(decimal viDo1, decimal kinhDo1, decimal viDo2, decimal kinhDo2)
    {
        static double Rad(decimal x) => (double)x * Math.PI / 180.0;
        var lat1 = Rad(viDo1);
        var lat2 = Rad(viDo2);
        var a = Math.Pow(Math.Sin((lat2 - lat1) / 2.0), 2)
            + Math.Cos(lat1) * Math.Cos(lat2) * Math.Pow(Math.Sin((Rad(kinhDo2) - Rad(kinhDo1)) / 2.0), 2);
        return 6371.0 * 2.0 * Math.Asin(Math.Sqrt(Math.Clamp(a, 0.0, 1.0)));
    }

    internal static decimal TinhPhiTuKm(double km)
    {
        return 15000m + (decimal)Math.Ceiling(Math.Max(0.0, km - 3.0)) * 5000m;
    }

    /// <summary>
    /// Phiên bản đồng bộ (tương thích ngược): tính theo Haversine và chặn tọa độ (0,0) / NULL.
    /// </summary>
    internal static (decimal Phi, double? Km) PhiGiao(CuaHang q, DiaChi d)
    {
        if (!ToaDoHopLe(q.ViDo, q.KinhDo) || !ToaDoHopLe(d.ViDo, d.KinhDo))
            return (15000m, null);

        var km = Math.Round(TinhHaversineKm(q.ViDo!.Value, q.KinhDo!.Value, d.ViDo!.Value, d.KinhDo!.Value), 2);
        return (TinhPhiTuKm(km), km);
    }

    /// <summary>
    /// Tính khoảng cách đường đi thực tế (OSRM miễn phí có cache 6 giờ),
    /// tự động dự phòng về Haversine x 1.15 nếu mất mạng hoặc OSRM chậm.
    /// </summary>
    internal static async Task<(double? Km, bool LaDuongDiThucTe)> TinhKhoangCachThucTeAsync(
        decimal? viDoQuan,
        decimal? kinhDoQuan,
        decimal? viDoGiao,
        decimal? kinhDoGiao,
        CancellationToken ct = default)
    {
        if (!ToaDoHopLe(viDoQuan, kinhDoQuan) || !ToaDoHopLe(viDoGiao, kinhDoGiao))
            return (null, false);

        var lat1 = viDoQuan!.Value;
        var lon1 = kinhDoQuan!.Value;
        var lat2 = viDoGiao!.Value;
        var lon2 = kinhDoGiao!.Value;

        var chimBayKm = TinhHaversineKm(lat1, lon1, lat2, lon2);

        // Nếu cùng vị trí / cách nhau dưới 50m -> không cần gọi mạng
        if (chimBayKm < 0.05)
            return (Math.Round(chimBayKm, 2), true);

        // Nếu đường chim bay đã > 20 km thì chắc chắn vượt xa phạm vi 10 km -> trả nhanh
        if (chimBayKm > 20.0)
            return (Math.Round(chimBayKm * HeSoDuongDiDuPhong, 2), false);

        var key = string.Format(
            CultureInfo.InvariantCulture,
            "{0:F5},{1:F5}->{2:F5},{3:F5}",
            lat1, lon1, lat2, lon2);

        var nowUtc = DateTime.UtcNow;
        if (_cacheKhoangCach.TryGetValue(key, out var cached) && cached.HetHanUtc > nowUtc)
            return (cached.Km, cached.ThucTe);

        try
        {
            var url = string.Format(
                CultureInfo.InvariantCulture,
                "https://router.project-osrm.org/route/v1/driving/{0:F6},{1:F6};{2:F6},{3:F6}?overview=false",
                lon1, lat1, lon2, lat2);

            using var resp = await _osrmClient.GetAsync(url, ct);
            if (resp.IsSuccessStatusCode)
            {
                await using var stream = await resp.Content.ReadAsStreamAsync(ct);
                using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: ct);
                if (doc.RootElement.TryGetProperty("routes", out var routes) &&
                    routes.ValueKind == JsonValueKind.Array &&
                    routes.GetArrayLength() > 0 &&
                    routes[0].TryGetProperty("distance", out var distProp) &&
                    distProp.TryGetDouble(out var meters) &&
                    meters >= 0)
                {
                    var kmThucTe = Math.Round(meters / 1000.0, 2);
                    // Bảo vệ trường hợp hiếm OSRM trả số vô lý nhỏ hơn chim bay nhiều
                    if (kmThucTe < chimBayKm * 0.85)
                        kmThucTe = Math.Round(chimBayKm, 2);

                    LuuCacheKhoangCach(key, kmThucTe, true, nowUtc.AddHours(6));
                    return (kmThucTe, true);
                }
            }
        }
        catch
        {
            // Bỏ qua lỗi mạng/timeout và dùng công thức dự phòng ổn định bên dưới
        }

        var kmDuPhong = Math.Round(chimBayKm * HeSoDuongDiDuPhong, 2);
        LuuCacheKhoangCach(key, kmDuPhong, false, nowUtc.AddMinutes(15));
        return (kmDuPhong, false);
    }

    private static void LuuCacheKhoangCach(string key, double km, bool thucTe, DateTime hetHanUtc)
    {
        if (_cacheKhoangCach.Count > 2000)
        {
            var now = DateTime.UtcNow;
            foreach (var item in _cacheKhoangCach)
            {
                if (item.Value.HetHanUtc <= now)
                    _cacheKhoangCach.TryRemove(item.Key, out _);
            }
            if (_cacheKhoangCach.Count > 2000)
                _cacheKhoangCach.Clear();
        }
        _cacheKhoangCach[key] = (km, thucTe, hetHanUtc);
    }

    internal static async Task<(decimal Phi, double? Km, bool LaDuongDiThucTe)> PhiGiaoAsync(
        CuaHang q,
        DiaChi d,
        CancellationToken ct = default)
    {
        var (km, thucTe) = await TinhKhoangCachThucTeAsync(q.ViDo, q.KinhDo, d.ViDo, d.KinhDo, ct);
        if (!km.HasValue)
            return (15000m, null, false);

        return (TinhPhiTuKm(km.Value), km.Value, thucTe);
    }

    internal static (bool HopLe, string? Loi) KiemTraPhamViGiaoHang(double? km)
    {
        if (km == null)
        {
            return (
                false,
                $"Chưa có tọa độ địa chỉ hoặc cửa hàng (chỉ nhận ship trong {BanKinhGiaoHangToiDaKm:0} km)."
            );
        }

        if (km.Value > BanKinhGiaoHangToiDaKm)
        {
            var kmHienThi = Math.Max(BanKinhGiaoHangToiDaKm + 0.01, Math.Round(km.Value, 2));
            return (
                false,
                $"Cách quán {kmHienThi:0.##} km, ngoài phạm vi {BanKinhGiaoHangToiDaKm:0} km — không nhận ship hàng."
            );
        }

        return (true, null);
    }

    /// <summary>
    /// Luôn lấy thời gian hiện tại theo múi giờ Việt Nam (UTC+7),
    /// tránh lệch 7 tiếng khi hosting (SmarterASP.NET) chạy theo UTC+0.
    /// </summary>
    internal static DateTime GioVietNam() => DateTime.UtcNow.AddHours(7);

    internal static int TinhSoPhutGiaoDuKien(double km, int tongSoLuongMon = 1)
    {
        var soPhanThem = Math.Max(0, tongSoLuongMon - 1);
        var phutThemTheoMon = Math.Min(PhutThemToiDaTheoMon, soPhanThem * PhutThemMoiPhan);
        var phutDiChuyen = (int)Math.Ceiling(Math.Max(0, km) * PhutDiChuyenMoiKm);
        return ThoiGianChuanBiPhut + phutThemTheoMon + phutDiChuyen;
    }

    internal static (bool DangGiaoTre, int SoPhutConLai, int SoPhutTre) TinhTrangThaiThoiGianGiao(
        string trangThaiDon,
        string? trangThaiGiao,
        DateTime? thoiGianGiaoDuKien,
        DateTime now)
    {
        if (!thoiGianGiaoDuKien.HasValue || trangThaiDon is "HOAN_THANH" or "DA_HUY")
            return (false, 0, 0);

        var chenhLechPhut = (thoiGianGiaoDuKien.Value - now).TotalMinutes;
        if (chenhLechPhut >= 0)
            return (false, (int)Math.Ceiling(chenhLechPhut), 0);

        var soPhutTre = Math.Max(1, (int)Math.Ceiling(-chenhLechPhut));
        var dangGiaoTre = trangThaiDon == "DANG_GIAO" && trangThaiGiao == "DA_LAY_MON";
        return (dangGiaoTre, 0, soPhutTre);
    }

    internal static async Task<(KhuyenMai? Ma, decimal Giam, string? Loi)> GiamGia(
        DatDoAnDbContext db,
        long maKhachHang,
        long cuaHang,
        decimal tienMon,
        decimal phiGiaoHang,
        string? code,
        string? phamViBatBuoc = null,
        string? phuongThucThanhToan = null)
    {
        if (string.IsNullOrWhiteSpace(code)) return (null, 0m, null);

        await DamBaoCotPhamViKhuyenMaiAsync(db);

        // Nhập trực tiếp mã không cần lưu trước, nhưng vẫn kiểm tra đủ mọi điều kiện áp dụng.
        code = code.Trim().ToUpperInvariant();
        var now = GioVietNam();
        var k = await db.KhuyenMais.AsNoTracking()
            .FirstOrDefaultAsync(x => x.MaCode == code && (x.MaCuaHang == null || x.MaCuaHang == cuaHang));

        if (k == null || k.TrangThai != "HOAT_DONG" || k.NgayBatDau > now || k.NgayKetThuc <= now)
            return (null, 0m, $"Mã {code} không khả dụng hoặc đã hết hạn.");

        var phamViThucTe = string.Equals(k.PhamViApDung, "PHI_GIAO_HANG", StringComparison.OrdinalIgnoreCase)
            ? "PHI_GIAO_HANG"
            : "SAN_PHAM";

        if (!string.IsNullOrWhiteSpace(phamViBatBuoc) &&
            !string.Equals(phamViThucTe, phamViBatBuoc, StringComparison.OrdinalIgnoreCase))
        {
            return phamViBatBuoc == "PHI_GIAO_HANG"
                ? (null, 0m, $"Mã {code} là mã giảm tiền hàng, vui lòng nhập vào ô Mã giảm tiền hàng.")
                : (null, 0m, $"Mã {code} là mã giảm phí vận chuyển, vui lòng nhập vào ô Mã giảm vận chuyển.");
        }

        if (k.ChiDonDauTien)
        {
            if (k.MaCuaHang == null)
            {
                bool daCoDonHeThong = await db.DonHangs.AsNoTracking()
                    .AnyAsync(x => x.MaKhachHang == maKhachHang && x.TrangThai != "DA_HUY");
                if (daCoDonHeThong)
                    return (null, 0m, $"Mã {code} chỉ áp dụng cho đơn hàng đầu tiên của tài khoản mới trên FoodGo.");
            }
            else
            {
                bool daCoDonTaiQuan = await db.DonHangs.AsNoTracking()
                    .AnyAsync(x => x.MaKhachHang == maKhachHang &&
                                   x.MaCuaHang == k.MaCuaHang &&
                                   x.TrangThai != "DA_HUY");
                if (daCoDonTaiQuan)
                    return (null, 0m, $"Mã {code} chỉ áp dụng cho đơn hàng đầu tiên tại cửa hàng này.");
            }
        }

        var ptttYeuCau = (k.PhuongThucThanhToanApDung ?? "").Trim().ToUpperInvariant();
        if (!string.IsNullOrEmpty(ptttYeuCau) && ptttYeuCau != "TAT_CA" && !string.IsNullOrWhiteSpace(phuongThucThanhToan))
        {
            var ptttHienTai = phuongThucThanhToan.Trim().ToUpperInvariant();
            bool khopPttt = ptttYeuCau switch
            {
                "ONLINE" => ptttHienTai is "MOMO" or "ZALOPAY" or "VNPAY",
                _ => ptttHienTai == ptttYeuCau
            };
            if (!khopPttt)
            {
                var tenPttt = ptttYeuCau switch
                {
                    "COD" => "Tiền mặt (COD)",
                    "ONLINE" => "Thanh toán online (MoMo / ZaloPay / VNPay)",
                    "MOMO" => "Ví MoMo",
                    "ZALOPAY" => "ZaloPay",
                    "VNPAY" => "VNPay",
                    _ => ptttYeuCau
                };
                return (null, 0m, $"Mã {code} chỉ áp dụng khi thanh toán bằng {tenPttt}.");
            }
        }

        if (tienMon < k.GiaTriDonToiThieu)
            return (null, 0m, $"Mã {code} yêu cầu đơn tối thiểu {k.GiaTriDonToiThieu:N0}đ.");

        if (k.SoLuotSuDungToiDa.HasValue)
        {
            int daDung = await db.DonHangs.AsNoTracking().CountAsync(x =>
                (x.MaKhuyenMai == k.MaKhuyenMai || x.MaKhuyenMaiVanChuyen == k.MaKhuyenMai) &&
                x.TrangThai != "DA_HUY");
            if (daDung >= k.SoLuotSuDungToiDa.Value)
                return (null, 0m, $"Mã {code} đã hết lượt sử dụng.");
        }

        if (k.SoLuotMoiNguoi.HasValue && maKhachHang > 0)
        {
            int khachDaDung = await db.DonHangs.AsNoTracking().CountAsync(x =>
                x.MaKhachHang == maKhachHang &&
                (x.MaKhuyenMai == k.MaKhuyenMai || x.MaKhuyenMaiVanChuyen == k.MaKhuyenMai) &&
                x.TrangThai != "DA_HUY");
            if (khachDaDung >= k.SoLuotMoiNguoi.Value)
                return (null, 0m, $"Bạn đã dùng hết giới hạn {k.SoLuotMoiNguoi.Value} lượt cho mã {code}.");
        }

        bool laGiamPhiShip = phamViThucTe == "PHI_GIAO_HANG";
        decimal coSoTinh = laGiamPhiShip ? Math.Max(0m, phiGiaoHang) : Math.Max(0m, tienMon);

        var g = k.LoaiGiamGia switch
        {
            "PHAN_TRAM" => coSoTinh * k.GiaTriGiam / 100m,
            "SO_TIEN" => k.GiaTriGiam,
            _ => 0m
        };
        if (k.GiamToiDa.HasValue)
            g = Math.Min(g, k.GiamToiDa.Value);

        var soTienGiam = Math.Min(
            coSoTinh,
            Math.Round(Math.Clamp(g, 0m, coSoTinh), 0, MidpointRounding.AwayFromZero));

        return (k, soTienGiam, null);
    }

    internal static async Task<(
        KhuyenMai? KmSanPham,
        decimal TienGiamSanPham,
        KhuyenMai? KmVanChuyen,
        decimal TienGiamVanChuyen,
        string? Loi)> ApDungHaiLoaiMaAsync(
        DatDoAnDbContext db,
        long maKhachHang,
        long cuaHang,
        decimal tienMon,
        decimal phiGiaoHang,
        string? maCodeSanPham,
        string? maCodeVanChuyen,
        string? maCodeDuPhong = null,
        string? phuongThucThanhToan = null)
    {
        var codeSp = maCodeSanPham?.Trim().ToUpperInvariant();
        var codeVc = maCodeVanChuyen?.Trim().ToUpperInvariant();

        if (string.IsNullOrEmpty(codeSp) && string.IsNullOrEmpty(codeVc) && !string.IsNullOrWhiteSpace(maCodeDuPhong))
        {
            var (kmDon, giamDon, loiDon) = await GiamGia(
                db, maKhachHang, cuaHang, tienMon, phiGiaoHang, maCodeDuPhong, null, phuongThucThanhToan);
            if (loiDon != null)
                return (null, 0m, null, 0m, loiDon);
            if (kmDon == null)
                return (null, 0m, null, 0m, null);

            return string.Equals(kmDon.PhamViApDung, "PHI_GIAO_HANG", StringComparison.OrdinalIgnoreCase)
                ? (null, 0m, kmDon, giamDon, null)
                : (kmDon, giamDon, null, 0m, null);
        }

        if (!string.IsNullOrEmpty(codeSp) && !string.IsNullOrEmpty(codeVc) && codeSp == codeVc)
        {
            return (null, 0m, null, 0m, "Không thể áp dụng cùng một mã cho cả hai mục.");
        }

        var (kmSp, giamSp, loiSp) = await GiamGia(
            db, maKhachHang, cuaHang, tienMon, phiGiaoHang, codeSp, "SAN_PHAM", phuongThucThanhToan);
        if (loiSp != null)
            return (null, 0m, null, 0m, loiSp);

        var (kmVc, giamVc, loiVc) = await GiamGia(
            db, maKhachHang, cuaHang, tienMon, phiGiaoHang, codeVc, "PHI_GIAO_HANG", phuongThucThanhToan);
        if (loiVc != null)
            return (null, 0m, null, 0m, loiVc);

        return (kmSp, giamSp, kmVc, giamVc, null);
    }
}
