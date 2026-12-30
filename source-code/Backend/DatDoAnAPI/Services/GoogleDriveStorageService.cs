using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

namespace DatDoAnAPI.Services;

public static class GoogleDriveStorageService
{
    private static readonly HttpClient _http = new()
    {
        Timeout = TimeSpan.FromSeconds(45)
    };

    private static readonly SemaphoreSlim _tokenLock = new(1, 1);
    private static string? _cachedAccessToken;
    private static DateTime _tokenExpiresAtUtc = DateTime.MinValue;
    private static string? _cachedTokenFingerprint;

    private static readonly SemaphoreSlim _folderLock = new(1, 1);
    private static readonly Dictionary<string, string> _folderCache = new(StringComparer.OrdinalIgnoreCase);

    public sealed record KetQuaLuuAnh(
        string TenFile,
        string UrlAnh,
        string NguonLuuTru, // "GOOGLE_DRIVE" | "LOCAL"
        string? GoogleDriveFileId = null);

    public static bool DaCauHinh(IConfiguration cauHinh)
    {
        var enabled = cauHinh.GetValue<bool?>("GoogleDrive:Enabled") ?? true;
        if (!enabled) return false;

        var clientId = cauHinh["GoogleDrive:ClientId"]?.Trim() ?? "";
        var clientSecret = cauHinh["GoogleDrive:ClientSecret"]?.Trim() ?? "";
        var refreshToken = cauHinh["GoogleDrive:RefreshToken"]?.Trim() ?? "";

        return !string.IsNullOrWhiteSpace(clientId) &&
               !string.IsNullOrWhiteSpace(clientSecret) &&
               !string.IsNullOrWhiteSpace(refreshToken) &&
               !clientId.StartsWith("YOUR_", StringComparison.OrdinalIgnoreCase) &&
               !clientSecret.StartsWith("YOUR_", StringComparison.OrdinalIgnoreCase) &&
               !refreshToken.StartsWith("YOUR_", StringComparison.OrdinalIgnoreCase);
    }

    public static async Task<KetQuaLuuAnh> LuuAnhAsync(
        IConfiguration cauHinh,
        IFormFile file,
        string loaiThuMuc, // "giao-hang" | "mon-an"
        string tenFile,
        HttpRequest request,
        CancellationToken ct = default)
    {
        await using var ms = new MemoryStream();
        await file.CopyToAsync(ms, ct);
        var bytes = ms.ToArray();

        if (DaCauHinh(cauHinh))
        {
            var (fileId, urlDrive) = await UploadLenGoogleDriveAsync(
                cauHinh, bytes, tenFile, loaiThuMuc, ct);
            return new KetQuaLuuAnh(tenFile, urlDrive, "GOOGLE_DRIVE", fileId);
        }

        // Dự phòng lưu cục bộ nếu chưa điền cấu hình Google Drive
        var urlLocal = await LuuCucBoAsync(cauHinh, bytes, loaiThuMuc, tenFile, request, ct);
        return new KetQuaLuuAnh(tenFile, urlLocal, "LOCAL", null);
    }

    private static async Task<(string FileId, string PublicUrl)> UploadLenGoogleDriveAsync(
        IConfiguration cauHinh,
        byte[] fileBytes,
        string fileName,
        string loaiThuMuc,
        CancellationToken ct)
    {
        var accessToken = await LayAccessTokenAsync(cauHinh, ct);
        var folderId = await XacDinhFolderIdAsync(cauHinh, accessToken, loaiThuMuc, ct);
        var mimeType = LayMimeType(fileName);

        var metadataObj = string.IsNullOrWhiteSpace(folderId)
            ? (object)new { name = fileName }
            : new { name = fileName, parents = new[] { folderId } };

        var metadataJson = JsonSerializer.Serialize(metadataObj);

        using var multipart = new MultipartContent("related");
        var metaPart = new StringContent(metadataJson, Encoding.UTF8, "application/json");
        var filePart = new ByteArrayContent(fileBytes);
        filePart.Headers.ContentType = new MediaTypeHeaderValue(mimeType);

        multipart.Add(metaPart);
        multipart.Add(filePart);

        using var uploadReq = new HttpRequestMessage(
            HttpMethod.Post,
            "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,webViewLink");
        uploadReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        uploadReq.Content = multipart;

        using var uploadRes = await _http.SendAsync(uploadReq, ct);
        var uploadBody = await uploadRes.Content.ReadAsStringAsync(ct);

        if (!uploadRes.IsSuccessStatusCode)
        {
            throw new InvalidOperationException(
                $"Google Drive từ chối tải ảnh ({(int)uploadRes.StatusCode}): {RutGonLoiGoogle(uploadBody)}");
        }

        using var doc = JsonDocument.Parse(uploadBody);
        var fileId = doc.RootElement.TryGetProperty("id", out var idProp)
            ? idProp.GetString()
            : null;

        if (string.IsNullOrWhiteSpace(fileId))
        {
            throw new InvalidOperationException("Google Drive không trả về mã tệp (File ID).");
        }

        // Cấp quyền xem công khai để ứng dụng Flutter tải trực tiếp bằng Image.network
        using var permReq = new HttpRequestMessage(
            HttpMethod.Post,
            $"https://www.googleapis.com/drive/v3/files/{Uri.EscapeDataString(fileId)}/permissions");
        permReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        permReq.Content = new StringContent(
            "{\"role\":\"reader\",\"type\":\"anyone\"}",
            Encoding.UTF8,
            "application/json");

        using var permRes = await _http.SendAsync(permReq, ct);
        if (!permRes.IsSuccessStatusCode)
        {
            var permBody = await permRes.Content.ReadAsStringAsync(ct);
            throw new InvalidOperationException(
                $"Không cấp được quyền xem công khai trên Google Drive ({(int)permRes.StatusCode}): {RutGonLoiGoogle(permBody)}");
        }

        // Link CDN trực tiếp của Google Drive, tải ổn định trên Flutter Image.network
        var directUrl = $"https://lh3.googleusercontent.com/d/{fileId}";
        return (fileId, directUrl);
    }

