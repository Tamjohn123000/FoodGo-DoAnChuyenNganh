using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;
namespace DatDoAnAPI.Data;
public partial class DatDoAnDbContext
{
    public DbSet<KhauPhanMonAn> KhauPhanMonAns => Set<KhauPhanMonAn>();
    public DbSet<NhomTopping> NhomToppings => Set<NhomTopping>();
    public DbSet<Topping> Toppings => Set<Topping>();
    public DbSet<HinhAnhMonAn> HinhAnhMonAns => Set<HinhAnhMonAn>();
    partial void OnModelCreatingPartial(ModelBuilder modelBuilder)
    {
        var m = modelBuilder;
        m.Entity<ChiTietGioHang>().HasOne<KhauPhanMonAn>().WithMany().HasForeignKey(x => x.MaKhauPhan).OnDelete(DeleteBehavior.NoAction);
        m.Entity<ChiTietDonHang>().HasOne<KhauPhanMonAn>().WithMany().HasForeignKey(x => x.MaKhauPhan).OnDelete(DeleteBehavior.NoAction);
        m.Entity<ChiTietDonHang>().Property(x => x.TenKhauPhanKhiDat).HasMaxLength(100);
        m.Entity<ChiTietGioHangTopping>(e => {
            e.ToTable("CHI_TIET_GIO_HANG_TOPPING"); e.HasKey(x => new { x.MaChiTietGio, x.MaTopping });
            e.HasOne<ChiTietGioHang>().WithMany(x => x.ToppingDaChon).HasForeignKey(x => x.MaChiTietGio).OnDelete(DeleteBehavior.Cascade);
            e.HasOne<Topping>().WithMany().HasForeignKey(x => x.MaTopping).OnDelete(DeleteBehavior.NoAction);
        });
        m.Entity<ChiTietDonHangTopping>(e => {
            e.ToTable("CHI_TIET_DON_HANG_TOPPING"); e.HasKey(x => new { x.MaChiTietDon, x.MaTopping });
            e.Property(x => x.TenToppingKhiDat).HasMaxLength(150);
            e.Property(x => x.GiaThemKhiDat).HasPrecision(18,2);
            e.HasOne<ChiTietDonHang>().WithMany(x => x.ToppingDaChon).HasForeignKey(x => x.MaChiTietDon).OnDelete(DeleteBehavior.NoAction);
            e.HasOne<Topping>().WithMany().HasForeignKey(x => x.MaTopping).OnDelete(DeleteBehavior.NoAction);
        });
        m.Entity<CuaHang>().Property(x => x.AnhBia).HasMaxLength(500);
        m.Entity<KhauPhanMonAn>(e => {
            e.ToTable("KHAU_PHAN_MON_AN"); e.HasKey(x => x.MaKhauPhan);
            e.Property(x => x.TenKhauPhan).HasMaxLength(100);
            e.Property(x => x.Gia).HasPrecision(18,2);
            e.HasOne<MonAn>().WithMany().HasForeignKey(x => x.MaMonAn).OnDelete(DeleteBehavior.NoAction);
        });
        m.Entity<NhomTopping>(e => {
            e.ToTable("NHOM_TOPPING"); e.HasKey(x => x.MaNhomTopping);
            e.Property(x => x.TenNhom).HasMaxLength(100);
            e.HasOne<MonAn>().WithMany().HasForeignKey(x => x.MaMonAn).OnDelete(DeleteBehavior.NoAction);
        });
        m.Entity<Topping>(e => {
            e.ToTable("TOPPING"); e.HasKey(x => x.MaTopping);
            e.Property(x => x.TenTopping).HasMaxLength(150);
            e.Property(x => x.GiaThem).HasPrecision(18,2);
            e.HasOne<NhomTopping>().WithMany().HasForeignKey(x => x.MaNhomTopping).OnDelete(DeleteBehavior.NoAction);
        });
        m.Entity<HinhAnhMonAn>(e => {
            e.ToTable("HINH_ANH_MON_AN");
            e.HasKey(x => x.MaHinhAnh);
            e.Property(x => x.DuongDanAnh).HasMaxLength(500).IsRequired();
            e.Property(x => x.LaAnhChinh).HasDefaultValue(false);
            e.Property(x => x.ThuTu).HasDefaultValue(0);
            e.Property(x => x.NgayTao).HasPrecision(0).HasDefaultValueSql("SYSDATETIME()");
            e.HasOne<MonAn>().WithMany().HasForeignKey(x => x.MaMonAn).OnDelete(DeleteBehavior.Cascade);
        });
        CauHinhDieuPhoiShipper(modelBuilder);
    }
}
