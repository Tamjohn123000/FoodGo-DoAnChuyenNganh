
using DatDoAnAPI.Data;
using ThanhToanModel = DatDoAnAPI.Models.ThanhToan;
using Microsoft.EntityFrameworkCore;
using System;
using System.Collections.Generic;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace DatDoAnAPI.Services.ThanhToan;

public sealed class ThanhToanService : IThanhToanService
{
    private readonly DatDoAnDbContext _db;
    private readonly IEnumerable<IThanhToanGateway> _gateways;

    public ThanhToanService(
        DatDoAnDbContext db,
        IEnumerable<IThanhToanGateway> gateways)
    {
        _db = db;
        _gateways = gateways;
    }

    public async Task<KetQuaThanhToan> TaoThanhToanAsync(
        long maKhachHang,
        YeuCauThanhToan request,
        string diaChiIp,
        CancellationToken cancellationToken = default)
    {
        var phuongThuc = request.PhuongThuc?.Trim().ToUpperInvariant();

        if (maKhachHang <= 0 || request.MaDonHang <= 0)
            return Loi("Thông tin đơn hàng không hợp lệ.");

        if (phuongThuc is not ("MOMO" or "ZALOPAY" or "VNPAY"))
            return Loi("Phương thức thanh toán không được hỗ trợ.");

        var gateway = _gateways.FirstOrDefault(
            g => g.PhuongThuc == phuongThuc);

        if (gateway == null)
            return Loi("Cổng thanh toán hiện chưa được kích hoạt.");

        var don = await _db.DonHangs
            .Include(d => d.ThanhToan)
            .FirstOrDefaultAsync(
                d => d.MaDonHang == request.MaDonHang &&
                     d.MaKhachHang == maKhachHang,
                cancellationToken);

        if (don == null)
            return Loi("Không tìm thấy đơn hàng.");

        if (don.TrangThai is "DA_HUY" or "HOAN_THANH")
            return Loi("Đơn hàng không còn được phép thanh toán.");

        var soTien = don.TongThanhToan ??
                     don.TongTienMon + don.PhiGiaoHang - don.TienGiamGia;

        if (soTien <= 0 || soTien != decimal.Truncate(soTien))
            return Loi("Số tiền thanh toán không hợp lệ.");

        if (don.ThanhToan == null || don.ThanhToan.PhuongThuc != phuongThuc)
            return Loi("Phương thức không khớp với đơn hàng.");

        if (don.ThanhToan?.TrangThai == "THANH_CONG")
            return Loi("Đơn hàng này đã được thanh toán.");

        var maYeuCau = $"FG{don.MaDonHang}_{Guid.NewGuid():N}";

        await using (var tx = await _db.Database.BeginTransactionAsync(
            cancellationToken))
        {
            var thanhToan = don.ThanhToan;

            if (thanhToan == null)
            {
                thanhToan = new ThanhToanModel
                {
                    MaDonHang = don.MaDonHang,
                    SoTien = soTien,
                    PhuongThuc = phuongThuc,
                    TrangThai = "CHO_THANH_TOAN",
                    MaGiaoDich = maYeuCau
                };

                _db.ThanhToans.Add(thanhToan);
            }
            else
            {
                if (thanhToan.TrangThai == "THANH_CONG")
                    return Loi("Đơn hàng đã được thanh toán.");

                thanhToan.PhuongThuc = phuongThuc;
                thanhToan.SoTien = soTien;
                thanhToan.TrangThai = "CHO_THANH_TOAN";
                thanhToan.MaGiaoDich = maYeuCau;
                thanhToan.NgayThanhToan = null;
            }

            await _db.SaveChangesAsync(cancellationToken);
            await tx.CommitAsync(cancellationToken);
        }

        var ketQua = await gateway.TaoThanhToanAsync(
            new TaoThanhToanRequest
            {
                MaDonHang = don.MaDonHang,
                SoTien = soTien,
                MaYeuCau = maYeuCau,
                NoiDung = $"FoodGo thanh toán đơn hàng {don.MaDonHang}",
                DiaChiIp = diaChiIp
            },
            cancellationToken);

        if (!ketQua.ThanhCong ||
            string.IsNullOrWhiteSpace(ketQua.UrlThanhToan))
        {
            var thanhToan = await _db.ThanhToans.FirstOrDefaultAsync(
                t => t.MaDonHang == don.MaDonHang &&
                     t.MaGiaoDich == maYeuCau,
                cancellationToken);

            if (thanhToan != null &&
                thanhToan.TrangThai == "CHO_THANH_TOAN")
            {
                thanhToan.TrangThai = "THAT_BAI";
                await _db.SaveChangesAsync(cancellationToken);
            }

            return Loi(ketQua.ThongBao ?? "Không thể tạo giao dịch.");
        }

        return new KetQuaThanhToan
        {
            ThanhCong = true,
            ThongBao = "Đã tạo yêu cầu thanh toán.",
            UrlThanhToan = ketQua.UrlThanhToan,
            MaDonHang = don.MaDonHang,
            PhuongThuc = phuongThuc,
            TrangThai = "CHO_THANH_TOAN",
            SoTien = soTien
        };
    }