    private static async Task<string> LayAccessTokenAsync(IConfiguration cauHinh, CancellationToken ct)
    {
        var clientId = cauHinh["GoogleDrive:ClientId"]!.Trim();
        var clientSecret = cauHinh["GoogleDrive:ClientSecret"]!.Trim();
        var refreshToken = cauHinh["GoogleDrive:RefreshToken"]!.Trim();
        var fingerprint = $"{clientId}|{refreshToken}";

        if (_cachedAccessToken != null &&
            _cachedTokenFingerprint == fingerprint &&
            DateTime.UtcNow < _tokenExpiresAtUtc)
        {
            return _cachedAccessToken;
        }

        await _tokenLock.WaitAsync(ct);
        try
        {
            if (_cachedAccessToken != null &&
                _cachedTokenFingerprint == fingerprint &&
                DateTime.UtcNow < _tokenExpiresAtUtc)
            {
                return _cachedAccessToken;
            }

            using var form = new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["client_id"] = clientId,
                ["client_secret"] = clientSecret,
                ["refresh_token"] = refreshToken,
                ["grant_type"] = "refresh_token"
            });

            using var res = await _http.PostAsync("https://oauth2.googleapis.com/token", form, ct);
            var body = await res.Content.ReadAsStringAsync(ct);

            if (!res.IsSuccessStatusCode)
            {
                throw new InvalidOperationException(
                    $"Không lấy được Access Token từ Google ({(int)res.StatusCode}): {RutGonLoiGoogle(body)}");
            }

            using var doc = JsonDocument.Parse(body);
            var token = doc.RootElement.TryGetProperty("access_token", out var tkProp)
                ? tkProp.GetString()
                : null;
            var expiresIn = doc.RootElement.TryGetProperty("expires_in", out var expProp)
                ? expProp.GetInt32()
                : 3500;

            if (string.IsNullOrWhiteSpace(token))
            {
                throw new InvalidOperationException("Google OAuth2 không trả về access_token.");
            }

