-- =====================================================================
-- FOODGO: AP DUNG DONG THOI 1 MA GIAM TIEN HANG + 1 MA GIAM VAN CHUYEN
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

IF COL_LENGTH(N'dbo.DON_HANG', N'MaKhuyenMaiVanChuyen') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD MaKhuyenMaiVanChuyen BIGINT NULL;
END
GO

IF COL_LENGTH(N'dbo.DON_HANG', N'MaCodeVanChuyenKhiDat') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD MaCodeVanChuyenKhiDat VARCHAR(50) NULL;
END
GO

IF COL_LENGTH(N'dbo.DON_HANG', N'TienGiamSanPham') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD TienGiamSanPham DECIMAL(12, 2) NOT NULL
            CONSTRAINT DF_DON_HANG_TienGiamSanPham DEFAULT (0);
END
GO

IF COL_LENGTH(N'dbo.DON_HANG', N'TienGiamVanChuyen') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD TienGiamVanChuyen DECIMAL(12, 2) NOT NULL
            CONSTRAINT DF_DON_HANG_TienGiamVanChuyen DEFAULT (0);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_DON_HANG_KhuyenMaiVanChuyen'
      AND parent_object_id = OBJECT_ID(N'dbo.DON_HANG')
)
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD CONSTRAINT FK_DON_HANG_KhuyenMaiVanChuyen
            FOREIGN KEY (MaKhuyenMaiVanChuyen) REFERENCES dbo.KHUYEN_MAI(MaKhuyenMai);
END
GO

-- Dong bo du lieu cac don cu co giam gia
UPDATE d
SET d.TienGiamVanChuyen = d.TienGiamGia,
    d.MaKhuyenMaiVanChuyen = d.MaKhuyenMai,
    d.MaCodeVanChuyenKhiDat = d.MaCodeKhiDat,
    d.MaKhuyenMai = NULL,
    d.MaCodeKhiDat = NULL
FROM dbo.DON_HANG d
INNER JOIN dbo.KHUYEN_MAI k ON k.MaKhuyenMai = d.MaKhuyenMai
WHERE d.TienGiamGia > 0
  AND d.TienGiamSanPham = 0
  AND d.TienGiamVanChuyen = 0
  AND k.PhamViApDung = 'PHI_GIAO_HANG';
GO

UPDATE dbo.DON_HANG
SET TienGiamSanPham = TienGiamGia
WHERE TienGiamGia > 0
  AND TienGiamSanPham = 0
  AND TienGiamVanChuyen = 0;
GO
