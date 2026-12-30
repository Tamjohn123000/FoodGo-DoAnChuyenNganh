import 'package:material_ui/material_ui.dart';

import '../services/tuong_tac_api_service.dart';
import '../theme/app_theme.dart';

class ManHinhBaoCao extends StatefulWidget {
  final bool laChuQuan;
  final int? maCuaHangMacDinh;
  final int? maDonHangMacDinh;
  final String? loaiMacDinh;
  final bool moFormNgay;

  const ManHinhBaoCao({
    super.key,
    this.laChuQuan = false,
    this.maCuaHangMacDinh,
    this.maDonHangMacDinh,
    this.loaiMacDinh,
    this.moFormNgay = false,
  });

  @override
  State<ManHinhBaoCao> createState() => _ManHinhBaoCaoState();
}

class _ManHinhBaoCaoState extends State<ManHinhBaoCao> {
  static const _mauCam = FoodGoTheme.primary;
  final _api = TuongTacApiService();

  bool _dangTai = true;
  String? _loi;
  List<Map<String, dynamic>> _cuaToi = [];
  List<Map<String, dynamic>> _lienQuan = [];

  @override
  void initState() {
    super.initState();
    _tai();
    if (widget.moFormNgay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _moForm(
            loaiBanDau: widget.loaiMacDinh,
            maCuaHang: widget.maCuaHangMacDinh,
            maDonHang: widget.maDonHangMacDinh,
          );
        }
      });
    }
  }

  Future<void> _tai() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final myReports = await _api.baoCaoCuaToi();
      final related = widget.laChuQuan
          ? await _api.baoCaoLienQuan()
          : <Map<String, dynamic>>[];
      if (!mounted) {
        return;
      }
      setState(() {
        _cuaToi = myReports;
        _lienQuan = related;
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

  String _tenLoai(String? loai) => switch (loai) {
    'BAO_CAO_QUAN' => 'Báo cáo cửa hàng',
    'SU_CO_DON' => 'Sự cố đơn hàng',
    'BAO_CAO_DANH_GIA' => 'Báo cáo đánh giá',
    'KHIEU_NAI' => 'Khiếu nại',
    _ => 'Khác',
  };

  IconData _iconLoai(String? loai) => switch (loai) {
    'BAO_CAO_QUAN' => Icons.storefront_rounded,
    'SU_CO_DON' => Icons.receipt_long_rounded,
    'BAO_CAO_DANH_GIA' => Icons.rate_review_rounded,
    'KHIEU_NAI' => Icons.gavel_rounded,
    _ => Icons.flag_rounded,
  };

  (String, Color, Color) _thongTinTrangThai(String? st) => switch (st) {
    'MOI' => ('Mới gửi', FoodGoTheme.warning, FoodGoTheme.warningSoft),
    'DANG_XU_LY' => ('Đang xử lý', FoodGoTheme.info, FoodGoTheme.infoSoft),
    'DA_GIAI_QUYET' => (
      'Đã giải quyết',
      FoodGoTheme.success,
      FoodGoTheme.successSoft,
    ),
    'TU_CHOI' => ('Từ chối', FoodGoTheme.danger, FoodGoTheme.dangerSoft),
    _ => (st ?? 'Không rõ', FoodGoTheme.inkMuted, FoodGoTheme.surfaceAlt),
  };

  Future<void> _moForm({
    String? loaiBanDau,
    int? maCuaHang,
    int? maDonHang,
    int? maBaoCaoGoc,
  }) async {
    var loai = maBaoCaoGoc != null ? 'KHIEU_NAI' : (loaiBanDau ?? 'SU_CO_DON');
    final tieuDeCtrl = TextEditingController(
      text: maBaoCaoGoc != null ? 'Khiếu nại báo cáo #$maBaoCaoGoc' : '',
    );
    final noiDungCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Dialog(
          backgroundColor: Colors.white,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: FoodGoTheme.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          maBaoCaoGoc != null
                              ? Icons.gavel_rounded
                              : Icons.flag_rounded,
                          color: _mauCam,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          maBaoCaoGoc != null
                              ? 'Khiếu nại báo cáo'
                              : 'Gửi báo cáo / Khiếu nại',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: FoodGoTheme.ink,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: loai,
                    decoration: FoodGoTheme.inputDecoration(
                      labelText: 'Loại báo cáo',
                      hintText: 'Chọn loại báo cáo',
                      prefixIcon: const Icon(
                        Icons.category_outlined,
                        color: _mauCam,
                        size: 20,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'BAO_CAO_QUAN',
                        child: Text('Báo cáo cửa hàng'),
                      ),
                      DropdownMenuItem(
                        value: 'SU_CO_DON',
                        child: Text('Sự cố đơn hàng'),
                      ),
                      DropdownMenuItem(
                        value: 'BAO_CAO_DANH_GIA',
                        child: Text('Báo cáo đánh giá'),
                      ),
                      DropdownMenuItem(
                        value: 'KHIEU_NAI',
                        child: Text('Khiếu nại'),
                      ),
                      DropdownMenuItem(value: 'KHAC', child: Text('Khác')),
                    ],
                    onChanged: maBaoCaoGoc != null
                        ? null
                        : (v) {
                            if (v != null) {
                              setS(() => loai = v);
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tieuDeCtrl,
                    maxLength: 200,
                    decoration: FoodGoTheme.inputDecoration(
                      labelText: 'Tiêu đề',
                      hintText: 'Tóm tắt vấn đề bạn gặp phải',
                      prefixIcon: const Icon(
                        Icons.title_rounded,
                        color: _mauCam,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noiDungCtrl,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: FoodGoTheme.inputDecoration(
                      labelText: 'Mô tả chi tiết sự cố / khiếu nại',
                      hintText: 'Nhập đầy đủ thông tin để Admin hỗ trợ nhanh...',
                    ),
                  ),
                  const SizedBox(height: 16),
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
                          label: 'Gửi báo cáo',
                          icon: Icons.send_rounded,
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
      tieuDeCtrl.dispose();
      noiDungCtrl.dispose();
      return;
    }

    try {
      await _api.guiBaoCao(
        loaiBaoCao: loai,
        tieuDe: tieuDeCtrl.text.trim(),
        noiDung: noiDungCtrl.text.trim(),
        maCuaHang: maCuaHang ?? widget.maCuaHangMacDinh,
        maDonHang: maDonHang ?? widget.maDonHangMacDinh,
        maBaoCaoGoc: maBaoCaoGoc,
      );
      tieuDeCtrl.dispose();
      noiDungCtrl.dispose();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi báo cáo đến quản trị viên.')),
      );
      await _tai();
    } catch (e) {
      tieuDeCtrl.dispose();
      noiDungCtrl.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Widget _danhSach(List<Map<String, dynamic>> ds, {bool choKhieuNai = false}) {
    if (ds.isEmpty) {
      return RefreshIndicator(
        color: _mauCam,
        onRefresh: _tai,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 90),
            Center(
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: FoodGoTheme.warningSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: FoodGoTheme.warning.withValues(alpha: 0.2),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.flag_outlined,
                  size: 42,
                  color: FoodGoTheme.warning,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Chưa có báo cáo hoặc khiếu nại',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: FoodGoTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Khi cần hỗ trợ sự cố đơn hàng hoặc cửa hàng, nhấn "Gửi báo cáo" bên dưới.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: FoodGoTheme.inkMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      color: _mauCam,
      onRefresh: _tai,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 92),
        itemCount: ds.length,
        itemBuilder: (_, i) {
          final b = ds[i];
          final id = (b['maBaoCao'] as num).toInt();
          final xuLy = b['noiDungXuLy']?.toString() ?? '';
          final loai = b['loaiBaoCao']?.toString();
          final (tenSt, mauSt, nenSt) = _thongTinTrangThai(
            b['trangThai']?.toString(),
          );

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(15),
            decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: FoodGoTheme.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _iconLoai(loai),
                        color: _mauCam,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '#${b['maBaoCao']} · ${b['tieuDe'] ?? ''}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: FoodGoTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _tenLoai(loai),
                            style: const TextStyle(
                              color: _mauCam,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: nenSt,
                        borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                      ),
                      child: Text(
                        tenSt,
                        style: TextStyle(
                          color: mauSt,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  b['noiDung']?.toString() ?? '',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: FoodGoTheme.ink,
                    height: 1.4,
                  ),
                ),
                if (xuLy.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: FoodGoTheme.infoSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: FoodGoTheme.info.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          size: 18,
                          color: FoodGoTheme.info,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Phản hồi Quản trị viên',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: FoodGoTheme.info,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                xuLy,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: FoodGoTheme.ink,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (choKhieuNai) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => _moForm(
                        loaiBanDau: 'KHIEU_NAI',
                        maBaoCaoGoc: id,
                        maCuaHang: (b['maCuaHang'] as num?)?.toInt(),
                        maDonHang: (b['maDonHang'] as num?)?.toInt(),
                      ),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.gavel_outlined, size: 17),
                      label: const Text('Khiếu nại báo cáo này'),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = _dangTai
        ? const Center(child: CircularProgressIndicator(color: _mauCam))
        : _loi != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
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
        : widget.laChuQuan
        ? TabBarView(
            children: [
              _danhSach(_cuaToi),
              _danhSach(_lienQuan, choKhieuNai: true),
            ],
          )
        : _danhSach(_cuaToi);

    final scaffold = Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        title: const Text('Báo cáo & Khiếu nại'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _dangTai ? null : _tai,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: widget.laChuQuan
            ? PreferredSize(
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
                    tabs: [
                      Tab(text: 'Tôi đã gửi (${_cuaToi.length})'),
                      Tab(text: 'Báo cáo về quán (${_lienQuan.length})'),
                    ],
                  ),
                ),
              )
            : null,
      ),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _mauCam,
        foregroundColor: Colors.white,
        elevation: 4,
        onPressed: () => _moForm(
          loaiBanDau: widget.loaiMacDinh,
          maCuaHang: widget.maCuaHangMacDinh,
          maDonHang: widget.maDonHangMacDinh,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Gửi báo cáo',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );

    if (widget.laChuQuan) {
      return DefaultTabController(length: 2, child: scaffold);
    }
    return scaffold;
  }
}
