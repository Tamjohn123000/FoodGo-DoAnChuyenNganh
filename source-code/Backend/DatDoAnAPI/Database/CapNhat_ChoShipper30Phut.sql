-- =====================================================================
-- FOODGO: THEO DOI CHO SHIPPER 30 PHUT -> TU DONG HUY DON HANG
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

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
END
GO

-- Dien moc 30 phut cho cac don dang CHO_SHIPPER hien co (neu chua co ban ghi theo doi)
INSERT INTO dbo.THEO_DOI_CHO_SHIPPER (MaDonHang, BatDauChoLuc, HanHuyLuc)
SELECT d.MaDonHang,
       ISNULL(d.NgayDat, SYSDATETIME()),
       DATEADD(MINUTE, 30, ISNULL(d.NgayDat, SYSDATETIME()))
FROM dbo.DON_HANG d
LEFT JOIN dbo.THEO_DOI_CHO_SHIPPER td ON td.MaDonHang = d.MaDonHang
WHERE d.TrangThai = 'CHO_SHIPPER'
  AND td.MaDonHang IS NULL;
GO
