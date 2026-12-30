-- =====================================================================
-- FOODGO: NANG CAP THUAT TOAN DIEU PHOI & GHEP DON CHO SHIPPER
-- Database: DatDoAnDB_16 (SQL Server)
-- Chay duoc nhieu lan an toan (Idempotent)
-- =====================================================================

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
END
GO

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
END
GO
