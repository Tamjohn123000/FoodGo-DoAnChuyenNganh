
using System;
using System.Security.Cryptography;
using System.Text;

namespace DatDoAnAPI.Services.ThanhToan;

public static class ThanhToanCrypto
{
    public static string HmacSha256(
        string key,
        string data)
    {
        var keyBytes = Encoding.UTF8.GetBytes(key);
        var dataBytes = Encoding.UTF8.GetBytes(data);

        using var hmac = new HMACSHA256(keyBytes);

        return Convert.ToHexString(
            hmac.ComputeHash(dataBytes)
        ).ToLowerInvariant();
    }

    public static bool SoSanhChuKy(
        string chuKy1,
        string chuKy2)
    {
        if (string.IsNullOrEmpty(chuKy1) ||
            string.IsNullOrEmpty(chuKy2))
        {
            return false;
        }

        var a = Encoding.UTF8.GetBytes(chuKy1);
        var b = Encoding.UTF8.GetBytes(chuKy2);

        return a.Length == b.Length &&
               CryptographicOperations.FixedTimeEquals(a, b);
    }
}
