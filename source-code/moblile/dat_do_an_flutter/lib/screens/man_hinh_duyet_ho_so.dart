import 'package:material_ui/material_ui.dart';

import '../services/quan_tri_vien_api_service.dart';
import '../widgets/anh_dai_dien_chung.dart';

class ManHinhDuyetHoSo extends StatefulWidget {
  final int tabBanDau;
  final int? moSanMaNguoiDung;

  const ManHinhDuyetHoSo({
    super.key,
    this.tabBanDau = 0,
    this.moSanMaNguoiDung,
  });

  @override
  State<ManHinhDuyetHoSo> createState() => _ManHinhDuyetHoSoState();
}

class _ManHinhDuyetHoSoState extends State<ManHinhDuyetHoSo> {
  static const Color _cam = Color(0xFFFF5A2C);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final _api = QuanTriVienApiService();

  late int _tab; // 0 = Quán ăn, 1 = Shipper
  String _locTrangThai = 'CHO_DUYET';
  bool _loading = true;
  bool _dangXuLy = false;
  bool _coThayDoi = false;
  bool _daMoSan = false;
  String? _error;

  List<Map<String, dynamic>> _dsQuan = [];
  List<Map<String, dynamic>> _dsShipper = [];
  int _demQuanCho = 0;
  int _demShipperCho = 0;

  static const _dsLoc = [
    ('CHO_DUYET', 'Chờ duyệt', Color(0xFFD97706)),
    ('DA_DUYET', 'Đã duyệt', Color(0xFF059669)),
    ('TU_CHOI', 'Từ chối', Color(0xFFDC2626)),
    ('TAT_CA', 'Tất cả', Color(0xFF1F2430)),
  ];

  @override
  void initState() {
    super.initState();
    _tab = widget.tabBanDau == 1 ? 1 : 0;
    _taiTatCa();
  }

