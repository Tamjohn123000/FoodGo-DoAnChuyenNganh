import 'package:material_ui/material_ui.dart';

import '../services/khach_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import 'man_hinh_chi_tiet_mon_an.dart';
import 'man_hinh_chi_tiet_quan.dart';

class ManHinhYeuThich extends StatefulWidget {
  const ManHinhYeuThich({super.key});

  @override
  State<ManHinhYeuThich> createState() => _ManHinhYeuThichState();
}

class _ManHinhYeuThichState extends State<ManHinhYeuThich> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = KhachHangApiService();

  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _monAn = [];
  List<Map<String, dynamic>> _cuaHang = [];

  @override
  void initState() {
    super.initState();
    _taiDuLieu();
  }

  Future<void> _taiDuLieu() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final kq = await Future.wait([_api.monYeuThich(), _api.cuaHangTheoDoi()]);
      if (!mounted) {
        return;
      }
      setState(() {
        _monAn = kq[0];
        _cuaHang = kq[1];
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

  Future<void> _boLuuMon(int id) async {
    try {
      await _api.luuMon(id, false);
      if (!mounted) {
        return;
      }
      setState(() {
        _monAn.removeWhere((x) => (x['maMonAn'] as num?)?.toInt() == id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã bỏ khỏi danh sách món yêu thích.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _boTheoDoiQuan(int id) async {
    try {
      await _api.luuCuaHang(id, false);
      if (!mounted) {
        return;
      }
      setState(() {
        _cuaHang.removeWhere((x) => (x['maCuaHang'] as num?)?.toInt() == id);
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã bỏ theo dõi cửa hàng.')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _trangTrong({
    required IconData icon,
    required String tieuDe,
    required String moTa,
  }) {
    return RefreshIndicator(
      color: _mauCam,
      onRefresh: _taiDuLieu,
      child: ListView(
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 90),
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: FoodGoTheme.roseSoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: FoodGoTheme.rose.withValues(alpha: 0.16),
                  width: 2,
                ),
              ),
              child: Icon(icon, size: 42, color: FoodGoTheme.rose),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            tieuDe,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: FoodGoTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            moTa,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: FoodGoTheme.inkMuted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: FoodGoTheme.background,
        appBar: AppBar(
          title: const Text('Yêu thích & Theo dõi'),
          actions: [
            IconButton(
              tooltip: 'Làm mới',
              onPressed: _dangTai ? null : _taiDuLieu,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: FoodGoTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: FoodGoTheme.softShadow,
                ),
                labelColor: _mauCam,
                unselectedLabelColor: FoodGoTheme.inkMuted,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                tabs: [
                  Tab(text: 'Món yêu thích (${_monAn.length})'),
                  Tab(text: 'Quán theo dõi (${_cuaHang.length})'),
                ],
              ),
            ),
          ),
        ),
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
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: const BoxDecoration(
                            color: FoodGoTheme.dangerSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.error_outline_rounded,
                            color: FoodGoTheme.danger,
                            size: 32,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _loi!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: FoodGoTheme.inkMuted),
                        ),
                        const SizedBox(height: 14),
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
            : TabBarView(children: [_tabMonAn(), _tabCuaHang()]),
      ),
    );
  }

  Widget _tabMonAn() {
    if (_monAn.isEmpty) {
      return _trangTrong(
        icon: Icons.favorite_border_rounded,
        tieuDe: 'Chưa có món yêu thích',
        moTa:
            'Chạm vào biểu tượng trái tim trên món ăn bạn thích để lưu lại và đặt nhanh lần sau.',
      );
    }
    return RefreshIndicator(
      color: _mauCam,
      onRefresh: _taiDuLieu,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        itemCount: _monAn.length,
        itemBuilder: (_, i) {
          final m = _monAn[i];
          final id = (m['maMonAn'] as num).toInt();
          final anh = m['hinhAnh']?.toString() ?? '';
          final coAnh = coUrlAnhHopLe(anh);

          return InkWell(
            borderRadius: BorderRadius.circular(FoodGoTheme.rLg),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ManHinhChiTietMonAn(maMonAn: id),
                ),
              );
              _taiDuLieu();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(12),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 74,
                      height: 74,
                      color: FoodGoTheme.primarySoft,
                      child: coAnh
                          ? Image.network(
                              anh,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.fastfood_rounded,
                                color: _mauCam,
                                size: 30,
                              ),
                            )
                          : const Icon(
                              Icons.fastfood_rounded,
                              color: _mauCam,
                              size: 30,
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['tenMonAn']?.toString() ?? 'Món ăn',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: FoodGoTheme.ink,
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
                                m['tenCuaHang']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: FoodGoTheme.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          giaTienVietNam(m['gia']),
                          style: const TextStyle(
                            color: _mauCam,
                            fontWeight: FontWeight.w900,
                            fontSize: 15.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bỏ yêu thích',
                    onPressed: () => _boLuuMon(id),
                    style: IconButton.styleFrom(
                      backgroundColor: FoodGoTheme.roseSoft,
                      foregroundColor: FoodGoTheme.rose,
                    ),
                    icon: const Icon(Icons.favorite_rounded, size: 20),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tabCuaHang() {
    if (_cuaHang.isEmpty) {
      return _trangTrong(
        icon: Icons.storefront_outlined,
        tieuDe: 'Chưa theo dõi quán nào',
        moTa:
            'Theo dõi các cửa hàng ruột để ghé xem thực đơn và ưu đãi bất cứ lúc nào.',
      );
    }
    return RefreshIndicator(
      color: _mauCam,
      onRefresh: _taiDuLieu,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        itemCount: _cuaHang.length,
        itemBuilder: (_, i) {
          final q = _cuaHang[i];
          final id = (q['maCuaHang'] as num).toInt();
          final tenQuan = q['tenCuaHang']?.toString() ?? 'Cửa hàng';
          final anhQuan = q['hinhAnh']?.toString().trim();

          return InkWell(
            borderRadius: BorderRadius.circular(FoodGoTheme.rLg),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ManHinhChiTietQuan(cuaHang: q),
                ),
              );
              _taiDuLieu();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(13),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Row(
                children: [
                  AnhDaiDienChung(
                    url: anhQuan,
                    ten: tenQuan,
                    radius: 28,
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
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            color: FoodGoTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1.5),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: FoodGoTheme.inkSubtle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                q['diaChi']?.toString() ?? 'Chưa có địa chỉ',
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
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Bỏ theo dõi',
                    onPressed: () => _boTheoDoiQuan(id),
                    style: IconButton.styleFrom(
                      backgroundColor: FoodGoTheme.roseSoft,
                      foregroundColor: FoodGoTheme.rose,
                    ),
                    icon: const Icon(Icons.favorite_rounded, size: 20),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
