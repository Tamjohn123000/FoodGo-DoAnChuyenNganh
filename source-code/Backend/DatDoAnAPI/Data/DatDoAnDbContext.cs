using System;
using System.Collections.Generic;
using DatDoAnAPI.Models;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Data;

public partial class DatDoAnDbContext : DbContext
{
    public DatDoAnDbContext(DbContextOptions<DatDoAnDbContext> options)
        : base(options)
    {
    }

    public virtual DbSet<BaoCao> BaoCaos { get; set; }

    public virtual DbSet<ChiTietDonHang> ChiTietDonHangs { get; set; }

    public virtual DbSet<ChiTietGioHang> ChiTietGioHangs { get; set; }

    public virtual DbSet<CuaHang> CuaHangs { get; set; }

    public virtual DbSet<DanhGium> DanhGia { get; set; }

    public virtual DbSet<DanhMuc> DanhMucs { get; set; }

    public virtual DbSet<DiaChi> DiaChis { get; set; }

    public virtual DbSet<DonHang> DonHangs { get; set; }

    public virtual DbSet<GiaoHang> GiaoHangs { get; set; }

    public virtual DbSet<GioHang> GioHangs { get; set; }

    public virtual DbSet<KhuyenMai> KhuyenMais { get; set; }

    public virtual DbSet<MonAn> MonAns { get; set; }

    public virtual DbSet<MonAnYeuThich> MonAnYeuThichs { get; set; }

    public virtual DbSet<NguoiDung> NguoiDungs { get; set; }

    public virtual DbSet<HoSoCuaHang> HoSoCuaHangs { get; set; }

    public virtual DbSet<HoSoShipper> HoSoShippers { get; set; }

    public virtual DbSet<TaiKhoanLienKet> TaiKhoanLienKets { get; set; }

    public virtual DbSet<ThanhToan> ThanhToans { get; set; }

    public virtual DbSet<TheoDoiCuaHang> TheoDoiCuaHangs { get; set; }

    public virtual DbSet<TinNhan> TinNhans { get; set; }

