using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Data;

public partial class DatDoAnDbContext
{
    public DbSet<ViTriShipper> ViTriShippers => Set<ViTriShipper>();
    public DbSet<DeXuatDonShipper> DeXuatDonShippers => Set<DeXuatDonShipper>();
    public DbSet<TheoDoiChoShipper> TheoDoiChoShippers => Set<TheoDoiChoShipper>();

    private static void CauHinhDieuPhoiShipper(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<ViTriShipper>(e =>
        {
            e.ToTable("VI_TRI_SHIPPER");
            e.HasKey(x => x.MaShipper);
            e.Property(x => x.ViDo).HasColumnType("decimal(9, 6)");
            e.Property(x => x.KinhDo).HasColumnType("decimal(9, 6)");
            e.Property(x => x.CapNhatLuc).HasPrecision(0);
            e.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(x => x.MaShipper)
                .OnDelete(DeleteBehavior.NoAction);
        });

        modelBuilder.Entity<DeXuatDonShipper>(e =>
        {
            e.ToTable("DE_XUAT_DON_SHIPPER");
            e.HasKey(x => x.MaDeXuat);
            e.Property(x => x.MaNhomGhep).HasMaxLength(40).IsUnicode(false);
            e.Property(x => x.TrangThai).HasMaxLength(25).IsUnicode(false);
            e.Property(x => x.LyDoUuTien).HasMaxLength(300);
            e.Property(x => x.ThoiGianGui).HasPrecision(0);
            e.Property(x => x.HetHanLuc).HasPrecision(0);
            e.Property(x => x.ThoiGianPhanHoi).HasPrecision(0);
            e.HasOne<DonHang>()
                .WithMany()
                .HasForeignKey(x => x.MaDonHang)
                .OnDelete(DeleteBehavior.NoAction);
            e.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(x => x.MaShipper)
                .OnDelete(DeleteBehavior.NoAction);
        });

        modelBuilder.Entity<DonHang>(e =>
        {
            e.Property(x => x.MaDonHienThi)
                .HasMaxLength(30)
                .IsUnicode(false);
            e.HasIndex(x => x.MaDonHienThi, "UX_DON_HANG_MaDonHienThi")
                .IsUnique()
                .HasFilter("([MaDonHienThi] IS NOT NULL)");
            e.Property(x => x.MaCodeVanChuyenKhiDat)
                .HasMaxLength(50)
                .IsUnicode(false);
            e.Property(x => x.TienGiamSanPham)
                .HasColumnType("decimal(12, 2)")
                .HasDefaultValue(0m);
            e.Property(x => x.TienGiamVanChuyen)
                .HasColumnType("decimal(12, 2)")
                .HasDefaultValue(0m);
            e.HasOne<KhuyenMai>()
                .WithMany()
                .HasForeignKey(x => x.MaKhuyenMaiVanChuyen)
                .OnDelete(DeleteBehavior.NoAction);
        });

        modelBuilder.Entity<TheoDoiChoShipper>(e =>
        {
            e.ToTable("THEO_DOI_CHO_SHIPPER");
            e.HasKey(x => x.MaDonHang);
            e.Property(x => x.BatDauChoLuc).HasPrecision(0);
            e.Property(x => x.HanHuyLuc).HasPrecision(0);
            e.HasOne<DonHang>()
                .WithMany()
                .HasForeignKey(x => x.MaDonHang)
                .OnDelete(DeleteBehavior.NoAction);
        });

        modelBuilder.Entity<KhuyenMai>(e =>
        {
            e.Property(x => x.PhamViApDung)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("SAN_PHAM");
            e.Property(x => x.ChiDonDauTien)
                .HasDefaultValue(false);
        });

        modelBuilder.Entity<GiaoHang>(e =>
        {
            e.Property<string?>("AnhXacNhanGiao")
                .HasMaxLength(500);
        });
    }
}