  Future<void> _taiTatCa() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        _api.danhSachHoSoCuaHang(trangThai: _locTrangThai),
        _api.danhSachHoSoShipper(trangThai: _locTrangThai),
        _api.get('/tong-quan'),
      ]);
      if (!mounted) return;
      final tq = results[2] is Map
          ? Map<String, dynamic>.from(results[2] as Map)
          : <String, dynamic>{};
      setState(() {
        _dsQuan = List<Map<String, dynamic>>.from(results[0] as List);
        _dsShipper = List<Map<String, dynamic>>.from(results[1] as List);
        _demQuanCho = (tq['choDuyetCuaHang'] as num?)?.toInt() ?? 0;
        _demShipperCho = (tq['choDuyetShipper'] as num?)?.toInt() ?? 0;
        _loading = false;
      });

      if (!_daMoSan && widget.moSanMaNguoiDung != null) {
        _daMoSan = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _moChiTietHoSo(
              laCuaHang: _tab == 0,
              maNguoiDung: widget.moSanMaNguoiDung!,
            );
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _str(Map<String, dynamic> m, String key, [String macDinh = '—']) {
    final v = m[key]?.toString().trim();
    return (v == null || v.isEmpty) ? macDinh : v;
  }

  String _ngayGio(dynamic raw) {
    final s = raw?.toString() ?? '';
    final dt = DateTime.tryParse(s);
    if (dt == null) return s.isEmpty ? '—' : s;
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mi · $dd/$mm/${dt.year}';
  }

  (String, Color) _styleTrangThai(String st) => switch (st) {
    'CHO_DUYET' => ('Chờ duyệt', const Color(0xFFD97706)),
    'DA_DUYET' => ('Đã duyệt', const Color(0xFF059669)),
    'TU_CHOI' => ('Đã từ chối', const Color(0xFFDC2626)),
    _ => (st, Colors.grey),
  };

  void _thongBao(String msg, {bool loi = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: loi ? Colors.red.shade700 : const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _xacNhanPheDuyet({
    required bool laCuaHang,
    required int maNguoiDung,
    required String tenHienThi,
  }) async {
    if (_dangXuLy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          laCuaHang ? 'Phê duyệt quán ăn?' : 'Phê duyệt Shipper?',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          laCuaHang
              ? 'Xác nhận phê duyệt hồ sơ "$tenHienThi"? Hệ thống sẽ kích hoạt tài khoản chủ quán và tự động tạo cửa hàng hoạt động.'
              : 'Xác nhận phê duyệt hồ sơ tài xế "$tenHienThi"? Tài xế sẽ được phép đăng nhập và nhận giao đơn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Phê duyệt'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _dangXuLy = true);
    try {
      if (laCuaHang) {
        await _api.duyetHoSoCuaHang(maNguoiDung, trangThai: 'DA_DUYET');
      } else {
        await _api.duyetHoSoShipper(maNguoiDung, trangThai: 'DA_DUYET');
      }
      _coThayDoi = true;
      _thongBao(
        laCuaHang
            ? 'Đã phê duyệt hồ sơ và tạo cửa hàng "$tenHienThi".'
            : 'Đã phê duyệt hồ sơ Shipper "$tenHienThi".',
      );
      await _taiTatCa();
    } catch (e) {
      _thongBao(e.toString().replaceFirst('Exception: ', ''), loi: true);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _tuChoiHoSo({
    required bool laCuaHang,
    required int maNguoiDung,
    required String tenHienThi,
  }) async {
    if (_dangXuLy) return;

    final goiY = laCuaHang
        ? const [
            'Ảnh CCCD hoặc giấy phép kinh doanh bị mờ, không rõ chữ',
            'Thiếu hoặc sai giấy chứng nhận vệ sinh ATTP',
            'Thông tin cửa hàng / mã số thuế không trùng khớp',
            'Địa chỉ cửa hàng chưa đầy đủ hoặc không hợp lệ',
          ]
        : const [
            'Ảnh CCCD bị mờ hoặc thiếu mặt trước / mặt sau',
            'Giấy phép lái xe không rõ thông tin hoặc hết hạn',
            'Giấy đăng ký xe không khớp thông tin đăng ký',
            'Hồ sơ thiếu giấy tờ bắt buộc',
          ];

    final lyDo = await showDialog<String>(
      context: context,
      builder: (_) => _DialogLyDoTuChoi(
        tieuDe: laCuaHang
            ? 'Từ chối quán "$tenHienThi"'
            : 'Từ chối Shipper "$tenHienThi"',
        goiY: goiY,
      ),
    );
    if (lyDo == null || !mounted) return;

    setState(() => _dangXuLy = true);
    try {
      if (laCuaHang) {
        await _api.duyetHoSoCuaHang(
          maNguoiDung,
          trangThai: 'TU_CHOI',
          lyDoTuChoi: lyDo,
        );
      } else {
        await _api.duyetHoSoShipper(
          maNguoiDung,
          trangThai: 'TU_CHOI',
          lyDoTuChoi: lyDo,
        );
      }
      _coThayDoi = true;
      _thongBao('Đã từ chối hồ sơ "$tenHienThi".');
      await _taiTatCa();
    } catch (e) {
      _thongBao(e.toString().replaceFirst('Exception: ', ''), loi: true);
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _xemGiayTo({
    required bool laCuaHang,
    required int maNguoiDung,
    required String loai,
    required String tieuDe,
  }) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: _cam),
      ),
    );

    try {
      final file = await _api.taiGiayTo(
        laCuaHang: laCuaHang,
        maNguoiDung: maNguoiDung,
        loai: loai,
      );
      if (!mounted) return;
      Navigator.of(context).pop();

      final laPdf = file.contentType.contains('pdf');
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: laPdf ? Colors.white : Colors.black,
          insetPadding: const EdgeInsets.all(14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tieuDe,
                        style: TextStyle(
                          color: laPdf ? _chuDam : Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        color: laPdf ? _chuDam : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              if (laPdf)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.red,
                        size: 54,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tệp giấy tờ là định dạng PDF (${(file.bytes.length / 1024).toStringAsFixed(0)} KB).',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tệp đã được xác nhận tồn tại hợp lệ trên máy chủ.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: Colors.black54),
                      ),
                    ],
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.72,
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(18),
                    ),
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Image.memory(
                        file.bytes,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(32),
                          child: Text(
                            'Không thể hiển thị định dạng tệp này.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        _thongBao(e.toString().replaceFirst('Exception: ', ''), loi: true);
      }
    }
  }

  Future<void> _moChiTietHoSo({
    required bool laCuaHang,
    required int maNguoiDung,
  }) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: _cam),
      ),
    );

    Map<String, dynamic> data;
    try {
      data = laCuaHang
          ? await _api.chiTietHoSoCuaHang(maNguoiDung)
          : await _api.chiTietHoSoShipper(maNguoiDung);
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        _thongBao(e.toString().replaceFirst('Exception: ', ''), loi: true);
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();

    final st = _str(data, 'trangThai', '');
    final (tenSt, mauSt) = _styleTrangThai(st);
    final tenHienThi = laCuaHang
        ? _str(data, 'tenCuaHang', _str(data, 'hoTen'))
        : _str(data, 'hoTen');

    final giayToList = laCuaHang
        ? [
            (
              'cccd-mat-truoc',
              'CCCD mặt trước',
              data['coCCCDMatTruoc'] == true,
            ),
            ('cccd-mat-sau', 'CCCD mặt sau', data['coCCCDMatSau'] == true),
            (
              'giay-phep-kinh-doanh',
              'Giấy phép kinh doanh',
              data['coGiayPhepKinhDoanh'] == true,
            ),
            (
              'giay-attp',
              'Giấy chứng nhận ATTP',
              data['coGiayATTP'] == true,
            ),
          ]
        : [
            (
              'cccd-mat-truoc',
              'CCCD mặt trước',
              data['coCCCDMatTruoc'] == true,
            ),
            ('cccd-mat-sau', 'CCCD mặt sau', data['coCCCDMatSau'] == true),
            (
              'giay-phep-lai-xe',
              'Giấy phép lái xe',
              data['coGiayPhepLaiXe'] == true,
            ),
            (
              'giay-dang-ky-xe',
              'Giấy đăng ký xe',
              data['coGiayDangKyXe'] == true,
            ),
          ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.84,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollCtrl) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
                child: Row(
                  children: [
                    AnhDaiDienChung(
                      url: data['anhDaiDien'],
                      ten: tenHienThi,
                      radius: 22,
                      iconMacDinh: laCuaHang
                          ? Icons.storefront_rounded
                          : Icons.delivery_dining_rounded,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tenHienThi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: _chuDam,
                            ),
                          ),
                          const SizedBox(height: 3),
                          _badge(tenSt, mauSt),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.all(18),
                  children: [
                    if (st == 'TU_CHOI' &&
                        _str(data, 'lyDoTuChoi', '').isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          'Lý do từ chối: ${_str(data, 'lyDoTuChoi')}',
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _khungThongTin('Thông tin đăng ký', [
                      _dong('Họ tên chủ hồ sơ', _str(data, 'hoTen')),
                      _dong('Số điện thoại', _str(data, 'soDienThoai')),
                      if (_str(data, 'email', '').isNotEmpty)
                        _dong('Email', _str(data, 'email')),
                      if (laCuaHang) ...[
                        _dong('Tên cửa hàng', _str(data, 'tenCuaHang')),
                        _dong('Địa chỉ quán', _str(data, 'diaChi')),
                        _dong('Mã số thuế', _str(data, 'maSoThue')),
                      ],
                      _dong('Ngày nộp hồ sơ', _ngayGio(data['ngayNop'])),
                      if (data['ngayDuyet'] != null)
                        _dong('Ngày xử lý', _ngayGio(data['ngayDuyet'])),
                    ]),
                    if (data['coHoSo'] == false) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: Color(0xFFD97706),
                              size: 19,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tài khoản này đăng ký trước khi có quy trình nộp bộ ảnh giấy tờ. Bạn vẫn có thể Phê duyệt hoặc Từ chối trực tiếp.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF92400E),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text(
                      'Giấy tờ đính kèm (chạm để xem ảnh)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...giayToList.map((g) {
                      final coTep = g.$3;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: _nen,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: coTep
                                ? const Color(0xFF059669).withValues(alpha: 0.3)
                                : Colors.red.withValues(alpha: 0.25),
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            coTep
                                ? Icons.verified_outlined
                                : Icons.warning_amber_rounded,
                            color: coTep
                                ? const Color(0xFF059669)
                                : Colors.redAccent,
                          ),
                          title: Text(
                            g.$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            coTep ? 'Đã tải lên · Chạm để xem' : 'Chưa nộp tệp',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: coTep ? Colors.black54 : Colors.red,
                            ),
                          ),
                          trailing: coTep
                              ? const Icon(
                                  Icons.visibility_outlined,
                                  color: _cam,
                                  size: 20,
                                )
                              : null,
                          onTap: coTep
                              ? () => _xemGiayTo(
                                  laCuaHang: laCuaHang,
                                  maNguoiDung: maNguoiDung,
                                  loai: g.$1,
                                  tieuDe: g.$2,
                                )
                              : null,
                        ),
                      );
                    }),
                  ],
                ),
              ),
              if (st == 'CHO_DUYET')
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, -3),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              side: BorderSide(color: Colors.red.shade300),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _dangXuLy
                                ? null
                                : () {
                                    Navigator.of(sheetCtx).pop();
                                    _tuChoiHoSo(
                                      laCuaHang: laCuaHang,
                                      maNguoiDung: maNguoiDung,
                                      tenHienThi: tenHienThi,
                                    );
                                  },
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text(
                              'Từ chối',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF059669),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: _dangXuLy
                                ? null
                                : () {
                                    Navigator.of(sheetCtx).pop();
                                    _xacNhanPheDuyet(
                                      laCuaHang: laCuaHang,
                                      maNguoiDung: maNguoiDung,
                                      tenHienThi: tenHienThi,
                                    );
                                  },
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 19,
                            ),
                            label: const Text(
                              'Phê duyệt hồ sơ',
                              style: TextStyle(fontWeight: FontWeight.w800),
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
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _khungThongTin(String title, List<Widget> children) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _nen,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: _cam,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );

  Widget _dong(String nhan, String giaTri) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            nhan,
            style: const TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ),
        Expanded(
          child: Text(
            giaTri,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _chuDam,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _theHoSo(Map<String, dynamic> row, {required bool laCuaHang}) {
    final maNguoiDung = (row['maNguoiDung'] as num?)?.toInt() ?? 0;
    final st = _str(row, 'trangThai', 'CHO_DUYET');
    final (tenSt, mauSt) = _styleTrangThai(st);
    final tenChinh = laCuaHang
        ? _str(row, 'tenCuaHang', _str(row, 'hoTen'))
        : _str(row, 'hoTen');

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () =>
          _moChiTietHoSo(laCuaHang: laCuaHang, maNguoiDung: maNguoiDung),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnhDaiDienChung(
                  url: row['anhDaiDien'],
                  ten: tenChinh,
                  radius: 23,
                  iconMacDinh: laCuaHang
                      ? Icons.storefront_rounded
                      : Icons.delivery_dining_rounded,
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
                              tenChinh,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: _chuDam,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _badge(tenSt, mauSt),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (laCuaHang) ...[
                        Text(
                          'Chủ quán: ${_str(row, 'hoTen')} · ${_str(row, 'soDienThoai')}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          row['coHoSo'] == false
                              ? 'Tài khoản đăng ký cũ (chưa có bộ hồ sơ giấy tờ)'
                              : _str(row, 'diaChi'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: row['coHoSo'] == false
                                ? const Color(0xFFD97706)
                                : Colors.black54,
                            fontWeight: row['coHoSo'] == false
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ] else ...[
                        Text(
                          'SĐT: ${_str(row, 'soDienThoai')}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Colors.black87,
                          ),
                        ),
                        if (_str(row, 'email', '').isNotEmpty)
                          Text(
                            _str(row, 'email'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Nộp lúc: ${_ngayGio(row['ngayNop'])}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (st == 'TU_CHOI' &&
                _str(row, 'lyDoTuChoi', '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Lý do từ chối: ${_str(row, 'lyDoTuChoi')}',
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
            const Divider(height: 18, color: Color(0xFFF0F1F5)),
            Row(
              children: [
                Flexible(
                  child: TextButton.icon(
                    onPressed: () => _moChiTietHoSo(
                      laCuaHang: laCuaHang,
                      maNguoiDung: maNguoiDung,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: _cam,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.description_outlined, size: 17),
                    label: Text(
                      row['coHoSo'] == false ? 'Xem chi tiết' : 'Xem giấy tờ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                if (st == 'CHO_DUYET') ...[
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: _dangXuLy
                        ? null
                        : () => _tuChoiHoSo(
                            laCuaHang: laCuaHang,
                            maNguoiDung: maNguoiDung,
                            tenHienThi: tenChinh,
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Từ chối', softWrap: false),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _dangXuLy
                        ? null
                        : () => _xacNhanPheDuyet(
                            laCuaHang: laCuaHang,
                            maNguoiDung: maNguoiDung,
                            tenHienThi: tenChinh,
                          ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Duyệt', softWrap: false),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _nutTab({
    required int index,
    required IconData icon,
    required String nhan,
    required int demCho,
  }) {
    final active = _tab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: active ? _cam : _nen,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: active ? Colors.white : Colors.black54,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  nhan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: active ? Colors.white : _chuDam,
                  ),
                ),
              ),
              if (demCho > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: active ? Colors.white : _cam,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$demCho',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: active ? _cam : Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dsHienTai = _tab == 0 ? _dsQuan : _dsShipper;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_coThayDoi);
        }
      },
      child: Scaffold(
        backgroundColor: _nen,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _chuDam,
          elevation: 0,
          scrolledUnderElevation: 1,
          title: const Text(
            'Duyệt Quán ăn & Shipper',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
          actions: [
            IconButton(
              tooltip: 'Làm mới',
              onPressed: _loading ? null : _taiTatCa,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      _nutTab(
                        index: 0,
                        icon: Icons.storefront_rounded,
                        nhan: 'Quán ăn',
                        demCho: _demQuanCho,
                      ),
                      const SizedBox(width: 10),
                      _nutTab(
                        index: 1,
                        icon: Icons.delivery_dining_rounded,
                        nhan: 'Shipper',
                        demCho: _demShipperCho,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _dsLoc.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final (code, label, color) = _dsLoc[idx];
                        final selected = _locTrangThai == code;
                        return ChoiceChip(
                          selected: selected,
                          showCheckmark: false,
                          label: Text(label),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : color,
                          ),
                          selectedColor: color,
                          backgroundColor: color.withValues(alpha: 0.09),
                          side: BorderSide(
                            color: selected
                                ? color
                                : color.withValues(alpha: 0.25),
                          ),
                          onSelected: (_) {
                            if (_locTrangThai == code) return;
                            setState(() => _locTrangThai = code);
                            _taiTatCa();
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: _cam))
                  : _error != null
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
                            const SizedBox(height: 10),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _cam,
                              ),
                              onPressed: _taiTatCa,
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: _cam,
                      onRefresh: _taiTatCa,
                      child: dsHienTai.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Icon(
                                  _tab == 0
                                      ? Icons.storefront_outlined
                                      : Icons.delivery_dining_outlined,
                                  size: 62,
                                  color: Colors.black26,
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: Text(
                                    _locTrangThai == 'CHO_DUYET'
                                        ? (_tab == 0
                                              ? 'Hiện không có hồ sơ quán ăn nào đang chờ duyệt.'
                                              : 'Hiện không có hồ sơ Shipper nào đang chờ duyệt.')
                                        : 'Không có hồ sơ nào trong mục này.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.black54,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                24,
                              ),
                              itemCount: dsHienTai.length,
                              itemBuilder: (_, i) => _theHoSo(
                                dsHienTai[i],
                                laCuaHang: _tab == 0,
                              ),
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogLyDoTuChoi extends StatefulWidget {
  final String tieuDe;
  final List<String> goiY;

  const _DialogLyDoTuChoi({
    required this.tieuDe,
    required this.goiY,
  });

  @override
  State<_DialogLyDoTuChoi> createState() => _DialogLyDoTuChoiState();
}

class _DialogLyDoTuChoiState extends State<_DialogLyDoTuChoi> {
  static const String _mucKhac = '__KHAC__';
  static const Color _mauDo = Color(0xFFDC2626);

  final _ctrl = TextEditingController();
  String? _chon;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String get _ketQua {
    if (_chon == null) return '';
    if (_chon == _mucKhac) return _ctrl.text.trim();
    return _chon!.trim();
  }

  @override
  Widget build(BuildContext context) {
    final hopLe = _ketQua.length >= 3;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.tieuDe,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chọn hoặc nhập lý do từ chối *',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              ...widget.goiY.map((g) => _muc(g, g)),
              _muc(_mucKhac, 'Lý do khác (tự nhập)'),
              if (_chon == _mucKhac) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 500,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Nhập cụ thể lý do từ chối hồ sơ...',
                    filled: true,
                    fillColor: const Color(0xFFF4F6FA),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _mauDo),
          onPressed: hopLe ? () => Navigator.of(context).pop(_ketQua) : null,
          child: const Text('Xác nhận từ chối'),
        ),
      ],
    );
  }

  Widget _muc(String val, String label) {
    final chon = _chon == val;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _chon = val),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: chon ? const Color(0xFFFEF2F2) : const Color(0xFFF6F7FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: chon ? _mauDo.withValues(alpha: 0.6) : Colors.black12,
          ),
        ),
        child: Row(
          children: [
            Icon(
              chon
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: chon ? _mauDo : Colors.black38,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: chon ? FontWeight.w700 : FontWeight.w500,
                  color: chon ? const Color(0xFF991B1B) : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
