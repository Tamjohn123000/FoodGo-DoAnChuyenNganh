using DatDoAnAPI.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DatDoAnAPI.Controllers;

[ApiController]
[Route("api/cua-hang")]
public class CuaHangController : ControllerBase
{
    private readonly DatDoAnDbContext _db;

    public CuaHangController(DatDoAnDbContext db)
    {
        _db = db;
    }

    // GET: api/cua-hang
    [HttpGet]
    public async Task<IActionResult> LayCuaHang(
        [FromQuery] string? tuKhoa,
        [FromQuery] decimal? viDo = null,
        [FromQuery] decimal? kinhDo = null,
        [FromQuery] double? banKinhKm = null,
        [FromQuery] int trang = 1,
        [FromQuery] int kichThuocTrang = 20)
    {
        if (trang < 1 || kichThuocTrang < 1 || kichThuocTrang > 50)
        {
            return BadRequest(new
            {
                thanhCong = false,
                thongBao = "Phân trang không hợp lệ (kichThuocTrang: 1–50)."
            });
        }

        bool locTheoViTri = viDo.HasValue || kinhDo.HasValue;
        double banKinh = banKinhKm ?? TinhTienDonHang.BanKinhGiaoHangToiDaKm;

        if (locTheoViTri)
        {
            if (!TinhTienDonHang.ToaDoHopLe(viDo, kinhDo))
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = "Tọa độ vị trí không hợp lệ."
                });
            }

            if (banKinh <= 0 || banKinh > 50)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = "Bán kính lọc phải lớn hơn 0 và tối đa 50 km."
                });
            }
        }

        var query = _db.CuaHangs
            .AsNoTracking()
            .Where(c => c.TrangThai == "HOAT_DONG");

        if (!string.IsNullOrWhiteSpace(tuKhoa))
        {
            var term = tuKhoa.Trim();

            if (term.Length > 100)
            {
                return BadRequest(new
                {
                    thanhCong = false,
                    thongBao = "Từ khóa quá dài."
                });
            }

            query = query.Where(c => c.TenCuaHang.Contains(term));
        }

        if (locTheoViTri)
        {
            var dsRaw = await query
                .Where(c => c.ViDo.HasValue && c.KinhDo.HasValue)
                .Select(c => new
                {
                    maCuaHang = c.MaCuaHang,
                    tenCuaHang = c.TenCuaHang,
                    moTa = c.MoTa,
                    diaChi = c.DiaChi,
                    hinhAnh = c.HinhAnh,
                    gioMoCua = c.GioMoCua,
                    gioDongCua = c.GioDongCua,
                    viDo = c.ViDo,
                    kinhDo = c.KinhDo,
                    trangThai = c.TrangThai
                })
                .ToListAsync();

            var dsLoc = dsRaw
                .Where(c => TinhTienDonHang.ToaDoHopLe(c.viDo, c.kinhDo))
                .Select(c => new
                {
                    c.maCuaHang,
                    c.tenCuaHang,
                    c.moTa,
                    c.diaChi,
                    c.hinhAnh,
                    c.gioMoCua,
                    c.gioDongCua,
                    c.viDo,
                    c.kinhDo,
                    c.trangThai,
                    khoangCachKm = Math.Round(
                        TinhTienDonHang.TinhHaversineKm(
                            viDo!.Value,
                            kinhDo!.Value,
                            c.viDo!.Value,
                            c.kinhDo!.Value),
                        2)
                })
                .Where(c => c.khoangCachKm <= banKinh)
                .OrderBy(c => c.khoangCachKm)
                .ThenBy(c => c.maCuaHang)
                .ToList();

            var tongSoLoc = dsLoc.Count;
            var dataLoc = dsLoc
                .Skip((trang - 1) * kichThuocTrang)
                .Take(kichThuocTrang)
                .ToList();

            return Ok(new
            {
                thanhCong = true,
                duLieu = dataLoc,
                phanTrang = new
                {
                    trang,
                    kichThuocTrang,
                    tongSo = tongSoLoc
                }
            });
        }

        var tongSo = await query.CountAsync();

        var data = await query
            .OrderBy(c => c.MaCuaHang)
            .Skip((trang - 1) * kichThuocTrang)
            .Take(kichThuocTrang)
            .Select(c => new
            {
                maCuaHang = c.MaCuaHang,
                tenCuaHang = c.TenCuaHang,
                moTa = c.MoTa,
                diaChi = c.DiaChi,
                hinhAnh = c.HinhAnh,
                gioMoCua = c.GioMoCua,
                gioDongCua = c.GioDongCua,
                viDo = c.ViDo,
                kinhDo = c.KinhDo,
                trangThai = c.TrangThai,
                khoangCachKm = (double?)null
            })
            .ToListAsync();

        return Ok(new
        {
            thanhCong = true,
            duLieu = data,
            phanTrang = new
            {
                trang,
                kichThuocTrang,
                tongSo
            }
        });
    }

    // GET: api/cua-hang/{id}
    [HttpGet("{id:long}")]
    public async Task<IActionResult> ChiTiet(long id)
    {
        var data = await _db.CuaHangs
            .AsNoTracking()
            .Where(c =>
                c.MaCuaHang == id &&
                c.TrangThai == "HOAT_DONG")
            .Select(c => new
            {
                maCuaHang = c.MaCuaHang,
                tenCuaHang = c.TenCuaHang,
                moTa = c.MoTa,
                diaChi = c.DiaChi,
                hinhAnh = c.HinhAnh,
                gioMoCua = c.GioMoCua,
                gioDongCua = c.GioDongCua,
                viDo = c.ViDo,
                kinhDo = c.KinhDo,
                trangThai = c.TrangThai
            })
            .FirstOrDefaultAsync();

        if (data is null)
        {
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });
        }

        return Ok(new
        {
            thanhCong = true,
            duLieu = data
        });
    }

    // GET: api/cua-hang/{id}/thanh-toan
    // Khách hàng xem phương thức thanh toán được cửa hàng hỗ trợ.
    [HttpGet("{id:long}/thanh-toan")]
    public async Task<IActionResult> LayCauHinhThanhToan(long id)
    {
        var data = await _db.CuaHangs
            .AsNoTracking()
            .Where(c =>
                c.MaCuaHang == id &&
                c.TrangThai == "HOAT_DONG")
            .Select(c => new
            {
                maCuaHang = c.MaCuaHang,
                choPhepCOD = c.ChoPhepCOD,
                choPhepMoMo = c.ChoPhepMoMo,
                choPhepZaloPay = c.ChoPhepZaloPay,
                choPhepVNPay = c.ChoPhepVNPay
            })
            .FirstOrDefaultAsync();

        if (data == null)
        {
            return NotFound(new
            {
                thanhCong = false,
                thongBao = "Không tìm thấy cửa hàng."
            });
        }

        return Ok(new
        {
            thanhCong = true,
            duLieu = data
        });
    }
}
