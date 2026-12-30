using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class BaoCao
{
    public long MaBaoCao { get; set; }

    public long MaNguoiBaoCao { get; set; }

    public long? MaNguoiBiBaoCao { get; set; }

    public long? MaCuaHang { get; set; }

    public long? MaDonHang { get; set; }

    public long? MaDanhGia { get; set; }

    public long? MaBaoCaoGoc { get; set; }

    public string LoaiBaoCao { get; set; } = null!;

    public string TieuDe { get; set; } = null!;

    public string NoiDung { get; set; } = null!;

    public string TrangThai { get; set; } = null!;

    public long? MaQuanTriXuLy { get; set; }

    public string? NoiDungXuLy { get; set; }

    public DateTime NgayTao { get; set; }

    public DateTime? NgayXuLy { get; set; }

    public virtual ICollection<BaoCao> InverseMaBaoCaoGocNavigation { get; set; } = new List<BaoCao>();

    public virtual BaoCao? MaBaoCaoGocNavigation { get; set; }

    public virtual CuaHang? MaCuaHangNavigation { get; set; }

    public virtual DanhGium? MaDanhGiaNavigation { get; set; }

    public virtual DonHang? MaDonHangNavigation { get; set; }

    public virtual NguoiDung MaNguoiBaoCaoNavigation { get; set; } = null!;

    public virtual NguoiDung? MaNguoiBiBaoCaoNavigation { get; set; }

    public virtual NguoiDung? MaQuanTriXuLyNavigation { get; set; }
}
