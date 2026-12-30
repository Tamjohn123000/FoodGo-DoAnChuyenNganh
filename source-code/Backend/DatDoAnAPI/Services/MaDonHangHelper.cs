using System.Security.Cryptography;
using DatDoAnAPI.Data;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Services;

public static class MaDonHangHelper
{
    private static volatile bool _schemaReady;
    private static readonly SemaphoreSlim _lock = new(1, 1);

    public static string DinhDang(string? maDonHienThi, long maDonHang)
    {
        if (!string.IsNullOrWhiteSpace(maDonHienThi))
        {
            return maDonHienThi.Trim();
        }
        return maDonHang < 10000
            ? $"FG-{maDonHang:D4}"
            : $"FG-{maDonHang}";
    }

    /// <summary>
    /// Tu dong dam bao cot MaDonHienThi ton tai trong dbo.DON_HANG va dien ma cho cac don cu.
    /// Tach rieng 2 batch SQL de SQL Server khong bao loi bien dich khi cot moi duoc them.
    /// </summary>
    public static async Task DamBaoCotMaDonHienThiAsync(DatDoAnDbContext db)
    {
        if (_schemaReady) return;
        await _lock.WaitAsync();
        try
        {
            if (_schemaReady) return;

            const string addColSql = @"
IF COL_LENGTH(N'dbo.DON_HANG', N'MaDonHienThi') IS NULL
BEGIN
    ALTER TABLE dbo.DON_HANG ADD MaDonHienThi VARCHAR(30) NULL;
END;";
            await db.Database.ExecuteSqlRawAsync(addColSql);

            const string backfillAndIndexSql = @"
UPDATE dbo.DON_HANG
SET MaDonHienThi =
    'FG-' + CONVERT(VARCHAR(6), ISNULL(NgayDat, SYSDATETIME()), 12) + '-' +
    CASE
        WHEN MaDonHang < 10000 THEN RIGHT('0000' + CAST(MaDonHang AS VARCHAR(10)), 4)
        ELSE CAST(MaDonHang AS VARCHAR(10))
    END
WHERE MaDonHienThi IS NULL OR LTRIM(RTRIM(MaDonHienThi)) = '';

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
END;";
            await db.Database.ExecuteSqlRawAsync(backfillAndIndexSql);
            _schemaReady = true;
        }
        catch
        {
            // Neu user DB khong co quyen DDL, van ky vong cot da duoc tao qua script SQL.
            _schemaReady = true;
        }
        finally
        {
            _lock.Release();
        }
    }

    /// <summary>
    /// Sinh ma don hang rieng duy nhat dang FG-yyMMdd-XXXX (vi du: FG-261216-4829).
    /// </summary>
    public static async Task<string> TaoMaDonMoiAsync(DatDoAnDbContext db, DateTime ngayDat)
    {
        var prefix = $"FG-{ngayDat:yyMMdd}-";
        for (int i = 0; i < 12; i++)
        {
            var suffix = RandomNumberGenerator.GetInt32(1000, 10000).ToString();
            var candidate = prefix + suffix;
            bool exists = await db.DonHangs.AsNoTracking()
                .AnyAsync(d => d.MaDonHienThi == candidate);
            if (!exists)
            {
                return candidate;
            }
        }

        // Du phong 6 ky tu neu ngay co rat nhieu don
        var fallback = prefix + RandomNumberGenerator.GetInt32(100000, 1000000);
        return fallback;
    }
}