    public async Task<KetQuaThanhToan> XuLyCallbackAsync(
        string phuongThuc,
        JsonElement duLieu,
        CancellationToken cancellationToken = default)
    {
        phuongThuc = phuongThuc.Trim().ToUpperInvariant();

        var gateway = _gateways.FirstOrDefault(
            g => g.PhuongThuc == phuongThuc);

        if (gateway == null)
            return Loi("Không tìm thấy cổng thanh toán.");

        var xacMinh = await gateway.XacMinhCallbackAsync(
            duLieu,
            cancellationToken);

        if (!xacMinh.HopLe)
            return Loi("Callback không hợp lệ.");

        if (string.IsNullOrWhiteSpace(xacMinh.MaYeuCau))
            return Loi("Thiếu mã yêu cầu thanh toán.");

        if (xacMinh.SoTien <= 0)
            return Loi("Số tiền Callback không hợp lệ.");

        await using var tx = await _db.Database.BeginTransactionAsync(
            System.Data.IsolationLevel.Serializable,
            cancellationToken);

        var thanhToan = await _db.ThanhToans
            .Include(t => t.MaDonHangNavigation)
            .FirstOrDefaultAsync(
                t => t.MaGiaoDich == xacMinh.MaYeuCau,
                cancellationToken);

        if (thanhToan == null)
            return Loi("Không tìm thấy giao dịch tương ứng.");

        if (thanhToan.PhuongThuc != phuongThuc)
            return Loi("Phương thức thanh toán không khớp.");

        var don = thanhToan.MaDonHangNavigation;

        var tongTien = don.TongThanhToan ??
                       don.TongTienMon + don.PhiGiaoHang - don.TienGiamGia;

        if (thanhToan.SoTien != tongTien ||
            xacMinh.SoTien != thanhToan.SoTien)
        {
            return Loi("Số tiền Callback không khớp đơn hàng.");
        }

        // Callback lặp lại: không cập nhật hoặc ghi nhận lần hai.
        if (thanhToan.TrangThai == "THANH_CONG")
        {
            return new KetQuaThanhToan
            {
                ThanhCong = true,
                ThongBao = "Giao dịch đã được ghi nhận trước đó.",
                MaDonHang = don.MaDonHang,
                PhuongThuc = phuongThuc,
                TrangThai = "THANH_CONG",
                SoTien = thanhToan.SoTien
            };
        }

        if (thanhToan.TrangThai != "CHO_THANH_TOAN")
            return Loi("Giao dịch không còn ở trạng thái chờ thanh toán.");

        if (!xacMinh.ThanhCong)
        {
            thanhToan.TrangThai = "THAT_BAI";

            await _db.SaveChangesAsync(cancellationToken);
            await tx.CommitAsync(cancellationToken);

            return new KetQuaThanhToan
            {
                ThanhCong = false,
                ThongBao = "Giao dịch thanh toán không thành công.",
                MaDonHang = don.MaDonHang,
                PhuongThuc = phuongThuc,
                TrangThai = "THAT_BAI",
                SoTien = thanhToan.SoTien
            };
        }

        if (string.IsNullOrWhiteSpace(xacMinh.MaGiaoDich))
            return Loi("Thiếu mã giao dịch từ nhà cung cấp.");


        thanhToan.TrangThai = "THANH_CONG";

        // Lưu mã giao dịch từ nhà cung cấp.
        thanhToan.MaGiaoDichNhaCungCap = xacMinh.MaGiaoDich;

        thanhToan.NgayThanhToan = DateTime.Now;

        // Lưu trạng thái vào SQL Server.
        await _db.SaveChangesAsync(cancellationToken);
        await tx.CommitAsync(cancellationToken);

        return new KetQuaThanhToan

        {
            ThanhCong = true,
            ThongBao = "Thanh toán thành công.",
            MaDonHang = don.MaDonHang,
            PhuongThuc = phuongThuc,
            TrangThai = "THANH_CONG",
            SoTien = thanhToan.SoTien
        };
    }

    private static KetQuaThanhToan Loi(string thongBao)
    {
        return new KetQuaThanhToan
        {
            ThanhCong = false,
            ThongBao = thongBao
        };
    }
}
