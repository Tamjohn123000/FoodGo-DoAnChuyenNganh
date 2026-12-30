import 'package:material_ui/material_ui.dart';

import '../services/dia_chi_hanh_chinh_service.dart';
import '../services/ho_so_ca_nhan_api_service.dart';
import '../services/khach_hang_api_service.dart';
import '../services/khuyen_mai_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import 'man_hinh_bao_cao.dart';
import 'man_hinh_bao_mat_tai_khoan.dart';
import 'man_hinh_chi_tiet_mon_an.dart';
import 'man_hinh_chi_tiet_quan.dart';
import 'man_hinh_dia_chi.dart';
import 'man_hinh_don_hang.dart';
import 'man_hinh_gio_hang.dart';
import 'man_hinh_ma_giam_gia.dart';
import 'man_hinh_tim_kiem.dart';
import 'man_hinh_tin_nhan.dart';
import 'man_hinh_yeu_thich.dart';

class ManHinhTrangChu extends StatefulWidget {
  final String tenNguoiDung;
  final VoidCallback onDangXuat;
  final bool dangDangXuat;

  const ManHinhTrangChu({
    super.key,
    required this.tenNguoiDung,
    required this.onDangXuat,
    this.dangDangXuat = false,
  });

  @override
  State<ManHinhTrangChu> createState() => _ManHinhTrangChuState();
}

class _ManHinhTrangChuState extends State<ManHinhTrangChu> {
  static const Color _mauCam = FoodGoTheme.primary;
  static const Color _nen = FoodGoTheme.background;
  static const Color _chuDam = FoodGoTheme.ink;
  static const double _banKinhLocKm = 10;

  final _api = MonAnApiService();
  final _diaChiHanhChinh = DiaChiHanhChinhService();
  final _gioHangKey = GlobalKey<ManHinhGioHangState>();
  final _tinNhanKey = GlobalKey<ManHinhDanhSachTinNhanState>();
  final _donHangKey = GlobalKey<ManHinhDonHangState>();
  final PageController _bannerCtrl = PageController(viewportFraction: 0.92);

  int _tab = 0;
  int _bannerIndex = 0;
  String? _tenHienThi;
  String? _anhDaiDien;
  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _danhMuc = [];
  List<Map<String, dynamic>> _cuaHang = [];
  List<Map<String, dynamic>> _monAn = [];
  List<Map<String, dynamic>> _voucherSan = [];
  String? _maVoucherDaSaoChep;
  double? _viDoLoc;
  double? _kinhDoLoc;
  String? _nhanDiaChiHienTai;
  bool _dungViTriGps = false;
  String? _canhBaoViTri;

  @override
  void initState() {
    super.initState();
    _taiHoSo();
    _taiDuLieu();
    _taiVoucherSan();
  }

  @override
  void dispose() {
    _bannerCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiHoSo() async {
    try {
      final hs = await HoSoCaNhanApiService().layHoSo();
      if (!mounted) return;
      setState(() {
        final ten = hs['hoTen']?.toString().trim() ?? '';
        if (ten.isNotEmpty) _tenHienThi = ten;
        _anhDaiDien = hs['anhDaiDien']?.toString().trim();
      });
    } catch (_) {}
  }

  Future<void> _doiAnhDaiDien() async {
    final urlMoi = await moHopThoaiDoiAnhDaiDien(
      context,
      tieuDe: 'Ảnh đại diện của bạn',
      anhHienTai: _anhDaiDien,
      moTa: 'Ảnh này sẽ hiển thị với quán ăn, shipper và quản trị viên.',
    );
    if (urlMoi == null || !mounted) return;
    setState(() => _anhDaiDien = urlMoi);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã cập nhật ảnh đại diện thành công.')),
    );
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

  Future<void> _xacDinhViTriLoc({bool uuTienGps = false}) async {
    double? lat;
    double? lon;
    String? nhan;
    bool laGps = false;

    if (!uuTienGps) {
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
          lat = (chon['viDo'] as num).toDouble();
          lon = (chon['kinhDo'] as num).toDouble();
          final dc = chon['diaChiChiTiet']?.toString().trim() ?? '';
          nhan = dc.isNotEmpty ? dc : 'Địa chỉ giao hàng mặc định';
          laGps = false;
        }
      } catch (_) {}
    }

