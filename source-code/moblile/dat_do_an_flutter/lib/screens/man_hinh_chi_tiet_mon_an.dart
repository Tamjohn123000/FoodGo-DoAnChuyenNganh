import 'package:material_ui/material_ui.dart';

import '../services/gio_hang_api_service.dart';
import '../services/khach_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../services/tuong_tac_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import 'man_hinh_chi_tiet_quan.dart';
import 'man_hinh_xac_nhan_dat_hang.dart';

class ManHinhChiTietMonAn extends StatefulWidget {
  final int maMonAn;

  const ManHinhChiTietMonAn({super.key, required this.maMonAn});

  @override
  State<ManHinhChiTietMonAn> createState() => _ManHinhChiTietMonAnState();
}

class _ManHinhChiTietMonAnState extends State<ManHinhChiTietMonAn> {
  static const Color _mauCam = FoodGoTheme.primary;
  static const Color _mauCamNhat = FoodGoTheme.primarySoft;
  static const Color _nen = FoodGoTheme.background;
  static const Color _chuDam = FoodGoTheme.ink;

  final _api = MonAnApiService();
  Map<String, dynamic>? _mon;
  Map<String, dynamic>? _cuaHang;
  String? _loi;
  bool _dangTai = true;
  bool _dangThem = false;
  bool _dangMuaNgay = false;
  bool _yeuThich = false;
  double _diemDanhGia = 0;
  List<Map<String, dynamic>> _danhGia = [];
  int _soLuong = 1;
  List<Map<String, dynamic>> _sizes = [], _groups = [];
  int? _size;
  final Map<int, int> _tops = {};
  final _note = TextEditingController();
  final _anhCtrl = PageController();
  int _anhHienTai = 0;

  @override
  void dispose() {
    _note.dispose();
    _anhCtrl.dispose();
    super.dispose();
  }

  bool get _valid => _sizes.isEmpty || _size != null;
  bool get _dangXuLy => _dangThem || _dangMuaNgay;

  @override
  void initState() {
    super.initState();
    _taiMon();
  }

  Future<void> _taiMon() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    Map<String, dynamic> dgRes = {};
    var daThich = false;

