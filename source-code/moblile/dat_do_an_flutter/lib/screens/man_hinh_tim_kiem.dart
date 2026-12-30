import 'package:material_ui/material_ui.dart';

import '../services/dia_chi_hanh_chinh_service.dart';
import '../services/khach_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import 'man_hinh_chi_tiet_mon_an.dart';
import 'man_hinh_chi_tiet_quan.dart';

class ManHinhTimKiem extends StatefulWidget {
  final String? tuKhoaBanDau;
  final double? viDo;
  final double? kinhDo;
  final double banKinhKm;
  final String? tenViTri;

  const ManHinhTimKiem({
    super.key,
    this.tuKhoaBanDau,
    this.viDo,
    this.kinhDo,
    this.banKinhKm = 10,
    this.tenViTri,
  });

  @override
  State<ManHinhTimKiem> createState() => _ManHinhTimKiemState();
}

class _ManHinhTimKiemState extends State<ManHinhTimKiem> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = MonAnApiService();
  final _timKiem = TextEditingController();
  final _focusNode = FocusNode();

  bool _dangTai = true;
  bool _dangHienKetQua = false;
  String? _loi;
  String _sapXep = 'PHU_HOP'; // 'PHU_HOP' | 'GIA_TANG' | 'GIA_GIAM'
  bool _chiQuanMoCua = false;
  List<String> _lichSu = ['Cơm', 'Bánh ngọt', 'Trà sữa'];
  List<Map<String, dynamic>> _cuaHang = [];
  List<Map<String, dynamic>> _monAn = [];
  double? _viDoLoc;
  double? _kinhDoLoc;
  String? _tenViTri;

  @override
  void initState() {
    super.initState();
    _timKiem.text = widget.tuKhoaBanDau ?? '';
    _taiDuLieu();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.tuKhoaBanDau != null &&
          widget.tuKhoaBanDau!.trim().isNotEmpty) {
        _batDauTimKiem();
      } else {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _timKiem.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _toaDoHopLe(double? lat, double? lon) {
    if (lat == null || lon == null) return false;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return false;
    if (lat.abs() < 0.0001 && lon.abs() < 0.0001) return false;
    return true;
  }

  String _dinhDangKhoangCach(dynamic kmVal) {
    final km = kmVal is num
        ? kmVal.toDouble()
        : double.tryParse(kmVal?.toString() ?? '');
    if (km == null) return '';
    if (km < 1) {
      final met = (km * 1000).round();
      return '${met < 50 ? 50 : met} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  Future<void> _xacDinhViTri() async {
    if (_toaDoHopLe(widget.viDo, widget.kinhDo)) {
      _viDoLoc = widget.viDo;
      _kinhDoLoc = widget.kinhDo;
      _tenViTri = widget.tenViTri;
      return;
    }

    try {
      final dsDiaChi = await KhachHangApiService().danhSachDiaChi();
      Map<String, dynamic>? chon;
      for (final d in dsDiaChi) {
        final v = (d['viDo'] as num?)?.toDouble();
        final k = (d['kinhDo'] as num?)?.toDouble();
        if (_toaDoHopLe(v, k)) {
          if (d['macDinh'] == true) {
            chon = d;
            break;
          }
          chon ??= d;
        }
      }
      if (chon != null) {
        _viDoLoc = (chon['viDo'] as num).toDouble();
        _kinhDoLoc = (chon['kinhDo'] as num).toDouble();
        _tenViTri = chon['diaChiChiTiet']?.toString().trim();
        return;
      }
    } catch (_) {}

    final gps = await DiaChiHanhChinhService().layToaDoGpsNhanh(
      yeuCauQuyen: true,
    );
    if (gps != null && _toaDoHopLe(gps.viDo, gps.kinhDo)) {
      _viDoLoc = gps.viDo;
      _kinhDoLoc = gps.kinhDo;
      _tenViTri = 'Vị trí GPS hiện tại';
    }
  }

  Future<void> _taiDuLieu() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    try {
      await _xacDinhViTri();

      if (!mounted) {
        return;
      }

      if (!_toaDoHopLe(_viDoLoc, _kinhDoLoc)) {
        setState(() {
          _cuaHang = [];
          _monAn = [];
          _dangTai = false;
        });
        return;
      }

      final ketQua = await Future.wait<dynamic>([
        _api.layCuaHang(
          viDo: _viDoLoc,
          kinhDo: _kinhDoLoc,
          banKinhKm: widget.banKinhKm,
          kichThuocTrang: 50,
        ),
        _api.layMonAn(
          viDo: _viDoLoc,
          kinhDo: _kinhDoLoc,
          banKinhKm: widget.banKinhKm,
          kichThuocTrang: 50,
        ),
      ]);

      if (!mounted) {
        return;
      }

      setState(() {
        _cuaHang = List<Map<String, dynamic>>.from(ketQua[0] as List);
        _monAn = List<Map<String, dynamic>>.from(ketQua[1] as List);
        _dangTai = false;
      });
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

  void _batDauTimKiem([String? tuKhoa]) {
    if (tuKhoa != null) {
      _timKiem.text = tuKhoa;
    }

    final text = _timKiem.text.trim();
    if (text.isEmpty) {
      setState(() => _dangHienKetQua = true);
      FocusScope.of(context).unfocus();
      return;
    }

    final lichSuMoi = <String>[text, ..._lichSu.where((e) => e != text)];
    setState(() {
      _lichSu = lichSuMoi.take(8).toList();
      _dangHienKetQua = true;
    });
    FocusScope.of(context).unfocus();
  }

  List<_KetQuaQuan> get _ketQuaQuan {
    final tuKhoa = _timKiem.text.trim().toLowerCase();
    final output = <_KetQuaQuan>[];

    for (final quan in _cuaHang) {
      final trangThai = quan['trangThai']?.toString() ?? 'HOAT_DONG';
      if (_chiQuanMoCua && trangThai != 'HOAT_DONG') continue;

      final maQuan = int.tryParse('${quan['maCuaHang']}');
      if (maQuan == null) continue;

      final tenQuan = (quan['tenCuaHang']?.toString() ?? '').toLowerCase();
      final diaChi = (quan['diaChi']?.toString() ?? '').toLowerCase();
      final monCuaQuan = _monAn.where((mon) {
        final ma = int.tryParse('${mon['maCuaHang']}');
        return ma == maQuan;
      }).toList();

      List<Map<String, dynamic>> monPhuHop;
      if (tuKhoa.isEmpty) {
        monPhuHop = monCuaQuan;
      } else {
        monPhuHop = monCuaQuan.where((mon) {
          final tenMon = (mon['tenMonAn']?.toString() ?? '').toLowerCase();
          final tenDm = (mon['tenDanhMuc']?.toString() ?? '').toLowerCase();
          return tenMon.contains(tuKhoa) || tenDm.contains(tuKhoa);
        }).toList();
      }

      final khopQuan =
          tuKhoa.isEmpty ||
          tenQuan.contains(tuKhoa) ||
          diaChi.contains(tuKhoa) ||
          monPhuHop.isNotEmpty;

      if (khopQuan) {
        final dsMon = List<Map<String, dynamic>>.from(
          monPhuHop.isEmpty ? monCuaQuan : monPhuHop,
        );
        if (_sapXep == 'GIA_TANG') {
          dsMon.sort((a, b) => _giaNum(a['gia']).compareTo(_giaNum(b['gia'])));
        } else if (_sapXep == 'GIA_GIAM') {
          dsMon.sort((a, b) => _giaNum(b['gia']).compareTo(_giaNum(a['gia'])));
        }
        output.add(
          _KetQuaQuan(
            cuaHang: quan,
            monAn: dsMon.take(6).toList(),
          ),
        );
      }
    }

    if (_sapXep == 'GIA_TANG') {
      output.sort(
        (a, b) => _giaNhoNhat(a.monAn).compareTo(_giaNhoNhat(b.monAn)),
      );
    } else if (_sapXep == 'GIA_GIAM') {
      output.sort(
        (a, b) => _giaNhoNhat(b.monAn).compareTo(_giaNhoNhat(a.monAn)),
      );
    }

    return output;
  }

  num _giaNum(dynamic v) =>
      v is num ? v : (num.tryParse(v?.toString() ?? '') ?? 0);

  num _giaNhoNhat(List<Map<String, dynamic>> mons) {
    if (mons.isEmpty) return 0;
    num best = _giaNum(mons.first['gia']);
    for (final m in mons) {
      final g = _giaNum(m['gia']);
      if (g < best) best = g;
    }
    return best;
  }

  Widget _thanhTimKiem({required bool hienNutQuayLaiKetQua}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: FoodGoTheme.border.withValues(alpha: 0.7)),
        ),
        boxShadow: FoodGoTheme.softShadow,
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              if (hienNutQuayLaiKetQua) {
                setState(() => _dangHienKetQua = false);
                _focusNode.requestFocus();
              } else {
                Navigator.pop(context);
              }
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: FoodGoTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: FoodGoTheme.ink,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: FoodGoTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _mauCam.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.search_rounded,
                    color: _mauCam,
                    size: 21,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _timKiem,
                      focusNode: _focusNode,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _batDauTimKiem(),
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        fontSize: 14.5,
                        color: FoodGoTheme.ink,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Tìm món ăn, danh mục, quán...',
                        hintStyle: TextStyle(
                          color: FoodGoTheme.inkSubtle,
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  if (_timKiem.text.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Xóa',
                      onPressed: () {
                        _timKiem.clear();
                        setState(() {});
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: FoodGoTheme.inkSubtle,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: FoodGoTheme.buttonGradient,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: _batDauTimKiem,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Text(
                    'Tìm',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      body: SafeArea(
        child: _dangTai
            ? const Center(child: CircularProgressIndicator(color: _mauCam))
            : _loi != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: FoodGoTheme.cardDecoration(
                      radius: FoodGoTheme.rXl,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_loi!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _taiDuLieu,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Tải lại'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : _dangHienKetQua
            ? _giaoDienKetQua()
            : _giaoDienNhapTimKiem(),
      ),
    );
  }

  Widget _giaoDienNhapTimKiem() {
    final goiYDanhMuc = _monAn
        .map((m) => m['tenDanhMuc']?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .take(8)
        .toList();

    return Column(
      children: [
        _thanhTimKiem(hienNutQuayLaiKetQua: false),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              if (_lichSu.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: FoodGoTheme.cardDecoration(
                    radius: FoodGoTheme.rLg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.history_rounded,
                            size: 19,
                            color: _mauCam,
                          ),
                          const SizedBox(width: 7),
                          const Expanded(
                            child: Text(
                              'Lịch sử tìm kiếm',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: FoodGoTheme.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _lichSu = []),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: FoodGoTheme.inkMuted,
                            ),
                            child: const Text('Xóa'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _lichSu
                            .map(
                              (text) => InkWell(
                                borderRadius: BorderRadius.circular(
                                  FoodGoTheme.rPill,
                                ),
                                onTap: () => _batDauTimKiem(text),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: FoodGoTheme.surfaceAlt,
                                    borderRadius: BorderRadius.circular(
                                      FoodGoTheme.rPill,
                                    ),
                                    border: Border.all(
                                      color: FoodGoTheme.border,
                                    ),
                                  ),
                                  child: Text(
                                    text,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: FoodGoTheme.ink,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (goiYDanhMuc.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: FoodGoTheme.cardDecoration(
                    radius: FoodGoTheme.rLg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 19,
                            color: _mauCam,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Danh mục phổ biến',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: FoodGoTheme.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: goiYDanhMuc
                            .map(
                              (dm) => InkWell(
                                borderRadius: BorderRadius.circular(
                                  FoodGoTheme.rPill,
                                ),
                                onTap: () => _batDauTimKiem(dm),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: FoodGoTheme.primarySoft,
                                    borderRadius: BorderRadius.circular(
                                      FoodGoTheme.rPill,
                                    ),
                                    border: Border.all(
                                      color: FoodGoTheme.primaryBorder,
                                    ),
                                  ),
                                  child: Text(
                                    dm,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: _mauCam,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _giaoDienKetQua() {
    final ketQua = _ketQuaQuan;

    return Column(
      children: [
        _thanhTimKiem(hienNutQuayLaiKetQua: true),
        if (_tenViTri != null && _tenViTri!.isNotEmpty)
          Container(
            width: double.infinity,
            color: FoodGoTheme.primarySoft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                const Icon(Icons.radar_rounded, size: 15, color: _mauCam),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Trong bán kính ${widget.banKinhKm.toStringAsFixed(0)} km quanh $_tenViTri',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _mauCam,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chipSapXep('PHU_HOP', 'Phù hợp nhất'),
                const SizedBox(width: 8),
                _chipSapXep('GIA_TANG', 'Giá thấp → cao'),
                const SizedBox(width: 8),
                _chipSapXep('GIA_GIAM', 'Giá cao → thấp'),
                const SizedBox(width: 8),
                FilterChip(
                  showCheckmark: false,
                  selected: _chiQuanMoCua,
                  selectedColor: FoodGoTheme.successSoft,
                  backgroundColor: FoodGoTheme.surfaceAlt,
                  side: BorderSide(
                    color: _chiQuanMoCua
                        ? FoodGoTheme.success.withValues(alpha: 0.4)
                        : FoodGoTheme.border,
                  ),
                  label: Text(
                    'Đang mở cửa',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: _chiQuanMoCua
                          ? FoodGoTheme.success
                          : FoodGoTheme.inkMuted,
                    ),
                  ),
                  onSelected: (v) => setState(() => _chiQuanMoCua = v),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ketQua.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: const BoxDecoration(
                            color: FoodGoTheme.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.search_off_rounded,
                            size: 40,
                            color: _mauCam,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Không tìm thấy quán hoặc món phù hợp',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: FoodGoTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _toaDoHopLe(_viDoLoc, _kinhDoLoc)
                              ? 'Chỉ hiển thị quán ăn trong bán kính ${widget.banKinhKm.toStringAsFixed(0)} km. Hãy thử từ khóa ngắn hơn hoặc đổi địa chỉ.'
                              : 'Chưa xác định được vị trí của bạn. Hãy bật GPS hoặc chọn địa chỉ giao hàng ở Trang chủ.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: FoodGoTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                  itemCount: ketQua.length,
                  itemBuilder: (_, index) => _theKetQuaQuan(ketQua[index]),
                ),
        ),
      ],
    );
  }

  Widget _chipSapXep(String code, String nhan) {
    final active = _sapXep == code;
    return ChoiceChip(
      showCheckmark: false,
      selected: active,
      selectedColor: _mauCam,
      backgroundColor: FoodGoTheme.surfaceAlt,
      side: BorderSide(color: active ? _mauCam : FoodGoTheme.border),
      label: Text(
        nhan,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : FoodGoTheme.inkMuted,
        ),
      ),
      onSelected: (_) => setState(() => _sapXep = code),
    );
  }

  Widget _theKetQuaQuan(_KetQuaQuan item) {
    final quan = item.cuaHang;
    final monAn = item.monAn;
    final tenQuan = quan['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final diaChi = quan['diaChi']?.toString() ?? '';
    final anhQuan = quan['hinhAnh']?.toString().trim();
    final dangMo = (quan['trangThai']?.toString() ?? 'HOAT_DONG') == 'HOAT_DONG';
    final kcText = _dinhDangKhoangCach(quan['khoangCachKm']);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ManHinhChiTietQuan(cuaHang: quan),
                ),
              );
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnhDaiDienChung(
                  url: anhQuan,
                  ten: tenQuan,
                  radius: 26,
                  iconMacDinh: Icons.storefront_rounded,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tenQuan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: FoodGoTheme.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: dangMo
                                  ? FoodGoTheme.successSoft
                                  : FoodGoTheme.dangerSoft,
                              borderRadius: BorderRadius.circular(
                                FoodGoTheme.rPill,
                              ),
                            ),
                            child: Text(
                              dangMo ? 'Mở cửa' : 'Tạm đóng',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: dangMo
                                    ? FoodGoTheme.success
                                    : FoodGoTheme.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (diaChi.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          diaChi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: FoodGoTheme.inkMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        kcText.isNotEmpty
                            ? 'Cách $kcText · ${monAn.length} món phù hợp'
                            : '${monAn.length} món phù hợp',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _mauCam,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (monAn.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 174,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: monAn.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, index) {
                  final mon = monAn[index];
                  final maMonAn = int.tryParse('${mon['maMonAn']}');
                  final anh = mon['hinhAnh']?.toString() ?? '';
                  final coAnh = coUrlAnhHopLe(anh);

                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: maMonAn == null
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ManHinhChiTietMonAn(maMonAn: maMonAn),
                              ),
                            );
                          },
                    child: Container(
                      width: 142,
                      decoration: BoxDecoration(
                        color: FoodGoTheme.surfaceAlt.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: FoodGoTheme.border.withValues(alpha: 0.8),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(13),
                            ),
                            child: Container(
                              width: double.infinity,
                              height: 94,
                              color: FoodGoTheme.primarySoft,
                              child: coAnh
                                  ? Image.network(
                                      anh,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.fastfood_rounded,
                                        color: _mauCam,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.fastfood_rounded,
                                      color: _mauCam,
                                    ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    mon['tenMonAn']?.toString() ?? 'Món ăn',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: FoodGoTheme.ink,
                                      height: 1.2,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    giaTienVietNam(mon['gia']),
                                    style: const TextStyle(
                                      color: _mauCam,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ],
                              ),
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
        ],
      ),
    );
  }
}

class _KetQuaQuan {
  final Map<String, dynamic> cuaHang;
  final List<Map<String, dynamic>> monAn;

  const _KetQuaQuan({required this.cuaHang, required this.monAn});
}
