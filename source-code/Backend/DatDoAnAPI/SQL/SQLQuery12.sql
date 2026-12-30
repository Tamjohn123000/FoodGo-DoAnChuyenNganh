SELECT
    MaThanhToan,
    MaDonHang,
    PhuongThuc,
    SoTien,
    TrangThai,
    MaGiaoDich,
    MaGiaoDichNhaCungCap,
    NgayThanhToan
FROM dbo.THANH_TOAN
ORDER BY MaThanhToan DESC;



SELECT
    name,
    definition
FROM sys.check_constraints
WHERE parent_object_id = OBJECT_ID('dbo.THANH_TOAN');