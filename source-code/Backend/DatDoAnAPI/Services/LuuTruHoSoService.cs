
using Microsoft.AspNetCore.Http;
using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services;

public static class LuuTruHoSoService
{
    // Dung luong toi da: 5 MB/file.
    public const long DungLuongToiDa = 5 * 1024 * 1024;

    private static string _gocUngDung = AppContext.BaseDirectory;

    /// Lưu ContentRootPath ngay khi khởi động để mọi đường dẫn tương đối
    /// luôn trỏ vào thư mục website (tránh bị trỏ sang System32\inetsrv trên IIS).
    public static void KhoiTaoGocUngDung(string? contentRootPath)
    {
        if (!string.IsNullOrWhiteSpace(contentRootPath))
        {
            _gocUngDung = Path.GetFullPath(contentRootPath);
        }
    }

    /// Chuẩn hóa đường dẫn thư mục lưu trữ: hỗ trợ cả đường dẫn tuyệt đối (máy cục bộ D:\...)
    /// lẫn đường dẫn tương đối (hosting SmarterASP.NET như uploads/mon-an, App_Data/ho-so-cua-hang).
    public static string ChuanHoaThuMuc(string? cauHinhThuMuc, string macDinhTuongDoi)
    {
        string duongDan = string.IsNullOrWhiteSpace(cauHinhThuMuc)
            ? macDinhTuongDoi
            : cauHinhThuMuc.Trim();

        return Path.IsPathFullyQualified(duongDan)
            ? Path.GetFullPath(duongDan)
            : Path.GetFullPath(Path.Combine(_gocUngDung, duongDan));
    }

    // ==========================================
    // 1. KIEM TRA FILE
    // ==========================================

    public static async Task<string?> KiemTraFileAsync(
        IFormFile? file,
        string tenGiayTo,
        bool choPhepPdf = false)
    {
        if (file == null || file.Length == 0)
        {
            return $"Vui lòng tải lên {tenGiayTo}.";
        }

        if (file.Length > DungLuongToiDa)
        {
            return $"{tenGiayTo} không được vượt quá 5 MB.";
        }

        string duoiFile = Path
            .GetExtension(file.FileName)
            .ToLowerInvariant();

        string[] dinhDangChoPhep = choPhepPdf
            ? new[] { ".jpg", ".jpeg", ".png", ".pdf" }
            : new[] { ".jpg", ".jpeg", ".png" };

        if (!dinhDangChoPhep.Contains(duoiFile))
        {
            return $"{tenGiayTo} có định dạng không hợp lệ.";
        }

        // Kiem tra chu ky dau file.
        byte[] header = new byte[8];

        await using var stream = file.OpenReadStream();

        int soByte = 0;

        while (soByte < header.Length)
        {
            int daDoc = await stream.ReadAsync(
                header.AsMemory(soByte));

            if (daDoc == 0)
                break;

            soByte += daDoc;
        }

        bool hopLe = duoiFile switch
        {
            ".jpg" or ".jpeg" =>
                soByte >= 3 &&
                header[0] == 0xFF &&
                header[1] == 0xD8 &&
                header[2] == 0xFF,

            ".png" =>
                soByte >= 8 &&
                header.SequenceEqual(new byte[]
                {
                    0x89, 0x50, 0x4E, 0x47,
                    0x0D, 0x0A, 0x1A, 0x0A
                }),

            ".pdf" =>
                choPhepPdf &&
                soByte >= 5 &&
                header[0] == 0x25 &&
                header[1] == 0x50 &&
                header[2] == 0x44 &&
                header[3] == 0x46 &&
                header[4] == 0x2D,

            _ => false
        };

        if (!hopLe)
        {
            return $"Nội dung {tenGiayTo} không đúng định dạng.";
        }

        return null;
    }

    // ==========================================
    // 2. LUU FILE
    // ==========================================

    public static async Task<string> LuuFileAsync(
        IFormFile file,
        string thuMuc,
        string loaiGiayTo)
    {
        if (file.Length <= 0 ||
            file.Length > DungLuongToiDa)
        {
            throw new InvalidDataException(
                "Dung lượng file không hợp lệ.");
        }

        Directory.CreateDirectory(thuMuc);

        string duoiFile = Path
            .GetExtension(file.FileName)
            .ToLowerInvariant();

        string tenFileMoi =
            $"{Guid.NewGuid():N}{duoiFile}";

        string duongDan = Path.Combine(
            thuMuc,
            tenFileMoi);

        bool daTaoFile = false;

        try
        {
            await using (var stream = new FileStream(
                duongDan,
                FileMode.CreateNew,
                FileAccess.Write,
                FileShare.None))
            {
                daTaoFile = true;

                await file.CopyToAsync(stream);
            }

            return tenFileMoi;
        }
        catch
        {
            if (daTaoFile)
            {
                XoaFile(thuMuc, tenFileMoi);
            }

            throw;
        }
    }

    // ==========================================
    // 3. XAC DINH DUONG DAN AN TOAN
    // ==========================================

    public static string? LayDuongDanFile(
        string thuMuc,
        string? tenFile)
    {
        if (string.IsNullOrWhiteSpace(tenFile))
            return null;

        if (tenFile != Path.GetFileName(tenFile))
            return null;

        string tenKhongDuoi =
            Path.GetFileNameWithoutExtension(tenFile);

        if (!Guid.TryParseExact(
            tenKhongDuoi, "N", out _))
        {
            return null;
        }

        string duoiFile =
            Path.GetExtension(tenFile).ToLowerInvariant();

        if (duoiFile is not
            (".jpg" or ".jpeg" or ".png" or ".pdf"))
        {
            return null;
        }

        return Path.Combine(thuMuc, tenFile);
    }

    // ==========================================
    // 4. XOA FILE KHI LUU HO SO THAT BAI
    // ==========================================

    public static bool XoaFile(
        string thuMuc,
        string? tenFile)
    {
        try
        {
            string? duongDan =
                LayDuongDanFile(thuMuc, tenFile);

            if (duongDan == null)
                return false;

            if (File.Exists(duongDan))
            {
                File.Delete(duongDan);
            }

            return true;
        }
        catch
        {
            return false;
        }
    }
}