    public virtual DbSet<VaiTro> VaiTros { get; set; }

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {

        modelBuilder.Entity<HoSoShipper>(entity =>
        {
            entity.HasKey(e => e.MaHoSo);

            entity.ToTable("HO_SO_SHIPPER");

            entity.Property(e => e.MaHoSo)
                .ValueGeneratedOnAdd();

            entity.HasIndex(e => e.MaNguoiDung)
                .IsUnique()
                .HasDatabaseName("UQ_HO_SO_SHIPPER_MaNguoiDung");

            entity.Property(e => e.CCCDMatTruoc)
                .HasMaxLength(1000);

            entity.Property(e => e.CCCDMatSau)
                .HasMaxLength(1000);

            entity.Property(e => e.GiayPhepLaiXe)
                .HasMaxLength(1000);

            entity.Property(e => e.GiayDangKyXe)
                .HasMaxLength(1000);

            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("CHO_DUYET");

            entity.Property(e => e.LyDoTuChoi)
                .HasMaxLength(1000);

            entity.Property(e => e.NgayNop)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");

            entity.Property(e => e.NgayDuyet)
                .HasPrecision(0);

            entity.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(e => e.MaNguoiDung)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_HO_SO_SHIPPER_NGUOI_DUNG");

            entity.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(e => e.MaNguoiDuyet)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_HO_SO_SHIPPER_NGUOI_DUYET");
        });

        modelBuilder.Entity<HoSoCuaHang>(entity =>
        {
            entity.HasKey(e => e.MaHoSo);

            entity.ToTable("HO_SO_CUA_HANG");

            entity.Property(e => e.MaHoSo)
                .ValueGeneratedOnAdd();

            entity.HasIndex(e => e.MaNguoiDung)
                .IsUnique();

            entity.Property(e => e.TenCuaHang)
                .HasMaxLength(150);

            entity.Property(e => e.DiaChi)
                .HasMaxLength(300);

            entity.Property(e => e.MaSoThue)
                .HasMaxLength(20)
                .IsUnicode(false);

            entity.Property(e => e.CCCDMatTruoc)
                .HasMaxLength(500);

            entity.Property(e => e.CCCDMatSau)
                .HasMaxLength(500);

            entity.Property(e => e.GiayPhepKinhDoanh)
                .HasMaxLength(500);

            entity.Property(e => e.GiayATTP)
                .HasMaxLength(500);

            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("CHO_DUYET");

            entity.Property(e => e.LyDoTuChoi)
                .HasMaxLength(1000);

            entity.Property(e => e.NgayNop)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");

            entity.Property(e => e.NgayDuyet)
                .HasPrecision(0);

            entity.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(e => e.MaNguoiDung)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_HO_SO_CUA_HANG_NGUOI_DUNG");

            entity.HasOne<NguoiDung>()
                .WithMany()
                .HasForeignKey(e => e.MaNguoiDuyet)
                .OnDelete(DeleteBehavior.Restrict)
                .HasConstraintName("FK_HO_SO_CUA_HANG_NGUOI_DUYET");
        });

        modelBuilder.Entity<BaoCao>(entity =>
        {
            entity.HasKey(e => e.MaBaoCao);

            entity.ToTable("BAO_CAO");

            entity.HasIndex(e => new { e.TrangThai, e.NgayTao }, "IX_BAO_CAO_TrangThai");

            entity.Property(e => e.LoaiBaoCao)
                .HasMaxLength(25)
                .IsUnicode(false);
            entity.Property(e => e.NgayTao)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");
            entity.Property(e => e.NgayXuLy).HasPrecision(0);
            entity.Property(e => e.TieuDe).HasMaxLength(200);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("MOI");

            entity.HasOne(d => d.MaBaoCaoGocNavigation).WithMany(p => p.InverseMaBaoCaoGocNavigation)
                .HasForeignKey(d => d.MaBaoCaoGoc)
                .HasConstraintName("FK_BAO_CAO_Goc");

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.BaoCaos)
                .HasForeignKey(d => d.MaCuaHang)
                .HasConstraintName("FK_BAO_CAO_Quan");

            entity.HasOne(d => d.MaDanhGiaNavigation).WithMany(p => p.BaoCaos)
                .HasForeignKey(d => d.MaDanhGia)
                .HasConstraintName("FK_BAO_CAO_DanhGia");

            entity.HasOne(d => d.MaDonHangNavigation).WithMany(p => p.BaoCaos)
                .HasForeignKey(d => d.MaDonHang)
                .HasConstraintName("FK_BAO_CAO_Don");

            entity.HasOne(d => d.MaNguoiBaoCaoNavigation).WithMany(p => p.BaoCaoMaNguoiBaoCaoNavigations)
                .HasForeignKey(d => d.MaNguoiBaoCao)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_BAO_CAO_NguoiGui");

            entity.HasOne(d => d.MaNguoiBiBaoCaoNavigation).WithMany(p => p.BaoCaoMaNguoiBiBaoCaoNavigations)
                .HasForeignKey(d => d.MaNguoiBiBaoCao)
                .HasConstraintName("FK_BAO_CAO_NguoiBiBC");

            entity.HasOne(d => d.MaQuanTriXuLyNavigation).WithMany(p => p.BaoCaoMaQuanTriXuLyNavigations)
                .HasForeignKey(d => d.MaQuanTriXuLy)
                .HasConstraintName("FK_BAO_CAO_Admin");
        });

        modelBuilder.Entity<ChiTietDonHang>(entity =>
        {
            entity.HasKey(e => e.MaChiTietDon);

            entity.ToTable("CHI_TIET_DON_HANG");

            entity.Property(e => e.DonGia).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.GhiChu).HasMaxLength(255);
            entity.Property(e => e.TenMonKhiDat).HasMaxLength(150);
            entity.Property(e => e.ThanhTien)
                .HasComputedColumnSql("(CONVERT([decimal](18,2),[SoLuong])*[DonGia])", true)
                .HasColumnType("decimal(31, 4)");

            entity.HasOne(d => d.MaDonHangNavigation).WithMany(p => p.ChiTietDonHangs)
                .HasForeignKey(d => d.MaDonHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_CT_DON_Don");

            entity.HasOne(d => d.MaMonAnNavigation).WithMany(p => p.ChiTietDonHangs)
                .HasForeignKey(d => d.MaMonAn)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_CT_DON_Mon");
        });