    try {
      final mon = await _api.layChiTietMonAn(widget.maMonAn);
      final options = await TuyChonMonAnApiService().goi(widget.maMonAn);
      Map<String, dynamic>? cuaHangTimThay;
      final maCuaHangMon = (mon['maCuaHang'] as num?)?.toInt();
      if (maCuaHangMon != null) {
        try {
          final dsQuan = await _api.layCuaHang();
          for (final q in dsQuan) {
            if ((q['maCuaHang'] as num?)?.toInt() == maCuaHangMon) {
              cuaHangTimThay = Map<String, dynamic>.from(q);
              break;
            }
          }
        } catch (_) {}
      }
      try {
        dgRes = await TuongTacApiService().danhGiaMonAn(widget.maMonAn);
      } catch (_) {}
      try {
        final favs = await KhachHangApiService().monYeuThich();
        daThich = favs.any(
          (x) => (x['maMonAn'] as num?)?.toInt() == widget.maMonAn,
        );
      } catch (_) {}
      if (!mounted) {
        return;
      }
      if (_anhCtrl.hasClients) {
        _anhCtrl.jumpToPage(0);
      }
      setState(() {
        _mon = mon;
        _anhHienTai = 0;
        _cuaHang = cuaHangTimThay;
        _sizes = dsTuyChon(options['khauPhan']);
        _groups = dsTuyChon(options['nhomTopping']);
        _tops.clear();
        _size = _sizes.isEmpty
            ? null
            : (_sizes.firstWhere(
                        (x) => x['macDinh'] == true,
                        orElse: () => _sizes.first,
                      )['maKhauPhan']
                      as num)
                  .toInt();
        _yeuThich = daThich;
        _diemDanhGia = (dgRes['diemTrungBinh'] as num?)?.toDouble() ?? 0;
        _danhGia = (dgRes['danhSach'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loi = e.toString();
        _yeuThich = daThich;
        _diemDanhGia = (dgRes['diemTrungBinh'] as num?)?.toDouble() ?? 0;
        _danhGia = (dgRes['danhSach'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _dangTai = false;
      });
    }
  }

  Future<void> _doiYeuThich() async {
    final moi = !_yeuThich;
    try {
      await KhachHangApiService().luuMon(widget.maMonAn, moi);
      if (!mounted) {
        return;
      }
      setState(() => _yeuThich = moi);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            moi ? 'Đã lưu vào món yêu thích.' : 'Đã bỏ khỏi món yêu thích.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _themVaoGio() async {
    if (_dangXuLy || !_valid) {
      return;
    }
    setState(() {
      _dangThem = true;
    });

    try {
      await GioHangApiService().themMon(
        widget.maMonAn,
        _soLuong,
        maKhauPhan: _size,
        toppings: _tops,
        ghiChu: _note.text.trim(),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm món vào giỏ hàng.')),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() {
          _dangThem = false;
        });
      }
    }
  }

  Future<void> _muaNgay() async {
    if (_dangXuLy || !_valid) {
      return;
    }
    setState(() {
      _dangMuaNgay = true;
    });

    Map<String, dynamic>? gioCanDat;
    try {
      final gioApi = GioHangApiService();
      await gioApi.themMon(
        widget.maMonAn,
        _soLuong,
        maKhauPhan: _size,
        toppings: _tops,
        ghiChu: _note.text.trim(),
      );

      final dsGio = await gioApi.layGioHang();
      final maCuaHang = (_mon?['maCuaHang'] as num?)?.toInt();

      if (maCuaHang != null) {
        for (final g in dsGio) {
          if ((g['maCuaHang'] as num?)?.toInt() == maCuaHang) {
            gioCanDat = g;
            break;
          }
        }
      }
      if (gioCanDat == null) {
        for (final g in dsGio) {
          final chiTiet = (g['chiTiet'] as List? ?? []).whereType<Map>();
          if (chiTiet.any(
            (c) => (c['maMonAn'] as num?)?.toInt() == widget.maMonAn,
          )) {
            gioCanDat = g;
            break;
          }
        }
      }

      if (gioCanDat == null) {
        throw Exception(
          'Không tìm thấy giỏ hàng sau khi thêm món. Vui lòng thử lại.',
        );
      }

      final chiTiet = (gioCanDat['chiTiet'] as List? ?? []).whereType<Map>();
      if (chiTiet.any((c) => c['conBan'] == false)) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Giỏ hàng của quán có món ngừng bán. Hãy vào Giỏ hàng để xóa trước khi đặt.',
            ),
          ),
        );
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
      return;
    } finally {
      if (mounted) {
        setState(() {
          _dangMuaNgay = false;
        });
      }
    }

    if (!mounted) {
      return;
    }

