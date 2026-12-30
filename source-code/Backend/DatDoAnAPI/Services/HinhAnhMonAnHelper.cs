using DatDoAnAPI.Data;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Services;

public static class HinhAnhMonAnHelper
{
    private static volatile bool _schemaReady;
    private static readonly SemaphoreSlim _lock = new(1, 1);

    /// <summary>
    /// Tự động đảm bảo bảng dbo.HINH_ANH_MON_AN, chỉ mục và dữ liệu ảnh cũ từ dbo.MON_AN đã sẵn sàng.
    /// Tách riêng 2 batch SQL để SQL Server không lỗi biên dịch khi bảng mới được tạo.
    /// </summary>
    public static async Task DamBaoBangAsync(DatDoAnDbContext db)
    {
        if (_schemaReady) return;
        await _lock.WaitAsync();
        try
        {
            if (_schemaReady) return;

            const string createTableSql = @"
IF OBJECT_ID(N'dbo.HINH_ANH_MON_AN', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.HINH_ANH_MON_AN (
        MaHinhAnh   BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        MaMonAn     BIGINT NOT NULL,
        DuongDanAnh NVARCHAR(500) NOT NULL,
        LaAnhChinh  BIT NOT NULL CONSTRAINT DF_HINH_ANH_MON_AN_LaAnhChinh DEFAULT (0),
        ThuTu       INT NOT NULL CONSTRAINT DF_HINH_ANH_MON_AN_ThuTu DEFAULT (0),
        NgayTao     DATETIME2(0) NOT NULL CONSTRAINT DF_HINH_ANH_MON_AN_NgayTao DEFAULT (SYSDATETIME()),
        CONSTRAINT FK_HINH_ANH_MON_AN_MonAn
            FOREIGN KEY (MaMonAn) REFERENCES dbo.MON_AN(MaMonAn) ON DELETE CASCADE
    );
END;

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IX_HINH_ANH_MON_AN_MaMonAn'
      AND object_id = OBJECT_ID(N'dbo.HINH_ANH_MON_AN')
)
BEGIN
    CREATE INDEX IX_HINH_ANH_MON_AN_MaMonAn
        ON dbo.HINH_ANH_MON_AN (MaMonAn, LaAnhChinh DESC, ThuTu ASC);
END;";
            await db.Database.ExecuteSqlRawAsync(createTableSql);

            const string backfillSql = @"
INSERT INTO dbo.HINH_ANH_MON_AN (MaMonAn, DuongDanAnh, LaAnhChinh, ThuTu)
SELECT m.MaMonAn, m.HinhAnh, 1, 0
FROM dbo.MON_AN m
WHERE m.HinhAnh IS NOT NULL
  AND LTRIM(RTRIM(m.HinhAnh)) <> N''
  AND NOT EXISTS (
      SELECT 1 FROM dbo.HINH_ANH_MON_AN h WHERE h.MaMonAn = m.MaMonAn
  );";
            await db.Database.ExecuteSqlRawAsync(backfillSql);
            _schemaReady = true;
        }
        catch
        {
            // Nếu tài khoản DB không có quyền DDL, giả định bảng đã được tạo bằng script SQL.
            _schemaReady = true;
        }
        finally
        {
            _lock.Release();
        }
    }
}
