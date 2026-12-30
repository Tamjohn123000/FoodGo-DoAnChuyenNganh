import 'package:material_ui/material_ui.dart';

import '../services/khach_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../services/tuong_tac_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import 'man_hinh_bao_cao.dart';
import 'man_hinh_chi_tiet_mon_an.dart';
import 'man_hinh_gio_hang.dart';
import 'man_hinh_ma_giam_gia.dart';
import 'man_hinh_tin_nhan.dart';

class ManHinhChiTietQuan extends StatefulWidget {
  final Map<String, dynamic> cuaHang;

  const ManHinhChiTietQuan({super.key, required this.cuaHang});

  @override
  State<ManHinhChiTietQuan> createState() => _ManHinhChiTietQuanState();
}

class _ManHinhChiTietQuanState extends State<ManHinhChiTietQuan> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = MonAnApiService();

  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _monAn = [];
  int _tabQuan = 0;
  String _danhMucChon = '';
  bool _dangTheoDoi = false;
  late Map<String, dynamic> _cuaHangHienTai;
  double _diemTb = 0;
  List<Map<String, dynamic>> _danhGia = [];

  @override
  void initState() {
    super.initState();
    _cuaHangHienTai = Map<String, dynamic>.from(widget.cuaHang);
    _taiMonAn();
  }

  Future<void> _taiMonAn() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    try {
      final tatCaMon = await _api.layMonAn();
      final maCuaHang = int.tryParse('${_cuaHangHienTai['maCuaHang']}');
      final monTheoQuan = tatCaMon.where((mon) {
        final maMonQuan = int.tryParse('${mon['maCuaHang']}');
        return maMonQuan == maCuaHang;
      }).toList();

      Map<String, dynamic>? cuaHangMoi;
      if (maCuaHang != null) {
        try {
          final dsQuan = await _api.layCuaHang();
          for (final q in dsQuan) {
            if (int.tryParse('${q['maCuaHang']}') == maCuaHang) {
              cuaHangMoi = Map<String, dynamic>.from(q);
              break;
            }
          }
        } catch (_) {}
      }

      if (!mounted) {
        return;
      }

      Map<String, dynamic> dgData = {};
      var theoDoi = false;
      if (maCuaHang != null) {
        try {
          dgData = await TuongTacApiService().danhGiaCuaHang(maCuaHang);
        } catch (_) {}
        try {
          final dsTheoDoi = await KhachHangApiService().cuaHangTheoDoi();
          theoDoi = dsTheoDoi.any(
            (x) => (x['maCuaHang'] as num?)?.toInt() == maCuaHang,
          );
        } catch (_) {}
      }

      if (!mounted) {
        return;
      }

      setState(() {
        if (cuaHangMoi != null) {
          _cuaHangHienTai = {..._cuaHangHienTai, ...cuaHangMoi};
        }
        _monAn = monTheoQuan;
        _dangTheoDoi = theoDoi;
        _diemTb = (dgData['diemTrungBinh'] as num?)?.toDouble() ?? 0;
        _danhGia = (dgData['danhSach'] as List? ?? [])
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
        _dangTai = false;
      });
    }
  }

  Future<void> _doiTheoDoi() async {
    final maCuaHang = int.tryParse('${widget.cuaHang['maCuaHang']}');
    if (maCuaHang == null) {
      return;
    }
    final moi = !_dangTheoDoi;
    try {
      await KhachHangApiService().luuCuaHang(maCuaHang, moi);
      if (!mounted) {
        return;
      }
      setState(() => _dangTheoDoi = moi);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            moi ? 'Đã theo dõi cửa hàng.' : 'Đã bỏ theo dõi cửa hàng.',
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

  Future<void> _moMon(Map<String, dynamic> mon) async {
    final maMon = int.tryParse('${mon['maMonAn']}');
    if (maMon == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ManHinhChiTietMonAn(maMonAn: maMon)),
    );
  }

  List<String> get _danhMuc => _monAn
      .map((e) => e['tenDanhMuc']?.toString().trim() ?? '')
      .where((e) => e.isNotEmpty)
      .toSet()
      .toList();

  List<Map<String, dynamic>> get _monHienThi {
    if (_danhMucChon.isEmpty) return _monAn;
    return _monAn
        .where(
          (m) => (m['tenDanhMuc']?.toString().trim() ?? '') == _danhMucChon,
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final tenQuan = _cuaHangHienTai['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final diaChi = _cuaHangHienTai['diaChi']?.toString() ?? '';
    final anhQuan = _cuaHangHienTai['hinhAnh']?.toString().trim() ?? '';
    final coAnhQuan = coUrlAnhHopLe(anhQuan);
    final trangThai = _cuaHangHienTai['trangThai']?.toString() ?? 'HOAT_DONG';
    final dangMo = trangThai == 'HOAT_DONG';
    final bannerAnh = coAnhQuan
        ? anhQuan
        : _monAn
              .map((e) => e['hinhAnh']?.toString() ?? '')
              .firstWhere((e) => coUrlAnhHopLe(e), orElse: () => '');
    final dsDanhMuc = _danhMuc;
    final dsMon = _monHienThi;

    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      body: _dangTai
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
                        onPressed: _taiMonAn,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Tải lại'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Stack(
              children: [
                RefreshIndicator(
                  color: _mauCam,
                  onRefresh: _taiMonAn,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      // Hero Banner
                      SizedBox(
                        height: 228,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            coUrlAnhHopLe(bannerAnh)
                                ? Image.network(
                                    bannerAnh,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        _bannerMacDinh(),
                                  )
                                : _bannerMacDinh(),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0x55000000),
                                    Colors.transparent,
                                    Color(0x66000000),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Overlapping Store Card
                      Transform.translate(
                        offset: const Offset(0, -26),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: FoodGoTheme.cardDecoration(
                                  radius: FoodGoTheme.rXl,
                                ).copyWith(boxShadow: FoodGoTheme.cardShadow),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: FoodGoTheme.primaryBorder,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: AnhDaiDienChung(
                                            url: anhQuan,
                                            ten: tenQuan,
                                            radius: 28,
                                            iconMacDinh:
                                                Icons.storefront_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: dangMo
                                                          ? FoodGoTheme
                                                                .successSoft
                                                          : FoodGoTheme
                                                                .dangerSoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            FoodGoTheme.rPill,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      dangMo
                                                          ? 'Đang mở cửa'
                                                          : 'Tạm đóng cửa',
                                                      style: TextStyle(
                                                        color: dangMo
                                                            ? FoodGoTheme
                                                                  .success
                                                            : FoodGoTheme
                                                                  .danger,
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: FoodGoTheme
                                                          .primarySoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            FoodGoTheme.rPill,
                                                          ),
                                                    ),
                                                    child: const Text(
                                                      'Đối tác FoodGo',
                                                      style: TextStyle(
                                                        color: _mauCam,
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                tenQuan,
                                                style: const TextStyle(
                                                  fontSize: 19,
                                                  fontWeight: FontWeight.w900,
                                                  color: FoodGoTheme.ink,
                                                  letterSpacing: -0.3,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (diaChi.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Padding(
                                            padding: EdgeInsets.only(top: 1.5),
                                            child: Icon(
                                              Icons.location_on_outlined,
                                              size: 16,
                                              color: FoodGoTheme.inkSubtle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              diaChi,
                                              style: const TextStyle(
                                                color: FoodGoTheme.inkMuted,
                                                fontSize: 13,
                                                height: 1.35,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: FoodGoTheme.warningSoft,
                                            borderRadius: BorderRadius.circular(
                                              FoodGoTheme.rPill,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.star_rounded,
                                                color: Color(0xFFF59E0B),
                                                size: 17,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                _danhGia.isEmpty
                                                    ? 'Mới mở'
                                                    : '$_diemTb (${_danhGia.length})',
                                                style: const TextStyle(
                                                  color: FoodGoTheme.ink,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Spacer(),
                                        InkWell(
                                          borderRadius: BorderRadius.circular(
                                            FoodGoTheme.rPill,
                                          ),
                                          onTap: () => Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const ManHinhMaGiamGia(),
                                            ),
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: FoodGoTheme.primarySoft,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    FoodGoTheme.rPill,
                                                  ),
                                              border: Border.all(
                                                color:
                                                    FoodGoTheme.primaryBorder,
                                              ),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .confirmation_number_rounded,
                                                  size: 15,
                                                  color: _mauCam,
                                                ),
                                                SizedBox(width: 5),
                                                Text(
                                                  'Kho voucher',
                                                  style: TextStyle(
                                                    color: _mauCam,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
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
                              // Segmented Tabs
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: FoodGoTheme.cardDecoration(
                                  radius: 15,
                                ),
                                child: Row(
                                  children: [
                                    _nutTabQuan(
                                      0,
                                      'Thực đơn (${_monAn.length})',
                                      Icons.restaurant_menu_rounded,
                                    ),
                                    const SizedBox(width: 4),
                                    _nutTabQuan(
                                      1,
                                      'Đánh giá (${_danhGia.length})',
                                      Icons.star_rounded,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (_tabQuan == 0) ...[
                                if (dsDanhMuc.length > 1) ...[
                                  SizedBox(
                                    height: 38,
                                    child: ListView(
                                      scrollDirection: Axis.horizontal,
                                      children: [
                                        _chipDanhMuc('', 'Tất cả'),
                                        for (final dm in dsDanhMuc) ...[
                                          const SizedBox(width: 8),
                                          _chipDanhMuc(dm, dm),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (dsMon.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(28),
                                    decoration: FoodGoTheme.cardDecoration(
                                      radius: FoodGoTheme.rLg,
                                    ),
                                    child: const Center(
                                      child: Text(
                                        'Quán chưa có món ăn nào trong mục này.',
                                        style: TextStyle(
                                          color: FoodGoTheme.inkMuted,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  ...dsMon.map(_theMon),
                              ] else
                                _danhSachDanhGia(),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Floating translucent top bar
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                      child: Row(
                        children: [
                          _nutTron(
                            icon: Icons.arrow_back_rounded,
                            onTap: () => Navigator.pop(context),
                          ),
                          const Spacer(),
                          _nutTron(
                            icon: Icons.shopping_cart_outlined,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                    appBar: AppBar(title: const Text('Quay lại cửa hàng')),
                                    body: const ManHinhGioHang(),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          _nutTron(
                            icon: _dangTheoDoi
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            mauIcon: _dangTheoDoi
                                ? FoodGoTheme.rose
                                : Colors.white,
                            onTap: _doiTheoDoi,
                          ),
                          const SizedBox(width: 8),
                          _nutTron(
                            icon: Icons.chat_bubble_outline_rounded,
                            onTap: () {
                              final ma = int.tryParse(
                                '${widget.cuaHang['maCuaHang']}',
                              );
                              if (ma == null) return;
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ManHinhPhongChat(
                                    maCuaHang: ma,
                                    tieuDe: tenQuan,
                                    anhDoiTac: coAnhQuan ? anhQuan : null,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          _nutTron(
                            icon: Icons.flag_outlined,
                            onTap: () {
                              final ma = int.tryParse(
                                '${widget.cuaHang['maCuaHang']}',
                              );
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ManHinhBaoCao(
                                    maCuaHangMacDinh: ma,
                                    loaiMacDinh: 'BAO_CAO_QUAN',
                                    moFormNgay: true,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _nutTabQuan(int index, String label, IconData icon) {
    final active = _tabQuan == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _tabQuan = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: active ? FoodGoTheme.buttonGradient : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? Colors.white : FoodGoTheme.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : FoodGoTheme.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chipDanhMuc(String value, String label) {
    final selected = _danhMucChon == value;
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      selectedColor: _mauCam,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? _mauCam : FoodGoTheme.border),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : FoodGoTheme.inkMuted,
        ),
      ),
      onSelected: (_) => setState(() => _danhMucChon = value),
    );
  }

  Widget _danhSachDanhGia() {
    if (_danhGia.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
        decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
        child: const Column(
          children: [
            Icon(
              Icons.rate_review_outlined,
              size: 46,
              color: FoodGoTheme.inkSubtle,
            ),
            SizedBox(height: 10),
            Text(
              'Cửa hàng chưa có đánh giá nào.',
              style: TextStyle(
                color: FoodGoTheme.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _danhGia.map((dg) {
        final sao = (dg['soSao'] as num?)?.toInt() ?? 0;
        final ph = dg['phanHoiCuaQuan']?.toString() ?? '';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnhDaiDienChung(
                    url: dg['anhNguoiDanhGia'],
                    ten: dg['tenNguoiDanhGia']?.toString(),
                    radius: 18,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dg['tenNguoiDanhGia']?.toString() ?? 'Khách hàng',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: FoodGoTheme.ink,
                          ),
                        ),
                        if ((dg['tenMonAn']?.toString() ?? '').isNotEmpty)
                          Text(
                            'Món: ${dg['tenMonAn']}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: FoodGoTheme.inkMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < sao
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: const Color(0xFFF59E0B),
                      ),
                    ),
                  ),
                ],
              ),
              if ((dg['noiDung']?.toString() ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  dg['noiDung'].toString(),
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: FoodGoTheme.ink,
                    height: 1.35,
                  ),
                ),
              ],
              if (ph.isNotEmpty)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: FoodGoTheme.primarySoft,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: FoodGoTheme.primaryBorder),
                  ),
                  child: Text(
                    'Phản hồi của quán: $ph',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: FoodGoTheme.ink,
                    ),
                  ),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _bannerMacDinh() {
    return Container(
      decoration: const BoxDecoration(gradient: FoodGoTheme.brandGradient),
      child: const Center(
        child: Icon(Icons.storefront_rounded, color: Colors.white, size: 68),
      ),
    );
  }

  Widget _nutTron({
    required IconData icon,
    required VoidCallback onTap,
    Color mauIcon = Colors.white,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(50),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.36),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Icon(icon, color: mauIcon, size: 20),
      ),
    );
  }

  Widget _theMon(Map<String, dynamic> mon) {
    final anh = mon['hinhAnh']?.toString() ?? '';
    final coAnh = coUrlAnhHopLe(anh);
    final moTa = mon['moTa']?.toString().trim() ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(FoodGoTheme.rLg),
      onTap: () => _moMon(mon),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.all(12),
        decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 88,
                height: 88,
                color: FoodGoTheme.primarySoft,
                child: coAnh
                    ? Image.network(
                        anh,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.fastfood_rounded,
                          color: _mauCam,
                          size: 32,
                        ),
                      )
                    : const Icon(
                        Icons.fastfood_rounded,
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
                  Text(
                    mon['tenMonAn']?.toString() ?? 'Món ăn',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: FoodGoTheme.ink,
                      height: 1.25,
                    ),
                  ),
                  if (moTa.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      moTa,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: FoodGoTheme.inkMuted,
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          giaTienVietNam(mon['gia']),
                          style: const TextStyle(
                            fontSize: 16.5,
                            color: _mauCam,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => _moMon(mon),
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            gradient: FoodGoTheme.buttonGradient,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: FoodGoTheme.brandShadow(
                              alpha: 0.25,
                              blur: 8,
                            ),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
