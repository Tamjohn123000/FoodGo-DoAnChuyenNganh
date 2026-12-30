import 'package:material_ui/material_ui.dart';

import '../services/dat_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import 'man_hinh_dia_chi.dart';
import '../theme/app_theme.dart';
import 'man_hinh_ma_giam_gia.dart';

class ManHinhXacNhanDatHang extends StatefulWidget {
  final Map<String, dynamic> gioHang;
  const ManHinhXacNhanDatHang({super.key, required this.gioHang});

  @override
  State<ManHinhXacNhanDatHang> createState() => _ManHinhXacNhanDatHangState();
}

class _ManHinhXacNhanDatHangState extends State<ManHinhXacNhanDatHang> {
  static const Color _mauCam = FoodGoTheme.primary;
  static const Color _mauCamNhat = FoodGoTheme.primarySoft;
  static const Color _mauXanhShip = FoodGoTheme.success;
  static const Color _mauNen = FoodGoTheme.background;
  static const Color _chuDam = FoodGoTheme.ink;

  final _api = DatHangApiService();
  final _ghiChu = TextEditingController();
  final _maCodeSanPhamCtrl = TextEditingController();
  final _maCodeVanChuyenCtrl = TextEditingController();

  Map<String, dynamic>? _diaChi;
  Map<String, dynamic>? _baoGia;
  Map<String, dynamic> _cauHinhThanhToan = {};

  bool _dangTai = true;
  bool _dangBaoGia = false;
  bool _dangDat = false;
  String? _loi;
  String? _loiChungBaoGia;
  String? _loiMaSanPham;
  String? _loiMaVanChuyen;
  int _luotBaoGia = 0;

  String? _maSanPhamDaApDung;
  String? _maVanChuyenDaApDung;
  String _phuongThucThanhToan = 'COD';

  @override
  void initState() {
    super.initState();
    _taiMacDinh();
  }

