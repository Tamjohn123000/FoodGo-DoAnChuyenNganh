using System.Data;
using DatDoAnAPI.Controllers;
using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Services;

public sealed class DieuPhoiShipperService
{
    public const int SoDonToiDaMoiShipper = 4;
    public const int ThoiGianChoPhanHoiGiay = 45;
    public const int ThoiGianChoShipperToiDaPhut = 30;
    public const string LyDoTuDongHuyKhongCoShipper = "[Tự động hủy: Quá 30 phút không có shipper nhận đơn]";
    public const string LyDoTuDongHuyQuaGioGiaoDuKien = "Tự động hủy do quá thời gian giao hàng dự kiến trước khi shipper lấy món.";
    public const double BanKinhGhepCungQuanKm = 2.5;
    public const double BanKinhGhepCungTuyenGiaoKm = 3.5;

    private static volatile bool _schemaChecked;
    private static readonly SemaphoreSlim _schemaLock = new(1, 1);

    private readonly DatDoAnDbContext _db;

    public DieuPhoiShipperService(DatDoAnDbContext db)
    {
        _db = db;
    }

    public sealed record HieuSuatShipper(
        long MaShipper,
        double DiemUyTin,
        string XepLoai,
        double TyLeNhanDon,
        double TyLeHuyTuChoi,
        double TyLeHoanThanh,
        double DiemSaoTrungBinh,
        int SoLuotDanhGia,
        int TongDonDaXuLy,
        int SoDonDangGiu,
        bool DangTrucTuyen,
        double? ViDo,
        double? KinhDo,
        DateTime? CapNhatViTriLuc
    );

    public sealed record DonChoUngVien(
        long MaDonHang,
        string MaDonHienThi,
        long MaCuaHang,
        string TenCuaHang,
        string? HinhAnhCuaHang,
        string DiaChiCuaHang,
        double? ViDoQuan,
        double? KinhDoQuan,
        string DiaChiGiao,
        double? ViDoGiao,
        double? KinhDoGiao,
        DateTime NgayDat,
        int? SoPhutGiaoDuKien,
        DateTime? ThoiGianGiaoDuKien,
        decimal TongThanhToan,
        decimal PhiGiaoHang,
        string TrangThai,
        double? KhoangCachKm,
        double DiemUuTien,
        string LyDoUuTien,
        long? MaDeXuatCuaToi,
        int? GiayConLaiDeXuat,
        bool DangDuocUuTienChoToi
    );

