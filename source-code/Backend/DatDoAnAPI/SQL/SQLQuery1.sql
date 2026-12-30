USE DatDoAnDB_16;

SELECT TOP (10)
    hs.MaHoSo,
    hs.MaNguoiDung,
    hs.TrangThai,
    hs.NgayNop,
    nd.TrangThaiDuyet
FROM dbo.HO_SO_SHIPPER hs
INNER JOIN dbo.NGUOI_DUNG nd
    ON hs.MaNguoiDung = nd.MaNguoiDung
ORDER BY hs.MaHoSo DESC;