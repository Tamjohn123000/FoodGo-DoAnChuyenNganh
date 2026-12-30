import 'dart:async';
import 'dart:typed_data';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ho_so_ca_nhan_api_service.dart';
import '../services/shipper_api_service.dart';
import '../widgets/anh_dai_dien_chung.dart';
import '../widgets/hop_thoai_ly_do_huy.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import 'man_hinh_bao_cao.dart';
import 'man_hinh_bao_mat_tai_khoan.dart';
import 'man_hinh_danh_gia.dart';
import 'man_hinh_tin_nhan.dart';

class ManHinhShipper extends StatefulWidget {
  final String tenNguoiDung;
  final VoidCallback onDangXuat;
  final bool dangDangXuat;

  const ManHinhShipper({
    super.key,
    required this.tenNguoiDung,
    required this.onDangXuat,
    this.dangDangXuat = false,
  });

  @override
  State<ManHinhShipper> createState() => _ManHinhShipperState();
}

class _ManHinhShipperState extends State<ManHinhShipper> {
  static const Color _orange = Color(0xFFFF5A2C);
  static const Color _orangeLight = Color(0xFFFFF1EC);
  static const Color _bg = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final ShipperApiService _api = ShipperApiService();
  final _tinNhanKey = GlobalKey<ManHinhDanhSachTinNhanState>();

  Timer? _countdownTimer;
  Timer? _pollTimer;

  int _tab = 0;
  int _requestId = 0;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  List<Map<String, dynamic>> _deXuatUuTien = [];
  List<Map<String, dynamic>> _nhomGhep = [];
  List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic> _thongTinShipper = {};
  String? _anhDaiDienShipper;

  // Trạng thái thống kê doanh thu (Tab 2)
  String _cheDoThongKe = 'ngay'; // 'ngay' | 'thang'
  DateTime _ngayThongKe = DateTime.now();
  int _thangThongKe = DateTime.now().month;
  int _namThongKe = DateTime.now().year;
  Map<String, dynamic> _thongKe = {};

  bool _dangTrucTuyen = true;
  double? _viDoGps;
  double? _kinhDoGps;
  bool _dangLayGps = false;