  @override
  void dispose() {
    _ghiChu.dispose();
    _maCodeSanPhamCtrl.dispose();
    _maCodeVanChuyenCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiBaoGia({
    String? codeSanPham,
    String? codeVanChuyen,
    String? nguonLoi, // 'SAN_PHAM' | 'PHI_GIAO_HANG' | null
  }) async {
    final luot = ++_luotBaoGia;
    final sp = (codeSanPham ?? _maSanPhamDaApDung ?? '').trim().toUpperCase();
    final vc = (codeVanChuyen ?? _maVanChuyenDaApDung ?? '').trim().toUpperCase();

    setState(() {
      _baoGia = null;
      _dangBaoGia = true;
      _loiChungBaoGia = null;
      if (nguonLoi == 'SAN_PHAM') {
        _loiMaSanPham = null;
      } else if (nguonLoi == 'PHI_GIAO_HANG') {
        _loiMaVanChuyen = null;
      } else {
        _loiMaSanPham = null;
        _loiMaVanChuyen = null;
      }
    });

    try {
      if (_diaChi == null || _phuongThucThanhToan.isEmpty) {
        return;
      }
      final gia = await _api.xemTruoc(
        maGioHang: (widget.gioHang['maGioHang'] as num).toInt(),
        maDiaChi: (_diaChi!['maDiaChi'] as num).toInt(),
        phuongThucThanhToan: _phuongThucThanhToan,
        maCodeSanPham: sp.isNotEmpty ? sp : null,
        maCodeVanChuyen: vc.isNotEmpty ? vc : null,
      );
      if (!mounted || luot != _luotBaoGia) {
        return;
      }
      if (gia['tongThanhToan'] is! num) {
        throw const DatHangApiException('Báo giá không hợp lệ.');
      }
      setState(() {
        _baoGia = gia;
        final kmGia = gia['khoangCachKm'];
        final banKinh =
            (gia['banKinhGiaoHangToiDaKm'] as num?)?.toDouble() ?? 10.0;
        final trongPhamVi =
            gia['coTheGiaoHang'] != false &&
                !(kmGia is num && kmGia.toDouble() > banKinh);

        if (trongPhamVi) {
          _maSanPhamDaApDung = gia['maCodeSanPham']?.toString();
          _maVanChuyenDaApDung = gia['maCodeVanChuyen']?.toString();
          if (_maSanPhamDaApDung == null) {
            _loiMaSanPham = null;
          }
          if (_maVanChuyenDaApDung == null) {
            _loiMaVanChuyen = null;
          }
        }
      });
    } catch (e) {
      if (mounted && luot == _luotBaoGia) {
        final msg = e.toString().replaceFirst('DatHangApiException: ', '');
        setState(() {
          if (nguonLoi == 'SAN_PHAM') {
            _loiMaSanPham = msg;
          } else if (nguonLoi == 'PHI_GIAO_HANG') {
            _loiMaVanChuyen = msg;
          } else {
            _loiChungBaoGia = msg;
          }
        });
      }
    } finally {
      if (mounted && luot == _luotBaoGia) {
        setState(() => _dangBaoGia = false);
      }
    }
  }

  Future<void> _chonMaTheoLoai({required bool laVanChuyen}) async {
    final phamViCanLoc = laVanChuyen ? 'PHI_GIAO_HANG' : 'SAN_PHAM';
    final mauChinh = laVanChuyen ? _mauXanhShip : _mauCam;
    final maDangDungCuaLoai = laVanChuyen
        ? _maVanChuyenDaApDung
        : _maSanPhamDaApDung;

    try {
      final tatCa = await _api.khuyenMai(
        (widget.gioHang['maCuaHang'] as num).toInt(),
      );
      if (!mounted) {
        return;
      }

      final ds = tatCa.where((k) {
        final pv =
            k['phamViApDung']?.toString().trim().toUpperCase() ?? 'SAN_PHAM';
        return pv == phamViCanLoc;
      }).toList();

      final ma = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      laVanChuyen
                          ? Icons.local_shipping_rounded
                          : Icons.local_offer_rounded,
                      color: mauChinh,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            laVanChuyen
                                ? 'Chọn mã giảm vận chuyển'
                                : 'Chọn mã giảm tiền hàng',
                            style: const TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: _chuDam,
                            ),
                          ),
                          const Text(
                            'Chỉ hiển thị mã đã lưu · Nhập tay mã ở ngoài không cần lưu',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, '__MO_KHO__'),
                      style: TextButton.styleFrom(
                        foregroundColor: mauChinh,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        'Lưu thêm',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (ds.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bookmark_border_rounded,
                          size: 44,
                          color: mauChinh.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          laVanChuyen
                              ? 'Bạn chưa lưu mã giảm phí vận chuyển nào khả dụng.'
                              : 'Bạn chưa lưu mã giảm tiền hàng nào khả dụng.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _chuDam,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Hãy vào Kho mã giảm giá để lưu mã, hoặc nhập trực tiếp mã vào ô ở màn hình đặt hàng.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: mauChinh,
                          ),
                          onPressed: () => Navigator.pop(ctx, '__MO_KHO__'),
                          icon: const Icon(
                            Icons.confirmation_number_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Mở Kho mã giảm giá để lưu',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.55,
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: ds.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final k = ds[i];
                        final code = k['maCode']?.toString() ?? '';
                        final dangDung = maDangDungCuaLoai == code;
                        final loai =
                            (k['loaiGiamGia'] ?? k['loaiGiam'])?.toString() ??
                                '';
                        final giaTri = k['giaTriGiam'];
                        final giamToiDa = k['giamToiDa'];
                        final moTaGiam = loai == 'PHAN_TRAM'
                            ? 'Giảm $giaTri%${giamToiDa != null ? ' (tối đa ${giaTienVietNam(giamToiDa)})' : ''}'
                            : giaTri != null
                            ? 'Giảm ${giaTienVietNam(giaTri)}'
                            : '';

                        return InkWell(
                          onTap: () => Navigator.pop(ctx, code),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: dangDung
                                  ? mauChinh.withValues(alpha: 0.08)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: dangDung
                                    ? mauChinh
                                    : const Color(0xFFE5E5EA),
                                width: dangDung ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: mauChinh,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        laVanChuyen
                                            ? Icons.local_shipping_rounded
                                            : Icons.local_offer_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        code,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: mauChinh.withValues(
                                                alpha: 0.12,
                                              ),
                                              borderRadius:
                                              BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              laVanChuyen
                                                  ? 'Giảm vận chuyển'
                                                  : 'Giảm tiền hàng',
                                              style: TextStyle(
                                                color: mauChinh,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          if (k['chiDonDauTien'] == true)
                                            Container(
                                              padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFEDE9FE),
                                                borderRadius:
                                                BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                k['maCuaHang'] == null
                                                    ? 'Đơn đầu FoodGo'
                                                    : 'Đơn đầu tại quán',
                                                style: const TextStyle(
                                                  color: Color(0xFF7C3AED),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        k['tenKhuyenMai']?.toString() ?? code,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (moTaGiam.isNotEmpty)
                                        Text(
                                          moTaGiam,
                                          style: TextStyle(
                                            color: mauChinh,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      Text(
                                        'Đơn tối thiểu ${giaTienVietNam(k['giaTriDonToiThieu'] ?? 0)}'
                                        '${k['soLuotMoiNguoi'] != null ? ' · Tối đa ${k['soLuotMoiNguoi']} lượt/người' : ''}',
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if ((k['phuongThucThanhToanApDung']
                                                  ?.toString() ??
                                              '')
                                          .trim()
                                          .isNotEmpty)
                                        Text(
                                          'Thanh toán: ${switch ((k['phuongThucThanhToanApDung']?.toString() ?? '').trim().toUpperCase()) { 'COD' => 'Chỉ tiền mặt (COD)', 'ONLINE' => 'Chỉ thanh toán online', 'MOMO' => 'Chỉ Ví MoMo', 'ZALOPAY' => 'Chỉ ZaloPay', 'VNPAY' => 'Chỉ VNPay', final v => v }}',
                                          style: const TextStyle(
                                            color: Color(0xFF0369A1),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      if ((k['dieuKienApDung']?.toString() ??
                                              '')
                                          .trim()
                                          .isNotEmpty)
                                        Text(
                                          'Điều kiện: ${k['dieuKienApDung'].toString().trim()}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF92400E),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  dangDung ? 'Đang dùng' : 'Chọn',
                                  style: TextStyle(
                                    color: dangDung
                                        ? Colors.green.shade700
                                        : mauChinh,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      if (!mounted || ma == null) {
        return;
      }
      if (ma == '__MO_KHO__') {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ManHinhMaGiamGia(boLocBanDau: phamViCanLoc),
          ),
        );
        if (mounted) {
          await _chonMaTheoLoai(laVanChuyen: laVanChuyen);
        }
        return;
      }
      if (laVanChuyen) {
        _maCodeVanChuyenCtrl.text = ma;
        await _taiBaoGia(
          codeSanPham: _maSanPhamDaApDung ?? '',
          codeVanChuyen: ma,
          nguonLoi: 'PHI_GIAO_HANG',
        );
      } else {
        _maCodeSanPhamCtrl.text = ma;
        await _taiBaoGia(
          codeSanPham: ma,
          codeVanChuyen: _maVanChuyenDaApDung ?? '',
          nguonLoi: 'SAN_PHAM',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _taiMacDinh() async {
    setState(() {
      _dangTai = true;
      _loi = null;
      _baoGia = null;
    });

    try {
      final maCuaHangValue = widget.gioHang['maCuaHang'];
      if (maCuaHangValue is! num || maCuaHangValue <= 0) {
        throw const DatHangApiException(
          'Không xác định được cửa hàng trong giỏ hàng.',
        );
      }

      final dsDiaChi = await _api.layDiaChi();
      final cauHinh = await _api.layCauHinhThanhToan(maCuaHangValue.toInt());

      if (!mounted) {
        return;
      }

      final diaChiMacDinh = dsDiaChi.isEmpty
          ? null
          : dsDiaChi.firstWhere(
            (d) => d['macDinh'] == true,
        orElse: () => dsDiaChi.first,
      );

      final cacMaDuocBat = [
        if (cauHinh['choPhepCOD'] == true) 'COD',
        if (cauHinh['choPhepMoMo'] == true) 'MOMO',
        if (cauHinh['choPhepZaloPay'] == true) 'ZALOPAY',
        if (cauHinh['choPhepVNPay'] == true) 'VNPAY',
      ];

      setState(() {
        _diaChi = diaChiMacDinh;
        _cauHinhThanhToan = cauHinh;
        if (!cacMaDuocBat.contains(_phuongThucThanhToan)) {
          _phuongThucThanhToan = cacMaDuocBat.isEmpty ? '' : cacMaDuocBat.first;
        }
        _dangTai = false;
      });
      await _taiBaoGia(
        codeSanPham: _maSanPhamDaApDung ?? '',
        codeVanChuyen: _maVanChuyenDaApDung ?? '',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  Future<void> _chonDiaChi() async {
    FocusScope.of(context).unfocus();
    final value = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ManHinhDiaChi(chonDeDatHang: true),
      ),
    );

    if (!mounted) {
      return;
    }

    if (value is Map) {
      setState(() {
        _diaChi = Map<String, dynamic>.from(value);
      });
      await _taiBaoGia(
        codeSanPham: _maSanPhamDaApDung ?? '',
        codeVanChuyen: _maVanChuyenDaApDung ?? '',
      );
    } else if (_diaChi == null) {
      await _taiMacDinh();
    }
  }

  Future<void> _datHang() async {
    if (_dangDat ||
        _dangBaoGia ||
        _baoGia == null ||
        _ngoaiPhamViGiaoHang ||
        _diaChi == null ||
        _phuongThucThanhToan != 'COD') {
      return;
    }

    setState(() {
      _dangDat = true;
    });

    try {
      final result = await _api.datHang(
        maGioHang: (widget.gioHang['maGioHang'] as num).toInt(),
        maDiaChi: (_diaChi!['maDiaChi'] as num).toInt(),
        ghiChu: _ghiChu.text.trim(),
        maCodeSanPham: _maSanPhamDaApDung,
        maCodeVanChuyen: _maVanChuyenDaApDung,
        tongThanhToanDuKien: _baoGia!['tongThanhToan'] as num,
        phuongThucThanhToan: _phuongThucThanhToan,
      );

      if (!mounted) {
        return;
      }

      final maDonHienThi =
      (result['maDonHienThi']?.toString().trim().isNotEmpty == true)
          ? result['maDonHienThi'].toString().trim()
          : '#${result['maDonHang']}';
      final soPhutDat =
          (result['soPhutGiaoDuKien'] as num?)?.toInt() ?? _soPhutGiaoDuKien;
      final gioDatDuKien =
          _dinhDangGioDuKien(result['thoiGianGiaoDuKien']) ?? _gioGiaoDuKien;
      final dongEta = soPhutDat != null
          ? '\nGiao dự kiến: ~$soPhutDat phút${gioDatDuKien != null ? ' (trước $gioDatDuKien)' : ''}'
          : '';

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  color: Color(0xFFE7F8EF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: Color(0xFF199B58),
                  size: 44,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Đặt hàng thành công!',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Đơn hàng $maDonHienThi đã được gửi tới quán.$dongEta\nTổng thanh toán: ${giaTienVietNam(result['tongThanhToan'] ?? _tongThanhToan)}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54, height: 1.45),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _mauCam,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Hoàn tất',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
        await _taiBaoGia(
          codeSanPham: _maSanPhamDaApDung ?? '',
          codeVanChuyen: _maVanChuyenDaApDung ?? '',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _dangDat = false;
        });
      }
    }
  }

  num get _tongTienMon =>
      num.tryParse(
        '${_baoGia?['tongTienMon'] ?? widget.gioHang['tongTien']}',
      ) ??
          0;
  num get _phiGiaoHang => _baoGia?['phiGiaoHang'] as num? ?? 0;
  num get _tienGiamSanPham => _baoGia?['tienGiamSanPham'] as num? ?? 0;
  num get _tienGiamVanChuyen => _baoGia?['tienGiamVanChuyen'] as num? ?? 0;
  num get _tienGiamGia =>
      _baoGia?['tienGiamGia'] as num? ??
          (_tienGiamSanPham + _tienGiamVanChuyen);
  num get _tongThanhToan => _baoGia?['tongThanhToan'] as num? ?? 0;

  double get _banKinhToiDaKm =>
      (_baoGia?['banKinhGiaoHangToiDaKm'] as num?)?.toDouble() ?? 10.0;

  bool get _ngoaiPhamViGiaoHang {
    if (_baoGia == null) {
      return false;
    }
    if (_baoGia!['coTheGiaoHang'] == false) {
      return true;
    }
    final km = _baoGia!['khoangCachKm'];
    return km is num && km.toDouble() > _banKinhToiDaKm;
  }

  String _dinhDangKm(num km, {required bool vuotPhamVi}) {
    final value = km.toDouble();
    if (vuotPhamVi && value < _banKinhToiDaKm + 0.01) {
      return (_banKinhToiDaKm + 0.01).toStringAsFixed(2);
    }
    if (vuotPhamVi && value < _banKinhToiDaKm + 0.1) {
      return value.toStringAsFixed(2);
    }
    return value.toStringAsFixed(1);
  }

  int? get _soPhutGiaoDuKien =>
      (_baoGia?['soPhutGiaoDuKien'] as num?)?.toInt();

  String? _dinhDangGioDuKien(dynamic raw) {
    final dt = DateTime.tryParse(raw?.toString() ?? '');
    if (dt == null) {
      return null;
    }
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String? get _gioGiaoDuKien =>
      _dinhDangGioDuKien(_baoGia?['thoiGianGiaoDuKien']);

  String? get _thongBaoPhamVi {
    if (!_ngoaiPhamViGiaoHang) {
      return null;
    }
    final tuApi = _baoGia?['thongBaoPhamVi']?.toString().trim();
    if (tuApi != null && tuApi.isNotEmpty) {
      return tuApi;
    }
    final km = _baoGia?['khoangCachKm'];
    if (km is num) {
      return 'Cách quán ${_dinhDangKm(km, vuotPhamVi: true)} km, ngoài phạm vi ${_banKinhToiDaKm.toStringAsFixed(0)} km — không nhận ship hàng.';
    }
    return 'Ngoài phạm vi ${_banKinhToiDaKm.toStringAsFixed(0)} km — không nhận ship hàng.';
  }

  String? get _thongBaoPhiNgan {
    if (_baoGia == null) {
      return null;
    }
    if (_ngoaiPhamViGiaoHang) {
      return _thongBaoPhamVi;
    }
    final tuApi = _baoGia!['thongBaoPhi']?.toString().trim();
    if (tuApi != null && tuApi.isNotEmpty) {
      return tuApi;
    }
    return 'Phí ước tính · Nhận ship trong ${_banKinhToiDaKm.toStringAsFixed(0)} km.';
  }

  @override
  Widget build(BuildContext context) {
    final chiTiet = (widget.gioHang['chiTiet'] as List? ?? [])
        .where((e) => e is Map)
        .toList();
    final tongSoMon = chiTiet.fold<int>(
      0,
          (s, m) => s + ((m['soLuong'] as num?)?.toInt() ?? 0),
    );

    return Scaffold(
      backgroundColor: _mauNen,
      appBar: AppBar(
        title: const Text('Xác nhận đơn hàng'),
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator(color: _mauCam))
          : _loi != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loi!, textAlign: TextAlign.center),
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _mauCam),
                onPressed: _taiMacDinh,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      )
          : ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          _theDiaChi(),
          const SizedBox(height: 12),
          _theMonDat(chiTiet, tongSoMon),
          const SizedBox(height: 12),
          _theKhuyenMai(),
          const SizedBox(height: 12),
          _chonThanhToan(),
          const SizedBox(height: 12),
          _theGhiChu(),
          const SizedBox(height: 12),
          _chiTietThanhToan(tongSoMon),
        ],
      ),
      bottomNavigationBar: _dangTai || _loi != null
          ? null
          : Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: FoodGoTheme.border.withValues(alpha: 0.7)),
          ),
          boxShadow: FoodGoTheme.navShadow,
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tổng thanh toán',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                    Text(
                      _baoGia == null
                          ? 'Đang tính...'
                          : _ngoaiPhamViGiaoHang
                          ? 'Không nhận ship'
                          : giaTienVietNam(_tongThanhToan),
                      style: TextStyle(
                        fontSize: _ngoaiPhamViGiaoHang ? 16 : 21,
                        fontWeight: FontWeight.w800,
                        color: _ngoaiPhamViGiaoHang
                            ? Colors.red.shade700
                            : _mauCam,
                      ),
                    ),
                    if (_ngoaiPhamViGiaoHang)
                      Text(
                        'Tối đa ${_banKinhToiDaKm.toStringAsFixed(0)} km',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (_tienGiamGia > 0)
                      Text(
                        'Tiết kiệm ${giaTienVietNam(_tienGiamGia)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 168,
                child: FoodGoGradientButton(
                  label: _ngoaiPhamViGiaoHang
                      ? 'Không nhận ship'
                      : 'Đặt đơn ngay',
                  loading: _dangDat,
                  height: 50,
                  radius: 14,
                  onPressed:
                      _dangDat ||
                          _diaChi == null ||
                          _dangBaoGia ||
                          _baoGia == null ||
                          _ngoaiPhamViGiaoHang ||
                          _phuongThucThanhToan != 'COD'
                      ? null
                      : _datHang,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  BoxDecoration _khungThe() => FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg);

  Widget _theDiaChi() {
    final km = _baoGia?['khoangCachKm'];
    return Container(
      decoration: _khungThe(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4.5, decoration: const BoxDecoration(gradient: FoodGoTheme.brandGradient)),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _mauCamNhat,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.location_on,
                        color: _mauCam,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Địa chỉ giao hàng',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _dangDat || _dangBaoGia ? null : _chonDiaChi,
                      style: TextButton.styleFrom(
                        foregroundColor: _mauCam,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        _diaChi == null ? 'Thêm địa chỉ' : 'Thay đổi',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_diaChi == null)
                  const Text(
                    'Chưa có địa chỉ giao hàng. Vui lòng thêm địa chỉ để tính phí giao.',
                    style: TextStyle(color: Colors.red),
                  )
                else ...[
                  Text(
                    '${_diaChi!['tenNguoiNhan'] ?? ''}  ·  ${_diaChi!['soDienThoaiNhan'] ?? ''}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_diaChi!['diaChiChiTiet'] ?? ''}',
                    style: const TextStyle(
                      color: Colors.black87,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _ngoaiPhamViGiaoHang
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFF3FBF8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _ngoaiPhamViGiaoHang
                          ? const Color(0xFFFECACA)
                          : const Color(0xFFC5EBDC),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _ngoaiPhamViGiaoHang
                            ? Icons.error_outline_rounded
                            : Icons.delivery_dining,
                        color: _ngoaiPhamViGiaoHang
                            ? Colors.red.shade700
                            : const Color(0xFF159A6E),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _ngoaiPhamViGiaoHang
                                  ? 'Không nhận ship (tối đa ${_banKinhToiDaKm.toStringAsFixed(0)} km)'
                                  : _soPhutGiaoDuKien != null
                                  ? 'Dự kiến ~$_soPhutGiaoDuKien phút${_gioGiaoDuKien != null ? ' · Trước $_gioGiaoDuKien' : ''}'
                                  : 'Giao tiêu chuẩn · Tối đa ${_banKinhToiDaKm.toStringAsFixed(0)} km',
                              style: TextStyle(
                                color: _ngoaiPhamViGiaoHang
                                    ? Colors.red.shade700
                                    : const Color(0xFF106B4D),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            if (!_ngoaiPhamViGiaoHang &&
                                _soPhutGiaoDuKien != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  _baoGia?['laDuongDiThucTe'] == true
                                      ? 'Đo theo đường đi thực tế · Quá giờ chưa lấy món đơn tự hủy'
                                      : 'Ước tính theo tọa độ · Quá giờ chưa lấy món đơn tự hủy',
                                  style: const TextStyle(
                                    color: Color(0xFF159A6E),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (km is num) ...[
                        const SizedBox(width: 8),
                        Text(
                          '~${_dinhDangKm(km, vuotPhamVi: _ngoaiPhamViGiaoHang)} km',
                          style: TextStyle(
                            color: _ngoaiPhamViGiaoHang
                                ? Colors.red.shade700
                                : const Color(0xFF159A6E),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_ngoaiPhamViGiaoHang && _thongBaoPhamVi != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _thongBaoPhamVi!,
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  if (km == null) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: _dangDat || _dangBaoGia ? null : _chonDiaChi,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.my_location_rounded, size: 16),
                      label: const Text('Chọn / cập nhật tọa độ địa chỉ'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _theMonDat(List chiTiet, int tongSoMon) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront, color: _mauCam, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.gioHang['tenCuaHang']?.toString() ?? 'Cửa hàng',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$tongSoMon phần',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: Color(0xFFEEEEEE)),
          ...chiTiet.map((m) {
            final anh = m['hinhAnh']?.toString() ?? '';
            final uri = Uri.tryParse(anh);
            final coAnh =
                uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
            final tuyChon = moTaTuyChon(m);
            final ghiChu = m['ghiChu']?.toString().trim() ?? '';
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 54,
                      height: 54,
                      color: _mauCamNhat,
                      child: coAnh
                          ? Image.network(
                        anh,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                        const Icon(Icons.fastfood, color: _mauCam),
                      )
                          : const Icon(Icons.fastfood, color: _mauCam),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              margin: const EdgeInsets.only(right: 6, top: 1),
                              decoration: BoxDecoration(
                                color: _mauCamNhat,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${m['soLuong']}×',
                                style: const TextStyle(
                                  color: _mauCam,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                m['tenMonAn']?.toString() ?? 'Món ăn',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (tuyChon.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              tuyChon,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.black54,
                              ),
                            ),
                          ),
                        if (ghiChu.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Ghi chú: $ghiChu',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black45,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    giaTienVietNam(m['thanhTien']),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _theKhuyenMai() => Container(
    padding: const EdgeInsets.all(15),
    decoration: _khungThe(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _mauCamNhat,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.confirmation_number_rounded,
                color: _mauCam,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ưu đãi & Mã giảm giá',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: _chuDam,
                    ),
                  ),
                  Text(
                    'Chọn từ mã đã lưu, hoặc nhập trực tiếp mã mà không cần lưu',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // -----------------------------------------------------------------
        // 1. MÃ GIẢM TIỀN HÀNG (TỐI ĐA 1 MÃ)
        // -----------------------------------------------------------------
        _khungNhapMotLoaiMa(
          laVanChuyen: false,
          tieuDe: '1. Mã giảm tiền hàng',
          hint: 'Nhập mã giảm tiền món...',
          mauChinh: _mauCam,
          icon: Icons.local_offer_rounded,
          controller: _maCodeSanPhamCtrl,
          maDaApDung: _maSanPhamDaApDung,
          tienGiamCuaLoai: _tienGiamSanPham,
          loiCuaLoai: _loiMaSanPham,
          onChanged: () {
            if (_maSanPhamDaApDung != null || _loiMaSanPham != null) {
              setState(() {
                _maSanPhamDaApDung = null;
                _loiMaSanPham = null;
              });
              _taiBaoGia(
                codeSanPham: '',
                codeVanChuyen: _maVanChuyenDaApDung ?? '',
              );
            }
          },
          onApDung: () => _taiBaoGia(
            codeSanPham: _maCodeSanPhamCtrl.text.trim(),
            codeVanChuyen: _maVanChuyenDaApDung ?? '',
            nguonLoi: 'SAN_PHAM',
          ),
          onXoaMa: () {
            _maCodeSanPhamCtrl.clear();
            setState(() {
              _maSanPhamDaApDung = null;
              _loiMaSanPham = null;
            });
            _taiBaoGia(
              codeSanPham: '',
              codeVanChuyen: _maVanChuyenDaApDung ?? '',
            );
          },
        ),

        const SizedBox(height: 12),

        // -----------------------------------------------------------------
        // 2. MÃ GIẢM VẬN CHUYỂN (TỐI ĐA 1 MÃ)
        // -----------------------------------------------------------------
        _khungNhapMotLoaiMa(
          laVanChuyen: true,
          tieuDe: '2. Mã giảm vận chuyển',
          hint: 'Nhập mã Freeship / giảm ship...',
          mauChinh: _mauXanhShip,
          icon: Icons.local_shipping_rounded,
          controller: _maCodeVanChuyenCtrl,
          maDaApDung: _maVanChuyenDaApDung,
          tienGiamCuaLoai: _tienGiamVanChuyen,
          loiCuaLoai: _loiMaVanChuyen,
          onChanged: () {
            if (_maVanChuyenDaApDung != null || _loiMaVanChuyen != null) {
              setState(() {
                _maVanChuyenDaApDung = null;
                _loiMaVanChuyen = null;
              });
              _taiBaoGia(
                codeSanPham: _maSanPhamDaApDung ?? '',
                codeVanChuyen: '',
              );
            }
          },
          onApDung: () => _taiBaoGia(
            codeSanPham: _maSanPhamDaApDung ?? '',
            codeVanChuyen: _maCodeVanChuyenCtrl.text.trim(),
            nguonLoi: 'PHI_GIAO_HANG',
          ),
          onXoaMa: () {
            _maCodeVanChuyenCtrl.clear();
            setState(() {
              _maVanChuyenDaApDung = null;
              _loiMaVanChuyen = null;
            });
            _taiBaoGia(
              codeSanPham: _maSanPhamDaApDung ?? '',
              codeVanChuyen: '',
            );
          },
        ),

        if (_dangBaoGia) ...[
          const SizedBox(height: 10),
          const LinearProgressIndicator(
            color: _mauCam,
            backgroundColor: _mauCamNhat,
          ),
        ],
      ],
    ),
  );

  Widget _khungNhapMotLoaiMa({
    required bool laVanChuyen,
    required String tieuDe,
    required String hint,
    required Color mauChinh,
    required IconData icon,
    required TextEditingController controller,
    required String? maDaApDung,
    required num tienGiamCuaLoai,
    required String? loiCuaLoai,
    required VoidCallback onChanged,
    required VoidCallback onApDung,
    required VoidCallback onXoaMa,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mauChinh.withValues(alpha: 0.045),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: maDaApDung != null
              ? mauChinh.withValues(alpha: 0.45)
              : mauChinh.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: mauChinh),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tieuDe,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: mauChinh,
                  ),
                ),
              ),
              TextButton(
                onPressed: _dangDat || _dangBaoGia || _ngoaiPhamViGiaoHang
                    ? null
                    : () => _chonMaTheoLoai(laVanChuyen: laVanChuyen),
                style: TextButton.styleFrom(
                  foregroundColor: mauChinh,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text(
                  'Mã đã lưu ›',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !_dangDat && !_dangBaoGia && !_ngoaiPhamViGiaoHang,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(
                      fontWeight: FontWeight.w400,
                      fontSize: 13,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide(color: mauChinh, width: 1.4),
                    ),
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _dangDat || _dangBaoGia || _ngoaiPhamViGiaoHang
                    ? null
                    : onApDung,
                style: FilledButton.styleFrom(
                  backgroundColor: mauChinh,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: const Text(
                  'Áp dụng',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ],
          ),
          if (maDaApDung != null &&
              _baoGia != null &&
              !_ngoaiPhamViGiaoHang) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE7F8EF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF199B58),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Đã áp dụng $maDaApDung (-${giaTienVietNam(tienGiamCuaLoai)})',
                      style: const TextStyle(
                        color: Color(0xFF127A44),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _dangDat || _dangBaoGia || _ngoaiPhamViGiaoHang
                        ? null
                        : onXoaMa,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: Color(0xFF127A44),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (loiCuaLoai != null) ...[
            const SizedBox(height: 6),
            Text(
              loiCuaLoai,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chonThanhToan() {
    final items = [
      if (_cauHinhThanhToan['choPhepCOD'] == true)
        const _ThanhToanUi(
          ma: 'COD',
          ten: 'Tiền mặt (COD)',
          phuDe: 'Thanh toán trực tiếp khi nhận món',
          icon: Icons.payments_outlined,
          mau: Color(0xFF199B58),
          hoTro: true,
        ),
      if (_cauHinhThanhToan['choPhepMoMo'] == true)
        const _ThanhToanUi(
          ma: 'MOMO',
          ten: 'Ví MoMo',
          phuDe: 'Thanh toán điện tử (đang phát triển)',
          icon: Icons.account_balance_wallet_outlined,
          mau: Color(0xFFA50064),
          hoTro: false,
        ),
      if (_cauHinhThanhToan['choPhepZaloPay'] == true)
        const _ThanhToanUi(
          ma: 'ZALOPAY',
          ten: 'ZaloPay',
          phuDe: 'Thanh toán điện tử (đang phát triển)',
          icon: Icons.account_balance_wallet_outlined,
          mau: Color(0xFF0068FF),
          hoTro: false,
        ),
      if (_cauHinhThanhToan['choPhepVNPay'] == true)
        const _ThanhToanUi(
          ma: 'VNPAY',
          ten: 'VNPay',
          phuDe: 'Cổng thanh toán (đang phát triển)',
          icon: Icons.credit_card_outlined,
          mau: Color(0xFF005BAA),
          hoTro: false,
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.wallet_outlined, color: _mauCam),
              SizedBox(width: 8),
              Text(
                'Phương thức thanh toán',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map((item) {
            final dangChon = _phuongThucThanhToan == item.ma;
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _dangDat || _dangBaoGia
                  ? null
                  : () {
                if (!item.hoTro) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Thanh toán online đang hoàn thiện. Vui lòng chọn Tiền mặt (COD).',
                      ),
                    ),
                  );
                  return;
                }
                setState(() => _phuongThucThanhToan = item.ma);
                _taiBaoGia(
                  codeSanPham: _maSanPhamDaApDung ?? '',
                  codeVanChuyen: _maVanChuyenDaApDung ?? '',
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: dangChon ? _mauCamNhat : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: dangChon ? _mauCam : const Color(0xFFE6E6EA),
                    width: dangChon ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: item.mau.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(item.icon, color: item.mau, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.ten,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            item.phuDe,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!item.hoTro)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Sắp mở',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      Icon(
                        dangChon
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: dangChon ? _mauCam : Colors.black38,
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _theGhiChu() => Container(
    padding: const EdgeInsets.all(15),
    decoration: _khungThe(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.edit_note, color: _mauCam),
            SizedBox(width: 8),
            Text(
              'Ghi chú đơn hàng',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _ghiChu,
          maxLines: 2,
          maxLength: 500,
          decoration: InputDecoration(
            filled: true,
            fillColor: _mauNen,
            counterText: '',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            hintText: 'Ví dụ: Không lấy hành, giao tới cổng phụ...',
          ),
        ),
      ],
    ),
  );

  Widget _chiTietThanhToan(int tongSoMon) {
    final thongBaoPhi = _thongBaoPhiNgan;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chi tiết thanh toán',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          _dongGia('Tổng tiền món ($tongSoMon phần)', giaTienVietNam(_tongTienMon)),
          _dongGia(
            'Phí giao hàng',
            _ngoaiPhamViGiaoHang
                ? 'Không nhận ship'
                : giaTienVietNam(_phiGiaoHang),
            mauGia: _ngoaiPhamViGiaoHang ? Colors.red.shade700 : null,
          ),
          if (thongBaoPhi != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                thongBaoPhi,
                style: TextStyle(
                  fontSize: 12,
                  color: _ngoaiPhamViGiaoHang
                      ? Colors.red.shade700
                      : Colors.black45,
                ),
              ),
            ),
          _dongGia(
            'Giảm tiền hàng${!_ngoaiPhamViGiaoHang && _maSanPhamDaApDung != null ? ' ($_maSanPhamDaApDung)' : ''}',
            _tienGiamSanPham > 0
                ? '- ${giaTienVietNam(_tienGiamSanPham)}'
                : '0đ',
            mauGia: _tienGiamSanPham > 0
                ? Colors.green.shade700
                : Colors.black54,
          ),
          _dongGia(
            'Giảm phí vận chuyển${!_ngoaiPhamViGiaoHang && _maVanChuyenDaApDung != null ? ' ($_maVanChuyenDaApDung)' : ''}',
            _tienGiamVanChuyen > 0
                ? '- ${giaTienVietNam(_tienGiamVanChuyen)}'
                : '0đ',
            mauGia: _tienGiamVanChuyen > 0
                ? Colors.green.shade700
                : Colors.black54,
          ),
          if (_baoGia == null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _loiChungBaoGia ?? 'Nhấn "Áp dụng" để cập nhật báo giá mới nhất.',
                style: const TextStyle(color: Colors.red, fontSize: 12.5),
              ),
            ),
          const Divider(height: 22, color: Color(0xFFEEEEEE)),
          _dongGia(
            'Tổng thanh toán',
            _ngoaiPhamViGiaoHang
                ? 'Không khả dụng'
                : giaTienVietNam(_tongThanhToan),
            dam: true,
            mauGia: _ngoaiPhamViGiaoHang ? Colors.red.shade700 : _mauCam,
          ),
        ],
      ),
    );
  }

  Widget _dongGia(
      String ten,
      String gia, {
        bool dam = false,
        Color? mauGia,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              ten,
              style: TextStyle(
                fontSize: dam ? 16 : 14.5,
                fontWeight: dam ? FontWeight.w800 : FontWeight.w400,
                color: dam ? Colors.black87 : Colors.black54,
              ),
            ),
          ),
          Text(
            gia,
            style: TextStyle(
              fontSize: dam ? 18 : 14.5,
              fontWeight: dam ? FontWeight.w800 : FontWeight.w600,
              color: mauGia ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThanhToanUi {
  final String ma;
  final String ten;
  final String phuDe;
  final IconData icon;
  final Color mau;
  final bool hoTro;

  const _ThanhToanUi({
    required this.ma,
    required this.ten,
    required this.phuDe,
    required this.icon,
    required this.mau,
    required this.hoTro,
  });
}
