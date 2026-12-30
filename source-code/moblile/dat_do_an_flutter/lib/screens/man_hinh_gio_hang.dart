import 'package:material_ui/material_ui.dart';

import '../services/gio_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import '../theme/app_theme.dart';
import 'man_hinh_chi_tiet_mon_an.dart';
import 'man_hinh_xac_nhan_dat_hang.dart';

List<Map<String, dynamic>> _trichXuatDanhSach(
  dynamic raw,
  List<String> goiYKey,
) {
  if (raw is List) {
    final out = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is Map) {
        final m = Map<String, dynamic>.from(item);
        // Nếu phần tử là nhóm topping chứa danh sách con `topping` hoặc `toppings`
        final subList = m['topping'] ?? m['toppings'] ?? m['danhSachTopping'];
        if (subList is List &&
            (m.containsKey('nhomTopping') ||
                m.containsKey('maNhomTopping') ||
                m.containsKey('tenNhom'))) {
          final nhomTen = m['tenNhom']?.toString().trim();
          final maxSl = (m['soLuongToiDa'] as num?)?.toInt();
          for (final sub in subList.whereType<Map>()) {
            final tpMap = Map<String, dynamic>.from(sub);
            if (nhomTen != null && nhomTen.isNotEmpty) {
              tpMap['_tenNhom'] = nhomTen;
            }
            if (maxSl != null && maxSl > 0) {
              tpMap['_soLuongToiDa'] = maxSl;
            }
            out.add(tpMap);
          }
          continue;
        }
        out.add(m);
      }
    }
    return out;
  }
  if (raw is Map) {
    for (final k in goiYKey) {
      final v = raw[k];
      if (v != null) {
        final extracted = _trichXuatDanhSach(v, goiYKey);
        if (extracted.isNotEmpty) {
          return extracted;
        }
      }
    }
    for (final v in raw.values) {
      if (v is List && v.isNotEmpty) {
        final extracted = _trichXuatDanhSach(v, goiYKey);
        if (extracted.isNotEmpty) {
          return extracted;
        }
      }
    }
  }
  return [];
}

int? _layIdTopping(Map tp) {
  for (final k in ['maTopping', 'MaTopping', 'id', 'maTuyChon', 'ma']) {
    final v = tp[k];
    if (v is num) {
      return v.toInt();
    }
    if (v != null) {
      final parsed = int.tryParse(v.toString());
      if (parsed != null) {
        return parsed;
      }
    }
  }
  return null;
}

String _layTenTopping(Map tp) {
  for (final k in ['tenTopping', 'TenTopping', 'ten', 'name', 'tieuDe']) {
    final v = tp[k]?.toString().trim();
    if (v != null && v.isNotEmpty) {
      return v;
    }
  }
  return 'Topping';
}

num _layGiaTopping(Map tp) {
  for (final k in ['giaThem', 'GiaThem', 'gia', 'donGia', 'price']) {
    final v = tp[k];
    if (v is num) {
      return v;
    }
    if (v != null) {
      final parsed = num.tryParse(v.toString());
      if (parsed != null) {
        return parsed;
      }
    }
  }
  return 0;
}



class ManHinhGioHang extends StatefulWidget {
  const ManHinhGioHang({super.key});

  @override
  State<ManHinhGioHang> createState() => ManHinhGioHangState();
}