        modelBuilder.Entity<ChiTietGioHang>(entity =>
        {
            entity.HasKey(e => e.MaChiTietGio);

            entity.ToTable("CHI_TIET_GIO_HANG");

            entity.HasIndex(e => new { e.MaGioHang, e.MaMonAn, e.MaKhauPhan }, "IX_CT_GIO_GioMonKhauPhan");

            entity.Property(e => e.GhiChu).HasMaxLength(255);

            entity.HasOne(d => d.MaGioHangNavigation).WithMany(p => p.ChiTietGioHangs)
                .HasForeignKey(d => d.MaGioHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_CT_GIO_Gio");

            entity.HasOne(d => d.MaMonAnNavigation).WithMany(p => p.ChiTietGioHangs)
                .HasForeignKey(d => d.MaMonAn)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_CT_GIO_Mon");
        });

        modelBuilder.Entity<CuaHang>(entity =>
        {
            entity.HasKey(e => e.MaCuaHang);

            entity.ToTable("CUA_HANG");

            entity.Property(e => e.ChoPhepCOD)
    .HasDefaultValue(true);

            entity.Property(e => e.ChoPhepMoMo)
                .HasDefaultValue(false);

            entity.Property(e => e.ChoPhepZaloPay)
                .HasDefaultValue(false);

            entity.Property(e => e.ChoPhepVNPay)
                .HasDefaultValue(false);

            entity.Property(e => e.DiaChi).HasMaxLength(300);
            entity.Property(e => e.GioDongCua).HasPrecision(0);
            entity.Property(e => e.GioMoCua).HasPrecision(0);
            entity.Property(e => e.HinhAnh).HasMaxLength(500);
            entity.Property(e => e.KinhDo).HasColumnType("decimal(10, 7)");
            entity.Property(e => e.SoDienThoai)
                .HasMaxLength(15)
                .IsUnicode(false);
            entity.Property(e => e.TenCuaHang).HasMaxLength(150);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("HOAT_DONG");
            entity.Property(e => e.ViDo).HasColumnType("decimal(10, 7)");

            entity.HasOne(d => d.MaChuCuaHangNavigation).WithMany(p => p.CuaHangs)
                .HasForeignKey(d => d.MaChuCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_CUA_HANG_Chu");
        });

        modelBuilder.Entity<DanhGium>(entity =>
        {
            entity.HasKey(e => e.MaDanhGia);

            entity.ToTable("DANH_GIA");

            entity.HasIndex(e => new { e.MaNguoiDanhGia, e.MaDonHang, e.MaMonAn }, "UX_DANH_GIA_Mon")
                .IsUnique()
                .HasFilter("([MaMonAn] IS NOT NULL)");

            entity.HasIndex(e => new { e.MaNguoiDanhGia, e.MaDonHang, e.MaCuaHang }, "UX_DANH_GIA_Quan")
                .IsUnique()
                .HasFilter("([MaCuaHang] IS NOT NULL)");

            entity.HasIndex(e => new { e.MaNguoiDanhGia, e.MaDonHang, e.MaShipper }, "UX_DANH_GIA_Shipper")
                .IsUnique()
                .HasFilter("([MaShipper] IS NOT NULL)");

            entity.Property(e => e.LoaiDanhGia)
                .HasMaxLength(20)
                .IsUnicode(false);
            entity.Property(e => e.NgayDanhGia)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");
            entity.Property(e => e.NgayPhanHoi).HasPrecision(0);

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.DanhGia)
                .HasForeignKey(d => d.MaCuaHang)
                .HasConstraintName("FK_DANH_GIA_Quan");

            entity.HasOne(d => d.MaDonHangNavigation).WithMany(p => p.DanhGia)
                .HasForeignKey(d => d.MaDonHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DANH_GIA_Don");

            entity.HasOne(d => d.MaMonAnNavigation).WithMany(p => p.DanhGia)
                .HasForeignKey(d => d.MaMonAn)
                .HasConstraintName("FK_DANH_GIA_Mon");

            entity.HasOne(d => d.MaNguoiDanhGiaNavigation).WithMany(p => p.DanhGiumMaNguoiDanhGiaNavigations)
                .HasForeignKey(d => d.MaNguoiDanhGia)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DANH_GIA_Nguoi");

            entity.HasOne(d => d.MaShipperNavigation).WithMany(p => p.DanhGiumMaShipperNavigations)
                .HasForeignKey(d => d.MaShipper)
                .HasConstraintName("FK_DANH_GIA_Shipper");
        });

        modelBuilder.Entity<DanhMuc>(entity =>
        {
            entity.HasKey(e => e.MaDanhMuc);

            entity.ToTable("DANH_MUC");

            entity.HasIndex(e => new { e.MaCuaHang, e.TenDanhMuc }, "UQ_DANH_MUC_CuaHang_Ten").IsUnique();

            entity.Property(e => e.MoTa).HasMaxLength(255);
            entity.Property(e => e.TenDanhMuc).HasMaxLength(100);

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.DanhMucs)
                .HasForeignKey(d => d.MaCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DANH_MUC_CuaHang");
        });

        modelBuilder.Entity<DiaChi>(entity =>
        {
            entity.HasKey(e => e.MaDiaChi);

            entity.ToTable("DIA_CHI");

            entity.HasIndex(e => e.MaNguoiDung, "UX_DIA_CHI_MacDinh")
                .IsUnique()
                .HasFilter("([MacDinh]=(1))");

            entity.Property(e => e.DiaChiChiTiet).HasMaxLength(300);
            entity.Property(e => e.KinhDo).HasColumnType("decimal(10, 7)");
            entity.Property(e => e.SoDienThoaiNhan)
                .HasMaxLength(15)
                .IsUnicode(false);
            entity.Property(e => e.TenNguoiNhan).HasMaxLength(100);
            entity.Property(e => e.ViDo).HasColumnType("decimal(10, 7)");

            entity.HasOne(d => d.MaNguoiDungNavigation).WithMany(p => p.DiaChis)
                .HasForeignKey(d => d.MaNguoiDung)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DIA_CHI_NguoiDung");
        });

        modelBuilder.Entity<DonHang>(entity =>
        {
            entity.HasKey(e => e.MaDonHang);

            entity.ToTable("DON_HANG");

            entity.HasIndex(e => new { e.MaKhachHang, e.NgayDat }, "IX_DON_HANG_Khach_Ngay").IsDescending(false, true);

            entity.HasIndex(e => new { e.MaCuaHang, e.TrangThai }, "IX_DON_HANG_Quan_TrangThai");

            entity.Property(e => e.DiaChiGiao).HasMaxLength(300);
            entity.Property(e => e.GhiChu).HasMaxLength(500);
            entity.Property(e => e.KinhDoGiao).HasColumnType("decimal(10, 7)");
            entity.Property(e => e.NgayDat)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");
            entity.Property(e => e.PhiGiaoHang).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.TienGiamGia).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.MaCodeKhiDat).HasMaxLength(50).IsUnicode(false);
            entity.HasOne<KhuyenMai>().WithMany().HasForeignKey(e => e.MaKhuyenMai).OnDelete(DeleteBehavior.NoAction);
            entity.Property(e => e.SoDienThoaiNhan)
                .HasMaxLength(15)
                .IsUnicode(false);
            entity.Property(e => e.TenNguoiNhan).HasMaxLength(100);
            entity.Property(e => e.TongThanhToan)
                .HasComputedColumnSql("CONVERT(decimal(13,2),[TongTienMon]+[PhiGiaoHang]-[TienGiamGia])", true)
                .HasColumnType("decimal(13, 2)");
            entity.Property(e => e.TongTienMon).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.TrangThai)
                .HasMaxLength(25)
                .IsUnicode(false)
                .HasDefaultValue("CHO_XAC_NHAN");
            entity.Property(e => e.ViDoGiao).HasColumnType("decimal(10, 7)");

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.DonHangs)
                .HasForeignKey(d => d.MaCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DON_HANG_Quan");

            entity.HasOne(d => d.MaDiaChiNavigation).WithMany(p => p.DonHangs)
                .HasForeignKey(d => d.MaDiaChi)
                .HasConstraintName("FK_DON_HANG_DiaChi");

            entity.HasOne(d => d.MaKhachHangNavigation).WithMany(p => p.DonHangs)
                .HasForeignKey(d => d.MaKhachHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_DON_HANG_Khach");
        });

