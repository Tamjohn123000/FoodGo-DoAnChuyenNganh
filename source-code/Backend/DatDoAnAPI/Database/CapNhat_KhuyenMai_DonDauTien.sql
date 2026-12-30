-- =====================================================================
-- FOODGO: KHUYEN MAI PHAN LOAI (SAN_PHAM / PHI_GIAO_HANG) + CHI DON DAU TIEN
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'PhamViApDung') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI
        ADD PhamViApDung VARCHAR(20) NOT NULL
            CONSTRAINT DF_KHUYEN_MAI_PhamViApDung DEFAULT ('SAN_PHAM');
END
GO

UPDATE dbo.KHUYEN_MAI
SET PhamViApDung = 'SAN_PHAM'
WHERE PhamViApDung IS NULL OR LTRIM(RTRIM(PhamViApDung)) = '';
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.check_constraints
    WHERE name = N'CK_KHUYEN_MAI_PhamViApDung'
      AND parent_object_id = OBJECT_ID(N'dbo.KHUYEN_MAI')
)
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI
        ADD CONSTRAINT CK_KHUYEN_MAI_PhamViApDung
            CHECK (PhamViApDung IN ('SAN_PHAM', 'PHI_GIAO_HANG'));
END
GO

IF COL_LENGTH(N'dbo.KHUYEN_MAI', N'ChiDonDauTien') IS NULL
BEGIN
    ALTER TABLE dbo.KHUYEN_MAI
        ADD ChiDonDauTien BIT NOT NULL
            CONSTRAINT DF_KHUYEN_MAI_ChiDonDauTien DEFAULT (0);
END
GO