    final thanhCong = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ManHinhXacNhanDatHang(gioHang: gioCanDat!),
      ),
    );

    if (thanhCong == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã tạo đơn hàng. Mở tab Đơn hàng để theo dõi.'),
        ),
      );
      Navigator.of(context).pop(true);
    }
  }

  num get _donGia {
    final chosen = _sizes.where((x) => x['maKhauPhan'] == _size);
    final giaGoc = _mon?['gia'];
    final giaDaChon = chosen.isEmpty ? giaGoc : chosen.first['gia'];
    final num base = giaDaChon is num
        ? giaDaChon
        : num.tryParse('$giaDaChon') ?? 0;
    return base +
        _groups
            .expand((g) => dsTuyChon(g['topping']))
            .fold<num>(
              0,
              (a, t) =>
                  a + (t['giaThem'] as num) * (_tops[t['maTopping']] ?? 0),
            );
  }

  num get _tongTien => _donGia * _soLuong;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _nen,
      body: _dangTai
          ? const Center(child: CircularProgressIndicator(color: _mauCam))
          : _loi != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 46,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(height: 12),
                    Text(_loi!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _mauCam),
                      onPressed: _taiMon,
                      child: const Text('Tải lại'),
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              children: [
                ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _hinhMon(),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(28),
                          topRight: Radius.circular(28),
                        ),
                      ),
                      transform: Matrix4.translationValues(0, -20, 0),
                      child: _noiDung(),
                    ),
                  ],
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                    children: [
                      _nutTron(
                        Icons.arrow_back_rounded,
                        () => Navigator.pop(context),
                      ),
                      const Spacer(),
                      _nutTron(
                        _yeuThich
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        _doiYeuThich,
                        mauIcon: _yeuThich ? FoodGoTheme.rose : Colors.white,
                      ),
                    ],
                  ),
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _mon == null || _dangTai || _loi != null
          ? null
          : _thanhDatHang(),
    );
  }

  Widget _thanhDatHang() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(
          top: BorderSide(color: FoodGoTheme.border.withValues(alpha: 0.7)),
        ),
        boxShadow: FoodGoTheme.navShadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Hàng 1: Tổng tiền + Bộ tăng/giảm số lượng
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tổng tạm tính',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            giaTienVietNam(_tongTien),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: _mauCam,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _nen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _dangXuLy || _soLuong <= 1
                              ? null
                              : () => setState(() => _soLuong--),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _soLuong > 1
                                    ? _mauCam.withValues(alpha: 0.45)
                                    : Colors.black12,
                              ),
                            ),
                            child: Icon(
                              Icons.remove_rounded,
                              size: 19,
                              color: _soLuong > 1 ? _mauCam : Colors.black26,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text(
                            '$_soLuong',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: _chuDam,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _dangXuLy || _soLuong >= 99
                              ? null
                              : () => setState(() => _soLuong++),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              gradient: FoodGoTheme.buttonGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.add_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              // Hàng 2: Nút "Thêm vào giỏ" kế bên nút "Mua ngay"
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _dangXuLy || !_valid ? null : _themVaoGio,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _mauCam,
                        backgroundColor: _mauCamNhat,
                        side: const BorderSide(color: _mauCam, width: 1.3),
                        padding: const EdgeInsets.symmetric(
                          vertical: 13,
                          horizontal: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: _dangThem
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _mauCam,
                              ),
                            )
                          : const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 18,
                            ),
                      label: Text(
                        _dangThem ? 'Đang thêm...' : 'Thêm vào giỏ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FoodGoGradientButton(
                      label: _dangMuaNgay ? 'Đang xử lý...' : 'Mua ngay',
                      icon: Icons.flash_on_rounded,
                      loading: _dangMuaNgay,
                      height: 48,
                      radius: 14,
                      onPressed: _dangXuLy || !_valid ? null : _muaNgay,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _layDanhSachAnhMon() {
    final ketQua = <String>[];
    final raw = _mon?['danhSachAnh'];
    if (raw is List) {
      for (final item in raw) {
        final url = item is Map
            ? (item['duongDanAnh']?.toString().trim() ?? '')
            : item.toString().trim();
        final uri = Uri.tryParse(url);
        if (uri != null &&
            (uri.scheme == 'https' || uri.scheme == 'http') &&
            !ketQua.contains(url)) {
          ketQua.add(url);
        }
      }
    }
    final anhChinh = _mon?['hinhAnh']?.toString().trim() ?? '';
    final uri = Uri.tryParse(anhChinh);
    if (ketQua.isEmpty &&
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http')) {
      ketQua.add(anhChinh);
    }
    return ketQua;
  }

  void _xemAnhPhongTo(List<String> dsAnh, int viTriDau) {
    final ctrl = PageController(initialPage: viTriDau);
    var trang = viTriDau;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              PageView.builder(
                controller: ctrl,
                itemCount: dsAnh.length,
                onPageChanged: (i) => setDlgState(() => trang = i),
                itemBuilder: (_, i) => InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: Center(
                    child: Image.network(
                      dsAnh[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => _hinhMacDinh(),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${trang + 1}/${dsAnh.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((_) => ctrl.dispose());
  }

  Widget _hinhMon() {
    final dsAnh = _layDanhSachAnhMon();
    final chiSo = _anhHienTai.clamp(0, dsAnh.isEmpty ? 0 : dsAnh.length - 1);

    return SizedBox(
      height: 326,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (dsAnh.isEmpty)
            _hinhMacDinh()
          else
            PageView.builder(
              controller: _anhCtrl,
              itemCount: dsAnh.length,
              onPageChanged: (i) => setState(() => _anhHienTai = i),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _xemAnhPhongTo(dsAnh, i),
                child: Image.network(
                  dsAnh[i],
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _hinhMacDinh(),
                ),
              ),
            ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x52000000),
                    Colors.transparent,
                    Color(0x45000000),
                  ],
                  stops: [0.0, 0.48, 1.0],
                ),
              ),
            ),
          ),
          if (dsAnh.length > 1) ...[
            Positioned(
              bottom: 32,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(dsAnh.length, (i) {
                    final dangChon = i == chiSo;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: dangChon ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: dangChon ? Colors.white : Colors.white54,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    );
                  }),
                ),
              ),
            ),
            Positioned(
              bottom: 28,
              right: 16,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${chiSo + 1}/${dsAnh.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _hinhMacDinh() {
    return Container(
      color: const Color(0xFFFFEFE8),
      child: const Center(
        child: Icon(Icons.fastfood_rounded, color: _mauCam, size: 78),
      ),
    );
  }

  void _moTrangCuaHang() {
    final mon = _mon;
    if (mon == null) return;
    final maCuaHang = (mon['maCuaHang'] as num?)?.toInt();
    if (maCuaHang == null) return;

    final cuaHang = _cuaHang ??
        <String, dynamic>{
          'maCuaHang': maCuaHang,
          'tenCuaHang': mon['tenCuaHang']?.toString() ?? 'Cửa hàng',
          'diaChi': mon['diaChiCuaHang']?.toString() ?? '',
          'hinhAnh': mon['hinhAnhCuaHang']?.toString() ?? '',
        };

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ManHinhChiTietQuan(cuaHang: cuaHang),
      ),
    );
  }

  Widget _theCuaHang(Map<String, dynamic> mon) {
    final maCuaHang = (mon['maCuaHang'] as num?)?.toInt();
    final tenQuan =
        (_cuaHang?['tenCuaHang']?.toString().trim().isNotEmpty == true)
        ? _cuaHang!['tenCuaHang'].toString().trim()
        : (mon['tenCuaHang']?.toString().trim() ?? '');
    if (tenQuan.isEmpty || maCuaHang == null) {
      return const SizedBox.shrink();
    }

    final anhQuan =
        (_cuaHang?['hinhAnh']?.toString().trim().isNotEmpty == true)
        ? _cuaHang!['hinhAnh'].toString().trim()
        : (mon['hinhAnhCuaHang']?.toString().trim() ?? '');
    final diaChiQuan =
        (_cuaHang?['diaChi']?.toString().trim().isNotEmpty == true)
        ? _cuaHang!['diaChi'].toString().trim()
        : (mon['diaChiCuaHang']?.toString().trim() ?? '');

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Material(
        color: const Color(0xFFFFFAF8),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: _moTrangCuaHang,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFDFD2)),
            ),
            child: Row(
              children: [
                AnhDaiDienChung(
                  url: anhQuan,
                  ten: tenQuan,
                  radius: 23,
                  iconMacDinh: Icons.storefront_rounded,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tenQuan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _chuDam,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        diaChiQuan.isNotEmpty
                            ? diaChiQuan
                            : 'Chạm để xem thực đơn & thông tin quán',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _mauCamNhat,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Xem quán',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _mauCam,
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: _mauCam,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _noiDung() {
    final mon = _mon!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          mon['tenMonAn']?.toString() ?? 'Món ăn',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: _chuDam,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          (mon['moTa']?.toString().trim().isNotEmpty ?? false)
              ? mon['moTa'].toString()
              : 'Chưa có mô tả cho món ăn này.',
          style: const TextStyle(
            fontSize: 14.5,
            color: Colors.black54,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              giaTienVietNam(_donGia),
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                color: _mauCam,
              ),
            ),
            const Spacer(),
            if (_danhGia.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFF59E0B),
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$_diemDanhGia (${_danhGia.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _chuDam,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        _theCuaHang(mon),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 14),
        if (_sizes.isNotEmpty) ...[
          const Text(
            'Khẩu phần',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _chuDam,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sizes.map((x) {
              final selected = _size == x['maKhauPhan'];
              return ChoiceChip(
                showCheckmark: false,
                selected: selected,
                selectedColor: _mauCam,
                backgroundColor: _nen,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : _chuDam,
                ),
                label: Text(
                  '${x['tenKhauPhan']} · ${giaTienVietNam(x['gia'])}',
                ),
                onSelected: _dangXuLy
                    ? null
                    : (_) => setState(
                        () => _size = (x['maKhauPhan'] as num).toInt(),
                      ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
        ],
        ..._groups.map(
          (g) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              Text(
                '${g['tenNhom']}',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: _chuDam,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Thêm tùy theo nhu cầu · Giá tính theo mỗi phần món',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 6),
              ...dsTuyChon(g['topping']).map((t) {
                final id = (t['maTopping'] as num).toInt();
                final count = _tops[id] ?? 0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: count > 0 ? _mauCamNhat : _nen,
                    borderRadius: BorderRadius.circular(14),
                    border: count > 0
                        ? Border.all(color: _mauCam.withValues(alpha: 0.35))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${t['tenTopping']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: _chuDam,
                              ),
                            ),
                            Text(
                              '+${giaTienVietNam(t['giaThem'])}/phần',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        color: _mauCam,
                        visualDensity: VisualDensity.compact,
                        onPressed: _dangXuLy || count == 0
                            ? null
                            : () => setState(() {
                                if (count == 1) {
                                  _tops.remove(id);
                                } else {
                                  _tops[id] = count - 1;
                                }
                              }),
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '$count',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      IconButton(
                        color: _mauCam,
                        visualDensity: VisualDensity.compact,
                        onPressed: _dangXuLy || count >= 2147483647
                            ? null
                            : () => setState(() {
                                _tops[id] = count + 1;
                              }),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: 'Ghi chú cho quán (không hành, ít cay...)',
            filled: true,
            fillColor: _nen,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _mauCam, width: 1.3),
            ),
          ),
        ),
        if (!_valid)
          const Text(
            'Vui lòng chọn đủ tùy chọn bắt buộc.',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
          ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 14),
        Row(
          children: [
            const Text(
              'Đánh giá món ăn',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: _chuDam,
              ),
            ),
            const Spacer(),
            if (_danhGia.isNotEmpty)
              Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFF59E0B),
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$_diemDanhGia (${_danhGia.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_danhGia.isEmpty)
          const Text(
            'Chưa có đánh giá nào cho món này.',
            style: TextStyle(color: Colors.black45),
          )
        else
          ..._danhGia.take(10).map((dg) {
            final sao = (dg['soSao'] as num?)?.toInt() ?? 0;
            final ph = dg['phanHoiCuaQuan']?.toString() ?? '';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _nen,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AnhDaiDienChung(
                        url: dg['anhNguoiDanhGia'],
                        ten: dg['tenNguoiDanhGia']?.toString(),
                        radius: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          dg['tenNguoiDanhGia']?.toString() ?? 'Khách hàng',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _chuDam,
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < sao
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 16,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if ((dg['noiDung']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      dg['noiDung'].toString(),
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ],
                  if (ph.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Phản hồi của quán: $ph',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black54,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _nutTron(
    IconData icon,
    VoidCallback onTap, {
    Color mauIcon = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.38),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: mauIcon, size: 22),
      ),
    );
  }
}