  @override
  void initState() {
    super.initState();
    _taiHoSoShipper();
    _reload();
    _batBoDem();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _taiHoSoShipper() async {
    try {
      final hs = await HoSoCaNhanApiService().layHoSo();
      if (!mounted) return;
      setState(() {
        _anhDaiDienShipper = hs['anhDaiDien']?.toString().trim();
      });
    } catch (_) {}
  }

  Future<void> _doiAnhDaiDienShipper() async {
    final urlMoi = await moHopThoaiDoiAnhDaiDien(
      context,
      tieuDe: 'Ảnh đại diện Shipper',
      anhHienTai: _anhDaiDienShipper,
      moTa: 'Khách hàng, chủ quán và admin sẽ thấy ảnh đại diện này của bạn.',
    );
    if (urlMoi == null || !mounted) return;
    setState(() => _anhDaiDienShipper = urlMoi);
    _message('Đã cập nhật ảnh đại diện thành công.');
  }

  void _batBoDem() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _tab != 0 || _deXuatUuTien.isEmpty) {
        return;
      }
      var canTaiLai = false;
      setState(() {
        for (final dx in _deXuatUuTien) {
          final conLai = (dx['giayConLai'] as num?)?.toInt() ?? 0;
          if (conLai > 1) {
            dx['giayConLai'] = conLai - 1;
          } else {
            dx['giayConLai'] = 0;
            canTaiLai = true;
          }
        }
      });
      if (canTaiLai && !_loading && !_submitting) {
        _reload(silent: true);
      }
    });

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _tab == 0 && _dangTrucTuyen && !_loading && !_submitting) {
        _reload(silent: true);
      }
    });
  }

  String _formatDateParam(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatGioPhut(dynamic raw) {
    final s = raw?.toString() ?? '';
    final dt = DateTime.tryParse(s);
    if (dt == null) return '—';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$hh:$mi · $dd/$mm';
  }

  Future<void> _reload({bool silent = false}) async {
    if (_tab == 3) {
      await _tinNhanKey.currentState?.taiLai();
      return;
    }
    final id = ++_requestId;
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      if (_tab == 0 && _viDoGps == null && _kinhDoGps == null && !silent) {
        await _capNhatViTriGps();
      }
      if (!mounted || id != _requestId) {
        return;
      }

      if (_tab == 0) {
        final goiY = await _api.donGoiY(viDo: _viDoGps, kinhDo: _kinhDoGps);
        if (!mounted || id != _requestId) {
          return;
        }
        final dsDeXuat = (goiY['deXuatUuTien'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final dsDon = (goiY['goiYDon'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final dsNhom = (goiY['nhomGhep'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final info = goiY['thongTinShipper'] is Map
            ? Map<String, dynamic>.from(goiY['thongTinShipper'] as Map)
            : <String, dynamic>{};

        setState(() {
          _deXuatUuTien = dsDeXuat;
          _orders = dsDon;
          _nhomGhep = dsNhom;
          _thongTinShipper = info;
          if (info['dangTrucTuyen'] is bool) {
            _dangTrucTuyen = info['dangTrucTuyen'] as bool;
          }
          _loading = false;
          _error = null;
        });
      } else if (_tab == 2) {
        final tk = await _api.thongKe(
          cheDo: _cheDoThongKe,
          ngay: _formatDateParam(_ngayThongKe),
          thang: _thangThongKe,
          nam: _namThongKe,
        );
        if (!mounted || id != _requestId) {
          return;
        }
        setState(() {
          _thongKe = tk;
          _loading = false;
          _error = null;
        });
      } else {
        final data = switch (_tab) {
          1 => await _api.donCuaToi(),
          _ => await _api.lichSu(),
        };
        if (!mounted || id != _requestId) {
          return;
        }
        setState(() {
          _orders = data;
          _nhomGhep = [];
          _deXuatUuTien = [];
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted || id != _requestId) {
        return;
      }
      if (!silent) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _changeTab(int index) {
    if (_tab == index) {
      return;
    }
    setState(() {
      _tab = index;
      if (index != 3 && index != 2) {
        _orders = [];
      }
    });
    if (index == 3) {
      _tinNhanKey.currentState?.taiLai();
    } else {
      _reload();
    }
  }

  int _id(Map<String, dynamic> d) => (d['maDonHang'] as num).toInt();
  String _str(dynamic x) => x?.toString() ?? '—';
  String _money(dynamic value) {
    final amount = value is num
        ? value.round()
        : (num.tryParse('$value')?.round() ?? 0);
    final digits = amount.toString();
    final formatted = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    return '$formattedđ';
  }

  String _status(String status) => switch (status) {
    'CHO_SHIPPER' => 'Chờ shipper',
    'DA_NHAN' => 'Đã nhận đơn',
    'DA_LAY_MON' => 'Đã lấy món',
    'DA_GIAO' => 'Đã giao thành công',
    'DANG_GIAO' => 'Đang giao',
    'HOAN_THANH' => 'Hoàn thành',
    _ => status,
  };

  void _message(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _diemBanDo(dynamic viDo, dynamic kinhDo, dynamic diaChi) {
    final lat = viDo is num ? viDo.toDouble() : double.tryParse('$viDo');
    final lng = kinhDo is num ? kinhDo.toDouble() : double.tryParse('$kinhDo');
    if (lat != null && lng != null && (lat != 0 || lng != 0)) {
      return '$lat,$lng';
    }
    return (diaChi?.toString() ?? '').trim();
  }

  Future<void> _moGoogleMaps({
    required String diemDen,
    String? diemDungGiua,
  }) async {
    if (diemDen.isEmpty) {
      _message('Chưa có địa chỉ hoặc tọa độ để chỉ đường.');
      return;
    }
    final params = <String, String>{
      'api': '1',
      'destination': diemDen,
      'travelmode': 'driving',
    };
    if (diemDungGiua != null && diemDungGiua.isNotEmpty) {
      params['waypoints'] = diemDungGiua;
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      _message('Không mở được Google Maps trên thiết bị này.');
    }
  }

  Future<void> _moLoTrinhDaDiem() async {
    // Xây dựng lộ trình tối ưu: các quán chưa lấy món -> các điểm giao khách
    final stops = <String>[];
    final quanDaThem = <String>{};

    for (final d in _orders) {
      if (_str(d['trangThaiGiao']) == 'DA_NHAN') {
        final pt = _diemBanDo(
          d['viDoCuaHang'],
          d['kinhDoCuaHang'],
          d['diaChiCuaHang'],
        );
        if (pt.isNotEmpty && quanDaThem.add(pt)) {
          stops.add(pt);
        }
      }
    }
    for (final d in _orders) {
      final pt = _diemBanDo(d['viDoGiao'], d['kinhDoGiao'], d['diaChiGiao']);
      if (pt.isNotEmpty) {
        stops.add(pt);
      }
    }

    if (stops.isEmpty) {
      _message('Chưa có điểm đến hợp lệ để mở lộ trình.');
      return;
    }
    if (stops.length == 1) {
      await _moGoogleMaps(diemDen: stops.first);
      return;
    }
    final destination = stops.last;
    final waypoints = stops.sublist(0, stops.length - 1).join('|');
    await _moGoogleMaps(diemDen: destination, diemDungGiua: waypoints);
  }

  Future<bool> _confirm(
    String title,
    String detail, {
    bool nguyHiem = false,
  }) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: nguyHiem
                ? FilledButton.styleFrom(backgroundColor: Colors.red)
                : FilledButton.styleFrom(backgroundColor: _orange),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    return accepted == true;
  }

  Future<void> _doiTrangThaiTrucTuyen(bool value) async {
    if (_submitting) {
      return;
    }
    setState(() {
      _dangTrucTuyen = value;
      _submitting = true;
    });
    try {
      if (value && _viDoGps == null) {
        await _capNhatViTriGps();
      }
      await _api.capNhatViTri(
        viDo: _viDoGps,
        kinhDo: _kinhDoGps,
        dangTrucTuyen: value,
      );
      if (!mounted) {
        return;
      }
      _message(
        value
            ? 'Đã bật trực tuyến. Hệ thống sẽ ưu tiên đẩy đơn gần bạn.'
            : 'Đã chuyển sang ngoại tuyến. Tạm dừng nhận đề xuất đơn mới.',
      );
      await _reload();
    } catch (e) {
      if (mounted) {
        setState(() => _dangTrucTuyen = !value);
        _message(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _xuLyDeXuat(Map<String, dynamic> dx, bool chapNhan) async {
    if (_submitting) {
      return;
    }
    final maDeXuat = (dx['maDeXuat'] as num?)?.toInt();
    final maDon = (dx['maDonHang'] as num?)?.toInt() ?? 0;
    if (maDeXuat == null) {
      return;
    }

    if (!chapNhan) {
      final ok = await _confirm(
        'Từ chối đơn #$maDon?',
        'Đơn sẽ được chuyển ngay cho tài xế đứng ưu tiên kế tiếp. Từ chối nhiều lần sẽ làm giảm điểm uy tín.',
        nguyHiem: true,
      );
      if (!ok || !mounted) {
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      if (chapNhan) {
        await _api.nhanDeXuat(maDeXuat);
        if (mounted) {
          _message('Đã nhận đơn ưu tiên #$maDon thành công!');
        }
      } else {
        await _api.tuChoiDeXuat(maDeXuat);
        if (mounted) {
          _message('Đã từ chối đơn #$maDon và chuyển sang tài xế tiếp theo.');
        }
      }
      if (mounted) {
        await _reload();
      }
    } catch (e) {
      _message(e.toString());
      if (mounted) {
        await _reload();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _xemAnhToanManHinh(String url, {String tieuDe = 'Ảnh xác nhận giao hàng'}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tieuDe,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(18),
              ),
              child: InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(40),
                    child: Text(
                      'Không tải được ảnh xác nhận.',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _hienPopupHoanThanh(
    Map<String, dynamic> ketQua,
    int id, {
    Uint8List? anhBytes,
  }) async {
    if (!mounted) return;
    final maDon =
        (ketQua['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? ketQua['maDonHienThi'].toString().trim()
        : 'Đơn #$id';
    final tenQuan = ketQua['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final tienShip = ketQua['tienShipNhanDuoc'] ?? ketQua['phiGiaoHang'] ?? 0;
    final doanhThuHomNay = ketQua['doanhThuHomNay'];
    final soDonHomNay = ketQua['soDonHomNay'];
    final anhUrl = ketQua['anhXacNhanGiao']?.toString().trim() ?? '';

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF059669).withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF059669),
                    size: 38,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Giao hàng thành công!',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _chuDam,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$maDon · $tenQuan',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                if (anhBytes != null || anhUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 130,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          anhBytes != null
                              ? Image.memory(anhBytes, fit: BoxFit.cover)
                              : Image.network(anhUrl, fit: BoxFit.cover),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 13,
                                    color: Color(0xFF34D399),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Đã lưu ảnh giao hàng',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF059669).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Tiền ship bạn nhận được',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF047857),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '+${_money(tienShip)}',
                        style: const TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
                if (doanhThuHomNay != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.today_rounded,
                          size: 16,
                          color: _orange,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Hôm nay: ${_money(doanhThuHomNay)} (${soDonHomNay ?? 1} đơn)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: _chuDam,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _changeTab(2);
                        },
                        child: const Text('Xem doanh thu'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Hoàn tất'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _moHopThoaiChupAnhGiaoHang(
    int id, {
    String? maHienThi,
    String? tenNguoiNhan,
    dynamic tongThanhToan,
    String? phuongThucThanhToan,
  }) async {
    if (_submitting) return;

    final nhanDon = (maHienThi != null && maHienThi.trim().isNotEmpty)
        ? maHienThi.trim()
        : '#$id';
    final pttt = (phuongThucThanhToan ?? 'COD').trim().toUpperCase();
    final picker = ImagePicker();

    Uint8List? anhBytes;
    String tenFileAnh = 'giao_hang_$id.jpg';
    String? loiChup;
    bool dangXuLy = false;

    final ketQua = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> chupAnh(ImageSource nguon) async {
            if (dangXuLy) return;
            try {
              setModalState(() => loiChup = null);
              final picked = await picker.pickImage(
                source: nguon,
                imageQuality: 82,
                maxWidth: 1600,
              );
              if (picked == null) return;
              final bytes = await picked.readAsBytes();
              if (bytes.isEmpty) {
                setModalState(() => loiChup = 'Không đọc được dữ liệu ảnh.');
                return;
              }
              if (bytes.length > 7 * 1024 * 1024) {
                setModalState(
                  () => loiChup = 'Ảnh vượt quá 7 MB, vui lòng chụp lại.',
                );
                return;
              }
              setModalState(() {
                anhBytes = bytes;
                tenFileAnh = picked.name.trim().isNotEmpty
                    ? picked.name.trim()
                    : 'giao_hang_$id.jpg';
                loiChup = null;
              });
            } catch (e) {
              setModalState(
                () => loiChup =
                    'Không mở được camera ($e). Hãy cấp quyền Camera cho ứng dụng.',
              );
            }
          }

          Future<void> xacNhanVaGui() async {
            if (dangXuLy) return;
            if (anhBytes == null) {
              setModalState(
                () => loiChup =
                    'Bạn bắt buộc phải chụp 1 ảnh xác nhận trước khi hoàn tất đơn.',
              );
              return;
            }

            setModalState(() {
              dangXuLy = true;
              loiChup = null;
            });

            try {
              final urlAnh = await _api.uploadAnhXacNhan(
                id,
                anhBytes!,
                tenFileAnh,
              );
              final res = await _api.hoanThanh(id, anhXacNhanGiao: urlAnh);
              if (dialogCtx.mounted) {
                Navigator.of(dialogCtx).pop({
                  'ketQua': res,
                  'anhBytes': anhBytes,
                });
              }
            } catch (e) {
              if (dialogCtx.mounted) {
                setModalState(() {
                  dangXuLy = false;
                  loiChup = e.toString().replaceFirst(
                    'ShipperApiException: ',
                    '',
                  );
                });
              }
            }
          }

          return Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 22,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Color(0xFF059669),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Xác nhận giao $nhanDon',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16.5,
                                  color: _chuDam,
                                ),
                              ),
                              const Text(
                                'Bắt buộc chụp 1 ảnh tại điểm giao hàng',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: dangXuLy
                              ? null
                              : () => Navigator.of(dialogCtx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    if (pttt == 'COD' && tongThanhToan != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.payments_outlined,
                              size: 18,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Đơn COD: Thu ${_money(tongThanhToan)}${(tenNguoiNhan != null && tenNguoiNhan.trim().isNotEmpty) ? ' từ $tenNguoiNhan' : ''} trước khi hoàn tất.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Khung chụp / xem trước ảnh xác nhận
                    Container(
                      width: double.infinity,
                      height: 225,
                      decoration: BoxDecoration(
                        color: _bg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: anhBytes != null
                              ? const Color(0xFF059669)
                              : _orange.withValues(alpha: 0.45),
                          width: 1.6,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: anhBytes != null
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(anhBytes!, fit: BoxFit.cover),
                                Positioned(
                                  left: 10,
                                  top: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF059669),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Đã chụp ảnh xác nhận',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.black.withValues(
                                        alpha: 0.72,
                                      ),
                                      foregroundColor: Colors.white,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: dangXuLy
                                        ? null
                                        : () => chupAnh(ImageSource.camera),
                                    icon: const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'Chụp lại',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : InkWell(
                              onTap: dangXuLy
                                  ? null
                                  : () => chupAnh(ImageSource.camera),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: _orangeLight,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.add_a_photo_rounded,
                                        size: 34,
                                        color: _orange,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    const Text(
                                      'Chụp ảnh giao hàng thành công',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                        color: _chuDam,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Chụp túi đồ ăn tại điểm giao hoặc khách nhận hàng',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: _orange,
                                      ),
                                      onPressed: dangXuLy
                                          ? null
                                          : () => chupAnh(ImageSource.camera),
                                      icon: const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Mở camera chụp ảnh',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    ),

                    if (anhBytes == null)
                      Center(
                        child: TextButton.icon(
                          onPressed: dangXuLy
                              ? null
                              : () => chupAnh(ImageSource.gallery),
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            size: 16,
                          ),
                          label: const Text(
                            'Hoặc chọn ảnh từ thư viện',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),

                    if (loiChup != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          loiChup!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: dangXuLy
                                ? null
                                : () => Navigator.of(dialogCtx).pop(),
                            child: const Text('Hủy'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: (dangXuLy || anhBytes == null)
                                ? null
                                : xacNhanVaGui,
                            icon: dangXuLy
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_circle_rounded,
                                    size: 19,
                                  ),
                            label: Text(
                              dangXuLy
                                  ? 'Đang gửi ảnh...'
                                  : 'Xác nhận giao thành công',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (ketQua != null && mounted) {
      await _reload();
      if (mounted) {
        await _hienPopupHoanThanh(
          Map<String, dynamic>.from(ketQua['ketQua'] as Map),
          id,
          anhBytes: ketQua['anhBytes'] as Uint8List?,
        );
      }
    }
  }

  Future<void> _action(
    int id,
    String step, {
    dynamic phiShip,
    String? maHienThi,
    String? tenNguoiNhan,
    dynamic tongThanhToan,
    String? phuongThucThanhToan,
  }) async {
    if (_submitting) {
      return;
    }
    if (step == 'giao') {
      await _moHopThoaiChupAnhGiaoHang(
        id,
        maHienThi: maHienThi,
        tenNguoiNhan: tenNguoiNhan,
        tongThanhToan: tongThanhToan,
        phuongThucThanhToan: phuongThucThanhToan,
      );
      return;
    }

    final nhanDon = (maHienThi != null && maHienThi.trim().isNotEmpty)
        ? maHienThi.trim()
        : '#$id';

    String? lyDoHuyShipper;
    if (step == 'huy') {
      lyDoHuyShipper = await moHopThoaiChonLyDoHuy(
        context,
        tieuDe: 'Hủy nhận đơn $nhanDon',
        moTa:
            'Đơn sẽ được chuyển lại cho tài xế khác và điểm uy tín của bạn có thể bị giảm.',
        goiYLyDo: const [
          'Xe gặp sự cố giữa đường',
          'Quán chuẩn bị món quá lâu',
          'Có việc đột xuất / sự cố cá nhân',
          'Thời tiết xấu không thể di chuyển',
          'Khoảng cách giao thực tế quá xa',
        ],
        nhanNutXacNhan: 'Xác nhận hủy nhận',
      );
      if (lyDoHuyShipper == null || !mounted) {
        return;
      }
    } else {
      final description = switch (step) {
        'nhan' => phiShip != null
            ? 'Bạn muốn nhận đơn $nhanDon?\nTiền ship bạn nhận được: +${_money(phiShip)}.\nSau khi nhận, chỉ bạn mới được xử lý đơn này.'
            : 'Bạn muốn nhận đơn $nhanDon? Sau khi nhận, chỉ bạn mới được xử lý đơn này.',
        _ => 'Xác nhận bạn đã lấy món từ cửa hàng cho đơn $nhanDon?',
      };
      if (!await _confirm('Xác nhận đơn $nhanDon', description) || !mounted) {
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      switch (step) {
        case 'nhan':
          await _api.nhanDon(id);
          break;
        case 'lay':
          await _api.layMon(id);
          break;
        default:
          await _api.huyNhanDon(id, lyDo: lyDoHuyShipper!);
          break;
      }
      if (!mounted) {
        return;
      }
      _message(
        step == 'huy'
            ? 'Đã hủy nhận đơn $nhanDon và chuyển sang tài xế khác.'
            : 'Cập nhật đơn $nhanDon thành công.',
      );
      await _reload();
    } catch (e) {
      _message(e.toString());
      await _reload();
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _details(int id) async {
    if (_submitting) {
      return;
    }
    try {
      final data = await _api.chiTiet(id);
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final items = data['chiTiet'] is List
              ? data['chiTiet'] as List
              : <dynamic>[];
          final state = _str(data['trangThaiGiao']);
          final maCuaHang = (data['maCuaHang'] as num?)?.toInt();
          final maChuCuaHang = (data['maChuCuaHang'] as num?)?.toInt();
          final maKhachHang = (data['maKhachHang'] as num?)?.toInt();
          final diemQuan = _diemBanDo(
            data['viDoCuaHang'],
            data['kinhDoCuaHang'],
            data['diaChiCuaHang'],
          );
          final diemKhach = _diemBanDo(
            data['viDoGiao'],
            data['kinhDoGiao'],
            data['diaChiGiao'],
          );

          return AlertDialog(
            title: Text(
              (data['maDonHienThi']?.toString().trim().isNotEmpty == true)
                  ? 'Đơn ${data['maDonHienThi']}'
                  : 'Đơn hàng #$id',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _detailRow('Trạng thái', _status(state)),
                    if ((data['ghiChuGiao']?.toString() ?? '').isNotEmpty)
                      _detailRow('Phân bổ', _str(data['ghiChuGiao'])),
                    Row(
                      children: [
                        AnhDaiDienChung(
                          url: data['hinhAnhCuaHang'],
                          ten: _str(data['tenCuaHang']),
                          radius: 18,
                          iconMacDinh: Icons.storefront_rounded,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _detailRow('Cửa hàng', _str(data['tenCuaHang'])),
                        ),
                      ],
                    ),
                    _detailRow('Lấy hàng tại', _str(data['diaChiCuaHang'])),
                    _detailRow(
                      'SĐT cửa hàng',
                      _str(data['soDienThoaiCuaHang']),
                    ),
                    const Divider(),
                    Row(
                      children: [
                        AnhDaiDienChung(
                          url: data['anhDaiDienKhachHang'],
                          ten: _str(data['tenNguoiNhan']),
                          radius: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _detailRow('Người nhận', _str(data['tenNguoiNhan'])),
                        ),
                      ],
                    ),
                    _detailRow('Điện thoại', _str(data['soDienThoaiNhan'])),
                    _detailRow('Giao tới', _str(data['diaChiGiao'])),
                    _detailRow('Ghi chú', _str(data['ghiChu'])),
                    const Divider(),
                    const Text(
                      'Bản đồ & Liên hệ',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _moGoogleMaps(diemDen: diemQuan),
                          icon: const Icon(Icons.storefront, size: 18),
                          label: const Text('Tới quán'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _moGoogleMaps(diemDen: diemKhach),
                          icon: const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                          ),
                          label: const Text('Giao khách'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _moGoogleMaps(
                            diemDen: diemKhach,
                            diemDungGiua: diemQuan,
                          ),
                          icon: const Icon(Icons.alt_route, size: 18),
                          label: const Text('Quán → Khách'),
                        ),
                        if (maCuaHang != null && maChuCuaHang != null)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ManHinhPhongChat(
                                    maCuaHang: maCuaHang,
                                    tieuDe: _str(data['tenCuaHang']),
                                    maDoiTac: maChuCuaHang,
                                    maDonHang: id,
                                    anhDoiTac: data['hinhAnhCuaHang']?.toString(),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.chat_bubble_outline,
                              size: 18,
                            ),
                            label: const Text('Nhắn quán'),
                          ),
                        if (maCuaHang != null && maKhachHang != null)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ManHinhPhongChat(
                                    maCuaHang: maCuaHang,
                                    tieuDe:
                                        '${_str(data['tenNguoiNhan'])} (Khách)',
                                    maDoiTac: maKhachHang,
                                    maDonHang: id,
                                    anhDoiTac: data['anhDaiDienKhachHang']?.toString(),
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.person_outline, size: 18),
                            label: const Text('Nhắn khách'),
                          ),
                      ],
                    ),
                    const Divider(),
                    Text(
                      'Món ăn',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 5),
                    ...items.whereType<Map>().map((item) {
                      final tuyChon = moTaTuyChon(item);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          tuyChon.isEmpty
                              ? '${_str(item['tenMonAn'])} × ${_str(item['soLuong'])}'
                              : '${_str(item['tenMonAn'])} × ${_str(item['soLuong'])} ($tuyChon)',
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    _detailRow('Tiền món', _money(data['tongTienMon'])),
                    _detailRow('Phí giao hàng', _money(data['phiGiaoHang'])),
                    _detailRow(
                      'Tổng thanh toán',
                      _money(data['tongThanhToan']),
                    ),
                    _detailRow('Thanh toán', _str(data['phuongThucThanhToan'])),
                    if ((data['anhXacNhanGiao']?.toString().trim() ?? '')
                        .isNotEmpty) ...[
                      const Divider(),
                      const Text(
                        'Ảnh xác nhận giao hàng',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _xemAnhToanManHinh(
                          data['anhXacNhanGiao'].toString().trim(),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: SizedBox(
                            height: 170,
                            width: double.infinity,
                            child: Image.network(
                              data['anhXacNhanGiao'].toString().trim(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: _bg,
                                alignment: Alignment.center,
                                child: const Text(
                                  'Không tải được ảnh xác nhận',
                                  style: TextStyle(color: Colors.black54),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Đóng'),
              ),
              if (state == 'DA_NHAN')
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Future<void>.delayed(const Duration(milliseconds: 250), () {
                      if (mounted) {
                        _action(id, 'huy', maHienThi: data['maDonHienThi']?.toString());
                      }
                    });
                  },
                  child: const Text('Hủy nhận'),
                ),
              if (state == 'DA_NHAN')
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _orange),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Future<void>.delayed(const Duration(milliseconds: 250), () {
                      if (mounted) {
                        _action(id, 'lay', maHienThi: data['maDonHienThi']?.toString());
                      }
                    });
                  },
                  child: const Text('Đã lấy món'),
                ),
              if (state == 'DA_LAY_MON')
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                  ),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Future<void>.delayed(const Duration(milliseconds: 250), () {
                      if (mounted) {
                        _action(
                          id,
                          'giao',
                          maHienThi: data['maDonHienThi']?.toString(),
                          tenNguoiNhan: data['tenNguoiNhan']?.toString(),
                          tongThanhToan: data['tongThanhToan'],
                          phuongThucThanhToan:
                              data['phuongThucThanhToan']?.toString(),
                        );
                      }
                    });
                  },
                  icon: const Icon(Icons.camera_alt_rounded, size: 17),
                  label: const Text('Giao thành công'),
                ),
              if (state == 'DA_GIAO')
                FilledButton.tonal(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ManHinhDanhGiaDon(maDonHang: id, laShipper: true),
                      ),
                    );
                  },
                  child: const Text('Đánh giá quán'),
                ),
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ManHinhBaoCao(
                        maCuaHangMacDinh: maCuaHang,
                        maDonHangMacDinh: id,
                        loaiMacDinh: 'SU_CO_DON',
                        moFormNgay: true,
                      ),
                    ),
                  );
                },
                child: const Text('Báo cáo'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      _message(e.toString());
    }
  }

  Future<void> _capNhatViTriGps({bool hienThongBao = false}) async {
    if (_dangLayGps) {
      return;
    }
    setState(() => _dangLayGps = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (hienThongBao) {
          _message('Vui lòng bật GPS để tính khoảng cách chính xác tới quán.');
        }
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (hienThongBao) {
          _message('Chưa được cấp quyền vị trí GPS.');
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _viDoGps = pos.latitude;
        _kinhDoGps = pos.longitude;
      });
      await _api.capNhatViTri(
        viDo: pos.latitude,
        kinhDo: pos.longitude,
        dangTrucTuyen: _dangTrucTuyen,
      );
      if (hienThongBao && mounted) {
        _message(
          'Đã đồng bộ GPS (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}).',
        );
      }
    } catch (_) {
      // Giữ hoạt động bình thường nếu thiết bị tạm chưa lấy được GPS
    } finally {
      if (mounted) {
        setState(() => _dangLayGps = false);
      }
    }
  }

  Future<void> _nhanNhomDon(Map<String, dynamic> nhom) async {
    if (_submitting) {
      return;
    }
    final maNhom = _str(nhom['maNhom']);
    final loaiNhan = _str(nhom['nhanLoaiGhep']);
    final dsDon = (nhom['donHangs'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final ids = dsDon
        .map((e) => (e['maDonHang'] as num?)?.toInt())
        .whereType<int>()
        .toList();
    if (ids.length < 2) {
      return;
    }

    final ok = await _confirm(
      'Nhận $loaiNhan ($maNhom)?',
      'Bạn sẽ nhận gộp ${ids.length} đơn (${ids.map((x) => '#$x').join(', ')}) theo thứ tự lộ trình đã tối ưu.',
    );
    if (!ok || !mounted) {
      return;
    }

    setState(() => _submitting = true);
    try {
      await _api.nhanNhom(ids);
      if (!mounted) {
        return;
      }
      _message('Đã nhận ghép ${ids.length} đơn! Mở tab Đang giao để xem lộ trình.');
      await _reload();
    } catch (e) {
      _message(e.toString());
      await _reload();
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Widget _theTrangThaiVaUyTin() {
    final uyTinNum = (_thongTinShipper['diemUyTin'] as num?)?.toDouble() ?? 85.0;
    final uyTin = _thongTinShipper['diemUyTin'] ?? 85;
    final xepLoai = _thongTinShipper['xepLoai']?.toString() ?? 'Tốt';
    final tyLeNhan = _thongTinShipper['tyLeNhanDon'] ?? 90;
    final tyLeHuy = _thongTinShipper['tyLeHuyTuChoi'] ?? 0;
    final saoTb = _thongTinShipper['diemSaoTrungBinh'] ?? 4.8;
    final dangGiu = _thongTinShipper['soDonDangGiu'] ?? 0;
    final toiDa = _thongTinShipper['soDonToiDa'] ?? 4;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Gradient Online/Offline Driver Banner
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _dangTrucTuyen
                    ? const [Color(0xFF059669), Color(0xFF047857)]
                    : const [Color(0xFF4B5563), Color(0xFF374151)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _dangTrucTuyen
                        ? Icons.radar_rounded
                        : Icons.power_settings_new_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _dangTrucTuyen
                            ? 'Đang trực tuyến nhận đơn'
                            : 'Đang tạm nghỉ (Ngoại tuyến)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _viDoGps != null
                            ? 'GPS: ${_viDoGps!.toStringAsFixed(4)}, ${_kinhDoGps!.toStringAsFixed(4)}'
                            : 'Bật GPS để ưu tiên nhận đơn gần quán nhất',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  activeThumbColor: Colors.white,
                  activeTrackColor: Colors.white.withValues(alpha: 0.42),
                  value: _dangTrucTuyen,
                  onChanged: _submitting ? null : _doiTrangThaiTrucTuyen,
                ),
              ],
            ),
          ),

          // Reputation Bar & 4 KPI Metrics
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      color: _orange,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Uy tín: $uyTin/100',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _orangeLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        xepLoai,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _orange,
                        ),
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _dangLayGps
                          ? null
                          : () async {
                              await _capNhatViTriGps(hienThongBao: true);
                              if (mounted) {
                                await _reload();
                              }
                            },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _orangeLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _dangLayGps
                                  ? Icons.hourglass_top_rounded
                                  : Icons.my_location_rounded,
                              size: 14,
                              color: _orange,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _dangLayGps ? 'Đang lấy...' : 'GPS',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _orange,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (uyTinNum / 100.0).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: const Color(0xFFFFEFE8),
                    color: uyTinNum >= 80
                        ? const Color(0xFF059669)
                        : (uyTinNum >= 60 ? _orange : Colors.red),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _oChiSo(
                        'Nhận đơn',
                        '$tyLeNhan%',
                        const Color(0xFF059669),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _oChiSo(
                        'Hủy/Từ chối',
                        '$tyLeHuy%',
                        const Color(0xFFDC2626),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _oChiSo(
                        'Đánh giá',
                        '$saoTb ★',
                        const Color(0xFFD97706),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _oChiSo('Đang giữ', '$dangGiu/$toiDa', _orange),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _oChiSo(String nhan, String giaTri, Color mau) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
    decoration: BoxDecoration(
      color: mau.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      children: [
        Text(
          giaTri,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
            color: mau,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          nhan,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            color: Colors.black54,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _theDeXuatUuTien(Map<String, dynamic> dx) {
    final maDon = (dx['maDonHang'] as num?)?.toInt() ?? 0;
    final giay = (dx['giayConLai'] as num?)?.toInt() ?? 0;
    final diem = dx['diemUuTien'];
    final km = dx['khoangCachKm'];
    final lyDo = _str(dx['lyDoUuTien']);
    final sapHet = giay <= 10;
    final maHienThi =
        (dx['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? dx['maDonHienThi'].toString().trim()
        : 'Đơn #$maDon';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF5F0), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: sapHet ? Colors.red : _orange,
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: (sapHet ? Colors.red : _orange).withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _orange,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt_rounded, size: 15, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'ĐƠN ƯU TIÊN ĐẨY RIÊNG',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: sapHet
                      ? Colors.red.shade50
                      : const Color(0xFFFFEFE8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: sapHet ? Colors.red : _orange),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_rounded,
                      size: 14,
                      color: sapHet ? Colors.red : _orange,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${giay}s',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: sapHet ? Colors.red : _orange,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (giay / 45.0).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: Colors.black12,
              color: sapHet ? Colors.red : _orange,
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              AnhDaiDienChung(
                url: dx['hinhAnhCuaHang'],
                ten: _str(dx['tenCuaHang']),
                radius: 17,
                iconMacDinh: Icons.storefront_rounded,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '$maHienThi · ${_str(dx['tenCuaHang'])}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    color: _chuDam,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF059669).withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'Ship +${_money(dx['phiGiaoHang'])}',
                  style: const TextStyle(
                    color: Color(0xFF059669),
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(Icons.storefront_rounded, size: 15, color: _orange),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Lấy tại: ${_str(dx['diaChiCuaHang'])}',
                  style: const TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              'Điểm phân bổ: $diem/100 · $lyDo${km != null ? '' : ' · Phí ship ${_money(dx['phiGiaoHang'])}'}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF047857),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _submitting ? null : () => _xuLyDeXuat(dx, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text(
                    'Từ chối',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : () => _xuLyDeXuat(dx, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: _orange,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_rounded, size: 19),
                  label: Text(
                    'Nhận ngay (+${_money(dx['phiGiaoHang'])})',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _theNhomGhep(Map<String, dynamic> nhom) {
    final loai = _str(nhom['loaiGhep']);
    final nhanLoai = _str(nhom['nhanLoaiGhep']);
    final tenQuan = _str(nhom['tenCuaHang']);
    final soDon = (nhom['soDon'] as num?)?.toInt() ?? 0;
    final tongTien = nhom['tongThanhToan'];
    final tongPhiShip = nhom['tongPhiGiaoHang'];
    final tongKm = nhom['tongQuangDuongKm'];
    final diemTb = nhom['diemUuTienTrungBinh'];
    final dsDon = (nhom['donHangs'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _orange.withValues(alpha: 0.45), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _orangeLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      loai == 'CUNG_QUAN' ? Icons.storefront : Icons.alt_route,
                      size: 15,
                      color: _orange,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      nhanLoai,
                      style: const TextStyle(
                        color: _orange,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (tongKm != null)
                Text(
                  '~$tongKm km',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: Color(0xFF159A6E),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tenQuan,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          if (diemTb != null)
            Text(
              'Điểm phân bổ TB: $diemTb/100 · Tối ưu thứ tự lấy & giao',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          const SizedBox(height: 8),
          ...dsDon.map((d) {
            final maD = (d['maDonHang'] as num?)?.toInt() ?? 0;
            final thuTu = (d['thuTuGiao'] as num?)?.toInt() ?? 1;
            final lyDo = _str(d['lyDoUuTien']);
            return Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(right: 8, top: 1),
                    decoration: const BoxDecoration(
                      color: _orangeLight,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$thuTu',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _orange,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${(d['maDonHienThi']?.toString().trim().isNotEmpty == true) ? d['maDonHienThi'] : 'Đơn #$maD'} · ${_str(d['tenCuaHang'])} · ${_money(d['tongThanhToan'])} ($lyDo)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const Divider(height: 16),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Phí giao gộp: ${_money(tongPhiShip)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF159A6E),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Tổng đơn: ${_money(tongTien)}',
                    style: const TextStyle(
                      color: _orange,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _submitting ? null : () => _nhanNhomDon(nhom),
                style: FilledButton.styleFrom(
                  backgroundColor: _orange,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.layers_outlined, size: 18),
                label: Text('Nhận nhóm ($soDon đơn)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.black54, fontSize: 13),
        ),
        Text(value, style: const TextStyle(fontSize: 15)),
      ],
    ),
  );

  Widget _orderCard(Map<String, dynamic> item) {
    final id = _id(item);
    final isWaiting = _tab == 0;
    final isHistory = _tab == 4;
    final status = isWaiting ? 'CHO_SHIPPER' : _str(item['trangThaiGiao']);
    final ghiChuGiao = item['ghiChuGiao']?.toString() ?? '';
    final phiShip = item['phiGiaoHang'];
    final pttt = item['phuongThucThanhToan']?.toString() ?? '';
    final maHienThi =
        (item['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? item['maDonHienThi'].toString().trim()
        : 'Đơn #$id';

    final Color mauSt = switch (status) {
      'CHO_SHIPPER' => const Color(0xFF4F46E5),
      'DA_NHAN' => const Color(0xFFD97706),
      'DA_LAY_MON' => const Color(0xFF7C3AED),
      'DA_GIAO' || 'HOAN_THANH' => const Color(0xFF059669),
      _ => _orange,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _orangeLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.confirmation_number_outlined,
                      size: 14,
                      color: _orange,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      maHienThi,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: _orange,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: mauSt.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _status(status),
                  style: TextStyle(
                    color: mauSt,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Thanh nổi bật Tiền ship nhận được vs Tổng đơn hàng
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF059669).withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.payments_rounded,
                    color: Color(0xFF059669),
                    size: 18,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isHistory
                            ? 'Tiền ship đã nhận'
                            : 'Tiền ship nhận được',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF047857),
                        ),
                      ),
                      Text(
                        '+${_money(phiShip)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      pttt.isNotEmpty ? 'Tổng đơn ($pttt)' : 'Tổng đơn',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _money(item['tongThanhToan']),
                      style: const TextStyle(
                        color: _chuDam,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          // Pickup -> Dropoff route timeline
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  const SizedBox(height: 3),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: _orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (!isWaiting)
                    Container(
                      width: 2,
                      height: 24,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: Colors.black12,
                    ),
                  if (!isWaiting)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                        color: Color(0xFF059669),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AnhDaiDienChung(
                          url: item['hinhAnhCuaHang'],
                          ten: _str(item['tenCuaHang']),
                          radius: 13,
                          iconMacDinh: Icons.storefront_rounded,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            _str(item['tenCuaHang']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: _chuDam,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      _str(item['diaChiCuaHang']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                    if (!isWaiting) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          AnhDaiDienChung(
                            url: item['anhDaiDienKhachHang'],
                            ten: _str(item['tenNguoiNhan']),
                            radius: 11,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Khách: ${_str(item['tenNguoiNhan'])}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _chuDam,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Giao tới: ${_str(item['diaChiGiao'])}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _chuDam,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (ghiChuGiao.isNotEmpty ||
              (isWaiting && item['diemUuTien'] != null)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (ghiChuGiao.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      ghiChuGiao,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF1D4ED8),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (isWaiting && item['diemUuTien'] != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Điểm ${item['diemUuTien']} · ${_str(item['lyDoUuTien'])}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFC2410C),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (isWaiting)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _orange,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _submitting
                        ? null
                        : () => _action(
                            id,
                            'nhan',
                            phiShip: phiShip,
                            maHienThi: maHienThi,
                          ),
                    icon: const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 19,
                    ),
                    label: Text(
                      'Nhận đơn (+${_money(phiShip)})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Xem đường tới quán trên Google Maps',
                  style: IconButton.styleFrom(
                    side: BorderSide(color: _orange.withValues(alpha: 0.4)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () =>
                      _moGoogleMaps(diemDen: _str(item['diaChiCuaHang'])),
                  icon: const Icon(Icons.map_outlined, color: _orange),
                ),
              ],
            )
          else if (_tab == 1 && (status == 'DA_NHAN' || status == 'DA_LAY_MON'))
            Row(
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _orange,
                    side: BorderSide(color: _orange.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(
                      vertical: 11,
                      horizontal: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _submitting ? null : () => _details(id),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text(
                    'Chi tiết',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: status == 'DA_LAY_MON'
                          ? const Color(0xFF059669)
                          : _orange,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _submitting
                        ? null
                        : () {
                            if (status == 'DA_NHAN') {
                              _action(id, 'lay', maHienThi: maHienThi);
                            } else {
                              _action(
                                id,
                                'giao',
                                maHienThi: maHienThi,
                                tenNguoiNhan: item['tenNguoiNhan']?.toString(),
                                tongThanhToan: item['tongThanhToan'],
                                phuongThucThanhToan:
                                    item['phuongThucThanhToan']?.toString(),
                              );
                            }
                          },
                    icon: Icon(
                      status == 'DA_LAY_MON'
                          ? Icons.camera_alt_rounded
                          : Icons.shopping_bag_outlined,
                      size: 18,
                    ),
                    label: Text(
                      status == 'DA_LAY_MON'
                          ? 'Giao thành công'
                          : 'Đã lấy món',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _orange,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submitting ? null : () => _details(id),
                icon: const Icon(Icons.info_outline_rounded, size: 19),
                label: const Text(
                  'Chi tiết đơn hàng',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================================
  // TAB 2: THỐNG KÊ DOANH THU SHIPPER THEO NGÀY & THEO THÁNG
  // =========================================================================
  void _chuyenKyThongKe(int buoc) {
    final now = DateTime.now();
    final homNay = DateTime(now.year, now.month, now.day);
    if (_cheDoThongKe == 'ngay') {
      final moi = _ngayThongKe.add(Duration(days: buoc));
      final chiNgay = DateTime(moi.year, moi.month, moi.day);
      if (chiNgay.isAfter(homNay)) return;
      setState(() => _ngayThongKe = chiNgay);
    } else {
      final moi = DateTime(_namThongKe, _thangThongKe + buoc, 1);
      final thangHienTai = DateTime(now.year, now.month, 1);
      if (moi.isAfter(thangHienTai)) return;
      setState(() {
        _thangThongKe = moi.month;
        _namThongKe = moi.year;
      });
    }
    _reload();
  }

  bool _laKyHienTai() {
    final now = DateTime.now();
    if (_cheDoThongKe == 'ngay') {
      return _ngayThongKe.year == now.year &&
          _ngayThongKe.month == now.month &&
          _ngayThongKe.day == now.day;
    }
    return _namThongKe == now.year && _thangThongKe == now.month;
  }

  Future<void> _chonNgayLich() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _ngayThongKe.isAfter(now) ? now : _ngayThongKe,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _ngayThongKe = DateTime(picked.year, picked.month, picked.day);
    });
    _reload();
  }

  Widget _noiDungThongKe() {
    final doanhThuKy = _thongKe['doanhThuKy'] ?? 0;
    final soDonKy = (_thongKe['soDonKy'] as num?)?.toInt() ?? 0;
    final trungBinh = _thongKe['trungBinhMoiDon'] ?? 0;
    final doanhThuHomNay = _thongKe['doanhThuHomNay'] ?? 0;
    final soDonHomNay = (_thongKe['soDonHomNay'] as num?)?.toInt() ?? 0;
    final doanhThuThangNay = _thongKe['doanhThuThangNay'] ?? 0;
    final soDonThangNay = (_thongKe['soDonThangNay'] as num?)?.toInt() ?? 0;
    final nhanKy = _thongKe['nhanKy']?.toString() ??
        (_cheDoThongKe == 'ngay'
            ? '${_ngayThongKe.day.toString().padLeft(2, '0')}/${_ngayThongKe.month.toString().padLeft(2, '0')}/${_ngayThongKe.year}'
            : 'Tháng ${_thangThongKe.toString().padLeft(2, '0')}/$_namThongKe');

    final bieuDo = (_thongKe['bieuDo'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final chiTietNgay = (_thongKe['chiTietNgayTrongThang'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final danhSachDon = (_thongKe['danhSachDon'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    double maxBar = 1;
    for (final item in bieuDo) {
      final v = (item['doanhThu'] as num?)?.toDouble() ?? 0;
      if (v > maxBar) maxBar = v;
    }

    return Column(
      children: [
        // Header + Bộ chọn Theo ngày / Theo tháng
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _nutCheDoThongKe(
                      nhan: 'Theo ngày',
                      icon: Icons.today_rounded,
                      dangChon: _cheDoThongKe == 'ngay',
                      onTap: () {
                        if (_cheDoThongKe == 'ngay') return;
                        setState(() => _cheDoThongKe = 'ngay');
                        _reload();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _nutCheDoThongKe(
                      nhan: 'Theo tháng',
                      icon: Icons.calendar_month_rounded,
                      dangChon: _cheDoThongKe == 'thang',
                      onTap: () {
                        if (_cheDoThongKe == 'thang') return;
                        setState(() => _cheDoThongKe = 'thang');
                        _reload();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Thanh điều hướng ngày / tháng
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _loading ? null : () => _chuyenKyThongKe(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                      tooltip: _cheDoThongKe == 'ngay'
                          ? 'Ngày trước'
                          : 'Tháng trước',
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: _cheDoThongKe == 'ngay'
                            ? _chonNgayLich
                            : () {
                                final now = DateTime.now();
                                setState(() {
                                  _thangThongKe = now.month;
                                  _namThongKe = now.year;
                                });
                                _reload();
                              },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.event_rounded,
                                size: 17,
                                color: _orange,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                nhanKy,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: _chuDam,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: (_loading || _laKyHienTai())
                          ? null
                          : () => _chuyenKyThongKe(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                      tooltip: _cheDoThongKe == 'ngay'
                          ? 'Ngày sau'
                          : 'Tháng sau',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading && _thongKe.isEmpty
              ? const Center(child: CircularProgressIndicator(color: _orange))
              : _error != null && _thongKe.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 44,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _orange,
                          ),
                          onPressed: _reload,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: _orange,
                  onRefresh: _reload,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                    children: [
                      // Hero Card Doanh thu kỳ đang chọn
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF059669), Color(0xFF047857)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF059669)
                                  .withValues(alpha: 0.25),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.account_balance_wallet_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _cheDoThongKe == 'ngay'
                                        ? 'Doanh thu ngày $nhanKy'
                                        : 'Doanh thu $nhanKy',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _money(doanhThuKy),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Đơn hoàn thành',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        Text(
                                          '$soDonKy đơn',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'TB mỗi đơn',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        Text(
                                          _money(trungBinh),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      // 2 thẻ tổng quan nhanh: Hôm nay & Tháng này
                      Row(
                        children: [
                          Expanded(
                            child: _theTomTatDoanhThu(
                              tieuDe: 'Hôm nay',
                              tien: _money(doanhThuHomNay),
                              soDon: '$soDonHomNay đơn',
                              mau: _orange,
                              icon: Icons.wb_sunny_rounded,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _theTomTatDoanhThu(
                              tieuDe: 'Tháng này',
                              tien: _money(doanhThuThangNay),
                              soDon: '$soDonThangNay đơn',
                              mau: const Color(0xFF2563EB),
                              icon: Icons.calendar_month_rounded,
                            ),
                          ),
                        ],
                      ),

                      // Biểu đồ cột tương tác (7 ngày hoặc 6 tháng)
                      if (bieuDo.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.bar_chart_rounded,
                                    color: _orange,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _cheDoThongKe == 'ngay'
                                        ? 'Biểu đồ 7 ngày gần nhất'
                                        : 'Biểu đồ 6 tháng gần nhất',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                      color: _chuDam,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Chạm vào cột để xem chi tiết từng mốc thời gian',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.black45,
                                ),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 150,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: bieuDo.map((col) {
                                    final dt =
                                        (col['doanhThu'] as num?)?.toDouble() ??
                                        0;
                                    final sd =
                                        (col['soDon'] as num?)?.toInt() ?? 0;
                                    final chon = col['dangChon'] == true;
                                    final ratio = maxBar > 0
                                        ? (dt / maxBar).clamp(0.0, 1.0)
                                        : 0.0;
                                    final barHeight = dt > 0
                                        ? (16.0 + ratio * 74.0)
                                        : 6.0;
                                    final shortVal = dt >= 1000000
                                        ? '${(dt / 1000000).toStringAsFixed(1)}tr'
                                        : (dt >= 1000
                                              ? '${(dt / 1000).round()}k'
                                              : (dt > 0 ? '${dt.round()}' : '0'));

                                    return Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          if (_cheDoThongKe == 'ngay') {
                                            final parsed = DateTime.tryParse(
                                              col['ngay']?.toString() ?? '',
                                            );
                                            if (parsed != null) {
                                              setState(
                                                () => _ngayThongKe = parsed,
                                              );
                                              _reload();
                                            }
                                          } else {
                                            final t =
                                                (col['thang'] as num?)?.toInt();
                                            final n =
                                                (col['nam'] as num?)?.toInt();
                                            if (t != null && n != null) {
                                              setState(() {
                                                _thangThongKe = t;
                                                _namThongKe = n;
                                              });
                                              _reload();
                                            }
                                          }
                                        },
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Text(
                                              shortVal,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: chon
                                                    ? FontWeight.w900
                                                    : FontWeight.w700,
                                                color: chon
                                                    ? _orange
                                                    : Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 250,
                                              ),
                                              width: 24,
                                              height: barHeight,
                                              decoration: BoxDecoration(
                                                color: chon
                                                    ? _orange
                                                    : (dt > 0
                                                          ? const Color(
                                                              0xFF059669,
                                                            ).withValues(
                                                              alpha: 0.72,
                                                            )
                                                          : Colors
                                                                .grey
                                                                .shade200),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              _str(col['nhan']),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: chon
                                                    ? FontWeight.w900
                                                    : FontWeight.w600,
                                                color: chon
                                                    ? _chuDam
                                                    : Colors.black54,
                                              ),
                                            ),
                                            Text(
                                              '${sd}đơn',
                                              style: const TextStyle(
                                                fontSize: 9.5,
                                                color: Colors.black38,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Nếu xem theo tháng -> bảng tổng hợp theo từng ngày có đơn
                      if (_cheDoThongKe == 'thang' &&
                          chiTietNgay.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Doanh thu từng ngày trong tháng',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: _chuDam,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...chiTietNgay.map((ng) {
                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap: () {
                                    final parsed = DateTime.tryParse(
                                      ng['ngay']?.toString() ?? '',
                                    );
                                    if (parsed != null) {
                                      setState(() {
                                        _cheDoThongKe = 'ngay';
                                        _ngayThongKe = parsed;
                                      });
                                      _reload();
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: _orangeLight,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.calendar_today_rounded,
                                            size: 15,
                                            color: _orange,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _str(ng['nhanNgay']),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                  color: _chuDam,
                                                ),
                                              ),
                                              Text(
                                                '${ng['soDon']} đơn hoàn thành',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  color: Colors.black54,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '+${_money(ng['doanhThu'])}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14.5,
                                            color: Color(0xFF059669),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: Colors.black26,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],

                      // Danh sách đơn hoàn thành trong kỳ
                      const SizedBox(height: 16),
                      Text(
                        'Chi tiết đơn đã giao ($soDonKy)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: _chuDam,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (danhSachDon.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 34,
                            horizontal: 18,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.receipt_long_outlined,
                                size: 46,
                                color: Colors.black26,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _cheDoThongKe == 'ngay'
                                    ? 'Chưa có đơn hoàn thành trong ngày $nhanKy.'
                                    : 'Chưa có đơn hoàn thành trong $nhanKy.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.black54),
                              ),
                            ],
                          ),
                        )
                      else
                        ...danhSachDon.map((d) {
                          final donId = (d['maDonHang'] as num?)?.toInt();
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: donId == null
                                ? null
                                : () => _details(donId),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFECFDF5),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.check_circle_rounded,
                                      color: Color(0xFF059669),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _str(d['maDonHienThi']),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5,
                                            color: _chuDam,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _str(d['tenCuaHang']),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Colors.black87,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          _formatGioPhut(
                                            d['thoiGianHoanThanh'],
                                          ),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.black45,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '+${_money(d['phiGiaoHang'])}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 15.5,
                                          color: Color(0xFF059669),
                                        ),
                                      ),
                                      Text(
                                        _str(d['phuongThucThanhToan']),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.black45,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _nutCheDoThongKe({
    required String nhan,
    required IconData icon,
    required bool dangChon,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: dangChon ? _orange : _bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 17,
            color: dangChon ? Colors.white : Colors.black54,
          ),
          const SizedBox(width: 6),
          Text(
            nhan,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: dangChon ? Colors.white : _chuDam,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _theTomTatDoanhThu({
    required String tieuDe,
    required String tien,
    required String soDon,
    required Color mau,
    required IconData icon,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.04),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: mau.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 16, color: mau),
            ),
            const SizedBox(width: 7),
            Text(
              tieuDe,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tien,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: mau,
          ),
        ),
        Text(
          soDon,
          style: const TextStyle(
            fontSize: 11.5,
            color: Colors.black45,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _noiDungDonHang() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Xin chào, ${widget.tenNguoiDung}!',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                switch (_tab) {
                  0 => 'Điều phối thông minh theo khoảng cách, uy tín & ghép đơn.',
                  1 => 'Đơn bạn đang nhận và lộ trình giao hàng.',
                  _ => 'Lịch sử các đơn bạn đã hoàn thành.',
                },
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _orange))
              : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 45,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: _orange,
                          ),
                          onPressed: _reload,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: _orange,
                  onRefresh: _reload,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                    children: [
                      if (_tab == 0) _theTrangThaiVaUyTin(),
                      if (_tab == 1 && _orders.length >= 2)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE7F8EF),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: const Color(0xFFA7E7C8)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.alt_route,
                                color: Color(0xFF159A6E),
                                size: 26,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Đang giao gộp ${_orders.length} đơn hàng',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF106B4D),
                                      ),
                                    ),
                                    const Text(
                                      'Mở lộ trình đa điểm qua các quán & khách trên Google Maps',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF159A6E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF159A6E),
                                  visualDensity: VisualDensity.compact,
                                ),
                                onPressed: _moLoTrinhDaDiem,
                                child: const Text('Mở Maps'),
                              ),
                            ],
                          ),
                        ),
                      if (_tab == 0 && _deXuatUuTien.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Đề xuất ưu tiên dành riêng cho bạn',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: _orange,
                            ),
                          ),
                        ),
                        ..._deXuatUuTien.map(_theDeXuatUuTien),
                      ],
                      if (_tab == 0 && _nhomGhep.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Đơn ghép thông minh (2–4 đơn cùng quán / cùng tuyến)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        ..._nhomGhep.map(_theNhomGhep),
                      ],
                      if (_orders.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 64),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.inbox_outlined,
                                size: 60,
                                color: Colors.black26,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _tab == 0
                                    ? (_dangTrucTuyen
                                        ? 'Hiện chưa có đơn chờ giao trong khu vực'
                                        : 'Bạn đang ngoại tuyến. Bật trực tuyến để nhận đơn.')
                                    : _tab == 1
                                    ? 'Bạn chưa nhận đơn nào'
                                    : 'Chưa có lịch sử giao hàng',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.black54),
                              ),
                            ],
                          ),
                        )
                      else ...[
                        if (_tab == 0)
                          const Padding(
                            padding: EdgeInsets.only(top: 2, bottom: 8),
                            child: Text(
                              'Danh sách đơn lẻ xếp theo điểm ưu tiên',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ..._orders.map(_orderCard),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Row(
          children: [
            Tooltip(
              message: 'Đổi ảnh đại diện',
              child: AnhDaiDienChung(
                url: _anhDaiDienShipper,
                ten: widget.tenNguoiDung,
                radius: 19,
                iconMacDinh: Icons.delivery_dining_rounded,
                hienNutSua: true,
                onTap: _submitting ? null : _doiAnhDaiDienShipper,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FoodGo Shipper',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16.5,
                      color: _chuDam,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _dangTrucTuyen
                              ? const Color(0xFF059669)
                              : Colors.grey,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _dangTrucTuyen ? 'Trực tuyến' : 'Ngoại tuyến',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _dangTrucTuyen
                              ? const Color(0xFF059669)
                              : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const ManHinhBaoCao()));
            },
            icon: const Icon(Icons.flag_outlined, color: _orange),
            tooltip: 'Báo cáo & Khiếu nại',
          ),
          IconButton(
            onPressed: _submitting ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tải lại',
          ),
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ManHinhBaoMatTaiKhoan(),
                ),
              );
            },
            icon: const Icon(Icons.security_rounded, color: Color(0xFF0284C7)),
            tooltip: 'Bảo mật & Đăng nhập',
          ),
          IconButton(
            onPressed: widget.dangDangXuat ? null : widget.onDangXuat,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Đăng xuất',
          ),
        ],
      ),
      body: _tab == 2
          ? _noiDungThongKe()
          : _tab == 3
          ? ManHinhDanhSachTinNhan(
              key: _tinNhanKey,
              vaiTro: 'SHIPPER',
              hienAppBar: false,
            )
          : _noiDungDonHang(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _changeTab,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        indicatorColor: const Color(0xFFFFE5DB),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            selectedIcon: Icon(Icons.local_shipping_rounded, color: _orange),
            label: 'Đơn chờ',
          ),
          NavigationDestination(
            icon: Icon(Icons.delivery_dining_outlined),
            selectedIcon: Icon(Icons.delivery_dining_rounded, color: _orange),
            label: 'Đang giao',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded, color: _orange),
            label: 'Doanh thu',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble_rounded, color: _orange),
            label: 'Tin nhắn',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded, color: _orange),
            label: 'Lịch sử',
          ),
        ],
      ),
    );
  }
}
