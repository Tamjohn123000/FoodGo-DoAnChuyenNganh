USE DatDoAnDB_16;

SELECT TOP (10)
    hs.MaHoSo,
    hs.MaNguoiDung,
    nd.HoTen,
    vt.TenVaiTro,
    nd.TrangThaiDuyet,
    hs.TrangThai AS TrangThaiHoSo,
    hs.CCCDMatTruoc,
    hs.CCCDMatSau,
    hs.GiayPhepLaiXe,
    hs.GiayDangKyXe,
    hs.NgayNop
FROM dbo.HO_SO_SHIPPER hs
INNER JOIN dbo.NGUOI_DUNG nd
    ON hs.MaNguoiDung = nd.MaNguoiDung
INNER JOIN dbo.VAI_TRO vt
    ON nd.MaVaiTro = vt.MaVaiTro
ORDER BY hs.MaHoSo DESC;