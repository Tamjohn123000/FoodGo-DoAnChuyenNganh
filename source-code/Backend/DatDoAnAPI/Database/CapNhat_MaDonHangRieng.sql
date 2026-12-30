-- =====================================================================
-- FOODGO: THEM MA DON HANG RIENG (MaDonHienThi) CHO BANG DON_HANG
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

IF COL_LENGTH(N'dbo.DON_HANG', N'MaDonHienThi') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG
        ADD MaDonHienThi VARCHAR(30) NULL;
END
GO

UPDATE dbo.DON_HANG
SET MaDonHienThi =
    'FG-' + CONVERT(VARCHAR(6), ISNULL(NgayDat, SYSDATETIME()), 12) + '-' +
    CASE
        WHEN MaDonHang < 10000 THEN RIGHT('0000' + CAST(MaDonHang AS VARCHAR(10)), 4)
        ELSE CAST(MaDonHang AS VARCHAR(10))
    END
WHERE MaDonHienThi IS NULL OR LTRIM(RTRIM(MaDonHienThi)) = '';
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'UX_DON_HANG_MaDonHienThi'
      AND object_id = OBJECT_ID(N'dbo.DON_HANG')
)
BEGIN
    CREATE UNIQUE INDEX UX_DON_HANG_MaDonHienThi
        ON dbo.DON_HANG (MaDonHienThi)
        WHERE MaDonHienThi IS NOT NULL;
END
GO