class ManHinhGioHangState extends State<ManHinhGioHang> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  final _api = GioHangApiService();
  bool _dangTai = true;
  bool _dangSua = false;
  String? _loi;
  List<Map<String, dynamic>> _gioHang = [];

  @override
  void initState() {
    super.initState();
    taiLai();
  }

  Future<void> taiLai() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final gio = await _api.layGioHang();
      if (!mounted) {
        return;
      }
      setState(() {
        _gioHang = gio;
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

  int get _tongSoPhan {
    var tong = 0;
    for (final gio in _gioHang) {
      final items = (gio['chiTiet'] as List<dynamic>? ?? []);
      for (final item in items.whereType<Map>()) {
        tong += (item['soLuong'] as num?)?.toInt() ?? 0;
      }
    }
    return tong;
  }

  Future<void> _thaySoLuong(int id, int soLuong) async {
    if (_dangSua || soLuong < 1 || soLuong > 99) {
      return;
    }
    setState(() => _dangSua = true);
    try {
      await _api.capNhat(id, soLuong);
      await taiLai();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _dangSua = false);
      }
    }
  }

  Future<void> _xoaMon(int id, String tenMon) async {
    if (_dangSua) {
      return;
    }
    final xacNhan = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa món khỏi giỏ?'),
        content: Text('Bạn muốn xóa "$tenMon" khỏi giỏ hàng?'),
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
    if (xacNhan != true || !mounted) {
      return;
    }
    setState(() => _dangSua = true);
    try {
      await _api.xoaMon(id);
      await taiLai();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _dangSua = false);
      }
    }
  }

  Future<void> _xoaGioCuaHang(int maGioHang, String tenQuan) async {
    if (_dangSua) {
      return;
    }
    final xacNhan = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa giỏ hàng này?'),
        content: Text('Xóa toàn bộ các món đã chọn tại "$tenQuan"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa tất cả'),
          ),
        ],
      ),
    );
    if (xacNhan != true || !mounted) {
      return;
    }
    setState(() => _dangSua = true);
    try {
      await _api.xoaGioHang(maGioHang);
      await taiLai();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã xóa giỏ hàng tại $tenQuan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _dangSua = false);
      }
    }
  }

  Future<void> _datHang(Map<String, dynamic> gio) async {
    if (_dangSua) {
      return;
    }
    final thanhCong = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ManHinhXacNhanDatHang(gioHang: gio)),
    );
    if (thanhCong == true && mounted) {
      await taiLai();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã tạo đơn hàng. Mở tab Đơn hàng để theo dõi.'),
          ),
        );
      }
    }
  }


  Future<void> _chinhSuaTuyChon(Map<String, dynamic> item) async {
    if (_dangSua) {
      return;
    }
    final maChiTietGio = (item['maChiTietGio'] as num).toInt();
    final maMonAn = (item['maMonAn'] as num?)?.toInt();
    if (maMonAn == null) {
      return;
    }

    final tenMon = item['tenMonAn']?.toString() ?? 'Món ăn';
    final messenger = ScaffoldMessenger.maybeOf(context);

    final daLuu = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _DialogTuyChonMonGioHang(
        item: item,
        maChiTietGio: maChiTietGio,
        maMonAn: maMonAn,
        tenMon: tenMon,
        api: _api,
      ),
    );

    if (daLuu == true && mounted) {
      setState(() => _dangSua = true);
      try {
        await taiLai();
        if (mounted) {
          messenger?.showSnackBar(
            SnackBar(content: Text('Đã cập nhật tùy chọn cho "$tenMon".')),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _dangSua = false);
        }
      }
    }
  }

  Widget _anhVuong(
    dynamic urlRaw, {
    double size = 72,
    double radius = 14,
    IconData fallbackIcon = Icons.fastfood,
  }) {
    final url = urlRaw?.toString() ?? '';
    final uri = Uri.tryParse(url);
    final coAnh =
        uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: _mauCamNhat,
        child: coAnh
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(fallbackIcon, color: _mauCam, size: size * 0.45),
              )
            : Icon(fallbackIcon, color: _mauCam, size: size * 0.45),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _mauNen,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: FoodGoTheme.border.withValues(alpha: 0.7),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _mauCamNhat,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.shopping_bag_rounded,
                    color: _mauCam,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Giỏ hàng',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: FoodGoTheme.ink,
                  ),
                ),
                if (!_dangTai && _tongSoPhan > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _mauCamNhat,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_tongSoPhan món',
                      style: const TextStyle(
                        color: _mauCam,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: 'Làm mới giỏ hàng',
                  onPressed: _dangTai ? null : taiLai,
                  icon: const Icon(Icons.refresh, color: _mauCam),
                ),
              ],
            ),
          ),
          if (_dangSua)
            const LinearProgressIndicator(
              minHeight: 2.5,
              color: _mauCam,
              backgroundColor: _mauCamNhat,
            ),
          Expanded(child: _noiDung()),
        ],
      ),
    );
  }

  Widget _noiDung() {
    if (_dangTai) {
      return const Center(child: CircularProgressIndicator(color: _mauCam));
    }
    if (_loi != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 48, color: _mauCam),
              const SizedBox(height: 12),
              Text(_loi!, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _mauCam),
                onPressed: taiLai,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }
    if (_gioHang.isEmpty) {
      return RefreshIndicator(
        color: _mauCam,
        onRefresh: taiLai,
        child: ListView(
          children: [
            const SizedBox(height: 110),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: _mauCamNhat,
                  shape: BoxShape.circle,
                  border: Border.all(color: FoodGoTheme.primaryBorder, width: 2),
                ),
                child: const Icon(
                  Icons.shopping_cart_outlined,
                  size: 48,
                  color: _mauCam,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Giỏ hàng của bạn đang trống',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                'Hãy khám phá thực đơn trên Trang chủ và thêm món yêu thích vào giỏ nhé.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: _mauCam,
      onRefresh: taiLai,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          if (_gioHang.length > 1)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFDF9B)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: Color(0xFFB77900),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bạn đang có món từ nhiều quán. Mỗi cửa hàng sẽ đặt thành một đơn riêng.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF7A5200),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ..._gioHang.map(_theGioHang),
        ],
      ),
    );
  }

  Widget _theGioHang(Map<String, dynamic> gio) {
    final items = (gio['chiTiet'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final maGio = (gio['maGioHang'] as num).toInt();
    final tenQuan = gio['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final diaChiQuan = gio['diaChiCuaHang']?.toString() ?? '';
    final soPhanQuan = items.fold<int>(
      0,
      (sum, e) => sum + ((e['soLuong'] as num?)?.toInt() ?? 0),
    );
    final coMonLoi = items.any((i) => i['conBan'] != true);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header cua hang
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
            child: Row(
              children: [
                _anhVuong(
                  gio['hinhAnhCuaHang'],
                  size: 40,
                  radius: 10,
                  fallbackIcon: Icons.storefront,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tenQuan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (diaChiQuan.isNotEmpty)
                        Text(
                          diaChiQuan,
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
                TextButton.icon(
                  onPressed: _dangSua
                      ? null
                      : () => _xoaGioCuaHang(maGio, tenQuan),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red.shade600,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Xóa giỏ', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFEEEEEE)),

          // Danh sach mon
          ...List.generate(items.length, (idx) {
            final item = items[idx];
            return Column(
              children: [
                _dongMon(item),
                if (idx < items.length - 1)
                  const Divider(
                    height: 1,
                    indent: 14,
                    endIndent: 14,
                    color: Color(0xFFF1F1F1),
                  ),
              ],
            );
          }),

          // Khối tổng kết & nút đặt hàng
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: const BoxDecoration(
              color: Color(0xFFFFFAF8),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
              border: Border(top: BorderSide(color: Color(0xFFF3E4DE))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (coMonLoi)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.red,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Có món ngừng bán hoặc thay đổi tùy chọn. Hãy xóa món đó để đặt hàng.',
                            style: TextStyle(color: Colors.red, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tạm tính ($soPhanQuan phần)',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            giaTienVietNam(gio['tongTien']),
                            style: const TextStyle(
                              color: _mauCam,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Phí giao & ưu đãi ở bước tiếp theo',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.black45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 146,
                      child: FoodGoGradientButton(
                        label: 'Đặt hàng',
                        icon: Icons.shopping_bag_rounded,
                        height: 46,
                        radius: 14,
                        onPressed: _dangSua || items.isEmpty || coMonLoi
                            ? null
                            : () => _datHang(gio),
                      ),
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

  Widget _dongMon(Map<String, dynamic> item) {
    final id = (item['maChiTietGio'] as num).toInt();
    final maMonAn = (item['maMonAn'] as num?)?.toInt();
    final tenMon = item['tenMonAn']?.toString() ?? 'Món ăn';
    final soLuong = (item['soLuong'] as num).toInt();
    final conBan = item['conBan'] == true;
    final tuyChon = moTaTuyChon(item);
    final ghiChu = item['ghiChu']?.toString().trim() ?? '';
    final loiTuyChon = item['loiTuyChon']?.toString();

    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: maMonAn == null
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManHinhChiTietMonAn(maMonAn: maMonAn),
                      ),
                    );
                    taiLai();
                  },
            child: _anhVuong(item['hinhAnh'], size: 72, radius: 14),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        tenMon,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: conBan ? Colors.black87 : Colors.black45,
                          decoration: conBan
                              ? null
                              : TextDecoration.lineThrough,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _dangSua ? null : () => _chinhSuaTuyChon(item),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _mauCamNhat,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.tune, size: 14, color: _mauCam),
                            SizedBox(width: 3),
                            Text(
                              'Chỉnh sửa',
                              style: TextStyle(
                                color: _mauCam,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: _dangSua ? null : () => _xoaMon(id, tenMon),
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: Colors.black45,
                        ),
                      ),
                    ),
                  ],
                ),
                if (tuyChon.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    tuyChon,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Colors.black54,
                      height: 1.3,
                    ),
                  ),
                ],
                if (ghiChu.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.edit_note,
                          size: 14,
                          color: Colors.black54,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            ghiChu,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (loiTuyChon != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    loiTuyChon,
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ] else if (!conBan) ...[
                  const SizedBox(height: 5),
                  const Text(
                    'Món hiện tạm ngừng bán',
                    style: TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          giaTienVietNam(item['thanhTien']),
                          style: const TextStyle(
                            color: _mauCam,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (soLuong > 1)
                          Text(
                            '${giaTienVietNam(item['gia'])} / phần',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.black45,
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F6F8),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE6E6EA)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _dangSua
                                ? null
                                : () {
                                    if (soLuong <= 1) {
                                      _xoaMon(id, tenMon);
                                    } else {
                                      _thaySoLuong(id, soLuong - 1);
                                    }
                                  },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                soLuong <= 1
                                    ? Icons.delete_outline
                                    : Icons.remove,
                                size: 17,
                                color: soLuong <= 1 ? Colors.red : _mauCam,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '$soLuong',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _dangSua || soLuong >= 99
                                ? null
                                : () => _thaySoLuong(id, soLuong + 1),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                gradient: FoodGoTheme.buttonGradient,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.add,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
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
}

class _SheetTuyChonMonGioHang extends StatefulWidget {
  final Map<String, dynamic> item;
  final int maChiTietGio;
  final int maMonAn;
  final String tenMon;
  final GioHangApiService api;

  const _SheetTuyChonMonGioHang({
    required this.item,
    required this.maChiTietGio,
    required this.maMonAn,
    required this.tenMon,
    required this.api,
  });

  @override
  State<_SheetTuyChonMonGioHang> createState() =>
      _SheetTuyChonMonGioHangState();
}

class _SheetTuyChonMonGioHangState extends State<_SheetTuyChonMonGioHang> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  late final TextEditingController _ghiChuCtrl;
  late final num _giaGoc;
  late final int _soLuong;

  int? _chonKhauPhan;
  final Map<int, int> _toppingSoLuong = {};
  List<Map<String, dynamic>> _dsKhauPhan = [];
  List<Map<String, dynamic>> _dsTopping = [];
  num _giaCoBanMon = 0;
  bool _dangTai = true;
  String? _loi;
  bool _dangLuu = false;

  @override
  void initState() {
    super.initState();
    _giaGoc = (widget.item['gia'] as num?) ?? 0;
    _soLuong = (widget.item['soLuong'] as num?)?.toInt() ?? 1;
    _giaCoBanMon = _giaGoc;
    _chonKhauPhan = (widget.item['maKhauPhan'] as num?)?.toInt();

    for (final t in dsTuyChon(widget.item['topping'])) {
      final tid = _layIdTopping(t);
      final tsl = (t['soLuong'] ?? t['SoLuong']) as num?;
      if (tid != null) {
        _toppingSoLuong[tid] = (tsl?.toInt() ?? 1).clamp(1, 20);
      }
    }
    for (final rawId in (widget.item['maToppings'] as List? ?? [])) {
      if (rawId is num) {
        _toppingSoLuong.putIfAbsent(rawId.toInt(), () => 1);
      }
    }

    _ghiChuCtrl = TextEditingController(
      text: widget.item['ghiChu']?.toString() ?? '',
    );
    _taiTuyChon();
  }

  @override
  void dispose() {
    _ghiChuCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiTuyChon() async {
    try {
      final duLieu = await TuyChonMonAnApiService().goi(widget.maMonAn);
      if (!mounted) {
        return;
      }
      final kp = _trichXuatDanhSach(
        duLieu['khauPhan'] ?? duLieu['danhSachKhauPhan'] ?? duLieu,
        ['khauPhan', 'danhSachKhauPhan', 'sizes'],
      );
      final tpRaw =
          duLieu['nhomTopping'] ??
          duLieu['topping'] ??
          duLieu['danhSachTopping'] ??
          duLieu['toppings'] ??
          duLieu;
      final tp = _trichXuatDanhSach(
        tpRaw,
        ['nhomTopping', 'topping', 'danhSachTopping', 'toppings', 'items'],
      );
      final giaApi =
          (duLieu['giaCoBan'] ?? duLieu['giaMonAn'] ?? duLieu['gia']) as num?;

      setState(() {
        _dsKhauPhan = kp;
        _dsTopping = tp;
        if (giaApi != null && giaApi > 0) {
          _giaCoBanMon = giaApi;
        }
        if (_chonKhauPhan == null && kp.isNotEmpty) {
          final macDinh = kp.firstWhere(
            (k) => k['macDinh'] == true,
            orElse: () => kp.first,
          );
          _chonKhauPhan = (macDinh['maKhauPhan'] as num?)?.toInt();
        }
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loi = e.toString().replaceFirst('Exception: ', '');
        _dangTai = false;
      });
    }
  }

  num _tinhThanhTienMoi() {
    num giaKpThem = 0;
    if (_chonKhauPhan != null) {
      for (final k in _dsKhauPhan) {
        if ((k['maKhauPhan'] as num?)?.toInt() == _chonKhauPhan) {
          giaKpThem = (k['giaThem'] ?? k['gia'] ?? 0) as num;
          break;
        }
      }
    }

    num giaTpThem = 0;
    for (final t in _dsTopping) {
      final tid = _layIdTopping(t);
      if (tid != null && _toppingSoLuong.containsKey(tid)) {
        final slTp = _toppingSoLuong[tid] ?? 1;
        giaTpThem += _layGiaTopping(t) * slTp;
      }
    }

    final donGiaMoi = _dsKhauPhan.isEmpty && _dsTopping.isEmpty
        ? _giaGoc
        : (_giaCoBanMon + giaKpThem + giaTpThem);
    return donGiaMoi * _soLuong;
  }

  Future<void> _luu() async {
    if (_dangTai || _dangLuu) {
      return;
    }
    setState(() => _dangLuu = true);
    try {
      await widget.api.capNhatTuyChon(
        widget.maChiTietGio,
        maKhauPhan: _chonKhauPhan,
        maToppings: _toppingSoLuong.keys.toList(),
        toppings: _toppingSoLuong,
        ghiChu: _ghiChuCtrl.text.trim(),
      );
      if (!mounted) {
        return;
      }
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _dangLuu = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final thanhTienMoi = _tinhThanhTienMoi();
    final donGiaMoi = _soLuong > 0 ? (thanhTienMoi / _soLuong) : _giaGoc;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.85;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tùy chỉnh · ${widget.tenMon}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$_soLuong phần · ${giaTienVietNam(donGiaMoi)}/phần',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _mauCam,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _dangLuu
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            Navigator.of(context).pop(false);
                          },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            Flexible(
              child: _dangTai
                  ? const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(
                        child: CircularProgressIndicator(color: _mauCam),
                      ),
                    )
                  : _loi != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _loi!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_dsKhauPhan.isNotEmpty) ...[
                            const Text(
                              'Khẩu phần / Size',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._dsKhauPhan.map((kp) {
                              final kid = (kp['maKhauPhan'] as num?)?.toInt();
                              final tenKp =
                                  kp['tenKhauPhan']?.toString() ?? 'Size';
                              final giaThem =
                                  (kp['giaThem'] ?? kp['gia'] ?? 0) as num;
                              final daChon =
                                  kid != null && kid == _chonKhauPhan;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: daChon
                                      ? _mauCamNhat
                                      : const Color(0xFFF8F8FA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: daChon
                                        ? _mauCam
                                        : const Color(0xFFE6E6EA),
                                    width: daChon ? 1.5 : 1,
                                  ),
                                ),
                                child: RadioListTile<int>(
                                  value: kid ?? -1,
                                  groupValue: _chonKhauPhan,
                                  activeColor: _mauCam,
                                  dense: true,
                                  title: Text(
                                    tenKp,
                                    style: TextStyle(
                                      fontWeight: daChon
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: giaThem > 0
                                      ? Text(
                                          '+ ${giaTienVietNam(giaThem)}',
                                          style: const TextStyle(
                                            color: _mauCam,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        )
                                      : const Text('Tiêu chuẩn'),
                                  onChanged: kid == null
                                      ? null
                                      : (v) =>
                                            setState(() => _chonKhauPhan = v),
                                ),
                              );
                            }),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Topping thêm',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_dsTopping.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6F6F8),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Món này hiện chưa có topping cấu hình. Bạn có thể đổi size hoặc ghi thêm yêu cầu ở ô Ghi chú bên dưới.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black54,
                                ),
                              ),
                            )
                          else ...[
                            ..._dsTopping.map((tp) {
                              final tid = _layIdTopping(tp);
                              if (tid == null) {
                                return const SizedBox.shrink();
                              }
                              final tenTp = _layTenTopping(tp);
                              final giaTp = _layGiaTopping(tp);
                              final maxTp =
                                  ((tp['_soLuongToiDa'] as num?)?.toInt() ??
                                          20)
                                      .clamp(1, 20);
                              final slTp = _toppingSoLuong[tid] ?? 0;
                              final chon = slTp > 0;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: chon
                                      ? _mauCamNhat
                                      : const Color(0xFFF8F8FA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: chon
                                        ? _mauCam
                                        : const Color(0xFFE6E6EA),
                                    width: chon ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tenTp,
                                            style: TextStyle(
                                              fontWeight: chon
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            [
                                              giaTp > 0
                                                  ? '+ ${giaTienVietNam(giaTp)}'
                                                  : 'Miễn phí',
                                              if ((tp['_tenNhom'] ?? '')
                                                  .toString()
                                                  .isNotEmpty)
                                                tp['_tenNhom'].toString(),
                                            ].join(' · '),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: _mauCam,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!chon)
                                      OutlinedButton(
                                        onPressed: _dangLuu
                                            ? null
                                            : () => setState(
                                                () => _toppingSoLuong[tid] = 1,
                                              ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: _mauCam,
                                          side: const BorderSide(
                                            color: _mauCam,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        child: const Text('+ Thêm'),
                                      )
                                    else
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          InkWell(
                                            onTap: _dangLuu
                                                ? null
                                                : () => setState(() {
                                                    if (slTp <= 1) {
                                                      _toppingSoLuong
                                                          .remove(tid);
                                                    } else {
                                                      _toppingSoLuong[tid] =
                                                          slTp - 1;
                                                    }
                                                  }),
                                            child: const Padding(
                                              padding: EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.remove_circle_outline,
                                                color: _mauCam,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            child: Text(
                                              '$slTp',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: _dangLuu || slTp >= maxTp
                                                ? null
                                                : () => setState(
                                                    () => _toppingSoLuong[tid] =
                                                        slTp + 1,
                                                  ),
                                            child: const Padding(
                                              padding: EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.add_circle,
                                                color: _mauCam,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Ghi chú cho món',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _ghiChuCtrl,
                            maxLength: 255,
                            enabled: !_dangLuu,
                            decoration: InputDecoration(
                              hintText: 'Ví dụ: Ít đá, nhiều sốt, không hành...',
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
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Thành tiền mới',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                          Text(
                            giaTienVietNam(thanhTienMoi),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _mauCam,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: _dangTai || _dangLuu ? null : _luu,
                      style: FilledButton.styleFrom(
                        backgroundColor: _mauCam,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _dangLuu
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Lưu tùy chọn',
                              style: TextStyle(fontWeight: FontWeight.w800),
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
  }
}

class _DialogTuyChonMonGioHang extends StatefulWidget {
  final Map<String, dynamic> item;
  final int maChiTietGio;
  final int maMonAn;
  final String tenMon;
  final GioHangApiService api;

  const _DialogTuyChonMonGioHang({
    required this.item,
    required this.maChiTietGio,
    required this.maMonAn,
    required this.tenMon,
    required this.api,
  });

  @override
  State<_DialogTuyChonMonGioHang> createState() =>
      _DialogTuyChonMonGioHangState();
}

class _DialogTuyChonMonGioHangState
    extends State<_DialogTuyChonMonGioHang> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  late final TextEditingController _ghiChuCtrl;
  late final num _giaGoc;
  late final int _soLuong;

  int? _chonKhauPhan;
  final Map<int, int> _toppingSoLuong = {};
  List<Map<String, dynamic>> _dsKhauPhan = [];
  List<Map<String, dynamic>> _dsTopping = [];
  num _giaCoBanMon = 0;
  bool _dangTai = true;
  String? _loi;
  bool _dangLuu = false;

  @override
  void initState() {
    super.initState();
    _giaGoc = (widget.item['gia'] as num?) ?? 0;
    _soLuong = (widget.item['soLuong'] as num?)?.toInt() ?? 1;
    _giaCoBanMon = _giaGoc;
    _chonKhauPhan = (widget.item['maKhauPhan'] as num?)?.toInt();

    for (final t in dsTuyChon(widget.item['topping'])) {
      final tid = _layIdTopping(t);
      final tsl = (t['soLuong'] ?? t['SoLuong']) as num?;
      if (tid != null) {
        _toppingSoLuong[tid] = (tsl?.toInt() ?? 1).clamp(1, 20);
      }
    }
    for (final rawId in (widget.item['maToppings'] as List? ?? [])) {
      if (rawId is num) {
        _toppingSoLuong.putIfAbsent(rawId.toInt(), () => 1);
      }
    }

    _ghiChuCtrl = TextEditingController(
      text: widget.item['ghiChu']?.toString() ?? '',
    );
    _taiTuyChon();
  }

  @override
  void dispose() {
    _ghiChuCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiTuyChon() async {
    try {
      final duLieu = await TuyChonMonAnApiService().goi(widget.maMonAn);
      if (!mounted) {
        return;
      }
      final kp = _trichXuatDanhSach(
        duLieu['khauPhan'] ?? duLieu['danhSachKhauPhan'] ?? duLieu,
        ['khauPhan', 'danhSachKhauPhan', 'sizes'],
      );
      final tpRaw =
          duLieu['nhomTopping'] ??
          duLieu['topping'] ??
          duLieu['danhSachTopping'] ??
          duLieu['toppings'] ??
          duLieu;
      final tp = _trichXuatDanhSach(
        tpRaw,
        ['nhomTopping', 'topping', 'danhSachTopping', 'toppings', 'items'],
      );
      final giaApi =
          (duLieu['giaCoBan'] ?? duLieu['giaMonAn'] ?? duLieu['gia']) as num?;

      setState(() {
        _dsKhauPhan = kp;
        _dsTopping = tp;
        if (giaApi != null && giaApi > 0) {
          _giaCoBanMon = giaApi;
        }
        if (_chonKhauPhan == null && kp.isNotEmpty) {
          final macDinh = kp.firstWhere(
            (k) => k['macDinh'] == true,
            orElse: () => kp.first,
          );
          _chonKhauPhan = (macDinh['maKhauPhan'] as num?)?.toInt();
        }
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loi = e.toString().replaceFirst('Exception: ', '');
        _dangTai = false;
      });
    }
  }

  num _tinhThanhTienMoi() {
    num giaKpThem = 0;
    if (_chonKhauPhan != null) {
      for (final k in _dsKhauPhan) {
        if ((k['maKhauPhan'] as num?)?.toInt() == _chonKhauPhan) {
          giaKpThem = (k['giaThem'] ?? k['gia'] ?? 0) as num;
          break;
        }
      }
    }

    num giaTpThem = 0;
    for (final t in _dsTopping) {
      final tid = _layIdTopping(t);
      if (tid != null && _toppingSoLuong.containsKey(tid)) {
        final slTp = _toppingSoLuong[tid] ?? 1;
        giaTpThem += _layGiaTopping(t) * slTp;
      }
    }

    final donGiaMoi = _dsKhauPhan.isEmpty && _dsTopping.isEmpty
        ? _giaGoc
        : (_giaCoBanMon + giaKpThem + giaTpThem);
    return donGiaMoi * _soLuong;
  }

  Future<void> _luu() async {
    if (_dangTai || _dangLuu) {
      return;
    }
    setState(() => _dangLuu = true);
    try {
      await widget.api.capNhatTuyChon(
        widget.maChiTietGio,
        maKhauPhan: _chonKhauPhan,
        maToppings: _toppingSoLuong.keys.toList(),
        toppings: _toppingSoLuong,
        ghiChu: _ghiChuCtrl.text.trim(),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _dangLuu = false);
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final thanhTienMoi = _tinhThanhTienMoi();
    final donGiaMoi = _soLuong > 0 ? (thanhTienMoi / _soLuong) : _giaGoc;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tùy chỉnh · ${widget.tenMon}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$_soLuong phần · ${giaTienVietNam(donGiaMoi)}/phần',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: _mauCam,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _dangLuu
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            Flexible(
              child: _dangTai
                  ? const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(
                        child: CircularProgressIndicator(color: _mauCam),
                      ),
                    )
                  : _loi != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _loi!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_dsKhauPhan.isNotEmpty) ...[
                            const Text(
                              'Khẩu phần / Size',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._dsKhauPhan.map((kp) {
                              final kid = (kp['maKhauPhan'] as num?)?.toInt();
                              final tenKp =
                                  kp['tenKhauPhan']?.toString() ?? 'Size';
                              final giaThem =
                                  (kp['giaThem'] ?? kp['gia'] ?? 0) as num;
                              final daChon =
                                  kid != null && kid == _chonKhauPhan;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: daChon
                                      ? _mauCamNhat
                                      : const Color(0xFFF8F8FA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: daChon
                                        ? _mauCam
                                        : const Color(0xFFE6E6EA),
                                    width: daChon ? 1.5 : 1,
                                  ),
                                ),
                                child: ListTile(
                                  dense: true,
                                  onTap: kid == null
                                      ? null
                                      : () =>
                                            setState(() => _chonKhauPhan = kid),
                                  leading: Icon(
                                    daChon
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                    color: daChon ? _mauCam : Colors.black45,
                                  ),
                                  title: Text(
                                    tenKp,
                                    style: TextStyle(
                                      fontWeight: daChon
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: giaThem > 0
                                      ? Text(
                                          '+ ${giaTienVietNam(giaThem)}',
                                          style: const TextStyle(
                                            color: _mauCam,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        )
                                      : const Text('Tiêu chuẩn'),
                                ),
                              );
                            }),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Topping thêm',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_dsTopping.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6F6F8),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Món này hiện chưa có topping cấu hình. Bạn có thể đổi size hoặc ghi thêm yêu cầu ở ô Ghi chú bên dưới.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.black54,
                                ),
                              ),
                            )
                          else ...[
                            ..._dsTopping.map((tp) {
                              final tid = _layIdTopping(tp);
                              if (tid == null) {
                                return const SizedBox.shrink();
                              }
                              final tenTp = _layTenTopping(tp);
                              final giaTp = _layGiaTopping(tp);
                              final maxTp =
                                  ((tp['_soLuongToiDa'] as num?)?.toInt() ??
                                          20)
                                      .clamp(1, 20);
                              final slTp = _toppingSoLuong[tid] ?? 0;
                              final chon = slTp > 0;

                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: chon
                                      ? _mauCamNhat
                                      : const Color(0xFFF8F8FA),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: chon
                                        ? _mauCam
                                        : const Color(0xFFE6E6EA),
                                    width: chon ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tenTp,
                                            style: TextStyle(
                                              fontWeight: chon
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            [
                                              giaTp > 0
                                                  ? '+ ${giaTienVietNam(giaTp)}'
                                                  : 'Miễn phí',
                                              if ((tp['_tenNhom'] ?? '')
                                                  .toString()
                                                  .isNotEmpty)
                                                tp['_tenNhom'].toString(),
                                            ].join(' · '),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: _mauCam,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!chon)
                                      OutlinedButton(
                                        onPressed: _dangLuu
                                            ? null
                                            : () => setState(
                                                () => _toppingSoLuong[tid] = 1,
                                              ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: _mauCam,
                                          side: const BorderSide(
                                            color: _mauCam,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        child: const Text('+ Thêm'),
                                      )
                                    else
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          InkWell(
                                            onTap: _dangLuu
                                                ? null
                                                : () => setState(() {
                                                    if (slTp <= 1) {
                                                      _toppingSoLuong
                                                          .remove(tid);
                                                    } else {
                                                      _toppingSoLuong[tid] =
                                                          slTp - 1;
                                                    }
                                                  }),
                                            child: const Padding(
                                              padding: EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.remove_circle_outline,
                                                color: _mauCam,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            child: Text(
                                              '$slTp',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: _dangLuu || slTp >= maxTp
                                                ? null
                                                : () => setState(
                                                    () => _toppingSoLuong[tid] =
                                                        slTp + 1,
                                                  ),
                                            child: const Padding(
                                              padding: EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.add_circle,
                                                color: _mauCam,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 12),
                          ],
                          const Text(
                            'Ghi chú cho món',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _ghiChuCtrl,
                            maxLength: 255,
                            enabled: !_dangLuu,
                            decoration: InputDecoration(
                              hintText: 'Ví dụ: Ít đá, nhiều sốt, không hành...',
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
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Thành tiền mới',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        Text(
                          giaTienVietNam(thanhTienMoi),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _mauCam,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: _dangTai || _dangLuu ? null : _luu,
                    style: FilledButton.styleFrom(
                      backgroundColor: _mauCam,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _dangLuu
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Lưu tùy chọn',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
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