            _cachedAccessToken = token;
            _cachedTokenFingerprint = fingerprint;
            _tokenExpiresAtUtc = DateTime.UtcNow.AddSeconds(Math.Max(60, expiresIn - 120));
            return token;
        }
        finally
        {
            _tokenLock.Release();
        }
    }

    private static async Task<string?> XacDinhFolderIdAsync(
        IConfiguration cauHinh,
        string accessToken,
        string loaiThuMuc,
        CancellationToken ct)
    {
        var specificKey = loaiThuMuc == "giao-hang"
            ? "GoogleDrive:FolderIdGiaoHang"
            : "GoogleDrive:FolderIdMonAn";

        var specificId = cauHinh[specificKey]?.Trim();
        if (!string.IsNullOrWhiteSpace(specificId) &&
            !specificId.StartsWith("YOUR_", StringComparison.OrdinalIgnoreCase))
        {
            return specificId;
        }

        var rootId = cauHinh["GoogleDrive:FolderIdRoot"]?.Trim();
        if (!string.IsNullOrWhiteSpace(rootId) &&
            rootId.StartsWith("YOUR_", StringComparison.OrdinalIgnoreCase))
        {
            rootId = null;
        }

        var folderName = loaiThuMuc == "giao-hang" ? "FoodGo-GiaoHang" : "FoodGo-MonAn";
        var cacheKey = $"{rootId ?? "ROOT"}::{folderName}";

        if (_folderCache.TryGetValue(cacheKey, out var cachedId))
            return cachedId;

        await _folderLock.WaitAsync(ct);
        try
        {
            if (_folderCache.TryGetValue(cacheKey, out cachedId))
                return cachedId;

            var q = string.IsNullOrWhiteSpace(rootId)
                ? $"mimeType='application/vnd.google-apps.folder' and name='{folderName}' and trashed=false"
                : $"mimeType='application/vnd.google-apps.folder' and name='{folderName}' and '{rootId}' in parents and trashed=false";

            var searchUrl = $"https://www.googleapis.com/drive/v3/files?q={Uri.EscapeDataString(q)}&fields=files(id,name)&pageSize=1";
            using var searchReq = new HttpRequestMessage(HttpMethod.Get, searchUrl);
            searchReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);

            using var searchRes = await _http.SendAsync(searchReq, ct);
            if (searchRes.IsSuccessStatusCode)
            {
                var searchBody = await searchRes.Content.ReadAsStringAsync(ct);
                using var sDoc = JsonDocument.Parse(searchBody);
                if (sDoc.RootElement.TryGetProperty("files", out var filesArr) &&
                    filesArr.GetArrayLength() > 0)
                {
                    var existingId = filesArr[0].GetProperty("id").GetString();
                    if (!string.IsNullOrWhiteSpace(existingId))
                    {
                        _folderCache[cacheKey] = existingId;
                        return existingId;
                    }
                }
            }

            // Tự động tạo thư mục trên Google Drive nếu chưa có
            var createMeta = string.IsNullOrWhiteSpace(rootId)
                ? (object)new
                {
                    name = folderName,
                    mimeType = "application/vnd.google-apps.folder"
                }
                : new
                {
                    name = folderName,
                    mimeType = "application/vnd.google-apps.folder",
                    parents = new[] { rootId }
                };

            using var createReq = new HttpRequestMessage(
                HttpMethod.Post,
                "https://www.googleapis.com/drive/v3/files?fields=id");
            createReq.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
            createReq.Content = new StringContent(
                JsonSerializer.Serialize(createMeta),
                Encoding.UTF8,
                "application/json");

            using var createRes = await _http.SendAsync(createReq, ct);
            if (createRes.IsSuccessStatusCode)
            {
                var createBody = await createRes.Content.ReadAsStringAsync(ct);
                using var cDoc = JsonDocument.Parse(createBody);
                var createdId = cDoc.RootElement.TryGetProperty("id", out var idEl)
                    ? idEl.GetString()
                    : null;
                if (!string.IsNullOrWhiteSpace(createdId))
                {
                    _folderCache[cacheKey] = createdId;
                    return createdId;
                }
            }

            return rootId;
        }
        finally
        {
            _folderLock.Release();
        }
    }

    private static async Task<string> LuuCucBoAsync(
        IConfiguration cauHinh,
        byte[] fileBytes,
        string loaiThuMuc,
        string tenFile,
        HttpRequest request,
        CancellationToken ct)
    {
        var thuMucMonAn = LuuTruHoSoService.ChuanHoaThuMuc(
            cauHinh["LuuTruAnhMonAn:ThuMuc"],
            Path.Combine("uploads", "mon-an"));
        string thuMucLuu;

        if (loaiThuMuc == "mon-an")
        {
            thuMucLuu = thuMucMonAn;
        }
        else
        {
            var trimmed = thuMucMonAn.TrimEnd('\\', '/');
            var parent = Directory.GetParent(trimmed)?.FullName;
            thuMucLuu = !string.IsNullOrWhiteSpace(parent)
                ? Path.Combine(parent, loaiThuMuc)
                : Path.Combine(trimmed, loaiThuMuc);
        }

        Directory.CreateDirectory(thuMucLuu);
        var duongDan = Path.Combine(thuMucLuu, tenFile);
        await File.WriteAllBytesAsync(duongDan, fileBytes, ct);

        return $"{request.Scheme}://{request.Host}/uploads/{loaiThuMuc}/{tenFile}";
    }

    private static string LayMimeType(string fileName) =>
        Path.GetExtension(fileName).ToLowerInvariant() switch
        {
            ".png" => "image/png",
            ".webp" => "image/webp",
            ".heic" => "image/heic",
            _ => "image/jpeg"
        };

    private static string RutGonLoiGoogle(string rawJson)
    {
        try
        {
            using var doc = JsonDocument.Parse(rawJson);
            if (doc.RootElement.TryGetProperty("error_description", out var desc))
                return desc.GetString() ?? rawJson;
            if (doc.RootElement.TryGetProperty("error", out var err))
            {
                if (err.ValueKind == JsonValueKind.String)
                    return err.GetString() ?? rawJson;
                if (err.ValueKind == JsonValueKind.Object &&
                    err.TryGetProperty("message", out var msg))
                    return msg.GetString() ?? rawJson;
            }
        }
        catch
        {
            // Giữ nguyên chuỗi thô nếu không phải JSON
        }
        return rawJson.Length > 220 ? rawJson[..220] + "..." : rawJson;
    }
}
