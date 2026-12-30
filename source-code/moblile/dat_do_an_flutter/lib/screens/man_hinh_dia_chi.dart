import 'package:material_ui/material_ui.dart';

import '../services/dat_hang_api_service.dart';
import '../services/dia_chi_hanh_chinh_service.dart';
import '../theme/app_theme.dart';

typedef _DiaChiJson = Map<String, dynamic>;

/// Trả về địa chỉ được chọn khi mở trong bước xác nhận đặt hàng.
class ManHinhDiaChi extends StatefulWidget {
  final bool chonDeDatHang;
  const ManHinhDiaChi({super.key, this.chonDeDatHang = false});
  @override
  State<ManHinhDiaChi> createState() => _ManHinhDiaChiState();
}

class _ManHinhDiaChiState extends State<ManHinhDiaChi> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  final _api = DatHangApiService();
  bool _dangTai = true;
  bool _dangXuLy = false;
  String? _loi;
  List<_DiaChiJson> _ds = [];

  @override
  void initState() {
    super.initState();
    _tai();
  }

  Future<void> _tai() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final data = await _api.layDiaChi();
      if (!mounted) {
        return;
      }
      setState(() {
        _ds = data;
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _dangTai = false;
        _loi = e.toString();
      });
    }
  }

  void _bao(String value) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _thucHien(Future<void> Function() task) async {
    if (_dangXuLy) {
      return;
    }
    setState(() => _dangXuLy = true);
    try {
      await task();
      if (mounted) {
        await _tai();
      }
    } catch (e) {
      _bao(e.toString());
    } finally {
      if (mounted) {
        setState(() => _dangXuLy = false);
      }
    }
  }

  Future<void> _moBieuMau([_DiaChiJson? diaChi]) async {
    final result = await Navigator.of(context).push<_DiaChiJson>(
      MaterialPageRoute(
        builder: (_) => _ManHinhBieuMauDiaChi(diaChiHienTai: diaChi),
      ),
    );
    if (result == null || !mounted) {
      return;
    }
    await _thucHien(
          () => diaChi == null
          ? _api.themDiaChi(result)
          : _api.suaDiaChi((diaChi['maDiaChi'] as num).toInt(), result),
    );
  }

  Future<void> _xoa(_DiaChiJson d) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa địa chỉ?'),
        content: const Text(
          'Địa chỉ đã được dùng cho đơn hàng có thể không xóa được.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _thucHien(() => _api.xoaDiaChi((d['maDiaChi'] as num).toInt()));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _mauNen,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: FoodGoTheme.ink,
      elevation: 0,
      title: Text(
        widget.chonDeDatHang ? 'Chọn địa chỉ nhận hàng' : 'Địa chỉ của tôi',
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    floatingActionButton: FloatingActionButton.extended(
      backgroundColor: _mauCam,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onPressed: _dangXuLy ? null : () => _moBieuMau(),
      icon: const Icon(Icons.add_location_alt_outlined),
      label: const Text(
        'Thêm địa chỉ',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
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
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _mauCam),
              onPressed: _tai,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    )
        : _ds.isEmpty
        ? Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 86,
              height: 86,
              decoration: const BoxDecoration(
                color: _mauCamNhat,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_on_outlined,
                size: 44,
                color: _mauCam,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Chưa có địa chỉ giao hàng',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Thêm địa chỉ bằng GPS hoặc chọn Tỉnh/Thành phố, Xã/Phường để đặt món nhanh hơn.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, height: 1.4),
            ),
          ],
        ),
      ),
    )
        : RefreshIndicator(
      color: _mauCam,
      onRefresh: _tai,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 96),
        itemCount: _ds.length,
        itemBuilder: (ctx, i) {
          final d = _ds[i];
          final id = (d['maDiaChi'] as num).toInt();
          final coGps = d['viDo'] != null && d['kinhDo'] != null;
          final macDinh = d['macDinh'] == true;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: FoodGoTheme.cardDecoration(
              radius: FoodGoTheme.rLg,
              borderColor: macDinh
                  ? _mauCam.withValues(alpha: 0.45)
                  : FoodGoTheme.border,
              borderWidth: macDinh ? 1.4 : 0.8,
            ),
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
                        Icons.location_on_rounded,
                        color: _mauCam,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${d['tenNguoiNhan'] ?? ''}  ·  ${d['soDienThoaiNhan'] ?? ''}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  d['diaChiChiTiet']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (macDinh)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _mauCamNhat,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Mặc định',
                          style: TextStyle(
                            color: _mauCam,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (coGps)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F8EF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.my_location,
                              size: 12,
                              color: Color(0xFF159A6E),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Đã định vị GPS',
                              style: TextStyle(
                                color: Color(0xFF159A6E),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const Divider(height: 20, color: Color(0xFFF0F0F0)),
                Row(
                  children: [
                    if (!macDinh)
                      TextButton(
                        onPressed: _dangXuLy
                            ? null
                            : () => _thucHien(() => _api.datMacDinh(id)),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Đặt mặc định'),
                      ),
                    TextButton(
                      onPressed: _dangXuLy ? null : () => _moBieuMau(d),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Sửa'),
                    ),
                    TextButton(
                      onPressed: _dangXuLy ? null : () => _xoa(d),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Xóa'),
                    ),
                    const Spacer(),
                    if (widget.chonDeDatHang)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _mauCam,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _dangXuLy
                            ? null
                            : () => Navigator.pop(context, d),
                        child: const Text('Giao đến đây'),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _ManHinhBieuMauDiaChi extends StatefulWidget {
  final _DiaChiJson? diaChiHienTai;
  const _ManHinhBieuMauDiaChi({this.diaChiHienTai});

  @override
  State<_ManHinhBieuMauDiaChi> createState() => _ManHinhBieuMauDiaChiState();
}

class _ManHinhBieuMauDiaChiState extends State<_ManHinhBieuMauDiaChi> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  final _formKey = GlobalKey<FormState>();
  final _hanhChinhService = DiaChiHanhChinhService();

  late final TextEditingController _tenCtrl;
  late final TextEditingController _sdtCtrl;
  late final TextEditingController _soNhaDuongCtrl;

  List<TinhThanh> _dsTinh = [];
  bool _dangTaiTinh = true;
  bool _dangLayGps = false;
  bool _dangLuu = false;
  bool _dungViTriGps = false;

  TinhThanh? _tinhDaChon;
  String? _tenTinhHienThi;
  String? _xaDaChon;
  String _duongTuGps = '';
  String _diaChiDayDuGps = '';
  double? _viDo;
  double? _kinhDo;
  bool _macDinh = false;

  @override
  void initState() {
    super.initState();
    final d = widget.diaChiHienTai;
    _tenCtrl = TextEditingController(text: d?['tenNguoiNhan']?.toString() ?? '');
    _sdtCtrl = TextEditingController(
      text: d?['soDienThoaiNhan']?.toString() ?? '',
    );
    _soNhaDuongCtrl = TextEditingController(
      text: d?['diaChiChiTiet']?.toString() ?? '',
    );
    _macDinh = d?['macDinh'] == true;
    _viDo = (d?['viDo'] as num?)?.toDouble();
    _kinhDo = (d?['kinhDo'] as num?)?.toDouble();

    _taiDanhSachTinh();
  }

  @override
  void dispose() {
    _tenCtrl.dispose();
    _sdtCtrl.dispose();
    _soNhaDuongCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiDanhSachTinh() async {
    final ds = await _hanhChinhService.layDanhSachTinhThanh();
    if (!mounted) {
      return;
    }
    setState(() {
      _dsTinh = ds;
      _dangTaiTinh = false;
    });
  }

  String _ghepDiaChi() {
    if (_dungViTriGps) {
      final phan = <String>[];
      final boSung = _soNhaDuongCtrl.text.trim();
      if (boSung.isNotEmpty) {
        phan.add(boSung);
      } else if (_duongTuGps.isNotEmpty) {
        phan.add(_duongTuGps);
      }
      if (_xaDaChon != null && _xaDaChon!.trim().isNotEmpty) {
        phan.add(_xaDaChon!.trim());
      }
      if (_tenTinhHienThi != null && _tenTinhHienThi!.trim().isNotEmpty) {
        phan.add(_tenTinhHienThi!.trim());
      }
      if (phan.isEmpty && _diaChiDayDuGps.isNotEmpty) {
        return _diaChiDayDuGps;
      }
      return phan.join(', ');
    }

    final phan = <String>[];
    final duong = _soNhaDuongCtrl.text.trim();
    if (duong.isNotEmpty) {
      phan.add(duong);
    }
    if (_xaDaChon != null && _xaDaChon!.trim().isNotEmpty) {
      final xa = _xaDaChon!.trim();
      if (!DiaChiHanhChinhService.boDau(duong).contains(
        DiaChiHanhChinhService.boDau(xa),
      )) {
        phan.add(xa);
      }
    }
    if (_tenTinhHienThi != null && _tenTinhHienThi!.trim().isNotEmpty) {
      final tinh = _tenTinhHienThi!.trim();
      if (!DiaChiHanhChinhService.boDau(duong).contains(
        DiaChiHanhChinhService.boDau(tinh),
      )) {
        phan.add(tinh);
      }
    }
    return phan.join(', ');
  }

  TinhThanh? _khopTinh(String tenCanTim) {
    if (tenCanTim.trim().isEmpty || _dsTinh.isEmpty) {
      return null;
    }
    final key = DiaChiHanhChinhService.boDau(tenCanTim)
        .replaceAll('thanh pho ', '')
        .replaceAll('tinh ', '')
        .trim();
    for (final t in _dsTinh) {
      final tKey = DiaChiHanhChinhService.boDau(t.ten)
          .replaceAll('thanh pho ', '')
          .replaceAll('tinh ', '')
          .trim();
      if (tKey == key || tKey.contains(key) || key.contains(tKey)) {
        return t;
      }
    }
    return null;
  }

  String? _khopXa(TinhThanh tinh, String xaCanTim) {
    if (xaCanTim.trim().isEmpty) {
      return null;
    }
    final key = DiaChiHanhChinhService.boDau(xaCanTim)
        .replaceAll('phuong ', '')
        .replaceAll('xa ', '')
        .replaceAll('thi tran ', '')
        .trim();
    for (final x in tinh.xaPhuong) {
      final xKey = DiaChiHanhChinhService.boDau(x)
          .replaceAll('phuong ', '')
          .replaceAll('xa ', '')
          .replaceAll('thi tran ', '')
          .trim();
      if (xKey == key || xKey.contains(key) || key.contains(xKey)) {
        return x;
      }
    }
    return null;
  }

  Future<void> _chuyenCheDo(bool dungGps) async {
    if (_dungViTriGps == dungGps) {
      if (dungGps && _viDo == null) {
        await _dungViTriHienTai();
      }
      return;
    }
    setState(() {
      _dungViTriGps = dungGps;
      if (!dungGps) {
        _viDo = null;
        _kinhDo = null;
      }
    });
    if (dungGps) {
      await _dungViTriHienTai();
    }
  }

  Future<void> _dungViTriHienTai() async {
    if (_dangLayGps) {
      return;
    }
    setState(() => _dangLayGps = true);
    try {
      final kq = await _hanhChinhService.layViTriHienTai();
      if (!mounted) {
        return;
      }
      final tinhKhop = _khopTinh(kq.tinhThanh);
      final xaKhop = tinhKhop != null ? _khopXa(tinhKhop, kq.xaPhuong) : null;

      setState(() {
        _viDo = kq.viDo;
        _kinhDo = kq.kinhDo;
        _duongTuGps = kq.soNhaDuong;
        _diaChiDayDuGps = kq.diaChiDayDu;

        if (tinhKhop != null) {
          _tinhDaChon = tinhKhop;
          _tenTinhHienThi = tinhKhop.ten;
        } else if (kq.tinhThanh.isNotEmpty) {
          _tinhDaChon = null;
          _tenTinhHienThi = kq.tinhThanh;
        } else {
          _tinhDaChon = null;
          _tenTinhHienThi = null;
        }

        if (xaKhop != null) {
          _xaDaChon = xaKhop;
        } else if (kq.xaPhuong.isNotEmpty) {
          _xaDaChon = kq.xaPhuong;
        } else {
          _xaDaChon = tinhKhop != null ? '(Chưa rõ xã - chạm để chọn)' : null;
        }

        _soNhaDuongCtrl.text = kq.soNhaDuong;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã định vị GPS và tự động điền Tỉnh/Xã thành công.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _dangLayGps = false);
      }
    }
  }

  Future<void> _chonTinhThanh() async {
    if (_dangTaiTinh) {
      return;
    }
    final chon = await _moBangTimKiem<TinhThanh>(
      tieuDe: 'Chọn Tỉnh / Thành phố',
      danhSach: _dsTinh,
      layTen: (t) => t.ten,
      dangChon: _tenTinhHienThi,
    );
    if (chon != null && mounted) {
      setState(() {
        if (_tinhDaChon?.ma != chon.ma) {
          _xaDaChon = null;
          _viDo = null;
          _kinhDo = null;
        }
        _tinhDaChon = chon;
        _tenTinhHienThi = chon.ten;
      });
    }
  }

  Future<void> _chonXaPhuong() async {
    if (_tinhDaChon == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn Tỉnh / Thành phố trước.')),
      );
      return;
    }
    final chon = await _moBangTimKiem<String>(
      tieuDe: 'Chọn Xã / Phường (${_tinhDaChon!.ten})',
      danhSach: _tinhDaChon!.xaPhuong,
      layTen: (x) => x,
      dangChon: _xaDaChon,
    );
    if (chon != null && mounted) {
      setState(() {
        _xaDaChon = chon;
        _viDo = null;
        _kinhDo = null;
      });
    }
  }

  Future<T?> _moBangTimKiem<T>({
    required String tieuDe,
    required List<T> danhSach,
    required String Function(T) layTen,
    String? dangChon,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _BangTimKiemDiaChiSheet<T>(
        tieuDe: tieuDe,
        danhSach: danhSach,
        layTen: layTen,
        dangChon: dangChon,
      ),
    );
  }

  Future<void> _luu() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_dungViTriGps && (_viDo == null || _kinhDo == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa lấy được tọa độ GPS. Hãy bấm "Lấy lại vị trí" hoặc chuyển sang nhập thủ công.',
          ),
        ),
      );
      return;
    }

    final diaChiDayDu = _ghepDiaChi();
    if (diaChiDayDu.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng định vị GPS hoặc chọn Tỉnh/Xã và nhập địa chỉ.'),
        ),
      );
      return;
    }
    if (diaChiDayDu.length > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Địa chỉ tối đa 300 ký tự.')),
      );
      return;
    }

    setState(() => _dangLuu = true);
    var lat = _viDo;
    var lon = _kinhDo;
    try {
      if (lat == null || lon == null) {
        final toaDo = await _hanhChinhService.timToaDoTheoDiaChi(
          diaChiDayDu,
          xaPhuong: _xaDaChon,
          tinhThanh: _tenTinhHienThi,
        );
        lat = toaDo?.viDo;
        lon = toaDo?.kinhDo;
      }
    } finally {
      if (mounted) {
        setState(() => _dangLuu = false);
      }
    }
    if (!mounted) {
      return;
    }

    Navigator.pop(context, {
      'tenNguoiNhan': _tenCtrl.text.trim(),
      'soDienThoaiNhan': _sdtCtrl.text.trim(),
      'diaChiChiTiet': diaChiDayDu,
      if (lat != null) 'viDo': double.parse(lat.toStringAsFixed(6)),
      if (lon != null) 'kinhDo': double.parse(lon.toStringAsFixed(6)),
      'macDinh': _macDinh,
    });
  }

  @override
  Widget build(BuildContext context) {
    final xemTruoc = _ghepDiaChi();

    return Scaffold(
      backgroundColor: _mauNen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: FoodGoTheme.ink,
        elevation: 0,
        title: Text(
          widget.diaChiHienTai == null ? 'Thêm địa chỉ mới' : 'Sửa địa chỉ',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            // Thông tin người nhận
            Container(
              padding: const EdgeInsets.all(15),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thông tin liên hệ',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tenCtrl,
                    maxLength: 100,
                    decoration: InputDecoration(
                      labelText: 'Tên người nhận',
                      prefixIcon: const Icon(Icons.person_outline),
                      filled: true,
                      fillColor: _mauNen,
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? 'Vui lòng nhập tên người nhận'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _sdtCtrl,
                    maxLength: 15,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Số điện thoại nhận hàng',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      filled: true,
                      fillColor: _mauNen,
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) =>
                    RegExp(r'^\+?[0-9]{9,15}$').hasMatch(v?.trim() ?? '')
                        ? null
                        : 'Số điện thoại không hợp lệ (9-15 chữ số)',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Chọn chế độ nhập địa chỉ: GPS tự động HOẶC Nhập thủ công
            Container(
              padding: const EdgeInsets.all(15),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Địa chỉ giao hàng',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _mauNen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _nutCheDo(
                            dangChon: _dungViTriGps,
                            icon: Icons.my_location,
                            nhan: 'Vị trí hiện tại',
                            onTap: _dangLayGps || _dangLuu
                                ? null
                                : () => _chuyenCheDo(true),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _nutCheDo(
                            dangChon: !_dungViTriGps,
                            icon: Icons.edit_location_alt_outlined,
                            nhan: 'Chọn Tỉnh / Xã',
                            onTap: _dangLayGps || _dangLuu
                                ? null
                                : () => _chuyenCheDo(false),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_dungViTriGps) ...[
                    // CHẾ ĐỘ 1: TỰ ĐỘNG ĐIỀN TỪ VỊ TRÍ HIỆN TẠI (GPS)
                    if (_dangLayGps)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        decoration: BoxDecoration(
                          color: _mauCamNhat,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Column(
                          children: [
                            CircularProgressIndicator(color: _mauCam),
                            SizedBox(height: 10),
                            Text(
                              'Đang định vị GPS và tự động điền Tỉnh, Xã...',
                              style: TextStyle(
                                color: _mauCam,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F8EF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFB7EBD1)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.my_location,
                                  size: 18,
                                  color: Color(0xFF159A6E),
                                ),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    'Tự động điền từ vị trí hiện tại',
                                    style: TextStyle(
                                      color: Color(0xFF106B4D),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _dangLuu ? null : _dungViTriHienTai,
                                  style: TextButton.styleFrom(
                                    foregroundColor: _mauCam,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: const Text('Lấy lại'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            _dongTuDong('Tỉnh / Thành phố', _tenTinhHienThi),
                            InkWell(
                              onTap: _tinhDaChon != null ? _chonXaPhuong : null,
                              child: _dongTuDong(
                                'Xã / Phường',
                                _xaDaChon,
                                goiYChon: _tinhDaChon != null,
                              ),
                            ),
                            if (_viDo != null && _kinhDo != null)
                              Text(
                                'Tọa độ: ${_viDo!.toStringAsFixed(5)}, ${_kinhDo!.toStringAsFixed(5)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF159A6E),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _soNhaDuongCtrl,
                        maxLength: 200,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Số nhà / tên đường (tự điền, có thể bổ sung)',
                          hintText: 'Ví dụ: Số 12, hẻm 3...',
                          prefixIcon: const Icon(Icons.home_outlined),
                          filled: true,
                          fillColor: _mauNen,
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    // CHẾ ĐỘ 2: CHỌN TỈNH/XÃ & ĐIỀN SỐ NHÀ THỦ CÔNG
                    _oChonHanhChinh(
                      nhan: 'Tỉnh / Thành phố',
                      giaTri: _tenTinhHienThi,
                      dangTai: _dangTaiTinh,
                      icon: Icons.location_city_outlined,
                      onTap: _chonTinhThanh,
                    ),
                    const SizedBox(height: 10),
                    _oChonHanhChinh(
                      nhan: 'Xã / Phường / Đặc khu',
                      giaTri: _xaDaChon,
                      dangTai: false,
                      icon: Icons.map_outlined,
                      onTap: _chonXaPhuong,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _soNhaDuongCtrl,
                      maxLength: 200,
                      maxLines: 2,
                      onChanged: (_) => setState(() {
                        _viDo = null;
                        _kinhDo = null;
                      }),
                      decoration: InputDecoration(
                        labelText: 'Số nhà, tên đường, ấp/khóm',
                        hintText: 'Ví dụ: 126 Nguyễn Thiện Thành',
                        prefixIcon: const Icon(Icons.home_outlined),
                        filled: true,
                        fillColor: _mauNen,
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      validator: (v) {
                        if (!_dungViTriGps &&
                            (v?.trim().isEmpty ?? true) &&
                            (_tenTinhHienThi == null || _xaDaChon == null)) {
                          return 'Vui lòng chọn Tỉnh, Xã và nhập số nhà/đường';
                        }
                        return null;
                      },
                    ),
                  ],

                  if (xemTruoc.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFAF8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF3DDD5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Địa chỉ sẽ lưu:',
                            style: TextStyle(
                              fontSize: 12,
                              color: _mauCam,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            xemTruoc,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _mauCam,
                    title: const Text(
                      'Đặt làm địa chỉ mặc định',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: _macDinh,
                    onChanged: (v) => setState(() => _macDinh = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: FoodGoTheme.border.withValues(alpha: 0.7))),
          boxShadow: FoodGoTheme.navShadow,
        ),
        child: SafeArea(
          top: false,
          child: FoodGoGradientButton(
            label: 'Lưu địa chỉ',
            icon: Icons.check_rounded,
            loading: _dangLuu,
            onPressed: _dangLuu || _dangLayGps ? null : _luu,
          ),
        ),
      ),
    );
  }

  Widget _nutCheDo({
    required bool dangChon,
    required IconData icon,
    required String nhan,
    required VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(11),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
      decoration: BoxDecoration(
        gradient: dangChon ? FoodGoTheme.buttonGradient : null,
        color: dangChon ? null : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        boxShadow: dangChon ? FoodGoTheme.brandShadow(alpha: 0.2, blur: 8) : null,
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
          Flexible(
            child: Text(
              nhan,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: dangChon ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _dongTuDong(
      String nhan,
      String? giaTri, {
        bool goiYChon = false,
      }) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Text(
          '$nhan: ',
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
        Expanded(
          child: Text(
            (giaTri != null && giaTri.isNotEmpty) ? giaTri : 'Đang xác định...',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),
        if (goiYChon)
          const Text(
            'Đổi',
            style: TextStyle(
              fontSize: 12,
              color: _mauCam,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );

  Widget _oChonHanhChinh({
    required String nhan,
    required String? giaTri,
    required bool dangTai,
    required IconData icon,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: dangTai ? null : onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: _mauNen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: _mauCam, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nhan,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 2),
                Text(
                  dangTai
                      ? 'Đang tải danh sách...'
                      : (giaTri ?? 'Chạm để chọn'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: giaTri != null
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: giaTri != null ? Colors.black87 : Colors.black45,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, color: Colors.black45),
        ],
      ),
    ),
  );
}

class _BangTimKiemDiaChiSheet<T> extends StatefulWidget {
  final String tieuDe;
  final List<T> danhSach;
  final String Function(T) layTen;
  final String? dangChon;

  const _BangTimKiemDiaChiSheet({
    required this.tieuDe,
    required this.danhSach,
    required this.layTen,
    this.dangChon,
  });

  @override
  State<_BangTimKiemDiaChiSheet<T>> createState() =>
      _BangTimKiemDiaChiSheetState<T>();
}

class _BangTimKiemDiaChiSheetState<T>
    extends State<_BangTimKiemDiaChiSheet<T>> {
  static const _mauCam = Color(0xFFFF5A2C);
  static const _mauNen = Color(0xFFF6F6F8);

  final _searchCtrl = TextEditingController();
  bool _daDong = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _dong([T? ketQua]) {
    if (_daDong) {
      return;
    }
    _daDong = true;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(ketQua);
  }

  @override
  Widget build(BuildContext context) {
    final query = DiaChiHanhChinhService.boDau(_searchCtrl.text.trim());
    final dsLoc = query.isEmpty
        ? widget.danhSach
        : widget.danhSach
        .where(
          (item) => DiaChiHanhChinhService.boDau(
        widget.layTen(item),
      ).contains(query),
    )
        .toList();

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.tieuDe,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _dong(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm nhanh (không cần gõ dấu)...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: _mauNen,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: dsLoc.isEmpty
                ? const Center(
              child: Text(
                'Không tìm thấy kết quả phù hợp.',
                style: TextStyle(color: Colors.black54),
              ),
            )
                : ListView.separated(
              controller: scrollCtrl,
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(bottom: bottomInset + 16),
              itemCount: dsLoc.length,
              separatorBuilder: (_, _) =>
              const Divider(height: 1, indent: 16),
              itemBuilder: (_, i) {
                final item = dsLoc[i];
                final ten = widget.layTen(item);
                final selected = ten == widget.dangChon;
                return ListTile(
                  title: Text(
                    ten,
                    style: TextStyle(
                      fontWeight: selected
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: selected ? _mauCam : Colors.black87,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(Icons.check, color: _mauCam)
                      : null,
                  onTap: () => _dong(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
