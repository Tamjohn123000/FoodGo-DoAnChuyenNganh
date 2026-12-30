using DatDoAnAPI.Data;
using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;
namespace DatDoAnAPI.Controllers;
internal static class GiaTuyChonMonAn
{
    internal record ToppingChon(long MaTopping, string TenTopping, decimal GiaThem, int SoLuong);
    internal record KetQua(decimal Gia, KhauPhanMonAn? KhauPhan, List<ToppingChon> Toppings, string? Loi);
    internal static async Task<KetQua> KiemTra(DatDoAnDbContext db, long mon, decimal giaGoc, long? kp, IEnumerable<(long MaTopping, int SoLuong)> luaChon)
    {
        var chonTp = luaChon.ToList();
        var ds = chonTp.Select(x => x.MaTopping).ToList();
        KetQua Loi(string s) => new(0, null, new(), s);
        if (chonTp.Any(x => x.SoLuong <= 0) || ds.Distinct().Count() != ds.Count || ds.Any(x => x <= 0)) return Loi("Danh sách topping không hợp lệ.");
        var cacKp = await db.KhauPhanMonAns.AsNoTracking().Where(x => x.MaMonAn == mon).ToListAsync();
        var chon = cacKp.FirstOrDefault(x => x.MaKhauPhan == kp && x.DangBan);
        if ((kp.HasValue && chon == null) || (!kp.HasValue && cacKp.Count > 0)) return Loi("Vui lòng chọn khẩu phần đang bán.");
        var nhom = await db.NhomToppings.AsNoTracking().Where(x => x.MaMonAn == mon && x.DangHoatDong).ToListAsync();
        var nhomIds = nhom.Select(x => x.MaNhomTopping).ToList();
        var tp = await db.Toppings.AsNoTracking().Where(x => ds.Contains(x.MaTopping) && nhomIds.Contains(x.MaNhomTopping) && x.DangBan).ToListAsync();
        if (tp.Count != ds.Count) return Loi("Topping không thuộc món hoặc đã ngừng bán.");
        var counts = chonTp.ToDictionary(x => x.MaTopping, x => x.SoLuong);
        var items = tp.Select(x => new ToppingChon(x.MaTopping, x.TenTopping, x.GiaThem, counts[x.MaTopping])).ToList();
        var gia = (chon?.Gia ?? giaGoc) + items.Sum(x => x.GiaThem * x.SoLuong);
        if (gia < 0 || gia > 9999999999.99m) return Loi("Giá món vượt giới hạn lưu trữ.");
        return new(gia, chon, items, null);
    }
}
