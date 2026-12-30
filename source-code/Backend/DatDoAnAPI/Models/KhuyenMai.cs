using System;
using System.Collections.Generic;

namespace DatDoAnAPI.Models;

public partial class KhuyenMai
{
    public long MaKhuyenMai { get; set; }

    public long? MaCuaHang { get; set; }

    public string MaCode { get; set; } = null!;

    public string TenKhuyenMai { get; set; } = null!;

    public string LoaiGiamGia { get; set; } = null!;

    public string PhamViApDung { get; set; } = "SAN_PHAM";

    public bool ChiDonDauTien { get; set; }

    public decimal GiaTriGiam { get; set; }

    public decimal GiaTriDonToiThieu { get; set; }

    public decimal? GiamToiDa { get; set; }

    public DateTime NgayBatDau { get; set; }

    public DateTime NgayKetThuc { get; set; }

    public int? SoLuotSuDungToiDa { get; set; }

    public int? SoLuotMoiNguoi { get; set; }

    public string? PhuongThucThanhToanApDung { get; set; }

    public string? DieuKienApDung { get; set; }

    public string TrangThai { get; set; } = null!;
}
