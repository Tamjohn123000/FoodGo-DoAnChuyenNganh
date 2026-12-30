import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/dat_hang_api_service.dart';
import '../services/mon_an_api_service.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';
import '../widgets/hop_thoai_ly_do_huy.dart';
import 'man_hinh_bao_cao.dart';
import 'man_hinh_danh_gia.dart';
import 'man_hinh_tin_nhan.dart';

typedef _JsonMap = Map<String, dynamic>;
typedef _AnyMap = Map<dynamic, dynamic>;

String _dinhDangThoiGian(dynamic raw) {
  final s = raw?.toString() ?? '';
  if (s.isEmpty) {
    return '—';
  }
  final dt = DateTime.tryParse(s);
  if (dt == null) {
    return s;
  }
  String haiSo(int n) => n.toString().padLeft(2, '0');
  return '${haiSo(dt.day)}/${haiSo(dt.month)}/${dt.year} · ${haiSo(dt.hour)}:${haiSo(dt.minute)}';
}

String? _dinhDangGioPhut(dynamic raw) {
  final dt = DateTime.tryParse(raw?.toString() ?? '');
  if (dt == null) {
    return null;
  }
  String haiSo(int n) => n.toString().padLeft(2, '0');
  return '${haiSo(dt.hour)}:${haiSo(dt.minute)}';
}

String _dinhDangDemNguoc(Duration d) {
  final tongGiay = d.inSeconds < 0 ? 0 : d.inSeconds;
  final gio = tongGiay ~/ 3600;
  final phut = (tongGiay % 3600) ~/ 60;
  final giay = tongGiay % 60;
  String haiSo(int n) => n.toString().padLeft(2, '0');
  if (gio > 0) {
    return '${haiSo(gio)}:${haiSo(phut)}:${haiSo(giay)}';
  }
  return '${haiSo(phut)}:${haiSo(giay)}';
}

String _tenTrangThaiDon(dynamic st) => switch (st?.toString()) {
  'CHO_XAC_NHAN' => 'Chờ xác nhận',
  'DANG_CHUAN_BI' => 'Đang chuẩn bị',
  'CHO_SHIPPER' => 'Đang tìm shipper',
  'DANG_GIAO' => 'Đang giao hàng',
  'HOAN_THANH' => 'Hoàn thành',
  'DA_HUY' => 'Đã hủy',
  _ => st?.toString() ?? 'Không rõ',
};

String _tenTrangThaiGiao(dynamic st) => switch (st?.toString()) {
  'DA_NHAN' => 'Shipper đã nhận đơn, đang đến quán',
  'DA_LAY_MON' => 'Shipper đã lấy món, đang giao tới bạn',
  'DA_GIAO' => 'Đã giao hàng thành công',
  _ => '',
};

String _tenTrangThaiThanhToan(dynamic st) => switch (st?.toString()) {
  'DA_THANH_TOAN' => 'Đã thanh toán',
  'CHO_XU_LY' => 'Thanh toán khi nhận hàng',
  'CHO_THANH_TOAN' => 'Chờ thanh toán',
  'THAT_BAI' => 'Đã hủy / Thất bại',
  _ => st?.toString() ?? '',
};

Color _mauTrangThai(dynamic st) => switch (st?.toString()) {
  'CHO_XAC_NHAN' => const Color(0xFFD97706),
  'DANG_CHUAN_BI' => const Color(0xFF2563EB),
  'CHO_SHIPPER' => const Color(0xFF7C3AED),
  'DANG_GIAO' => const Color(0xFFFF5A2C),
  'HOAN_THANH' => const Color(0xFF16A34A),
  'DA_HUY' => const Color(0xFFDC2626),
  _ => Colors.grey,
};

IconData _iconTrangThai(dynamic st) => switch (st?.toString()) {
  'CHO_XAC_NHAN' => Icons.schedule,
  'DANG_CHUAN_BI' => Icons.soup_kitchen_outlined,
  'CHO_SHIPPER' => Icons.person_search_outlined,
  'DANG_GIAO' => Icons.delivery_dining,
  'HOAN_THANH' => Icons.check_circle_outline,
  'DA_HUY' => Icons.cancel_outlined,
  _ => Icons.receipt_long_outlined,
};

