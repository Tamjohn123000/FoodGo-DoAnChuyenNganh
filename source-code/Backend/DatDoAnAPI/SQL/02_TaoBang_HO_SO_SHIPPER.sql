
USE DatDoAnDB_16;
GO

IF OBJECT_ID('dbo.HO_SO_SHIPPER', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.HO_SO_SHIPPER
    (
        MaHoSo BIGINT IDENTITY(1,1) NOT NULL,

        MaNguoiDung BIGINT NOT NULL,

        CCCDMatTruoc NVARCHAR(1000) NOT NULL,
        CCCDMatSau NVARCHAR(1000) NOT NULL,

        GiayPhepLaiXe NVARCHAR(1000) NOT NULL,
        GiayDangKyXe NVARCHAR(1000) NOT NULL,

        TrangThai VARCHAR(20) NOT NULL
            CONSTRAINT DF_HO_SO_SHIPPER_TrangThai
            DEFAULT ('CHO_DUYET'),

        LyDoTuChoi NVARCHAR(1000) NULL,

        NgayNop DATETIME2 NOT NULL
            CONSTRAINT DF_HO_SO_SHIPPER_NgayNop
            DEFAULT (SYSDATETIME()),

        NgayDuyet DATETIME2 NULL,

        MaNguoiDuyet BIGINT NULL,

        CONSTRAINT PK_HO_SO_SHIPPER
            PRIMARY KEY CLUSTERED (MaHoSo),

        CONSTRAINT UQ_HO_SO_SHIPPER_MaNguoiDung
            UNIQUE (MaNguoiDung),

        CONSTRAINT FK_HO_SO_SHIPPER_NGUOI_DUNG
            FOREIGN KEY (MaNguoiDung)
            REFERENCES dbo.NGUOI_DUNG(MaNguoiDung),

        CONSTRAINT FK_HO_SO_SHIPPER_NGUOI_DUYET
            FOREIGN KEY (MaNguoiDuyet)
            REFERENCES dbo.NGUOI_DUNG(MaNguoiDung),

        CONSTRAINT CK_HO_SO_SHIPPER_TrangThai
            CHECK (TrangThai IN (
                'CHO_DUYET',
                'DA_DUYET',
                'TU_CHOI'
            ))
    );

    CREATE INDEX IX_HO_SO_SHIPPER_TrangThai
    ON dbo.HO_SO_SHIPPER (TrangThai, NgayNop DESC);

    PRINT N'DA TAO BANG HO_SO_SHIPPER THANH CONG';
END
ELSE
BEGIN
    PRINT N'BANG HO_SO_SHIPPER DA TON TAI';
END;
GO

USE DatDoAnDB_16;
GO

EXEC sp_help 'dbo.HO_SO_SHIPPER';
GO