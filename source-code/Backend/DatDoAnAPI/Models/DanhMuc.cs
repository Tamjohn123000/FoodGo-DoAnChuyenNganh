using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class DanhMuc
{
    public long MaDanhMuc { get; set; }

    public long? MaCuaHang { get; set; }

    public string TenDanhMuc { get; set; } = null!;

    public string? MoTa { get; set; }

    // Nếu dự án chưa có file partial class DanhMuc nào khác khai báo ThuTu,
    // hãy bỏ dấu // ở dòng dưới để tránh lỗi biên dịch:
    // public int ThuTu { get; set; }

    public virtual CuaHang? MaCuaHangNavigation { get; set; }

    public virtual ICollection<MonAn> MonAns { get; set; } = new List<MonAn>();
}
