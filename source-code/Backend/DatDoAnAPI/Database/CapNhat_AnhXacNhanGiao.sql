-- =====================================================================
-- FOODGO: ANH XAC NHAN GIAO HANG THANH CONG (PROOF OF DELIVERY)
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

IF COL_LENGTH(N'dbo.GIAO_HANG', N'AnhXacNhanGiao') IS NULL
BEGIN
    ALTER TABLE dbo.GIAO_HANG
        ADD AnhXacNhanGiao NVARCHAR(500) NULL;
END
GO
