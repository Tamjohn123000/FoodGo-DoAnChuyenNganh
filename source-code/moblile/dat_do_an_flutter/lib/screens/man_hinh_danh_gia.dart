import 'package:material_ui/material_ui.dart';

import '../services/tuong_tac_api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/anh_dai_dien_chung.dart';

class ManHinhDanhGiaDon extends StatefulWidget {
  final int maDonHang;
  final bool laShipper;

  const ManHinhDanhGiaDon({
    super.key,
    required this.maDonHang,
    this.laShipper = false,
  });

  @override
  State<ManHinhDanhGiaDon> createState() => _ManHinhDanhGiaDonState();
}

class _ManHinhDanhGiaDonState extends State<ManHinhDanhGiaDon> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauSao = Color(0xFFF59E0B);
  final _api = TuongTacApiService();

  bool _dangTai = true;
  String? _loi;
  Map<String, dynamic> _data = {};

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
      final res = await _api.trangThaiDanhGiaDon(widget.maDonHang);
      if (!mounted) {
        return;
      }
      setState(() {
        _data = res;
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

  Map<String, dynamic>? _timDaDanhGia(String loai, {int? maMonAn}) {
    final ds = (_data['daDanhGia'] as List? ?? []).whereType<Map>();
    for (final item in ds) {
      if (item['loaiDanhGia'] == loai) {
        if (loai != 'MON_AN' || (item['maMonAn'] as num?)?.toInt() == maMonAn) {
          return Map<String, dynamic>.from(item);
        }
      }
    }
    return null;
  }

  String _nhanSao(int sao) => switch (sao) {
    1 => 'Rất tệ',
    2 => 'Chưa hài lòng',
    3 => 'Bình thường',
    4 => 'Hài lòng',
    _ => 'Tuyệt vời!',
  };

  Future<void> _moForm({
    required String tieuDe,
    required String loaiDanhGia,
    int? maMonAn,
  }) async {
    var soSao = 5;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FoodGoTheme.rXl),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Đánh giá $tieuDe',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17.5,
                      fontWeight: FontWeight.w900,
                      color: FoodGoTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: FoodGoTheme.warningSoft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            5,
                            (idx) => IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setS(() => soSao = idx + 1),
                              icon: Icon(
                                idx < soSao
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                color: _mauSao,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _nhanSao(soSao),
                          style: const TextStyle(
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: FoodGoTheme.inputDecoration(
                      labelText: 'Nhận xét (không bắt buộc)',
                      hintText: 'Chia sẻ trải nghiệm của bạn...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          child: const Text('Hủy'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FoodGoGradientButton(
                          label: 'Gửi đánh giá',
                          height: 46,
                          radius: 14,
                          onPressed: () => Navigator.pop(ctx, true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (ok != true || !mounted) {
      ctrl.dispose();
      return;
    }

    try {
      await _api.guiDanhGia(
        maDonHang: widget.maDonHang,
        loaiDanhGia: loaiDanhGia,
        maMonAn: maMonAn,
        soSao: soSao,
        noiDung: ctrl.text.trim(),
      );
      ctrl.dispose();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cảm ơn bạn đã gửi đánh giá!')),
      );
      await _tai();
    } catch (e) {
      ctrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _theMuc({
    required String nhan,
    required String ten,
    required IconData icon,
    required String loai,
    dynamic anhUrl,
    int? maMonAn,
  }) {
    final daCo = _timDaDanhGia(loai, maMonAn: maMonAn);
    final coThe = _data['coTheDanhGia'] == true;
    final soSaoDaCo = (daCo?['soSao'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnhDaiDienChung(
                url: anhUrl,
                ten: ten,
                radius: 22,
                iconMacDinh: icon,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nhan,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: _mauCam,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ten,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
              if (daCo != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: FoodGoTheme.successSoft,
                    borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: FoodGoTheme.success,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Đã gửi',
                        style: TextStyle(
                          color: FoodGoTheme.success,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (daCo != null) ...[
            Row(
              children: [
                ...List.generate(
                  5,
                  (i) => Icon(
                    i < soSaoDaCo
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _mauSao,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _nhanSao(soSaoDaCo),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: FoodGoTheme.inkMuted,
                  ),
                ),
              ],
            ),
            if ((daCo['noiDung']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                daCo['noiDung'].toString(),
                style: const TextStyle(
                  fontSize: 13.5,
                  color: FoodGoTheme.ink,
                  height: 1.35,
                ),
              ),
            ],
            if ((daCo['phanHoiCuaQuan']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: FoodGoTheme.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: FoodGoTheme.primaryBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Phản hồi của quán',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: _mauCam,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      daCo['phanHoiCuaQuan'].toString(),
                      style: const TextStyle(
                        fontSize: 13,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (coThe) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () =>
                    _moForm(tieuDe: ten, loaiDanhGia: loai, maMonAn: maMonAn),
                style: OutlinedButton.styleFrom(
                  backgroundColor: FoodGoTheme.primarySoft,
                  side: const BorderSide(color: FoodGoTheme.primaryBorder),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                ),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text(
                  'Viết đánh giá',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: FoodGoTheme.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Đơn hàng cần ở trạng thái Hoàn thành mới có thể đánh giá.',
                style: TextStyle(color: FoodGoTheme.inkMuted, fontSize: 12.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monAn = (_data['monAn'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        title: Text('Đánh giá đơn #${widget.maDonHang}'),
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
                      Text(_loi!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _tai,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
              children: [
                _theMuc(
                  nhan: widget.laShipper ? 'Thái độ cửa hàng' : 'Cửa hàng',
                  ten: _data['tenCuaHang']?.toString() ?? 'Cửa hàng',
                  icon: Icons.storefront_rounded,
                  loai: 'CUA_HANG',
                  anhUrl: _data['hinhAnhCuaHang'],
                ),
                if (!widget.laShipper && _data['maShipper'] != null)
                  _theMuc(
                    nhan: 'Tài xế giao hàng',
                    ten: _data['tenShipper']?.toString() ?? 'Shipper',
                    icon: Icons.delivery_dining_rounded,
                    loai: 'SHIPPER',
                    anhUrl: _data['anhDaiDienShipper'],
                  ),
                if (!widget.laShipper)
                  ...monAn.map(
                    (m) => _theMuc(
                      nhan: 'Món ăn',
                      ten: m['tenMonAn']?.toString() ?? 'Món ăn',
                      icon: Icons.fastfood_rounded,
                      loai: 'MON_AN',
                      maMonAn: (m['maMonAn'] as num).toInt(),
                    ),
                  ),
              ],
            ),
    );
  }
}

class ManHinhQuanLyDanhGia extends StatefulWidget {
  final int? maCuaHang;

  const ManHinhQuanLyDanhGia({super.key, this.maCuaHang});

  @override
  State<ManHinhQuanLyDanhGia> createState() => _ManHinhQuanLyDanhGiaState();
}

class _ManHinhQuanLyDanhGiaState extends State<ManHinhQuanLyDanhGia> {
  static const _mauCam = FoodGoTheme.primary;
  static const _mauSao = Color(0xFFF59E0B);
  final _api = TuongTacApiService();

  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _ds = [];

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
      final data = await _api.danhGiaCuaQuanToi(maCuaHang: widget.maCuaHang);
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
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  Future<void> _phanHoi(Map<String, dynamic> dg) async {
    final id = (dg['maDanhGia'] as num).toInt();
    final ctrl = TextEditingController(
      text: dg['phanHoiCuaQuan']?.toString() ?? '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FoodGoTheme.rXl),
        ),
        title: const Text(
          'Phản hồi đánh giá',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          maxLines: 4,
          maxLength: 1000,
          decoration: FoodGoTheme.inputDecoration(
            labelText: 'Nội dung phản hồi của cửa hàng',
            hintText: 'Cảm ơn khách hàng hoặc giải thích hỗ trợ...',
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
            child: const Text('Lưu phản hồi'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) {
      ctrl.dispose();
      return;
    }
    try {
      await _api.phanHoiDanhGia(id, ctrl.text.trim());
      ctrl.dispose();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi phản hồi đánh giá.')),
      );
      await _tai();
    } catch (e) {
      ctrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        title: const Text('Đánh giá từ khách hàng'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _tai,
          ),
        ],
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
                    FilledButton(onPressed: _tai, child: const Text('Thử lại')),
                  ],
                ),
              ),
            )
          : _ds.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.star_outline_rounded,
                    size: 56,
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
            )
          : RefreshIndicator(
              color: _mauCam,
              onRefresh: _tai,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                itemCount: _ds.length,
                itemBuilder: (_, i) {
                  final dg = _ds[i];
                  final soSao = (dg['soSao'] as num?)?.toInt() ?? 0;
                  final phanHoi = dg['phanHoiCuaQuan']?.toString() ?? '';
                  final loai = dg['loaiDanhGia'] == 'MON_AN'
                      ? 'Món: ${dg['tenMonAn'] ?? ''}'
                      : 'Đánh giá quán';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: FoodGoTheme.cardDecoration(
                      radius: FoodGoTheme.rLg,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AnhDaiDienChung(
                              url: dg['anhNguoiDanhGia'],
                              ten: dg['tenNguoiDanhGia']?.toString(),
                              radius: 19,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dg['tenNguoiDanhGia']?.toString() ??
                                        'Người dùng',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: FoodGoTheme.ink,
                                    ),
                                  ),
                                  Text(
                                    loai,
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
                                (idx) => Icon(
                                  idx < soSao
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 17,
                                  color: _mauSao,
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
                        if (phanHoi.isNotEmpty) ...[
                          const SizedBox(height: 9),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: FoodGoTheme.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: FoodGoTheme.primaryBorder,
                              ),
                            ),
                            child: Text(
                              'Phản hồi của bạn: $phanHoi',
                              style: const TextStyle(
                                fontSize: 13,
                                color: FoodGoTheme.ink,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => _phanHoi(dg),
                            icon: const Icon(Icons.reply_rounded, size: 18),
                            label: Text(
                              phanHoi.isEmpty ? 'Phản hồi' : 'Sửa phản hồi',
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