        modelBuilder.Entity<GiaoHang>(entity =>
        {
            entity.HasKey(e => e.MaGiaoHang);

            entity.ToTable("GIAO_HANG");

            entity.HasIndex(e => e.MaDonHang, "UX_GIAO_HANG_DangHoatDong")
                .IsUnique()
                .HasFilter("([TrangThai] IN ('DA_PHAN_CONG', 'DA_NHAN', 'DA_LAY_MON'))");

            entity.Property(e => e.GhiChu).HasMaxLength(500);
            entity.Property(e => e.ThoiGianHoanThanh).HasPrecision(0);
            entity.Property(e => e.ThoiGianLayMon).HasPrecision(0);
            entity.Property(e => e.ThoiGianNhanDon).HasPrecision(0);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(25)
                .IsUnicode(false)
                .HasDefaultValue("DA_PHAN_CONG");

            entity.HasOne(d => d.MaDonHangNavigation).WithOne(p => p.GiaoHang)
                .HasForeignKey<GiaoHang>(d => d.MaDonHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_GIAO_HANG_Don");

            entity.HasOne(d => d.MaShipperNavigation).WithMany(p => p.GiaoHangs)
                .HasForeignKey(d => d.MaShipper)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_GIAO_HANG_Shipper");
        });

        modelBuilder.Entity<GioHang>(entity =>
        {
            entity.HasKey(e => e.MaGioHang);

            entity.ToTable("GIO_HANG");

            entity.HasIndex(e => new { e.MaKhachHang, e.MaCuaHang }, "UQ_GIO_HANG_Khach_Quan").IsUnique();

            entity.Property(e => e.NgayCapNhat)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.GioHangs)
                .HasForeignKey(d => d.MaCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_GIO_HANG_CuaHang");

            entity.HasOne(d => d.MaKhachHangNavigation).WithMany(p => p.GioHangs)
                .HasForeignKey(d => d.MaKhachHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_GIO_HANG_Khach");
        });

        modelBuilder.Entity<KhuyenMai>(entity =>
        {
            entity.HasKey(e => e.MaKhuyenMai).HasName("PK__KHUYEN_M__6F56B3BDE316129F");

            entity.ToTable("KHUYEN_MAI");
            entity.HasOne<CuaHang>().WithMany().HasForeignKey(e => e.MaCuaHang).OnDelete(DeleteBehavior.NoAction);

            entity.HasIndex(e => e.MaCode, "UQ__KHUYEN_M__152C7C5C2EA88AD3").IsUnique();

            entity.Property(e => e.GiaTriDonToiThieu).HasColumnType("decimal(18, 2)");
            entity.Property(e => e.GiaTriGiam).HasColumnType("decimal(18, 2)");
            entity.Property(e => e.GiamToiDa).HasColumnType("decimal(18, 2)");
            entity.Property(e => e.LoaiGiamGia)
                .HasMaxLength(20)
                .IsUnicode(false);
            entity.Property(e => e.MaCode)
                .HasMaxLength(50)
                .IsUnicode(false);
            entity.Property(e => e.TenKhuyenMai).HasMaxLength(200);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("HOAT_DONG");
        });

        modelBuilder.Entity<MonAn>(entity =>
        {
            entity.HasKey(e => e.MaMonAn);

            entity.ToTable("MON_AN");

            entity.HasIndex(e => e.TenMonAn, "IX_MON_AN_Ten");

            entity.Property(e => e.Gia).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.HinhAnh).HasMaxLength(500);
            entity.Property(e => e.TenMonAn).HasMaxLength(150);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("DANG_BAN");

            entity.HasOne(d => d.MaDanhMucNavigation).WithMany(p => p.MonAns)
                .HasForeignKey(d => d.MaDanhMuc)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_MON_AN_DanhMuc");
        });

        modelBuilder.Entity<NguoiDung>(entity =>
        {
            entity.HasKey(e => e.MaNguoiDung);

            entity.ToTable("NGUOI_DUNG");

            entity.HasIndex(e => e.Email, "UX_NGUOI_DUNG_Email")
                .IsUnique()
                .HasFilter("([Email] IS NOT NULL)");

            entity.HasIndex(e => e.SoDienThoai, "UX_NGUOI_DUNG_SDT")
                .IsUnique()
                .HasFilter("([SoDienThoai] IS NOT NULL)");

            entity.Property(e => e.AnhDaiDien).HasMaxLength(500);
            entity.Property(e => e.Email)
                .HasMaxLength(150)
                .IsUnicode(false);
            entity.Property(e => e.HoTen).HasMaxLength(100);
            entity.Property(e => e.MatKhauHash)
                .HasMaxLength(255)
                .IsUnicode(false);
            entity.Property(e => e.NgayTao)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");
            entity.Property(e => e.SoDienThoai)
                .HasMaxLength(15)
                .IsUnicode(false);
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("HOAT_DONG");

            entity.Property(e => e.TrangThaiDuyet)
                .HasMaxLength(20)
                .HasDefaultValue("DA_DUYET");

            entity.HasOne(d => d.MaVaiTroNavigation).WithMany(p => p.NguoiDungs)
                .HasForeignKey(d => d.MaVaiTro)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_NGUOI_DUNG_VaiTro");
        });

        modelBuilder.Entity<TaiKhoanLienKet>(entity =>
        {
            entity.HasKey(e => e.MaLienKet).HasName("PK__TAI_KHOA__64752CF6CF97D5BB");

            entity.ToTable("TAI_KHOAN_LIEN_KET");

            entity.HasIndex(e => new { e.MaNguoiDung, e.NhaCungCap }, "UQ_TKLK_NguoiDung_NhaCungCap").IsUnique();

            entity.HasIndex(e => new { e.NhaCungCap, e.MaNguoiDungNgoai }, "UQ_TKLK_NhaCungCap_MaNgoai").IsUnique();

            entity.Property(e => e.MaNguoiDungNgoai)
                .HasMaxLength(255)
                .IsUnicode(false);
            entity.Property(e => e.NgayLienKet).HasDefaultValueSql("(sysdatetime())");
            entity.Property(e => e.NhaCungCap)
                .HasMaxLength(30)
                .IsUnicode(false);

            entity.HasOne(d => d.MaNguoiDungNavigation).WithMany(p => p.TaiKhoanLienKets)
                .HasForeignKey(d => d.MaNguoiDung)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_TKLK_NguoiDung");
        });

        modelBuilder.Entity<ThanhToan>(entity =>
        {
            entity.HasKey(e => e.MaThanhToan);

            entity.ToTable("THANH_TOAN");

            entity.HasIndex(e => e.MaGiaoDich, "UX_THANH_TOAN_MaGiaoDich")
                .IsUnique()
                .HasFilter("([MaGiaoDich] IS NOT NULL)");

            entity.HasIndex(e => e.MaDonHang, "UX_THANH_TOAN_ThanhCong")
                .IsUnique()
                .HasFilter("([TrangThai]='THANH_CONG')");

            entity.Property(e => e.MaGiaoDich)
                .HasMaxLength(100)
                .IsUnicode(false);

            // Ma giao dich noi bo cua FoodGo.
            entity.Property(e => e.MaGiaoDich)
                .HasMaxLength(100)
                .IsUnicode(false);

            // Ma giao dich do nha cung cap thanh toan tra ve.
            entity.Property(e => e.MaGiaoDichNhaCungCap)
                .HasMaxLength(100)
                .IsUnicode(false);

            // Chong trung ma giao dich tu nha cung cap.
            entity.HasIndex(
                e => new
                {
                    e.PhuongThuc,
                    e.MaGiaoDichNhaCungCap
                },
                "UX_THANH_TOAN_NhaCungCap_GiaoDich")
                .IsUnique()
                .HasFilter("([MaGiaoDichNhaCungCap] IS NOT NULL)");

            entity.Property(e => e.NgayThanhToan).HasPrecision(0);
            entity.Property(e => e.PhuongThuc)
                .HasMaxLength(20)
                .IsUnicode(false);
            entity.Property(e => e.SoTien).HasColumnType("decimal(12, 2)");
            entity.Property(e => e.TrangThai)
                .HasMaxLength(20)
                .IsUnicode(false)
                .HasDefaultValue("CHO_XU_LY");

            entity.HasOne(d => d.MaDonHangNavigation).WithOne(p => p.ThanhToan)
                .HasForeignKey<ThanhToan>(d => d.MaDonHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_THANH_TOAN_Don");
        });

        modelBuilder.Entity<MonAnYeuThich>(entity =>
        {
            entity.HasKey(e => new
            {
                e.MaNguoiDung,
                e.MaMonAn
            }).HasName("PK_MON_AN_YEU_THICH");

            entity.ToTable("MON_AN_YEU_THICH");

            entity.HasIndex(
                e => e.MaMonAn,
                "IX_MON_AN_YEU_THICH_MaMonAn"
            );

            entity.Property(e => e.NgayYeuThich)
                .HasColumnType("datetime2")
                .HasDefaultValueSql("(sysdatetime())");

            entity.HasOne(d => d.MaNguoiDungNavigation)
                .WithMany()
                .HasForeignKey(d => d.MaNguoiDung)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName(
                    "FK_MON_AN_YEU_THICH_NGUOI_DUNG"
                );

            entity.HasOne(d => d.MaMonAnNavigation)
                .WithMany()
                .HasForeignKey(d => d.MaMonAn)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName(
                    "FK_MON_AN_YEU_THICH_MON_AN"
                );
        });


        modelBuilder.Entity<TheoDoiCuaHang>(entity =>
        {
            entity.HasKey(e => new { e.MaNguoiDung, e.MaCuaHang });

            entity.ToTable("THEO_DOI_CUA_HANG");

            entity.Property(e => e.NgayTheoDoi)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.TheoDoiCuaHangs)
                .HasForeignKey(d => d.MaCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_THEO_DOI_CuaHang");

            entity.HasOne(d => d.MaNguoiDungNavigation).WithMany(p => p.TheoDoiCuaHangs)
                .HasForeignKey(d => d.MaNguoiDung)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_THEO_DOI_NguoiDung");
        });

        modelBuilder.Entity<TinNhan>(entity =>
        {
            entity.HasKey(e => e.MaTinNhan);

            entity.ToTable("TIN_NHAN");

            entity.HasIndex(e => new { e.MaCuaHang, e.MaNguoiGui, e.MaNguoiNhan, e.ThoiGianGui }, "IX_TIN_NHAN_HoiThoai");

            entity.Property(e => e.ThoiGianGui)
                .HasPrecision(0)
                .HasDefaultValueSql("(sysdatetime())");

            entity.HasOne(d => d.MaCuaHangNavigation).WithMany(p => p.TinNhans)
                .HasForeignKey(d => d.MaCuaHang)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_TIN_NHAN_Quan");

            entity.HasOne(d => d.MaDonHangNavigation).WithMany(p => p.TinNhans)
                .HasForeignKey(d => d.MaDonHang)
                .HasConstraintName("FK_TIN_NHAN_Don");

            entity.HasOne(d => d.MaNguoiGuiNavigation).WithMany(p => p.TinNhanMaNguoiGuiNavigations)
                .HasForeignKey(d => d.MaNguoiGui)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_TIN_NHAN_Gui");

            entity.HasOne(d => d.MaNguoiNhanNavigation).WithMany(p => p.TinNhanMaNguoiNhanNavigations)
                .HasForeignKey(d => d.MaNguoiNhan)
                .OnDelete(DeleteBehavior.ClientSetNull)
                .HasConstraintName("FK_TIN_NHAN_Nhan");
        });

        modelBuilder.Entity<VaiTro>(entity =>
        {
            entity.HasKey(e => e.MaVaiTro);

            entity.ToTable("VAI_TRO");

            entity.HasIndex(e => e.TenVaiTro, "UQ_VAI_TRO_Ten").IsUnique();

            entity.Property(e => e.MoTa).HasMaxLength(200);
            entity.Property(e => e.TenVaiTro)
                .HasMaxLength(30)
                .IsUnicode(false);
        });

        OnModelCreatingPartial(modelBuilder);
    }

    partial void OnModelCreatingPartial(ModelBuilder modelBuilder);
}