    public async Task DamBaoBangDieuPhoiAsync()
    {
        await MaDonHangHelper.DamBaoCotMaDonHienThiAsync(_db);
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(_db);
        if (_schemaChecked) return;
        await _schemaLock.WaitAsync();
        try
        {
            if (_schemaChecked) return;
            const string ddl = @"
IF OBJECT_ID(N'dbo.VI_TRI_SHIPPER', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.VI_TRI_SHIPPER (
        MaShipper      BIGINT         NOT NULL PRIMARY KEY,
        ViDo           DECIMAL(9, 6)  NULL,
        KinhDo         DECIMAL(9, 6)  NULL,
        DangTrucTuyen  BIT            NOT NULL CONSTRAINT DF_VI_TRI_SHIPPER_Online DEFAULT (1),
        CapNhatLuc     DATETIME2(0)   NOT NULL CONSTRAINT DF_VI_TRI_SHIPPER_CapNhat DEFAULT (SYSDATETIME()),
        CONSTRAINT FK_VI_TRI_SHIPPER_NguoiDung
            FOREIGN KEY (MaShipper) REFERENCES dbo.NGUOI_DUNG(MaNguoiDung)
    );
END;

IF OBJECT_ID(N'dbo.DE_XUAT_DON_SHIPPER', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DE_XUAT_DON_SHIPPER (
        MaDeXuat         BIGINT          IDENTITY(1,1) NOT NULL PRIMARY KEY,
        MaDonHang        BIGINT          NOT NULL,
        MaShipper        BIGINT          NOT NULL,
        MaNhomGhep       VARCHAR(40)     NULL,
        TrangThai        VARCHAR(25)     NOT NULL CONSTRAINT DF_DE_XUAT_TrangThai DEFAULT ('CHO_PHAN_HOI'),
        KhoangCachKm     FLOAT           NULL,
        DiemUuTien       FLOAT           NOT NULL CONSTRAINT DF_DE_XUAT_Diem DEFAULT (0),
        LyDoUuTien       NVARCHAR(300)   NULL,
        ThoiGianGui      DATETIME2(0)    NOT NULL CONSTRAINT DF_DE_XUAT_Gui DEFAULT (SYSDATETIME()),
        HetHanLuc        DATETIME2(0)    NOT NULL,
        ThoiGianPhanHoi  DATETIME2(0)    NULL,
        CONSTRAINT FK_DE_XUAT_DonHang
            FOREIGN KEY (MaDonHang) REFERENCES dbo.DON_HANG(MaDonHang),
        CONSTRAINT FK_DE_XUAT_Shipper
            FOREIGN KEY (MaShipper) REFERENCES dbo.NGUOI_DUNG(MaNguoiDung),
        CONSTRAINT CK_DE_XUAT_TrangThai
            CHECK (TrangThai IN ('CHO_PHAN_HOI', 'DA_NHAN', 'TU_CHOI', 'HET_HAN', 'HUY_SAU_NHAN'))
    );
    CREATE INDEX IX_DE_XUAT_Shipper_TrangThai
        ON dbo.DE_XUAT_DON_SHIPPER (MaShipper, TrangThai, HetHanLuc);
    CREATE INDEX IX_DE_XUAT_DonHang_TrangThai
        ON dbo.DE_XUAT_DON_SHIPPER (MaDonHang, TrangThai);
END;

IF OBJECT_ID(N'dbo.THEO_DOI_CHO_SHIPPER', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.THEO_DOI_CHO_SHIPPER (
        MaDonHang     BIGINT        NOT NULL PRIMARY KEY,
        BatDauChoLuc  DATETIME2(0)  NOT NULL CONSTRAINT DF_TDCS_BatDau DEFAULT (SYSDATETIME()),
        HanHuyLuc     DATETIME2(0)  NOT NULL,
        CONSTRAINT FK_THEO_DOI_CHO_SHIPPER_DonHang
            FOREIGN KEY (MaDonHang) REFERENCES dbo.DON_HANG(MaDonHang)
    );
    CREATE INDEX IX_THEO_DOI_CHO_SHIPPER_HanHuy
        ON dbo.THEO_DOI_CHO_SHIPPER (HanHuyLuc);
END;";
            await _db.Database.ExecuteSqlRawAsync(ddl);
            _schemaChecked = true;
        }
        catch
        {
            _schemaChecked = true;
        }
        finally
        {
            _schemaLock.Release();
        }
    }

    public static double TinhKhoangCachKm(double? lat1, double? lon1, double? lat2, double? lon2)
    {
        if (!lat1.HasValue || !lon1.HasValue || !lat2.HasValue || !lon2.HasValue)
            return 999.0;
        if ((lat1.Value == 0 && lon1.Value == 0) || (lat2.Value == 0 && lon2.Value == 0))
            return 999.0;

        const double R = 6371.0;
        static double ToRad(double deg) => deg * Math.PI / 180.0;

        var dLat = ToRad(lat2.Value - lat1.Value);
        var dLon = ToRad(lon2.Value - lon1.Value);
        var a = Math.Sin(dLat / 2) * Math.Sin(dLat / 2) +
                Math.Cos(ToRad(lat1.Value)) * Math.Cos(ToRad(lat2.Value)) *
                Math.Sin(dLon / 2) * Math.Sin(dLon / 2);
        var c = 2 * Math.Atan2(Math.Sqrt(a), Math.Sqrt(1 - a));
        return Math.Round(R * c, 2);
    }

    public static double TinhDiemPhanBo(double? khoangCachKm, double diemUyTin)
    {
        double diemKc = khoangCachKm.HasValue
            ? Math.Clamp(100.0 - Math.Min(khoangCachKm.Value, 10.0) * 10.0, 0.0, 100.0)
            : 50.0;
        double diemUt = Math.Clamp(diemUyTin, 0.0, 100.0);
        return Math.Round(diemKc * 0.55 + diemUt * 0.45, 1);
    }

    public async Task<ViTriShipper> CapNhatViTriAsync(
        long shipperId,
        double? viDo,
        double? kinhDo,
        bool? dangTrucTuyen)
    {
        await DamBaoBangDieuPhoiAsync();

        var vt = await _db.ViTriShippers.FirstOrDefaultAsync(x => x.MaShipper == shipperId);
        if (vt == null)
        {
            vt = new ViTriShipper
            {
                MaShipper = shipperId,
                ViDo = viDo.HasValue ? (decimal)Math.Round(viDo.Value, 6) : null,
                KinhDo = kinhDo.HasValue ? (decimal)Math.Round(kinhDo.Value, 6) : null,
                DangTrucTuyen = dangTrucTuyen ?? true,
                CapNhatLuc = DateTime.Now
            };
            _db.ViTriShippers.Add(vt);
        }
        else
        {
            if (viDo.HasValue && kinhDo.HasValue && (viDo.Value != 0 || kinhDo.Value != 0))
            {
                vt.ViDo = (decimal)Math.Round(viDo.Value, 6);
                vt.KinhDo = (decimal)Math.Round(kinhDo.Value, 6);
            }
            if (dangTrucTuyen.HasValue)
            {
                vt.DangTrucTuyen = dangTrucTuyen.Value;
            }
            vt.CapNhatLuc = DateTime.Now;
        }

        await _db.SaveChangesAsync();

        if (!vt.DangTrucTuyen)
        {
            var now = DateTime.Now;
            await _db.DeXuatDonShippers
                .Where(dx => dx.MaShipper == shipperId && dx.TrangThai == "CHO_PHAN_HOI")
                .ExecuteUpdateAsync(s => s
                    .SetProperty(x => x.TrangThai, "HET_HAN")
                    .SetProperty(x => x.ThoiGianPhanHoi, now));
        }

        await DieuPhoiTatCaDonChoAsync();
        return vt;
    }

    public async Task<HieuSuatShipper> TinhHieuSuatShipperAsync(long shipperId)
    {
        await DamBaoBangDieuPhoiAsync();

        var vt = await _db.ViTriShippers.AsNoTracking()
            .FirstOrDefaultAsync(x => x.MaShipper == shipperId);

        var giaoList = await _db.GiaoHangs.AsNoTracking()
            .Where(g => g.MaShipper == shipperId)
            .Select(g => new { g.TrangThai, TrangThaiDon = g.MaDonHangNavigation.TrangThai })
            .ToListAsync();

        int soDonDangGiu = giaoList.Count(x => x.TrangThai is "DA_NHAN" or "DA_LAY_MON" or "DA_PHAN_CONG");
        int tongGiao = giaoList.Count;
        int soHoanThanh = giaoList.Count(x => x.TrangThai == "DA_GIAO" || x.TrangThaiDon == "HOAN_THANH");
        double tyLeHoanThanh = tongGiao > 0 ? Math.Round((double)soHoanThanh / tongGiao * 100.0, 1) : 100.0;

        var deXuatList = await _db.DeXuatDonShippers.AsNoTracking()
            .Where(dx => dx.MaShipper == shipperId && dx.TrangThai != "CHO_PHAN_HOI")
            .Select(dx => dx.TrangThai)
            .ToListAsync();

        int tongDeXuat = deXuatList.Count;
        int soDaNhan = deXuatList.Count(s => s == "DA_NHAN");
        int soTuChoiHoacHuy = deXuatList.Count(s => s is "TU_CHOI" or "HUY_SAU_NHAN");

        double tyLeNhanDon = tongDeXuat > 0
            ? Math.Round((double)soDaNhan / tongDeXuat * 100.0, 1)
            : 90.0;
        double tyLeHuyTuChoi = tongDeXuat > 0
            ? Math.Round((double)soTuChoiHoacHuy / tongDeXuat * 100.0, 1)
            : 0.0;

        var saoList = await _db.DanhGia.AsNoTracking()
            .Where(dg => dg.LoaiDanhGia == "SHIPPER" && dg.MaShipper == shipperId)
            .Select(dg => (int)dg.SoSao)
            .ToListAsync();

        int soLuotDanhGia = saoList.Count;
        double saoTb = soLuotDanhGia > 0 ? Math.Round(saoList.Average(), 2) : 4.8;

        double diemUyTin = Math.Round(Math.Clamp(
            tyLeNhanDon * 0.35 +
            (100.0 - tyLeHuyTuChoi) * 0.25 +
            (saoTb / 5.0 * 100.0) * 0.30 +
            tyLeHoanThanh * 0.10,
            0.0,
            100.0
        ), 1);

        string xepLoai = diemUyTin switch
        {
            >= 90 => "Xuất sắc",
            >= 75 => "Tốt",
            >= 60 => "Khá",
            _ => "Cần cải thiện"
        };

        return new HieuSuatShipper(
            shipperId,
            diemUyTin,
            xepLoai,
            tyLeNhanDon,
            tyLeHuyTuChoi,
            tyLeHoanThanh,
            saoTb,
            soLuotDanhGia,
            tongGiao,
            soDonDangGiu,
            vt?.DangTrucTuyen ?? true,
            vt?.ViDo != null ? (double)vt.ViDo.Value : null,
            vt?.KinhDo != null ? (double)vt.KinhDo.Value : null,
            vt?.CapNhatLuc
        );
    }

    public async Task<TheoDoiChoShipper> BatDauChoShipperAsync(long maDonHang)
    {
        await DamBaoBangDieuPhoiAsync();
        var now = DateTime.Now;
        var hanHuy = now.AddMinutes(ThoiGianChoShipperToiDaPhut);

        var td = await _db.TheoDoiChoShippers.FirstOrDefaultAsync(x => x.MaDonHang == maDonHang);
        if (td == null)
        {
            td = new TheoDoiChoShipper
            {
                MaDonHang = maDonHang,
                BatDauChoLuc = now,
                HanHuyLuc = hanHuy
            };
            _db.TheoDoiChoShippers.Add(td);
        }
        else
        {
            td.BatDauChoLuc = now;
            td.HanHuyLuc = hanHuy;
        }

        await _db.SaveChangesAsync();
        return td;
    }

    public Task<int> HuyDonQuaHanKhongCoShipperAsync() =>
        HuyDonQuaHanKhongCoShipperAsync(_db);

    /// <summary>
    /// Tự động hủy các đơn đã quá thời gian giao dự kiến (ThoiGianGiaoDuKien <= now)
    /// khi shipper CHƯA lấy món (chờ xác nhận, đang chuẩn bị, chờ shipper hoặc shipper mới nhận chưa lấy món).
    /// Các đơn shipper đã lấy món (DA_LAY_MON) không bị hủy mà chuyển sang cảnh báo "Giao trễ".
    /// </summary>
    public static async Task<int> HuyDonQuaThoiGianGiaoDuKienAsync(DatDoAnDbContext db)
    {
        await TinhTienDonHang.DamBaoCotPhamViKhuyenMaiAsync(db);

        var now = DateTime.Now;
        var donQuaGios = await db.DonHangs
            .Include(d => d.ThanhToan)
            .Include(d => d.GiaoHang)
            .Where(d =>
                d.ThoiGianGiaoDuKien != null &&
                d.ThoiGianGiaoDuKien <= now &&
                d.TrangThai != "HOAN_THANH" &&
                d.TrangThai != "DA_HUY")
            .ToListAsync();

        if (donQuaGios.Count == 0) return 0;

        var daHuyIds = new List<long>();

        foreach (var don in donQuaGios)
        {
            // Nếu shipper đã lấy món (DA_LAY_MON) hoặc đã giao (DA_GIAO) -> KHÔNG hủy ngang, chỉ báo Giao trễ.
            if (don.GiaoHang != null && don.GiaoHang.TrangThai is "DA_LAY_MON" or "DA_GIAO")
                continue;

            don.TrangThai = "DA_HUY";
            don.LyDoHuy = LyDoTuDongHuyQuaGioGiaoDuKien;

            if (don.GiaoHang != null)
            {
                db.GiaoHangs.Remove(don.GiaoHang);
            }

            if (don.ThanhToan != null &&
                (don.ThanhToan.TrangThai == "CHO_XU_LY" || don.ThanhToan.TrangThai == "CHO_THANH_TOAN"))
            {
                don.ThanhToan.TrangThai = "THAT_BAI";
            }

            daHuyIds.Add(don.MaDonHang);
        }

        if (daHuyIds.Count == 0) return 0;

        await db.SaveChangesAsync();

        await db.DeXuatDonShippers
            .Where(dx => daHuyIds.Contains(dx.MaDonHang) && dx.TrangThai == "CHO_PHAN_HOI")
            .ExecuteUpdateAsync(s => s
                .SetProperty(x => x.TrangThai, "HET_HAN")
                .SetProperty(x => x.ThoiGianPhanHoi, now));

        return daHuyIds.Count;
    }

    /// <summary>
    /// Kiểm tra và tự động hủy:
    /// 1) Các đơn quá thời gian giao hàng dự kiến trước khi shipper lấy món.
    /// 2) Các đơn ở trạng thái CHO_SHIPPER quá 30 phút không có tài xế nhận.
    /// </summary>
    public static async Task<int> HuyDonQuaHanKhongCoShipperAsync(DatDoAnDbContext db)
    {
        var svc = new DieuPhoiShipperService(db);
        await svc.DamBaoBangDieuPhoiAsync();

        var soDonHuyQuaEta = await HuyDonQuaThoiGianGiaoDuKienAsync(db);

        var now = DateTime.Now;
        var donChos = await db.DonHangs
            .Include(d => d.ThanhToan)
            .Where(d => d.TrangThai == "CHO_SHIPPER" && d.GiaoHang == null)
            .ToListAsync();

        if (donChos.Count == 0) return soDonHuyQuaEta;

        var donIds = donChos.Select(d => d.MaDonHang).ToList();
        var tdMap = await db.TheoDoiChoShippers
            .Where(x => donIds.Contains(x.MaDonHang))
            .ToDictionaryAsync(x => x.MaDonHang);

        var daHuyIds = new List<long>();
        var coThayDoi = false;

        foreach (var don in donChos)
        {
            if (!tdMap.TryGetValue(don.MaDonHang, out var td))
            {
                var batDau = don.NgayDat;
                td = new TheoDoiChoShipper
                {
                    MaDonHang = don.MaDonHang,
                    BatDauChoLuc = batDau,
                    HanHuyLuc = batDau.AddMinutes(ThoiGianChoShipperToiDaPhut)
                };
                db.TheoDoiChoShippers.Add(td);
                tdMap[don.MaDonHang] = td;
                coThayDoi = true;
            }

            if (td.HanHuyLuc <= now)
            {
                don.TrangThai = "DA_HUY";
                don.LyDoHuy = "Tự động hủy do quá 30 phút không có shipper nhận đơn.";

                if (string.IsNullOrWhiteSpace(don.GhiChu))
                {
                    don.GhiChu = LyDoTuDongHuyKhongCoShipper;
                }
                else if (!don.GhiChu.Contains("Quá 30 phút", StringComparison.OrdinalIgnoreCase))
                {
                    var ghep = $"{don.GhiChu.Trim()} | {LyDoTuDongHuyKhongCoShipper}";
                    don.GhiChu = ghep.Length <= 500 ? ghep : ghep[..500];
                }

                if (don.ThanhToan != null &&
                    (don.ThanhToan.TrangThai == "CHO_XU_LY" || don.ThanhToan.TrangThai == "CHO_THANH_TOAN"))
                {
                    don.ThanhToan.TrangThai = "THAT_BAI";
                }

                daHuyIds.Add(don.MaDonHang);
                coThayDoi = true;
            }
        }

        if (coThayDoi)
        {
            await db.SaveChangesAsync();
        }

        if (daHuyIds.Count > 0)
        {
            await db.DeXuatDonShippers
                .Where(dx => daHuyIds.Contains(dx.MaDonHang) && dx.TrangThai == "CHO_PHAN_HOI")
                .ExecuteUpdateAsync(s => s
                    .SetProperty(x => x.TrangThai, "HET_HAN")
                    .SetProperty(x => x.ThoiGianPhanHoi, now));
        }

        return soDonHuyQuaEta + daHuyIds.Count;
    }

    public async Task DieuPhoiTatCaDonChoAsync()
    {
        await DamBaoBangDieuPhoiAsync();
        await HuyDonQuaHanKhongCoShipperAsync(_db);
        var now = DateTime.Now;

        await _db.DeXuatDonShippers
            .Where(dx => dx.TrangThai == "CHO_PHAN_HOI" && dx.HetHanLuc <= now)
            .ExecuteUpdateAsync(s => s
                .SetProperty(x => x.TrangThai, "HET_HAN")
                .SetProperty(x => x.ThoiGianPhanHoi, now));

        var donChos = await _db.DonHangs.AsNoTracking()
            .Where(d => d.TrangThai == "CHO_SHIPPER" && d.GiaoHang == null)
            .OrderBy(d => d.NgayDat)
            .Take(50)
            .Select(d => new
            {
                d.MaDonHang,
                d.MaCuaHang,
                ViDoQuan = (double?)d.MaCuaHangNavigation.ViDo,
                KinhDoQuan = (double?)d.MaCuaHangNavigation.KinhDo
            })
            .ToListAsync();

        if (donChos.Count == 0) return;

        var donIds = donChos.Select(d => d.MaDonHang).ToList();

        var existingOffers = await _db.DeXuatDonShippers.AsNoTracking()
            .Where(dx => donIds.Contains(dx.MaDonHang))
            .Select(dx => new { dx.MaDonHang, dx.MaShipper, dx.TrangThai, dx.HetHanLuc })
            .ToListAsync();

        var mocTrucTuyen = now.AddHours(-2);
        var shipperOnline = await (
            from vt in _db.ViTriShippers.AsNoTracking()
            join nd in _db.NguoiDungs.AsNoTracking() on vt.MaShipper equals nd.MaNguoiDung
            where vt.DangTrucTuyen
                  && vt.CapNhatLuc >= mocTrucTuyen
                  && nd.TrangThai == "HOAT_DONG"
                  && nd.MaVaiTroNavigation.TenVaiTro == "SHIPPER"
            select new
            {
                vt.MaShipper,
                ViDo = (double?)vt.ViDo,
                KinhDo = (double?)vt.KinhDo
            }
        ).ToListAsync();

        if (shipperOnline.Count == 0) return;

        var hieuSuatMap = new Dictionary<long, HieuSuatShipper>();
        foreach (var s in shipperOnline)
        {
            hieuSuatMap[s.MaShipper] = await TinhHieuSuatShipperAsync(s.MaShipper);
        }

        var dangChoTheoShipper = existingOffers
            .Where(x => x.TrangThai == "CHO_PHAN_HOI" && x.HetHanLuc > now)
            .GroupBy(x => x.MaShipper)
            .ToDictionary(g => g.Key, g => g.Count());

        foreach (var don in donChos)
        {
            bool daCoDeXuatDangMo = existingOffers.Any(x =>
                x.MaDonHang == don.MaDonHang &&
                x.TrangThai == "CHO_PHAN_HOI" &&
                x.HetHanLuc > now);
            if (daCoDeXuatDangMo) continue;

            var daTuChoiSet = existingOffers
                .Where(x => x.MaDonHang == don.MaDonHang &&
                            (x.TrangThai == "TU_CHOI" || x.TrangThai == "HUY_SAU_NHAN"))
                .Select(x => x.MaShipper)
                .ToHashSet();

            var daHetHanSet = existingOffers
                .Where(x => x.MaDonHang == don.MaDonHang && x.TrangThai == "HET_HAN")
                .Select(x => x.MaShipper)
                .ToHashSet();

            List<(long ShipperId, double? Km, double DiemUyTin, double DiemUuTien)> XepHangUngVien(bool boQuaDaHetHan)
            {
                var kq = new List<(long, double?, double, double)>();
                foreach (var s in shipperOnline)
                {
                    if (daTuChoiSet.Contains(s.MaShipper)) continue;
                    if (boQuaDaHetHan && daHetHanSet.Contains(s.MaShipper)) continue;

                    var hs = hieuSuatMap[s.MaShipper];
                    int dangCho = dangChoTheoShipper.GetValueOrDefault(s.MaShipper, 0);
                    if (hs.SoDonDangGiu + dangCho >= SoDonToiDaMoiShipper) continue;

                    bool coToaDo = s.ViDo.HasValue && s.KinhDo.HasValue &&
                                   don.ViDoQuan.HasValue && don.KinhDoQuan.HasValue &&
                                   (s.ViDo.Value != 0 || s.KinhDo.Value != 0) &&
                                   (don.ViDoQuan.Value != 0 || don.KinhDoQuan.Value != 0);

                    double? km = coToaDo
                        ? TinhKhoangCachKm(s.ViDo, s.KinhDo, don.ViDoQuan, don.KinhDoQuan)
                        : null;

                    double diem = TinhDiemPhanBo(km, hs.DiemUyTin);
                    kq.Add((s.MaShipper, km, hs.DiemUyTin, diem));
                }

                return kq
                    .OrderByDescending(x => x.Item4)
                    .ThenBy(x => x.Item2 ?? 9999.0)
                    .ThenByDescending(x => x.Item3)
                    .ToList();
            }

            var ungViens = XepHangUngVien(boQuaDaHetHan: true);
            if (ungViens.Count == 0)
            {
                ungViens = XepHangUngVien(boQuaDaHetHan: false);
            }
            if (ungViens.Count == 0) continue;

            var top1 = ungViens[0];
            var lyDo = top1.Km.HasValue
                ? $"Hạng #1/{ungViens.Count} · Cách quán {top1.Km.Value:0.0} km · Uy tín {top1.DiemUyTin:0.#}đ"
                : $"Hạng #1/{ungViens.Count} · Uy tín {top1.DiemUyTin:0.#}đ";

            _db.DeXuatDonShippers.Add(new DeXuatDonShipper
            {
                MaDonHang = don.MaDonHang,
                MaShipper = top1.ShipperId,
                TrangThai = "CHO_PHAN_HOI",
                KhoangCachKm = top1.Km,
                DiemUuTien = top1.DiemUuTien,
                LyDoUuTien = lyDo,
                ThoiGianGui = now,
                HetHanLuc = now.AddSeconds(ThoiGianChoPhanHoiGiay)
            });

            dangChoTheoShipper[top1.ShipperId] = dangChoTheoShipper.GetValueOrDefault(top1.ShipperId, 0) + 1;
        }

        await _db.SaveChangesAsync();
    }

    public async Task<object> LayBangDieuPhoiChoShipperAsync(
        long shipperId,
        double? viDoQuery,
        double? kinhDoQuery)
    {
        await DamBaoBangDieuPhoiAsync();

        if (viDoQuery.HasValue && kinhDoQuery.HasValue && (viDoQuery.Value != 0 || kinhDoQuery.Value != 0))
        {
            await CapNhatViTriAsync(shipperId, viDoQuery, kinhDoQuery, null);
        }
        else
        {
            var daCoVt = await _db.ViTriShippers.AnyAsync(x => x.MaShipper == shipperId);
            if (!daCoVt)
            {
                await CapNhatViTriAsync(shipperId, null, null, true);
            }
            else
            {
                await DieuPhoiTatCaDonChoAsync();
            }
        }

        var hs = await TinhHieuSuatShipperAsync(shipperId);
        var now = DateTime.Now;

        var rawDons = await _db.DonHangs.AsNoTracking()
            .Where(d => d.TrangThai == "CHO_SHIPPER" && d.GiaoHang == null)
            .OrderBy(d => d.NgayDat).ThenBy(d => d.MaDonHang)
            .Take(100)
            .Select(d => new
            {
                d.MaDonHang,
                d.MaDonHienThi,
                d.MaCuaHang,
                TenCuaHang = d.MaCuaHangNavigation.TenCuaHang,
                HinhAnhCuaHang = d.MaCuaHangNavigation.HinhAnh ?? d.MaCuaHangNavigation.MaChuCuaHangNavigation.AnhDaiDien,
                DiaChiCuaHang = d.MaCuaHangNavigation.DiaChi,
                ViDoQuan = (double?)d.MaCuaHangNavigation.ViDo,
                KinhDoQuan = (double?)d.MaCuaHangNavigation.KinhDo,
                d.DiaChiGiao,
                ViDoGiao = (double?)d.ViDoGiao,
                KinhDoGiao = (double?)d.KinhDoGiao,
                d.NgayDat,
                d.SoPhutGiaoDuKien,
                d.ThoiGianGiaoDuKien,
                TongThanhToan = d.TongThanhToan ?? (d.TongTienMon + d.PhiGiaoHang - d.TienGiamGia),
                d.PhiGiaoHang,
                d.TrangThai
            })
            .ToListAsync();

        var donIds = rawDons.Select(d => d.MaDonHang).ToList();

        var activeOffers = donIds.Count == 0
            ? new List<DeXuatDonShipper>()
            : await _db.DeXuatDonShippers.AsNoTracking()
                .Where(dx => donIds.Contains(dx.MaDonHang) &&
                             dx.TrangThai == "CHO_PHAN_HOI" &&
                             dx.HetHanLuc > now)
                .ToListAsync();

        var offerByDon = activeOffers
            .GroupBy(x => x.MaDonHang)
            .ToDictionary(g => g.Key, g => g.OrderByDescending(x => x.MaDeXuat).First());

        var viDoShipper = viDoQuery ?? hs.ViDo;
        var kinhDoShipper = kinhDoQuery ?? hs.KinhDo;

        var deXuatUuTien = new List<object>();
        var dsDonKhaDung = new List<DonChoUngVien>();

        foreach (var d in rawDons)
        {
            offerByDon.TryGetValue(d.MaDonHang, out var offer);

            if (offer != null && offer.MaShipper != shipperId)
            {
                continue;
            }

            bool coToaDo = viDoShipper.HasValue && kinhDoShipper.HasValue &&
                           d.ViDoQuan.HasValue && d.KinhDoQuan.HasValue &&
                           (viDoShipper.Value != 0 || kinhDoShipper.Value != 0) &&
                           (d.ViDoQuan.Value != 0 || d.KinhDoQuan.Value != 0);

            double? km = offer?.KhoangCachKm ?? (coToaDo
                ? TinhKhoangCachKm(viDoShipper, kinhDoShipper, d.ViDoQuan, d.KinhDoQuan)
                : null);

            double diemUuTien = offer?.DiemUuTien ?? TinhDiemPhanBo(km, hs.DiemUyTin);
            string lyDo = !string.IsNullOrWhiteSpace(offer?.LyDoUuTien)
                ? offer!.LyDoUuTien!
                : (km.HasValue
                    ? $"Cách quán {km.Value:0.0} km · Uy tín {hs.DiemUyTin:0.#}đ"
                    : $"Uy tín {hs.DiemUyTin:0.#}đ");

            int? giayConLai = offer != null
                ? Math.Max(1, (int)Math.Ceiling((offer.HetHanLuc - now).TotalSeconds))
                : null;

            var maHienThi = MaDonHangHelper.DinhDang(d.MaDonHienThi, d.MaDonHang);
            var item = new DonChoUngVien(
                d.MaDonHang,
                maHienThi,
                d.MaCuaHang,
                d.TenCuaHang,
                d.HinhAnhCuaHang,
                d.DiaChiCuaHang,
                d.ViDoQuan,
                d.KinhDoQuan,
                d.DiaChiGiao,
                d.ViDoGiao,
                d.KinhDoGiao,
                d.NgayDat,
                d.SoPhutGiaoDuKien,
                d.ThoiGianGiaoDuKien,
                d.TongThanhToan,
                d.PhiGiaoHang,
                d.TrangThai,
                km,
                diemUuTien,
                lyDo,
                offer?.MaDeXuat,
                giayConLai,
                offer != null
            );

            dsDonKhaDung.Add(item);

            if (offer != null && hs.DangTrucTuyen)
            {
                deXuatUuTien.Add(new
                {
                    maDeXuat = offer.MaDeXuat,
                    maDonHang = d.MaDonHang,
                    maDonHienThi = maHienThi,
                    maCuaHang = d.MaCuaHang,
                    tenCuaHang = d.TenCuaHang,
                    hinhAnhCuaHang = d.HinhAnhCuaHang,
                    diaChiCuaHang = d.DiaChiCuaHang,
                    ngayDat = d.NgayDat,
                    soPhutGiaoDuKien = d.SoPhutGiaoDuKien,
                    thoiGianGiaoDuKien = d.ThoiGianGiaoDuKien,
                    tongThanhToan = d.TongThanhToan,
                    phiGiaoHang = d.PhiGiaoHang,
                    khoangCachKm = km,
                    diemUuTien,
                    lyDoUuTien = lyDo,
                    giayConLai = giayConLai ?? ThoiGianChoPhanHoiGiay,
                    hetHanLuc = offer.HetHanLuc
                });
            }
        }

        dsDonKhaDung = dsDonKhaDung
            .OrderByDescending(x => x.DangDuocUuTienChoToi)
            .ThenByDescending(x => x.DiemUuTien)
            .ThenBy(x => x.KhoangCachKm ?? 9999.0)
            .ThenBy(x => x.NgayDat)
            .ToList();

        var nhomGhep = TaoNhomGhepDon(dsDonKhaDung, viDoShipper, kinhDoShipper);

        var goiYDon = dsDonKhaDung.Select(x => new
        {
            maDonHang = x.MaDonHang,
            maDonHienThi = x.MaDonHienThi,
            maCuaHang = x.MaCuaHang,
            tenCuaHang = x.TenCuaHang,
            hinhAnhCuaHang = x.HinhAnhCuaHang,
            diaChiCuaHang = x.DiaChiCuaHang,
            ngayDat = x.NgayDat,
            soPhutGiaoDuKien = x.SoPhutGiaoDuKien,
            thoiGianGiaoDuKien = x.ThoiGianGiaoDuKien,
            tongThanhToan = x.TongThanhToan,
            phiGiaoHang = x.PhiGiaoHang,
            trangThai = x.TrangThai,
            khoangCachKm = x.KhoangCachKm,
            diemUuTien = x.DiemUuTien,
            lyDoUuTien = x.LyDoUuTien,
            maDeXuat = x.MaDeXuatCuaToi,
            giayConLai = x.GiayConLaiDeXuat,
            duocUuTien = x.DangDuocUuTienChoToi
        }).ToList();

        return new
        {
            thongTinShipper = new
            {
                diemUyTin = hs.DiemUyTin,
                xepLoai = hs.XepLoai,
                tyLeNhanDon = hs.TyLeNhanDon,
                tyLeHuyTuChoi = hs.TyLeHuyTuChoi,
                tyLeHoanThanh = hs.TyLeHoanThanh,
                diemSaoTrungBinh = hs.DiemSaoTrungBinh,
                soLuotDanhGia = hs.SoLuotDanhGia,
                tongDonDaXuLy = hs.TongDonDaXuLy,
                soDonDangGiu = hs.SoDonDangGiu,
                soDonToiDa = SoDonToiDaMoiShipper,
                dangTrucTuyen = hs.DangTrucTuyen,
                viDo = hs.ViDo,
                kinhDo = hs.KinhDo
            },
            deXuatUuTien,
            nhomGhep,
            goiYDon
        };
    }

    private static List<object> TaoNhomGhepDon(
        List<DonChoUngVien> dsDon,
        double? viDoShipper,
        double? kinhDoShipper)
    {
        var used = new HashSet<long>();
        var groups = new List<object>();
        int groupSeq = 1;

        static List<DonChoUngVien> SapXepLoTrinhGiao(
            List<DonChoUngVien> chunk,
            double? startLat,
            double? startLon)
        {
            if (chunk.Count <= 1) return chunk;
            var remaining = new List<DonChoUngVien>(chunk);
            var ordered = new List<DonChoUngVien>(chunk.Count);
            double? curLat = startLat ?? chunk[0].ViDoQuan;
            double? curLon = startLon ?? chunk[0].KinhDoQuan;

            while (remaining.Count > 0)
            {
                int bestIdx = 0;
                double bestDist = double.MaxValue;
                for (int i = 0; i < remaining.Count; i++)
                {
                    var d = TinhKhoangCachKm(curLat, curLon, remaining[i].ViDoGiao, remaining[i].KinhDoGiao);
                    if (d < bestDist)
                    {
                        bestDist = d;
                        bestIdx = i;
                    }
                }
                var chosen = remaining[bestIdx];
                ordered.Add(chosen);
                remaining.RemoveAt(bestIdx);
                if (chosen.ViDoGiao.HasValue && chosen.KinhDoGiao.HasValue)
                {
                    curLat = chosen.ViDoGiao;
                    curLon = chosen.KinhDoGiao;
                }
            }
            return ordered;
        }

        static double? UocTinhTongQuangDuongKm(
            List<DonChoUngVien> ordered,
            double? startLat,
            double? startLon)
        {
            double total = 0;
            bool hasAny = false;
            double? curLat = startLat;
            double? curLon = startLon;

            foreach (var quan in ordered.GroupBy(x => x.MaCuaHang).Select(g => g.First()))
            {
                if (curLat.HasValue && curLon.HasValue && quan.ViDoQuan.HasValue && quan.KinhDoQuan.HasValue)
                {
                    var km = TinhKhoangCachKm(curLat, curLon, quan.ViDoQuan, quan.KinhDoQuan);
                    if (km < 900) { total += km; hasAny = true; }
                }
                if (quan.ViDoQuan.HasValue && quan.KinhDoQuan.HasValue)
                {
                    curLat = quan.ViDoQuan;
                    curLon = quan.KinhDoQuan;
                }
            }

            foreach (var stop in ordered)
            {
                if (curLat.HasValue && curLon.HasValue && stop.ViDoGiao.HasValue && stop.KinhDoGiao.HasValue)
                {
                    var km = TinhKhoangCachKm(curLat, curLon, stop.ViDoGiao, stop.KinhDoGiao);
                    if (km < 900) { total += km; hasAny = true; }
                }
                if (stop.ViDoGiao.HasValue && stop.KinhDoGiao.HasValue)
                {
                    curLat = stop.ViDoGiao;
                    curLon = stop.KinhDoGiao;
                }
            }

            return hasAny ? Math.Round(total, 1) : null;
        }

        foreach (var q in dsDon.GroupBy(x => x.MaCuaHang))
        {
            var cands = q.Where(x => !used.Contains(x.MaDonHang)).ToList();
            if (cands.Count < 2) continue;

            for (int i = 0; i < cands.Count; i += 4)
            {
                var rawChunk = cands.Skip(i).Take(4).ToList();
                if (rawChunk.Count < 2) continue;

                var ordered = SapXepLoTrinhGiao(rawChunk, rawChunk[0].ViDoQuan, rawChunk[0].KinhDoQuan);
                foreach (var c in ordered) used.Add(c.MaDonHang);

                groups.Add(new
                {
                    maNhom = $"GHEP-QUAN-{groupSeq++}",
                    loaiGhep = "CUNG_QUAN",
                    nhanLoaiGhep = $"Đơn ghép {ordered.Count} đơn · Cùng quán",
                    tenCuaHang = ordered[0].TenCuaHang,
                    hinhAnhCuaHang = ordered[0].HinhAnhCuaHang,
                    diaChiCuaHang = ordered[0].DiaChiCuaHang,
                    soDon = ordered.Count,
                    tongThanhToan = ordered.Sum(x => x.TongThanhToan),
                    tongPhiGiaoHang = ordered.Sum(x => x.PhiGiaoHang),
                    tongQuangDuongKm = UocTinhTongQuangDuongKm(ordered, viDoShipper, kinhDoShipper),
                    diemUuTienTrungBinh = Math.Round(ordered.Average(x => x.DiemUuTien), 1),
                    donHangs = ordered.Select((x, idx) => new
                    {
                        thuTuGiao = idx + 1,
                        maDonHang = x.MaDonHang,
                        maDonHienThi = x.MaDonHienThi,
                        tenCuaHang = x.TenCuaHang,
                        hinhAnhCuaHang = x.HinhAnhCuaHang,
                        diaChiCuaHang = x.DiaChiCuaHang,
                        ngayDat = x.NgayDat,
                        soPhutGiaoDuKien = x.SoPhutGiaoDuKien,
                        thoiGianGiaoDuKien = x.ThoiGianGiaoDuKien,
                        tongThanhToan = x.TongThanhToan,
                        phiGiaoHang = x.PhiGiaoHang,
                        khoangCachKm = x.KhoangCachKm,
                        diemUuTien = x.DiemUuTien,
                        lyDoUuTien = x.LyDoUuTien
                    }).ToList()
                });
            }
        }

        var remaining = dsDon.Where(x => !used.Contains(x.MaDonHang)).ToList();
        for (int i = 0; i < remaining.Count; i++)
        {
            var seed = remaining[i];
            if (used.Contains(seed.MaDonHang)) continue;

            var cluster = new List<DonChoUngVien> { seed };
            for (int j = i + 1; j < remaining.Count && cluster.Count < 4; j++)
            {
                var cand = remaining[j];
                if (used.Contains(cand.MaDonHang)) continue;

                double kcQuan = TinhKhoangCachKm(seed.ViDoQuan, seed.KinhDoQuan, cand.ViDoQuan, cand.KinhDoQuan);
                double kcGiao = TinhKhoangCachKm(seed.ViDoGiao, seed.KinhDoGiao, cand.ViDoGiao, cand.KinhDoGiao);

                bool ganTuyenGps = kcQuan <= BanKinhGhepCungQuanKm && kcGiao <= BanKinhGhepCungTuyenGiaoKm;
                bool ganMotChieu = kcQuan <= 1.5 || kcGiao <= 2.0;

                if (ganTuyenGps || ganMotChieu)
                {
                    cluster.Add(cand);
                }
            }

            if (cluster.Count >= 2)
            {
                var ordered = SapXepLoTrinhGiao(cluster, viDoShipper ?? seed.ViDoQuan, kinhDoShipper ?? seed.KinhDoQuan);
                foreach (var c in ordered) used.Add(c.MaDonHang);

                var soQuan = ordered.Select(x => x.MaCuaHang).Distinct().Count();
                groups.Add(new
                {
                    maNhom = $"GHEP-TUYEN-{groupSeq++}",
                    loaiGhep = "CUNG_TUYEN",
                    nhanLoaiGhep = $"Đơn ghép {ordered.Count} đơn · Cùng tuyến ({soQuan} quán)",
                    tenCuaHang = string.Join(" + ", ordered.Select(x => x.TenCuaHang).Distinct().Take(2)),
                    hinhAnhCuaHang = ordered[0].HinhAnhCuaHang,
                    diaChiCuaHang = ordered[0].DiaChiCuaHang,
                    soDon = ordered.Count,
                    tongThanhToan = ordered.Sum(x => x.TongThanhToan),
                    tongPhiGiaoHang = ordered.Sum(x => x.PhiGiaoHang),
                    tongQuangDuongKm = UocTinhTongQuangDuongKm(ordered, viDoShipper, kinhDoShipper),
                    diemUuTienTrungBinh = Math.Round(ordered.Average(x => x.DiemUuTien), 1),
                    donHangs = ordered.Select((x, idx) => new
                    {
                        thuTuGiao = idx + 1,
                        maDonHang = x.MaDonHang,
                        maDonHienThi = x.MaDonHienThi,
                        tenCuaHang = x.TenCuaHang,
                        hinhAnhCuaHang = x.HinhAnhCuaHang,
                        diaChiCuaHang = x.DiaChiCuaHang,
                        ngayDat = x.NgayDat,
                        soPhutGiaoDuKien = x.SoPhutGiaoDuKien,
                        thoiGianGiaoDuKien = x.ThoiGianGiaoDuKien,
                        tongThanhToan = x.TongThanhToan,
                        phiGiaoHang = x.PhiGiaoHang,
                        khoangCachKm = x.KhoangCachKm,
                        diemUuTien = x.DiemUuTien,
                        lyDoUuTien = x.LyDoUuTien
                    }).ToList()
                });
            }
        }

        return groups;
    }

    public async Task<(bool Ok, int StatusCode, string ThongBao, object? DuLieu)> NhanDeXuatAsync(
        long shipperId,
        long maDeXuat)
    {
        await DamBaoBangDieuPhoiAsync();
        var now = DateTime.Now;

        var dx = await _db.DeXuatDonShippers
            .FirstOrDefaultAsync(x => x.MaDeXuat == maDeXuat && x.MaShipper == shipperId);
        if (dx == null)
            return (false, 404, "Không tìm thấy đề xuất đơn hàng của bạn.", null);

        if (dx.TrangThai != "CHO_PHAN_HOI")
            return (false, 409, "Đề xuất này đã được xử lý trước đó.", null);

        if (dx.HetHanLuc <= now)
        {
            dx.TrangThai = "HET_HAN";
            dx.ThoiGianPhanHoi = now;
            await _db.SaveChangesAsync();
            await DieuPhoiTatCaDonChoAsync();
            return (false, 409, "Đề xuất đã hết thời gian phản hồi và được chuyển sang tài xế tiếp theo.", null);
        }

        return await NhanMotDonNoiBoAsync(shipperId, dx.MaDonHang, dx.MaDeXuat);
    }

    public async Task<(bool Ok, int StatusCode, string ThongBao, object? DuLieu)> TuChoiDeXuatAsync(
        long shipperId,
        long maDeXuat)
    {
        await DamBaoBangDieuPhoiAsync();
        var now = DateTime.Now;

        var dx = await _db.DeXuatDonShippers
            .FirstOrDefaultAsync(x => x.MaDeXuat == maDeXuat && x.MaShipper == shipperId);
        if (dx == null)
            return (false, 404, "Không tìm thấy đề xuất đơn hàng của bạn.", null);

        if (dx.TrangThai != "CHO_PHAN_HOI")
            return (false, 409, "Đề xuất này không còn ở trạng thái chờ phản hồi.", null);

        dx.TrangThai = "TU_CHOI";
        dx.ThoiGianPhanHoi = now;
        await _db.SaveChangesAsync();

        await DieuPhoiTatCaDonChoAsync();

        return (true, 200, "Đã từ chối đơn. Hệ thống đã chuyển đơn sang tài xế tiếp theo.", new
        {
            maDeXuat = dx.MaDeXuat,
            maDonHang = dx.MaDonHang,
            trangThai = dx.TrangThai
        });
    }

    public async Task<(bool Ok, int StatusCode, string ThongBao, object? DuLieu)> NhanMotDonNoiBoAsync(
        long shipperId,
        long maDonHang,
        long? maDeXuat = null)
    {
        await DamBaoBangDieuPhoiAsync();
        await HuyDonQuaHanKhongCoShipperAsync(_db);

        int dangGiu = await _db.GiaoHangs.AsNoTracking()
            .CountAsync(g => g.MaShipper == shipperId &&
                             (g.TrangThai == "DA_NHAN" || g.TrangThai == "DA_LAY_MON" || g.TrangThai == "DA_PHAN_CONG"));
        if (dangGiu >= SoDonToiDaMoiShipper)
            return (false, 409, $"Bạn đang giữ tối đa {SoDonToiDaMoiShipper} đơn. Hãy hoàn thành bớt trước khi nhận thêm.", null);

        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.ReadCommitted);
        var updated = await _db.DonHangs
            .Where(d => d.MaDonHang == maDonHang && d.TrangThai == "CHO_SHIPPER" && d.GiaoHang == null)
            .ExecuteUpdateAsync(s => s.SetProperty(d => d.TrangThai, "DANG_GIAO"));

        if (updated != 1)
        {
            await tx.RollbackAsync();
            return (false, 409, "Đơn đã được tài xế khác nhận, đã hủy quá hạn hoặc không còn chờ shipper.", null);
        }

        var now = DateTime.Now;
        _db.GiaoHangs.Add(new GiaoHang
        {
            MaDonHang = maDonHang,
            MaShipper = shipperId,
            TrangThai = "DA_NHAN",
            ThoiGianNhanDon = now
        });

        var myOffer = maDeXuat.HasValue
            ? await _db.DeXuatDonShippers.FirstOrDefaultAsync(x => x.MaDeXuat == maDeXuat.Value && x.MaShipper == shipperId)
            : await _db.DeXuatDonShippers
                .Where(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId && x.TrangThai == "CHO_PHAN_HOI")
                .OrderByDescending(x => x.MaDeXuat)
                .FirstOrDefaultAsync();

        if (myOffer != null)
        {
            myOffer.TrangThai = "DA_NHAN";
            myOffer.ThoiGianPhanHoi = now;
        }
        else
        {
            _db.DeXuatDonShippers.Add(new DeXuatDonShipper
            {
                MaDonHang = maDonHang,
                MaShipper = shipperId,
                TrangThai = "DA_NHAN",
                DiemUuTien = 80,
                LyDoUuTien = "Nhận trực tiếp từ danh sách gợi ý",
                ThoiGianGui = now,
                HetHanLuc = now,
                ThoiGianPhanHoi = now
            });
        }

        await _db.DeXuatDonShippers
            .Where(x => x.MaDonHang == maDonHang && x.MaShipper != shipperId && x.TrangThai == "CHO_PHAN_HOI")
            .ExecuteUpdateAsync(s => s
                .SetProperty(x => x.TrangThai, "HET_HAN")
                .SetProperty(x => x.ThoiGianPhanHoi, now));

        try
        {
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        }
        catch (DbUpdateException)
        {
            await tx.RollbackAsync();
            return (false, 409, "Đơn này vừa được phân công. Vui lòng tải lại.", null);
        }

        return (true, 200, "Nhận đơn thành công.", new
        {
            maDonHang,
            trangThai = "DANG_GIAO",
            trangThaiGiao = "DA_NHAN"
        });
    }

    public async Task<(bool Ok, int StatusCode, string ThongBao, object? DuLieu)> NhanNhomDonAsync(
        long shipperId,
        List<long> maDonHangs)
    {
        await DamBaoBangDieuPhoiAsync();
        await HuyDonQuaHanKhongCoShipperAsync(_db);

        var ids = maDonHangs.Where(x => x > 0).Distinct().ToList();
        if (ids.Count is < 2 or > SoDonToiDaMoiShipper)
            return (false, 400, $"Mỗi đơn ghép cần từ 2 đến {SoDonToiDaMoiShipper} đơn hàng.", null);

        int dangGiu = await _db.GiaoHangs.AsNoTracking()
            .CountAsync(g => g.MaShipper == shipperId &&
                             (g.TrangThai == "DA_NHAN" || g.TrangThai == "DA_LAY_MON" || g.TrangThai == "DA_PHAN_CONG"));
        if (dangGiu + ids.Count > SoDonToiDaMoiShipper)
            return (false, 409, $"Bạn đang giữ {dangGiu} đơn. Tổng số đơn đang giao không vượt quá {SoDonToiDaMoiShipper} đơn.", null);

        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.ReadCommitted);
        var now = DateTime.Now;
        var maNhom = $"GHEP-{now:HHmmss}-{shipperId}";
        var daNhan = new List<long>();

        foreach (var maDon in ids)
        {
            var updated = await _db.DonHangs
                .Where(d => d.MaDonHang == maDon && d.TrangThai == "CHO_SHIPPER" && d.GiaoHang == null)
                .ExecuteUpdateAsync(s => s.SetProperty(d => d.TrangThai, "DANG_GIAO"));

            if (updated != 1)
            {
                await tx.RollbackAsync();
                return (false, 409, $"Đơn #{maDon} đã được shipper khác nhận, đã hủy quá hạn hoặc không còn khả dụng.", null);
            }

            _db.GiaoHangs.Add(new GiaoHang
            {
                MaDonHang = maDon,
                MaShipper = shipperId,
                TrangThai = "DA_NHAN",
                ThoiGianNhanDon = now,
                GhiChu = $"Đơn ghép {maNhom}"
            });

            var offer = await _db.DeXuatDonShippers
                .Where(x => x.MaDonHang == maDon && x.MaShipper == shipperId && x.TrangThai == "CHO_PHAN_HOI")
                .OrderByDescending(x => x.MaDeXuat)
                .FirstOrDefaultAsync();
            if (offer != null)
            {
                offer.TrangThai = "DA_NHAN";
                offer.MaNhomGhep = maNhom;
                offer.ThoiGianPhanHoi = now;
            }
            else
            {
                _db.DeXuatDonShippers.Add(new DeXuatDonShipper
                {
                    MaDonHang = maDon,
                    MaShipper = shipperId,
                    MaNhomGhep = maNhom,
                    TrangThai = "DA_NHAN",
                    DiemUuTien = 85,
                    LyDoUuTien = $"Nhận ghép {ids.Count} đơn ({maNhom})",
                    ThoiGianGui = now,
                    HetHanLuc = now,
                    ThoiGianPhanHoi = now
                });
            }

            await _db.DeXuatDonShippers
                .Where(x => x.MaDonHang == maDon && x.MaShipper != shipperId && x.TrangThai == "CHO_PHAN_HOI")
                .ExecuteUpdateAsync(s => s
                    .SetProperty(x => x.TrangThai, "HET_HAN")
                    .SetProperty(x => x.ThoiGianPhanHoi, now));

            daNhan.Add(maDon);
        }

        try
        {
            await _db.SaveChangesAsync();
            await tx.CommitAsync();
        }
        catch (DbUpdateException)
        {
            await tx.RollbackAsync();
            return (false, 409, "Nhóm đơn vừa được phân công. Vui lòng tải lại.", null);
        }

        return (true, 200, $"Đã nhận ghép {daNhan.Count} đơn hàng thành công!", new
        {
            maNhom,
            maDonHangs = daNhan,
            soDonDaNhan = daNhan.Count
        });
    }

    public async Task<(bool Ok, int StatusCode, string ThongBao)> HuyNhanDonTruocKhiLayAsync(
        long shipperId,
        long maDonHang,
        string? lyDo = null)
    {
        var lyDoSach = lyDo?.Trim();
        if (string.IsNullOrWhiteSpace(lyDoSach) || lyDoSach.Length < 3)
            return (false, 400, "Vui lòng chọn hoặc nhập lý do hủy nhận đơn (tối thiểu 3 ký tự).");

        await DamBaoBangDieuPhoiAsync();
        await using var tx = await _db.Database.BeginTransactionAsync(IsolationLevel.ReadCommitted);

        var g = await _db.GiaoHangs
            .Include(x => x.MaDonHangNavigation)
            .FirstOrDefaultAsync(x => x.MaDonHang == maDonHang && x.MaShipper == shipperId);

        if (g == null)
            return (false, 404, "Đơn hàng không thuộc tài khoản shipper của bạn.");

        if (g.TrangThai != "DA_NHAN" || g.MaDonHangNavigation.TrangThai != "DANG_GIAO")
            return (false, 409, "Chỉ có thể hủy nhận đơn khi bạn chưa lấy món từ quán.");

        var now = DateTime.Now;
        g.MaDonHangNavigation.TrangThai = "CHO_SHIPPER";
        _db.GiaoHangs.Remove(g);

        var ghiNhanLyDo = $"Tài xế hủy nhận: {lyDoSach}";
        if (ghiNhanLyDo.Length > 300) ghiNhanLyDo = ghiNhanLyDo[..300];

        _db.DeXuatDonShippers.Add(new DeXuatDonShipper
        {
            MaDonHang = maDonHang,
            MaShipper = shipperId,
            TrangThai = "HUY_SAU_NHAN",
            DiemUuTien = 0,
            LyDoUuTien = ghiNhanLyDo,
            ThoiGianGui = now,
            HetHanLuc = now,
            ThoiGianPhanHoi = now
        });

        await _db.SaveChangesAsync();
        await tx.CommitAsync();

        await DieuPhoiTatCaDonChoAsync();
        return (true, 200, "Đã hủy nhận đơn. Đơn đã được chuyển sang tài xế khác.");
    }
}