Widget _anhTronBoGoc(
  dynamic urlRaw, {
  double size = 60,
  double radius = 12,
  IconData icon = Icons.fastfood,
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
      color: const Color(0xFFFFF1EC),
      child: coAnh
          ? Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Icon(icon, color: const Color(0xFFFF5A2C), size: size * 0.45),
            )
          : Icon(icon, color: const Color(0xFFFF5A2C), size: size * 0.45),
    ),
  );
}

class ManHinhDonHang extends StatefulWidget {
  const ManHinhDonHang({super.key});
  @override
  State<ManHinhDonHang> createState() => ManHinhDonHangState();
}

class ManHinhDonHangState extends State<ManHinhDonHang> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  final _api = DatHangApiService();
  bool _dangTai = true;
  bool _dangDatLai = false;
  String? _loi;
  String _boLoc = 'TAT_CA';
  List<_JsonMap> _ds = [];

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
      final data = await _api.layDonHang();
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

  bool _thuocBoLoc(_JsonMap d, String loc) {
    final st = d['trangThai']?.toString() ?? '';
    return switch (loc) {
      'DANG_XU_LY' =>
        st == 'CHO_XAC_NHAN' ||
            st == 'DANG_CHUAN_BI' ||
            st == 'CHO_SHIPPER' ||
            st == 'DANG_GIAO',
      'HOAN_THANH' => st == 'HOAN_THANH',
      'DA_HUY' => st == 'DA_HUY',
      _ => true,
    };
  }

  Future<void> _chiTiet(int id) async {
    try {
      final don = await _api.chiTietDonHang(id);
      if (!mounted) {
        return;
      }
      final thayDoi = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => _ChiTietDonHang(data: don)),
      );
      if (thayDoi == true && mounted) {
        await taiLai();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _datLaiNhanh(int id) async {
    if (_dangDatLai) {
      return;
    }
    setState(() => _dangDatLai = true);
    try {
      await _api.datLaiDonHang(id);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã thêm các món vào giỏ hàng. Mở tab Giỏ hàng để đặt.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _dangDatLai = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dsLoc = _ds.where((d) => _thuocBoLoc(d, _boLoc)).toList();

    return Container(
      color: _mauNen,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: FoodGoTheme.border.withValues(alpha: 0.7),
                ),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _mauCamNhat,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: _mauCam,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Đơn hàng của tôi',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: FoodGoTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Làm mới đơn hàng',
                      onPressed: _dangTai ? null : taiLai,
                      icon: const Icon(Icons.refresh, color: _mauCam),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _nutLoc('TAT_CA', 'Tất cả', _ds.length),
                      _nutLoc(
                        'DANG_XU_LY',
                        'Đang xử lý',
                        _ds.where((d) => _thuocBoLoc(d, 'DANG_XU_LY')).length,
                      ),
                      _nutLoc(
                        'HOAN_THANH',
                        'Hoàn thành',
                        _ds.where((d) => _thuocBoLoc(d, 'HOAN_THANH')).length,
                      ),
                      _nutLoc(
                        'DA_HUY',
                        'Đã hủy',
                        _ds.where((d) => _thuocBoLoc(d, 'DA_HUY')).length,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _dangTai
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
                            style: FilledButton.styleFrom(
                              backgroundColor: _mauCam,
                            ),
                            onPressed: taiLai,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : dsLoc.isEmpty
                ? RefreshIndicator(
                    color: _mauCam,
                    onRefresh: taiLai,
                    child: ListView(
                      children: [
                        const SizedBox(height: 110),
                        Center(
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              color: _mauCamNhat,
                              shape: BoxShape.circle,
                              border: Border.all(color: FoodGoTheme.primaryBorder, width: 2),
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 44,
                              color: _mauCam,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _boLoc == 'TAT_CA'
                              ? 'Bạn chưa có đơn hàng nào'
                              : 'Không có đơn hàng trong mục này',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    color: _mauCam,
                    onRefresh: taiLai,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                      itemCount: dsLoc.length,
                      itemBuilder: (_, i) => _theDonHang(dsLoc[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _nutLoc(String ma, String nhan, int dem) {
    final dangChon = _boLoc == ma;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: dangChon,
        onSelected: (_) => setState(() => _boLoc = ma),
        selectedColor: _mauCam,
        backgroundColor: FoodGoTheme.surfaceAlt,
        side: BorderSide(color: dangChon ? _mauCam : FoodGoTheme.border),
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        label: Text(
          '$nhan ($dem)',
          style: TextStyle(
            color: dangChon ? Colors.white : Colors.black87,
            fontWeight: dangChon ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _theDonHang(_JsonMap d) {
    final id = (d['maDonHang'] as num).toInt();
    final st = d['trangThai']?.toString() ?? '';
    final mauSt = _mauTrangThai(st);
    final tenQuan = d['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final monDau = d['monDauTien']?.toString() ?? '';
    final soMon = (d['soMon'] as num?)?.toInt() ?? 0;
    final tongSoLuong = (d['tongSoLuong'] as num?)?.toInt() ?? 0;
    final pttt = d['phuongThucThanhToan']?.toString() ?? 'COD';
    final tenShipper = d['tenShipper']?.toString() ?? '';
    final lyDoHuy = d['lyDoHuy']?.toString().trim() ?? '';

    final gioDuKien = _dinhDangGioPhut(d['thoiGianGiaoDuKien']);
    final dangGiaoTre = d['dangGiaoTre'] == true;
    final soPhutConLai = (d['soPhutConLai'] as num?)?.toInt() ?? 0;
    final soPhutTre = (d['soPhutTre'] as num?)?.toInt() ?? 0;
    final dangXuLy = st != 'HOAN_THANH' && st != 'DA_HUY';

    final moTaMon = monDau.isEmpty
        ? 'Đơn hàng #$id'
        : soMon > 1
        ? '$monDau và ${soMon - 1} món khác'
        : monDau;

    return GestureDetector(
      onTap: () => _chiTiet(id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnhDaiDienChung(
                  url: d['hinhAnhCuaHang'],
                  ten: tenQuan,
                  radius: 13,
                  iconMacDinh: Icons.storefront,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tenQuan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: mauSt.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_iconTrangThai(st), size: 13, color: mauSt),
                      const SizedBox(width: 4),
                      Text(
                        _tenTrangThaiDon(st),
                        style: TextStyle(
                          color: mauSt,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 18, color: Color(0xFFF0F0F0)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _anhTronBoGoc(
                  d['hinhAnhMonDauTien'] ?? d['hinhAnhCuaHang'],
                  size: 64,
                  radius: 12,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        moTaMon,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(d['maDonHienThi']?.toString().trim().isNotEmpty == true) ? d['maDonHienThi'] : 'Đơn #$id'} · ${_dinhDangThoiGian(d['ngayDat'])}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (tongSoLuong > 0) _nhanNho('$tongSoLuong phần'),
                          _nhanNho(pttt),
                          if (tenShipper.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnhDaiDienChung(
                                    url: d['anhDaiDienShipper'],
                                    ten: tenShipper,
                                    radius: 9,
                                    iconMacDinh: Icons.delivery_dining,
                                    mauNen: Colors.white,
                                    mauIcon: const Color(0xFF059669),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    tenShipper,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF059669),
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
            if (dangXuLy && gioDuKien != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: dangGiaoTre
                      ? const Color(0xFFFFF7ED)
                      : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: dangGiaoTre
                        ? const Color(0xFFFED7AA)
                        : const Color(0xFFBBF7D0),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      dangGiaoTre
                          ? Icons.warning_amber_rounded
                          : Icons.schedule_rounded,
                      size: 16,
                      color: dangGiaoTre
                          ? const Color(0xFFC2410C)
                          : const Color(0xFF15803D),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        dangGiaoTre
                            ? 'Giao trễ ~$soPhutTre phút (dự kiến $gioDuKien)'
                            : soPhutConLai > 0
                            ? 'Giao dự kiến trước $gioDuKien · Còn ~$soPhutConLai phút'
                            : 'Giao dự kiến trước $gioDuKien',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: dangGiaoTre
                              ? const Color(0xFFC2410C)
                              : const Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (st == 'DA_HUY' && lyDoHuy.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lyDoHuy,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 18, color: Color(0xFFF0F0F0)),
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tổng thanh toán',
                      style: TextStyle(fontSize: 11.5, color: Colors.black45),
                    ),
                    Text(
                      giaTienVietNam(d['tongThanhToan']),
                      style: const TextStyle(
                        color: _mauCam,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (st == 'HOAN_THANH') ...[
                  OutlinedButton(
                    onPressed: _dangDatLai ? null : () => _datLaiNhanh(id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _mauCam,
                      side: const BorderSide(color: _mauCam),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Đặt lại'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ManHinhDanhGiaDon(maDonHang: id),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _mauCam,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Đánh giá'),
                  ),
                ] else if (st == 'DA_HUY')
                  OutlinedButton.icon(
                    onPressed: _dangDatLai ? null : () => _datLaiNhanh(id),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _mauCam,
                      side: const BorderSide(color: _mauCam),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.replay, size: 16),
                    label: const Text('Đặt lại'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: () => _chiTiet(id),
                    style: FilledButton.styleFrom(
                      backgroundColor: _mauCamNhat,
                      foregroundColor: _mauCam,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Theo dõi đơn'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _nhanNho(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: const Color(0xFFF3F3F6),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11.5, color: Colors.black54),
    ),
  );
}

class _ChiTietDonHang extends StatefulWidget {
  final _JsonMap data;
  const _ChiTietDonHang({required this.data});

  @override
  State<_ChiTietDonHang> createState() => _ChiTietDonHangState();
}

class _ChiTietDonHangState extends State<_ChiTietDonHang> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauCamNhat = FoodGoTheme.primarySoft;
  static const _mauNen = FoodGoTheme.background;

  final _api = DatHangApiService();
  late _JsonMap _data;
  Timer? _timer;
  DateTime _now = DateTime.now();
  DateTime? _lanTuDongLamMoiGanNhat;

  bool _dangXuLy = false;
  bool _dangLamMoi = false;
  bool _coThayDoi = false;

  @override
  void initState() {
    super.initState();
    _data = _JsonMap.from(widget.data);
    _batDongHoTheoDoi();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _canTheoDoiThoiGian {
    final st = _data['trangThai']?.toString() ?? '';
    if (st == 'HOAN_THANH' || st == 'DA_HUY') {
      return false;
    }
    return DateTime.tryParse(_data['thoiGianGiaoDuKien']?.toString() ?? '') !=
        null;
  }

  void _batDongHoTheoDoi() {
    _timer?.cancel();
    if (!_canTheoDoiThoiGian) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      final now = DateTime.now();
      setState(() => _now = now);

      final eta = DateTime.tryParse(
        _data['thoiGianGiaoDuKien']?.toString() ?? '',
      );
      if (eta == null || !now.isAfter(eta)) {
        return;
      }

      final stGiao = _data['trangThaiGiao']?.toString() ?? '';
      if (stGiao != 'DA_LAY_MON' && stGiao != 'DA_GIAO' && !_dangLamMoi) {
        final daQua5Giay =
            _lanTuDongLamMoiGanNhat == null ||
            now.difference(_lanTuDongLamMoiGanNhat!).inSeconds >= 5;
        if (daQua5Giay) {
          _lanTuDongLamMoiGanNhat = now;
          _lamMoi(imLang: true);
        }
      }
    });
  }

  Future<void> _lamMoi({bool imLang = false}) async {
    final id = (_data['maDonHang'] as num).toInt();
    final trangThaiCu = _data['trangThai']?.toString();
    if (!imLang) {
      setState(() => _dangLamMoi = true);
    } else {
      _dangLamMoi = true;
    }
    try {
      final moi = await _api.chiTietDonHang(id);
      if (!mounted) {
        return;
      }
      final trangThaiMoi = moi['trangThai']?.toString();
      if (trangThaiMoi != trangThaiCu) {
        _coThayDoi = true;
      }
      setState(() {
        _data = moi;
        _now = DateTime.now();
        _dangLamMoi = false;
      });
      _batDongHoTheoDoi();
    } catch (e) {
      if (mounted) {
        setState(() => _dangLamMoi = false);
        if (!imLang) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
  }

  Future<void> _huyDon() async {
    final id = (_data['maDonHang'] as num).toInt();
    final maHienThi =
        (_data['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? _data['maDonHienThi'].toString().trim()
        : '#$id';

    final lyDo = await moHopThoaiChonLyDoHuy(
      context,
      tieuDe: 'Hủy đơn $maHienThi',
      moTa: 'Vui lòng chọn hoặc nhập lý do hủy đơn. Thao tác không thể hoàn tác.',
      goiYLyDo: const [
        'Đặt nhầm món hoặc nhầm số lượng',
        'Thay đổi địa chỉ hoặc số điện thoại nhận',
        'Đặt trùng đơn hàng',
        'Quán xác nhận quá lâu',
        'Thay đổi ý định, không muốn đặt nữa',
      ],
      nhanNutXacNhan: 'Xác nhận hủy đơn',
    );
    if (lyDo == null || !mounted) {
      return;
    }
    setState(() => _dangXuLy = true);
    try {
      await _api.huyDonHang(id, lyDo: lyDo);
      if (!mounted) {
        return;
      }
      _coThayDoi = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã hủy đơn hàng thành công.')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _dangXuLy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _datLai() async {
    final id = (_data['maDonHang'] as num).toInt();
    setState(() => _dangXuLy = true);
    try {
      await _api.datLaiDonHang(id);
      if (!mounted) {
        return;
      }
      setState(() => _dangXuLy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã thêm các món vào giỏ hàng. Hãy mở tab Giỏ hàng để đặt.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _dangXuLy = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  int _buocHienTai(String st) => switch (st) {
    'CHO_XAC_NHAN' => 0,
    'DANG_CHUAN_BI' => 1,
    'CHO_SHIPPER' => 2,
    'DANG_GIAO' => 3,
    'HOAN_THANH' => 4,
    _ => -1,
  };

  BoxDecoration _khungThe() => FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg);

  @override
  Widget build(BuildContext context) {
    final items = (_data['chiTiet'] as List? ?? [])
        .whereType<_AnyMap>()
        .toList();
    final thanhToan = _data['thanhToan'] is _AnyMap
        ? _data['thanhToan'] as _AnyMap
        : null;
    final maDonHang = (_data['maDonHang'] as num).toInt();
    final maCuaHang = (_data['maCuaHang'] as num?)?.toInt();
    final maShipper = (_data['maShipper'] as num?)?.toInt();
    final tenShipper = _data['tenShipper']?.toString() ?? 'Shipper';
    final trangThai = _data['trangThai']?.toString() ?? '';
    final tienGiam = (_data['tienGiamGia'] as num?) ?? 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_coThayDoi);
        }
      },
      child: Scaffold(
        backgroundColor: _mauNen,
        appBar: AppBar(
          title: Text(
            (_data['maDonHienThi']?.toString().trim().isNotEmpty == true)
                ? 'Đơn ${_data['maDonHienThi']}'
                : 'Chi tiết đơn #$maDonHang',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),

          actions: [
            IconButton(
              tooltip: 'Cập nhật trạng thái',
              onPressed: _dangLamMoi ? null : () => _lamMoi(),
              icon: const Icon(Icons.refresh, color: _mauCam),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: _mauCam,
          onRefresh: () => _lamMoi(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 30),
            children: [
              _theTienTrinh(trangThai),
              const SizedBox(height: 12),
              if (maShipper != null) ...[
                _theShipper(maDonHang, maCuaHang, maShipper, tenShipper),
                const SizedBox(height: 12),
              ],
              if ((_data['anhXacNhanGiao']?.toString().trim() ?? '')
                  .isNotEmpty) ...[
                _theAnhXacNhanGiao(_data['anhXacNhanGiao'].toString().trim()),
                const SizedBox(height: 12),
              ],
              _theDiaChiNhan(),
              const SizedBox(height: 12),
              _theMonAn(maDonHang, maCuaHang, items),
              const SizedBox(height: 12),
              _theHoaDon(thanhToan, tienGiam),
              const SizedBox(height: 16),
              _cacNutHanhDong(maDonHang, maCuaHang, trangThai),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _hopThoiGianDuKien(String trangThai) {
    if (trangThai == 'HOAN_THANH' || trangThai == 'DA_HUY') {
      return null;
    }
    final eta = DateTime.tryParse(_data['thoiGianGiaoDuKien']?.toString() ?? '');
    if (eta == null) {
      return null;
    }

    final gioDuKien = _dinhDangGioPhut(_data['thoiGianGiaoDuKien']) ?? '';
    final conLai = eta.difference(_now);
    final stGiao = _data['trangThaiGiao']?.toString() ?? '';
    final daLayMon = stGiao == 'DA_LAY_MON';
    final dangTre =
        conLai.isNegative && (daLayMon || _data['dangGiaoTre'] == true);

    if (dangTre) {
      final phutTre = (conLai.inSeconds.abs() / 60).ceil().clamp(1, 9999);
      return Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFED7AA)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFC2410C),
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Đơn đang giao trễ ~$phutTre phút (dự kiến $gioDuKien)',
                    style: const TextStyle(
                      color: Color(0xFF9A3412),
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Shipper đã lấy món và đang trên đường giao đến bạn, đơn hàng sẽ không bị hủy ngang.',
                    style: TextStyle(
                      color: Color(0xFFC2410C),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final quaHanChuaLayMon = conLai.isNegative;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: quaHanChuaLayMon
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: quaHanChuaLayMon
              ? const Color(0xFFFECACA)
              : const Color(0xFFBBF7D0),
        ),
      ),
      child: Row(
        children: [
          Icon(
            quaHanChuaLayMon
                ? Icons.hourglass_bottom_rounded
                : Icons.timer_outlined,
            color: quaHanChuaLayMon
                ? const Color(0xFFDC2626)
                : const Color(0xFF15803D),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quaHanChuaLayMon
                      ? 'Đã quá giờ dự kiến ($gioDuKien)'
                      : 'Giao dự kiến trước $gioDuKien',
                  style: TextStyle(
                    color: quaHanChuaLayMon
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF166534),
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  quaHanChuaLayMon
                      ? 'Đang kiểm tra và tự động hủy đơn...'
                      : 'Quá giờ trước khi shipper lấy món đơn sẽ tự hủy',
                  style: TextStyle(
                    color: quaHanChuaLayMon
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF15803D),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          if (!quaHanChuaLayMon) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF15803D),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _dinhDangDemNguoc(conLai),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _theAnhXacNhanGiao(String url) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.verified_rounded,
                color: Color(0xFF059669),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Ảnh xác nhận giao hàng',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              showDialog<void>(
                context: context,
                builder: (ctx) => Dialog(
                  backgroundColor: Colors.black,
                  insetPadding: const EdgeInsets.all(14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(18),
                        ),
                        child: InteractiveViewer(
                          child: Image.network(url, fit: BoxFit.contain),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: _mauNen,
                    alignment: Alignment.center,
                    child: const Text(
                      'Không tải được ảnh xác nhận giao hàng.',
                      style: TextStyle(color: Colors.black54),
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

  Widget _theTienTrinh(String trangThai) {
    final buoc = _buocHienTai(trangThai);
    final mau = _mauTrangThai(trangThai);
    final subGiao = _tenTrangThaiGiao(_data['trangThaiGiao']);
    final lyDoHuy = _data['lyDoHuy']?.toString().trim() ?? '';

    if (trangThai == 'DA_HUY') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFECDD3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.cancel, color: Color(0xFFDC2626), size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Đơn hàng đã bị hủy',
                    style: TextStyle(
                      color: Color(0xFF991B1B),
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Đặt lúc ${_dinhDangThoiGian(_data['ngayDat'])}',
                    style: const TextStyle(
                      color: Color(0xFFB91C1C),
                      fontSize: 13,
                    ),
                  ),
                  if (lyDoHuy.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Lý do: $lyDoHuy',
                        style: const TextStyle(
                          color: Color(0xFF991B1B),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    const cacBuoc = [
      ('Chờ duyệt', Icons.receipt_outlined),
      ('Chuẩn bị', Icons.soup_kitchen_outlined),
      ('Tìm xe', Icons.person_search_outlined),
      ('Đang giao', Icons.delivery_dining),
      ('Hoàn tất', Icons.check_circle_outline),
    ];

    final hopEta = _hopThoiGianDuKien(trangThai);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: mau.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_iconTrangThai(trangThai), color: mau, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tenTrangThaiDon(trangThai),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: mau,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subGiao.isNotEmpty
                          ? subGiao
                          : 'Đặt lúc ${_dinhDangThoiGian(_data['ngayDat'])}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (hopEta != null) hopEta,
          const SizedBox(height: 18),
          Row(
            children: List.generate(cacBuoc.length * 2 - 1, (idx) {
              if (idx.isOdd) {
                final stepIndex = idx ~/ 2;
                final daQua = buoc > stepIndex;
                return Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 18),
                    color: daQua ? _mauCam : const Color(0xFFE5E5EA),
                  ),
                );
              }
              final i = idx ~/ 2;
              final daQua = buoc >= i;
              final hienTai = buoc == i;
              return Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      gradient: daQua ? FoodGoTheme.buttonGradient : null,
                      color: daQua ? null : FoodGoTheme.surfaceAlt,
                      shape: BoxShape.circle,
                      border: hienTai
                          ? Border.all(
                              color: _mauCam.withValues(alpha: 0.32),
                              width: 4,
                            )
                          : null,
                    ),
                    child: Icon(
                      daQua ? Icons.check : cacBuoc[i].$2,
                      size: 14,
                      color: daQua ? Colors.white : Colors.black38,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    cacBuoc[i].$1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: hienTai ? FontWeight.w800 : FontWeight.w500,
                      color: daQua ? Colors.black87 : Colors.black45,
                    ),
                  ),
                ],
              );
            }),
          ),
          if (_data['thoiGianGiaoDuKien'] != null ||
              _data['thoiGianNhanDon'] != null ||
              _data['thoiGianLayMon'] != null ||
              _data['thoiGianHoanThanh'] != null) ...[
            const Divider(height: 22, color: Color(0xFFF0F0F0)),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                if (_data['thoiGianGiaoDuKien'] != null)
                  _mocThoiGian('Dự kiến giao', _data['thoiGianGiaoDuKien']),
                if (_data['thoiGianNhanDon'] != null)
                  _mocThoiGian('Nhận đơn', _data['thoiGianNhanDon']),
                if (_data['thoiGianLayMon'] != null)
                  _mocThoiGian('Lấy món', _data['thoiGianLayMon']),
                if (_data['thoiGianHoanThanh'] != null)
                  _mocThoiGian('Hoàn tất', _data['thoiGianHoanThanh']),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _mocThoiGian(String nhan, dynamic raw) => Text(
    '$nhan: ${_dinhDangThoiGian(raw)}',
    style: const TextStyle(fontSize: 11.5, color: Colors.black54),
  );

  Widget _theShipper(
    int maDonHang,
    int? maCuaHang,
    int maShipper,
    String tenShipper,
  ) {
    final sub = _tenTrangThaiGiao(_data['trangThaiGiao']);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _khungThe(),
      child: Row(
        children: [
          AnhDaiDienChung(
            url: _data['anhDaiDienShipper'],
            ten: tenShipper,
            radius: 22,
            iconMacDinh: Icons.delivery_dining,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tài xế giao hàng',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                Text(
                  tenShipper,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF159A6E),
                    ),
                  ),
              ],
            ),
          ),
          if (maCuaHang != null)
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ManHinhPhongChat(
                      maCuaHang: maCuaHang,
                      tieuDe: '$tenShipper (Shipper)',
                      maDoiTac: maShipper,
                      maDonHang: maDonHang,
                      anhDoiTac: _data['anhDaiDienShipper']?.toString(),
                    ),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: _mauCamNhat,
                foregroundColor: _mauCam,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.chat_bubble_outline, size: 16),
              label: const Text('Nhắn'),
            ),
        ],
      ),
    );
  }

  Widget _theDiaChiNhan() {
    final ghiChu = _data['ghiChu']?.toString().trim() ?? '';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on, color: _mauCam, size: 20),
              SizedBox(width: 8),
              Text(
                'Thông tin nhận hàng',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${_data['tenNguoiNhan'] ?? ''}  ·  ${_data['soDienThoaiNhan'] ?? ''}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
          ),
          const SizedBox(height: 4),
          Text(
            _data['diaChiGiao']?.toString() ?? '',
            style: const TextStyle(color: Colors.black87, height: 1.35),
          ),
          if (ghiChu.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: _mauNen,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Ghi chú đơn: $ghiChu',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black54,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _theMonAn(int maDonHang, int? maCuaHang, List<_AnyMap> items) {
    final tenQuan = _data['tenCuaHang']?.toString() ?? 'Cửa hàng';
    final diaChiQuan = _data['diaChiCuaHang']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _anhTronBoGoc(
                _data['hinhAnhCuaHang'],
                size: 40,
                radius: 10,
                icon: Icons.storefront,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tenQuan,
                      style: const TextStyle(
                        fontSize: 15.5,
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
              if (maCuaHang != null)
                TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManHinhPhongChat(
                          maCuaHang: maCuaHang,
                          tieuDe: tenQuan,
                          maDonHang: maDonHang,
                          anhDoiTac: _data['hinhAnhCuaHang']?.toString(),
                        ),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: _mauCam,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: const Text('Nhắn quán'),
                ),
            ],
          ),
          const Divider(height: 20, color: Color(0xFFEEEEEE)),
          ...items.map((m) {
            final tuyChon = moTaTuyChon(m);
            final ghiChu = m['ghiChu']?.toString().trim() ?? '';
            final thanhTien =
                m['thanhTien'] ??
                ((m['donGia'] as num? ?? 0) * (m['soLuong'] as num? ?? 0));
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _anhTronBoGoc(m['hinhAnh'], size: 54, radius: 10),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['tenMonAn']?.toString() ?? 'Món ăn',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${m['soLuong']} × ${giaTienVietNam(m['donGia'])}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.black54,
                          ),
                        ),
                        if (tuyChon.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              tuyChon,
                              style: const TextStyle(
                                fontSize: 12,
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
                    giaTienVietNam(thanhTien),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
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

  Widget _theHoaDon(_AnyMap? thanhToan, num tienGiam) {
    final pttt = thanhToan?['phuongThuc']?.toString() ?? 'COD';
    final ttThanhToan = _tenTrangThaiThanhToan(thanhToan?['trangThai']);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: _khungThe(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.receipt_outlined, color: _mauCam, size: 20),
              SizedBox(width: 8),
              Text(
                'Chi tiết thanh toán',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _dongTien('Tiền món', giaTienVietNam(_data['tongTienMon'])),
          _dongTien('Phí giao hàng', giaTienVietNam(_data['phiGiaoHang'])),
          _dongTien(
            'Giảm giá${_data['maCode'] != null ? ' (${_data['maCode']})' : ''}',
            tienGiam > 0 ? '- ${giaTienVietNam(tienGiam)}' : '0đ',
            mauGia: tienGiam > 0 ? Colors.green.shade700 : Colors.black54,
          ),
          const Divider(height: 20, color: Color(0xFFEEEEEE)),
          _dongTien(
            'Tổng thanh toán',
            giaTienVietNam(_data['tongThanhToan']),
            dam: true,
            mauGia: _mauCam,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: _mauNen,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.payments_outlined,
                  size: 18,
                  color: Colors.black54,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$pttt${ttThanhToan.isNotEmpty ? ' · $ttThanhToan' : ''}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dongTien(
    String nhan,
    String gia, {
    bool dam = false,
    Color? mauGia,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            nhan,
            style: TextStyle(
              fontSize: dam ? 15.5 : 14,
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

  Widget _cacNutHanhDong(int maDonHang, int? maCuaHang, String trangThai) {
    return Column(
      children: [
        if (trangThai == 'HOAN_THANH')
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _mauCam,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ManHinhDanhGiaDon(maDonHang: maDonHang),
                  ),
                );
              },
              icon: const Icon(Icons.star_outline),
              label: const Text(
                'Đánh giá đơn hàng',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        if (trangThai == 'HOAN_THANH') const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _dangXuLy ? null : _datLai,
                style: FilledButton.styleFrom(
                  backgroundColor: _mauCamNhat,
                  foregroundColor: _mauCam,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.replay, size: 19),
                label: const Text(
                  'Đặt lại đơn',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ManHinhBaoCao(
                        maCuaHangMacDinh: maCuaHang,
                        maDonHangMacDinh: maDonHang,
                        loaiMacDinh: 'SU_CO_DON',
                        moFormNgay: true,
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.flag_outlined, size: 19),
                label: const Text('Báo cáo sự cố'),
              ),
            ),
          ],
        ),
        if (trangThai == 'CHO_XAC_NHAN') ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _dangXuLy ? null : _huyDon,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.cancel_outlined, size: 19),
              label: const Text(
                'Hủy đơn hàng',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