    if (!_toaDoHopLe(lat, lon)) {
      final gps = await _diaChiHanhChinh.layToaDoGpsNhanh(yeuCauQuyen: true);
      if (gps != null && _toaDoHopLe(gps.viDo, gps.kinhDo)) {
        lat = gps.viDo;
        lon = gps.kinhDo;
        nhan = 'Vị trí GPS hiện tại';
        laGps = true;
      }
    }

    _viDoLoc = lat;
    _kinhDoLoc = lon;
    _nhanDiaChiHienTai = nhan;
    _dungViTriGps = laGps;
    _canhBaoViTri = _toaDoHopLe(lat, lon)
        ? null
        : 'Chưa xác định được vị trí của bạn. Hãy bật GPS hoặc thêm địa chỉ giao hàng để xem các quán ăn trong bán kính 10 km.';
  }

  Future<void> _moChonDiaChi() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ManHinhDiaChi()),
    );
    if (!mounted) return;
    await _taiDuLieu();
  }

  void _moTimKiem([String? tuKhoaBanDau]) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ManHinhTimKiem(
          tuKhoaBanDau: tuKhoaBanDau,
          viDo: _viDoLoc,
          kinhDo: _kinhDoLoc,
          banKinhKm: _banKinhLocKm,
          tenViTri: _nhanDiaChiHienTai,
        ),
      ),
    );
  }

  Future<void> _taiDuLieu({bool uuTienGps = false}) async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    try {
      await _xacDinhViTriLoc(uuTienGps: uuTienGps);

      if (!mounted) {
        return;
      }

      if (!_toaDoHopLe(_viDoLoc, _kinhDoLoc)) {
        setState(() {
          _danhMuc = [];
          _cuaHang = [];
          _monAn = [];
          _dangTai = false;
        });
        return;
      }

      final ketQua = await Future.wait<dynamic>([
        _api.layDanhMuc(),
        _api.layCuaHang(
          viDo: _viDoLoc,
          kinhDo: _kinhDoLoc,
          banKinhKm: _banKinhLocKm,
          kichThuocTrang: 50,
        ),
        _api.layMonAn(
          viDo: _viDoLoc,
          kinhDo: _kinhDoLoc,
          banKinhKm: _banKinhLocKm,
          kichThuocTrang: 50,
        ),
      ]);

      if (!mounted) {
        return;
      }

      final allDm = List<Map<String, dynamic>>.from(ketQua[0] as List);
      final dsQuan = List<Map<String, dynamic>>.from(ketQua[1] as List);
      final dsMon = List<Map<String, dynamic>>.from(ketQua[2] as List);
      final dmHeThong = allDm
          .where((dm) => dm['maCuaHang'] == null)
          .toList()
        ..sort((a, b) {
          final ta = int.tryParse('${a['thuTu']}') ?? 999;
          final tb = int.tryParse('${b['thuTu']}') ?? 999;
          return ta.compareTo(tb);
        });

      setState(() {
        _danhMuc = dmHeThong;
        _cuaHang = dsQuan;
        _monAn = dsMon;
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

  String _loiChaoTheoGio() {
    final gio = DateTime.now().hour;
    if (gio < 11) return 'Chào buổi sáng';
    if (gio < 14) return 'Chào buổi trưa';
    if (gio < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  bool _laUrlHopLe(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url.trim());
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  }

  (IconData, Color, Color) _styleDanhMuc(String ten, int index) {
    final lower = ten.toLowerCase();
    if (lower.contains('cơm') || lower.contains('com')) {
      return (Icons.rice_bowl_rounded, const Color(0xFFEA580C), const Color(0xFFFFF1E6));
    }
    if (lower.contains('phở') || lower.contains('bún') || lower.contains('mì') || lower.contains('hủ tiếu')) {
      return (Icons.ramen_dining_rounded, const Color(0xFFD97706), const Color(0xFFFEF3C7));
    }
    if (lower.contains('trà') || lower.contains('nước') || lower.contains('uống') || lower.contains('cà phê') || lower.contains('cafe')) {
      return (Icons.local_cafe_rounded, const Color(0xFF0284C7), const Color(0xFFE0F2FE));
    }
    if (lower.contains('bánh') || lower.contains('pizza') || lower.contains('burger')) {
      return (Icons.bakery_dining_rounded, const Color(0xFFDB2777), const Color(0xFFFCE7F3));
    }
    if (lower.contains('gà') || lower.contains('chiên') || lower.contains('nướng') || lower.contains('thịt')) {
      return (Icons.lunch_dining_rounded, const Color(0xFFDC2626), const Color(0xFFFEE2E2));
    }
    if (lower.contains('lẩu') || lower.contains('canh') || lower.contains('súp')) {
      return (Icons.soup_kitchen_rounded, const Color(0xFF059669), const Color(0xFFD1FAE5));
    }
    if (lower.contains('vặt') || lower.contains('kem') || lower.contains('chè') || lower.contains('tráng miệng')) {
      return (Icons.icecream_rounded, const Color(0xFF7C3AED), const Color(0xFFEDE9FE));
    }
    if (lower.contains('hải sản') || lower.contains('cá') || lower.contains('ốc')) {
      return (Icons.set_meal_rounded, const Color(0xFF0D9488), const Color(0xFFCCFBF1));
    }

    const palette = [
      (Icons.restaurant_rounded, Color(0xFFFF5A2C), Color(0xFFFFEFE8)),
      (Icons.fastfood_rounded, Color(0xFF2563EB), Color(0xFFDBEAFE)),
      (Icons.dinner_dining_rounded, Color(0xFF059669), Color(0xFFD1FAE5)),
      (Icons.local_pizza_rounded, Color(0xFFD97706), Color(0xFFFEF3C7)),
      (Icons.emoji_food_beverage_rounded, Color(0xFF7C3AED), Color(0xFFEDE9FE)),
    ];
    return palette[index % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _nen,
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            _xayDungTrangChu(),
            ManHinhGioHang(key: _gioHangKey),
            ManHinhDanhSachTinNhan(
              key: _tinNhanKey,
              vaiTro: 'KHACH_HANG',
              hienAppBar: false,
            ),
            ManHinhDonHang(key: _donHangKey),
            _xayDungTaiKhoan(),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(color: FoodGoTheme.border.withValues(alpha: 0.7)),
          ),
          boxShadow: FoodGoTheme.navShadow,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: NavigationBar(
            selectedIndex: _tab,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            onDestinationSelected: (index) {
              setState(() {
                _tab = index;
              });

              if (index == 1) {
                _gioHangKey.currentState?.taiLai();
              }
              if (index == 2) {
                _tinNhanKey.currentState?.taiLai();
              }
              if (index == 3) {
                _donHangKey.currentState?.taiLai();
              }
            },
            indicatorColor: FoodGoTheme.primarySoft,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded, color: _mauCam),
                label: 'Trang chủ',
              ),
              NavigationDestination(
                icon: Icon(Icons.shopping_cart_outlined),
                selectedIcon: Icon(Icons.shopping_cart_rounded, color: _mauCam),
                label: 'Giỏ hàng',
              ),
              NavigationDestination(
                icon: Icon(Icons.chat_bubble_outline_rounded),
                selectedIcon: Icon(Icons.chat_bubble_rounded, color: _mauCam),
                label: 'Tin nhắn',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded, color: _mauCam),
                label: 'Đơn hàng',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded, color: _mauCam),
                label: 'Tôi',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _xayDungTrangChu() {
    if (_dangTai) {
      return const Center(
        child: CircularProgressIndicator(color: _mauCam),
      );
    }

    if (_loi != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: FoodGoTheme.primarySoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    size: 40,
                    color: _mauCam,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _loi!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: FoodGoTheme.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _taiDuLieu,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Tải lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final ten = _tenHienThi ?? widget.tenNguoiDung;
    final monNoiBat = _monAn.take(10).toList();
    final cuaHangNoiBat = _cuaHang.take(8).toList();

    return RefreshIndicator(
      color: _mauCam,
      onRefresh: () async {
        await Future.wait([_taiHoSo(), _taiDuLieu(), _taiVoucherSan()]);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          // Header Gradient FoodGo với họa tiết tròn mờ tinh tế
          Container(
            decoration: BoxDecoration(
              gradient: FoodGoTheme.brandGradient,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(FoodGoTheme.rHero),
                bottomRight: Radius.circular(FoodGoTheme.rHero),
              ),
              boxShadow: FoodGoTheme.brandShadow(alpha: 0.25, blur: 18),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(FoodGoTheme.rHero),
                bottomRight: Radius.circular(FoodGoTheme.rHero),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -45,
                    right: -35,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -55,
                    left: -30,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _moChonDiaChi,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(9),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.22,
                                        ),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.26,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.location_on_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${_loiChaoTheoGio()}, $ten',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.85,
                                              ),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  _nhanDiaChiHienTai ??
                                                      'Chọn địa chỉ giao hàng',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              const Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                color: Colors.white,
                                                size: 19,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  width: 1.6,
                                ),
                              ),
                              child: AnhDaiDienChung(
                                url: _anhDaiDien,
                                ten: ten,
                                radius: 18,
                                mauNen: Colors.white,
                                mauIcon: _mauCam,
                                onTap: () => setState(() => _tab = 4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                              ),
                              child: IconButton(
                                tooltip: 'Yêu thích',
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const ManHinhYeuThich(),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.favorite_border_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        // Floating Search Bar
                        GestureDetector(
                          onTap: () => _moTimKiem(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(17),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.10),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  color: _mauCam,
                                  size: 23,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Hôm nay bạn muốn ăn gì?',
                                    style: TextStyle(
                                      color: FoodGoTheme.inkMuted,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: FoodGoTheme.buttonGradient,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Text(
                                    'Tìm món',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_voucherSan.isNotEmpty) ...[
            const SizedBox(height: 15),
            _carouselBanner(),
          ] else if (_maVoucherDaSaoChep != null) ...[
            const SizedBox(height: 12),
            Center(child: _badgeVoucherDaSaoChep()),
          ],

          if (_danhMuc.isNotEmpty) ...[
            const SizedBox(height: 16),
            _khungDanhMuc(),
          ],

          if (monNoiBat.isNotEmpty) ...[
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tieuDeMuc('Món ngon gợi ý'),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                    onTap: () => _moTimKiem(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: FoodGoTheme.primarySoft,
                        borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Xem thêm',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: _mauCam,
                            ),
                          ),
                          SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: _mauCam,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 262,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: monNoiBat.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, index) => _theMonNoiBat(monNoiBat[index]),
              ),
            ),
          ],

          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: _tieuDeMuc('Quán ăn gần bạn')),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: FoodGoTheme.primarySoft,
                    borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                    border: Border.all(color: FoodGoTheme.primaryBorder),
                  ),
                  child: Text(
                    '${_cuaHang.length} quán · ≤ 10 km',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: _mauCam,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_canhBaoViTri != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(20),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Column(
                children: [
                  const Icon(
                    Icons.location_off_rounded,
                    color: _mauCam,
                    size: 42,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Cần vị trí để lọc quán trong 10 km',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: _chuDam,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _canhBaoViTri!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: FoodGoTheme.inkMuted,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _taiDuLieu(uuTienGps: true),
                          icon: const Icon(Icons.my_location_rounded, size: 17),
                          label: const Text('Lấy GPS'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _mauCam,
                          ),
                          onPressed: _moChonDiaChi,
                          icon: const Icon(
                            Icons.add_location_alt_outlined,
                            size: 17,
                          ),
                          label: const Text('Chọn địa chỉ'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (cuaHangNoiBat.isEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(22),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Column(
                children: [
                  const Icon(
                    Icons.store_mall_directory_outlined,
                    color: FoodGoTheme.inkSubtle,
                    size: 40,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Không có quán ăn nào trong bán kính 10 km quanh vị trí này.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: FoodGoTheme.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _moChonDiaChi,
                        icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
                        label: const Text('Đổi địa chỉ'),
                      ),
                      if (!_dungViTriGps) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => _taiDuLieu(uuTienGps: true),
                          icon: const Icon(Icons.my_location_rounded, size: 16),
                          label: const Text('Dùng GPS'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: cuaHangNoiBat.map(_theCuaHang).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _badgeVoucherDaSaoChep() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: FoodGoTheme.primarySoft,
        borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
        border: Border.all(color: FoodGoTheme.primaryBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.confirmation_number_rounded,
            size: 14,
            color: _mauCam,
          ),
          const SizedBox(width: 6),
          Text(
            'Đã sao chép $_maVoucherDaSaoChep — dán khi đặt hàng',
            style: const TextStyle(
              fontSize: 11.5,
              color: _mauCam,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _khungDanhMuc() {
    final soNhom = _danhMuc.length;
    final itNhom = soNhom <= 3;

    return _khungNoiDung(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _tieuDeMuc('Danh mục nổi bật'),
              const Spacer(),
              Text(
                '$soNhom nhóm',
                style: const TextStyle(
                  fontSize: 12,
                  color: FoodGoTheme.inkSubtle,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (itNhom)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < soNhom; i++) ...[
                    Expanded(child: _theDanhMucRong(_danhMuc[i], i)),
                    if (i < soNhom - 1) const SizedBox(width: 10),
                  ],
                ],
              ),
            )
          else
            SizedBox(
              height: 102,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: soNhom > 12 ? 12 : soNhom,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, index) => _oDanhMuc(_danhMuc[index], index),
              ),
            ),
        ],
      ),
    );
  }

  Widget _theDanhMucRong(Map<String, dynamic> dm, int index) {
    final ten = dm['tenDanhMuc']?.toString() ?? 'Danh mục';
    final (icon, mauIcon, mauNen) = _styleDanhMuc(ten, index);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _moTimKiem(ten),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: mauNen.withValues(alpha: 0.68),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: mauIcon.withValues(alpha: 0.16)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                boxShadow: [
                  BoxShadow(
                    color: mauIcon.withValues(alpha: 0.14),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon, color: mauIcon, size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              ten,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: _chuDam,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _taiVoucherSan() async {
    try {
      final ds = await KhuyenMaiApiService().danhSachVoucherSan();
      if (!mounted) return;
      setState(() {
        _voucherSan = ds;
        if (_bannerIndex >= _voucherSan.length) {
          _bannerIndex = 0;
          if (_bannerCtrl.hasClients && _voucherSan.isNotEmpty) {
            _bannerCtrl.jumpToPage(0);
          }
        }
      });
    } catch (_) {
      // Khi lỗi kết nối tạm thời thì không hiện 3 banner mặc định.
    }
  }

  String _dinhDangTienVoucher(dynamic val) {
    final n = val is num ? val.round() : (num.tryParse('$val')?.round() ?? 0);
    final s = n.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    return '${s}đ';
  }

  Future<void> _moManHinhMaGiamGia({
    int? maKhuyenMaiNoiBat,
    String boLocBanDau = 'TAT_CA',
  }) async {
    final ketQua = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ManHinhMaGiamGia(
          maKhuyenMaiNoiBat: maKhuyenMaiNoiBat,
          boLocBanDau: boLocBanDau,
        ),
      ),
    );
    if (!mounted) return;
    await _taiVoucherSan();
    if (!mounted) return;

    if (ketQua != null && ketQua.startsWith('DUNG_NGAY:')) {
      final ma = ketQua.substring('DUNG_NGAY:'.length).trim();
      setState(() {
        if (ma.isNotEmpty) _maVoucherDaSaoChep = ma;
        _tab = 1;
      });
      _gioHangKey.currentState?.taiLai();
      if (ma.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã lưu & sao chép mã $ma — chọn quán trong Giỏ hàng để áp mã ngay.',
            ),
          ),
        );
      }
    }
  }

  Widget _carouselBanner() {
    if (_voucherSan.isEmpty) return const SizedBox.shrink();
    final total = _voucherSan.length;
    const gradients = [
      [Color(0xFFFF7A45), Color(0xFFFF5A2C), Color(0xFFD93B14)],
      [Color(0xFF0EA5E9), Color(0xFF2563EB), Color(0xFF1D4ED8)],
      [Color(0xFF9333EA), Color(0xFF7C3AED), Color(0xFF5B21B6)],
    ];

    return Column(
      children: [
        SizedBox(
          height: 146,
          child: PageView.builder(
            controller: _bannerCtrl,
            itemCount: total,
            onPageChanged: (i) => setState(() => _bannerIndex = i),
            itemBuilder: (_, i) {
              final grad = gradients[i % gradients.length];
              final voucher = _voucherSan[i];
              final ma = (voucher['maCode']?.toString() ?? '').toUpperCase();
              final phamVi = (voucher['phamViApDung']?.toString() ?? 'SAN_PHAM')
                  .toUpperCase();
              final loai = (voucher['loaiGiamGia']?.toString() ?? 'SO_TIEN')
                  .toUpperCase();
              final giaTri = (voucher['giaTriGiam'] as num?) ?? 0;
              final donMin = (voucher['giaTriDonToiThieu'] as num?) ?? 0;
              final daLuu = voucher['daLuu'] == true;
              final badge = phamVi == 'PHI_GIAO_HANG'
                  ? 'FREESHIP · $ma${daLuu ? ' · ĐÃ LƯU' : ''}'
                  : 'VOUCHER · $ma${daLuu ? ' · ĐÃ LƯU' : ''}';
              final tieuDe = loai == 'PHAN_TRAM'
                  ? 'Giảm ${giaTri.toStringAsFixed(giaTri % 1 == 0 ? 0 : 1)}%'
                  : 'Giảm ${_dinhDangTienVoucher(giaTri)}';
              final moTa =
                  'Đơn từ ${_dinhDangTienVoucher(donMin)} · ${daLuu ? 'Đã lưu trong kho voucher' : 'Chạm để mở & lưu mã'}';
              final icon = phamVi == 'PHI_GIAO_HANG'
                  ? Icons.local_shipping_rounded
                  : Icons.confirmation_number_rounded;

              return GestureDetector(
                onTap: () {
                  final maKm = (voucher['maKhuyenMai'] as num?)?.toInt();
                  _moManHinhMaGiamGia(maKhuyenMaiNoiBat: maKm);
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: grad,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: grad[1].withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned(
                        right: -24,
                        top: -28,
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 26,
                        bottom: -36,
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(17),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        FoodGoTheme.rPill,
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.28,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (daLuu) ...[
                                          const Icon(
                                            Icons.check_circle_rounded,
                                            color: Colors.white,
                                            size: 12,
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        Flexible(
                                          child: Text(
                                            badge,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    tieuDe,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 21,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    moTa,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.20),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Icon(icon, size: 34, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (total > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(total, (i) {
              final active = i == _bannerIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 22 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? _mauCam : FoodGoTheme.border,
                  borderRadius: BorderRadius.circular(6),
                ),
              );
            }),
          ),
        ],
        if (_maVoucherDaSaoChep != null) ...[
          const SizedBox(height: 8),
          _badgeVoucherDaSaoChep(),
        ],
      ],
    );
  }

  Widget _khungNoiDung({required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
      child: child,
    );
  }

  Widget _tieuDeMuc(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w900,
        color: _chuDam,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _oDanhMuc(Map<String, dynamic> dm, int index) {
    final ten = dm['tenDanhMuc']?.toString() ?? 'Danh mục';
    final (icon, mauIcon, mauNen) = _styleDanhMuc(ten, index);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _moTimKiem(ten),
      child: SizedBox(
        width: 74,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: mauNen,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: mauIcon.withValues(alpha: 0.14)),
              ),
              child: Icon(icon, color: mauIcon, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              ten,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _chuDam,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _theMonNoiBat(Map<String, dynamic> mon) {
    final anh = mon['hinhAnh']?.toString() ?? '';
    final coAnh = _laUrlHopLe(anh);
    final kcText = _dinhDangKhoangCach(mon['khoangCachKm']);

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        final maMonAn = int.tryParse('${mon['maMonAn']}');
        if (maMonAn == null) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ManHinhChiTietMonAn(maMonAn: maMonAn),
          ),
        );
      },
      child: Container(
        width: 176,
        decoration: FoodGoTheme.cardDecoration(radius: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(21),
                  ),
                  child: Container(
                    height: 132,
                    width: double.infinity,
                    color: FoodGoTheme.primarySoft,
                    child: coAnh
                        ? Image.network(
                            anh,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.fastfood_rounded,
                                color: _mauCam,
                                size: 40,
                              ),
                            ),
                          )
                        : const Center(
                            child: Icon(
                              Icons.fastfood_rounded,
                              color: _mauCam,
                              size: 40,
                            ),
                          ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(21),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.16),
                          ],
                          stops: const [0.6, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 9,
                  top: 9,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          color: Color(0xFFFFB703),
                          size: 13,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'Gợi ý',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mon['tenMonAn']?.toString() ?? 'Món ăn',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: _chuDam,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.storefront_rounded,
                          size: 13,
                          color: FoodGoTheme.inkSubtle,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            kcText.isNotEmpty
                                ? '${mon['tenCuaHang'] ?? 'Cửa hàng'} · $kcText'
                                : (mon['tenCuaHang']?.toString() ?? 'Cửa hàng'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FoodGoTheme.inkMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            giaTienVietNam(mon['gia']),
                            style: const TextStyle(
                              color: _mauCam,
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: FoodGoTheme.buttonGradient,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: FoodGoTheme.brandShadow(
                              alpha: 0.25,
                              blur: 8,
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _theCuaHang(Map<String, dynamic> quan) {
    final anh = quan['hinhAnh']?.toString() ?? '';
    final coAnh = _laUrlHopLe(anh);
    final trangThai = quan['trangThai']?.toString() ?? 'HOAT_DONG';
    final dangMo = trangThai == 'HOAT_DONG';
    final kcText = _dinhDangKhoangCach(quan['khoangCachKm']);

    return InkWell(
      borderRadius: BorderRadius.circular(FoodGoTheme.rLg),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ManHinhChiTietQuan(cuaHang: quan),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 78,
                height: 78,
                color: FoodGoTheme.primarySoft,
                child: coAnh
                    ? Image.network(
                        anh,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.storefront_rounded,
                          color: _mauCam,
                          size: 32,
                        ),
                      )
                    : const Icon(
                        Icons.storefront_rounded,
                        color: _mauCam,
                        size: 32,
                      ),
              ),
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
                          quan['tenCuaHang']?.toString() ?? 'Cửa hàng',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            color: _chuDam,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: dangMo
                              ? FoodGoTheme.successSoft
                              : FoodGoTheme.dangerSoft,
                          borderRadius: BorderRadius.circular(
                            FoodGoTheme.rPill,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: dangMo
                                    ? FoodGoTheme.success
                                    : FoodGoTheme.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              dangMo ? 'Mở cửa' : 'Tạm đóng',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: dangMo
                                    ? FoodGoTheme.success
                                    : FoodGoTheme.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: FoodGoTheme.inkSubtle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          quan['diaChi']?.toString() ?? 'Chưa có địa chỉ',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: FoodGoTheme.inkMuted,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: _mauCam,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          kcText.isNotEmpty
                              ? 'Cách $kcText · Giao nhanh'
                              : 'Đối tác FoodGo · Giao nhanh',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _mauCam,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: FoodGoTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                color: FoodGoTheme.inkSubtle,
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _doiHoTen() async {
    final ctrl = TextEditingController(
      text: _tenHienThi ?? widget.tenNguoiDung,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FoodGoTheme.rXl),
        ),
        title: const Text(
          'Chỉnh sửa họ tên',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 100,
          decoration: FoodGoTheme.inputDecoration(
            labelText: 'Họ và tên',
            hintText: 'Nhập họ và tên của bạn',
            prefixIcon: const Icon(
              Icons.person_outline_rounded,
              color: _mauCam,
              size: 20,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _mauCam),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      ctrl.dispose();
      return;
    }
    final moi = ctrl.text.trim();
    ctrl.dispose();
    if (moi.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Họ tên phải có ít nhất 2 ký tự.')),
      );
      return;
    }
    try {
      await KhachHangApiService().capNhatHoTen(moi);
      if (!mounted) {
        return;
      }
      setState(() => _tenHienThi = moi);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật họ tên thành công.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _xayDungTaiKhoan() {
    final ten = _tenHienThi ?? widget.tenNguoiDung;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        // Profile Header Card
        Container(
          decoration: BoxDecoration(
            gradient: FoodGoTheme.brandGradient,
            borderRadius: BorderRadius.circular(FoodGoTheme.rXl),
            boxShadow: FoodGoTheme.brandShadow(alpha: 0.28, blur: 18),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                top: -35,
                right: -25,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.7),
                          width: 2,
                        ),
                      ),
                      child: AnhDaiDienChung(
                        url: _anhDaiDien,
                        ten: ten,
                        radius: 32,
                        mauNen: Colors.white,
                        mauIcon: _mauCam,
                        hienNutSua: true,
                        onTap: _doiAnhDaiDien,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ten,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Thành viên FoodGo',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _chipHanhDongHoSo(
                                icon: Icons.edit_outlined,
                                label: 'Sửa tên',
                                onTap: _doiHoTen,
                              ),
                              _chipHanhDongHoSo(
                                icon: Icons.camera_alt_outlined,
                                label: 'Đổi ảnh',
                                onTap: _doiAnhDaiDien,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        // Quick Shortcuts Row (4 balanced shortcuts)
        Row(
          children: [
            Expanded(
              child: _nutPhimTatTaiKhoan(
                icon: Icons.confirmation_number_rounded,
                mau: _mauCam,
                nhan: 'Voucher',
                onTap: () => _moManHinhMaGiamGia(boLocBanDau: 'DA_LUU'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _nutPhimTatTaiKhoan(
                icon: Icons.favorite_rounded,
                mau: FoodGoTheme.rose,
                nhan: 'Yêu thích',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ManHinhYeuThich()),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _nutPhimTatTaiKhoan(
                icon: Icons.receipt_long_rounded,
                mau: FoodGoTheme.purple,
                nhan: 'Đơn hàng',
                onTap: () {
                  setState(() => _tab = 3);
                  _donHangKey.currentState?.taiLai();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _nutPhimTatTaiKhoan(
                icon: Icons.location_on_rounded,
                mau: FoodGoTheme.info,
                nhan: 'Địa chỉ',
                onTap: _moChonDiaChi,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),
        Container(
          decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
          child: Column(
            children: [
              _mucTaiKhoan(
                icon: Icons.confirmation_number_outlined,
                mau: _mauCam,
                tieuDe: 'Kho mã giảm giá (Voucher)',
                moTa: 'Lưu ưu đãi FoodGo và xem các mã bạn đã lưu',
                onTap: () => _moManHinhMaGiamGia(boLocBanDau: 'DA_LUU'),
              ),
              const Divider(height: 1, indent: 68, endIndent: 16),
              _mucTaiKhoan(
                icon: Icons.favorite_outline_rounded,
                mau: FoodGoTheme.rose,
                tieuDe: 'Yêu thích & Quán theo dõi',
                moTa: 'Xem món ăn đã lưu và cửa hàng đang theo dõi',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ManHinhYeuThich()),
                  );
                },
              ),
              const Divider(height: 1, indent: 68, endIndent: 16),
              _mucTaiKhoan(
                icon: Icons.chat_bubble_outline_rounded,
                mau: FoodGoTheme.success,
                tieuDe: 'Tin nhắn với cửa hàng',
                moTa: 'Xem lại các cuộc trò chuyện với quán ăn',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ManHinhDanhSachTinNhan(),
                    ),
                  );
                },
              ),
              const Divider(height: 1, indent: 68, endIndent: 16),
              _mucTaiKhoan(
                icon: Icons.location_on_outlined,
                mau: FoodGoTheme.info,
                tieuDe: 'Địa chỉ giao hàng',
                moTa: 'Thêm, sửa, xóa và chọn địa chỉ mặc định',
                onTap: _moChonDiaChi,
              ),
              const Divider(height: 1, indent: 68, endIndent: 16),
              _mucTaiKhoan(
                icon: Icons.security_rounded,
                mau: const Color(0xFF0284C7),
                tieuDe: 'Bảo mật & Đăng nhập',
                moTa: 'Đổi số điện thoại, liên kết Google và mật khẩu',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ManHinhBaoMatTaiKhoan(),
                    ),
                  );
                },
              ),
              const Divider(height: 1, indent: 68, endIndent: 16),
              _mucTaiKhoan(
                icon: Icons.flag_outlined,
                mau: FoodGoTheme.warning,
                tieuDe: 'Báo cáo & Khiếu nại',
                moTa: 'Gửi phản ánh và xem kết quả xử lý của Admin',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ManHinhBaoCao()),
                  );
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: FoodGoTheme.danger,
              side: BorderSide(
                color: FoodGoTheme.danger.withValues(alpha: 0.35),
                width: 1.2,
              ),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
              ),
            ),
            onPressed: widget.dangDangXuat ? null : widget.onDangXuat,
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: Text(
              widget.dangDangXuat ? 'Đang đăng xuất...' : 'Đăng xuất tài khoản',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chipHanhDongHoSo({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _nutPhimTatTaiKhoan({
    required IconData icon,
    required Color mau,
    required String nhan,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
      decoration: FoodGoTheme.cardDecoration(radius: 18),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: mau.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: mau, size: 21),
          ),
          const SizedBox(height: 6),
          Text(
            nhan,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 11.5,
              color: _chuDam,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _mucTaiKhoan({
    required IconData icon,
    required Color mau,
    required String tieuDe,
    required String moTa,
    required VoidCallback onTap,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
    leading: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: mau.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: mau, size: 21),
    ),
    title: Text(
      tieuDe,
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 14.5,
        color: _chuDam,
      ),
    ),
    subtitle: Text(
      moTa,
      style: const TextStyle(fontSize: 12, color: FoodGoTheme.inkMuted),
    ),
    trailing: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: FoodGoTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(
        Icons.chevron_right_rounded,
        color: FoodGoTheme.inkSubtle,
        size: 18,
      ),
    ),
    onTap: onTap,
  );
}
