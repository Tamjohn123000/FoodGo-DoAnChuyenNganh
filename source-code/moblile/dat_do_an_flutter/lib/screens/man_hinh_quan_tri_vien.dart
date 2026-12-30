import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/ho_so_ca_nhan_api_service.dart';
import '../services/quan_tri_vien_api_service.dart';
import '../widgets/anh_dai_dien_chung.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import 'man_hinh_duyet_ho_so.dart';
import 'man_hinh_bao_mat_tai_khoan.dart';
import 'man_hinh_khuyen_mai.dart';
import 'man_hinh_danh_muc_he_thong.dart';

class ManHinhQuanTriVien extends StatefulWidget {
  const ManHinhQuanTriVien({
    super.key,
    required this.tenNguoiDung,
    required this.onDangXuat,
    required this.dangDangXuat,
  });

  final String tenNguoiDung;
  final VoidCallback onDangXuat;
  final bool dangDangXuat;

  @override
  State<ManHinhQuanTriVien> createState() => _ManHinhQuanTriVienState();
}

class _ManHinhQuanTriVienState extends State<ManHinhQuanTriVien> {
  static const Color _cam = Color(0xFFFF5A2C);
  static const Color _camDam = Color(0xFFE04318);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final _api = QuanTriVienApiService();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  int _tab = 0;
  int _page = 1;
  int _requestId = 0;
  bool _loading = false;
  String? _error;

  String _tuKhoa = '';
  String _locTrangThaiDon = '';
  String _locVaiTro = '';

  Map<String, dynamic> _summary = {};
  String? _anhDaiDienAdmin;
  List<Map<String, dynamic>> _rows = [];

  final _tabs = const [
    (Icons.dashboard_rounded, Icons.dashboard_outlined, 'Tổng quan', '/tong-quan'),
    (Icons.people_alt_rounded, Icons.people_alt_outlined, 'Tài khoản', '/nguoi-dung'),
    (Icons.storefront_rounded, Icons.storefront_outlined, 'Cửa hàng', '/cua-hang'),
    (Icons.receipt_long_rounded, Icons.receipt_long_outlined, 'Đơn hàng', '/don-hang'),
    (Icons.flag_rounded, Icons.flag_outlined, 'Báo cáo', '/bao-cao'),
  ];

  static const _dsTrangThaiDon = <(String, String, Color)>[
    ('', 'Tất cả', Color(0xFF4B5563)),
    ('CHO_XAC_NHAN', 'Chờ xác nhận', Color(0xFFD97706)),
    ('DANG_CHUAN_BI', 'Đang chuẩn bị', Color(0xFF2563EB)),
    ('CHO_SHIPPER', 'Chờ shipper', Color(0xFF4F46E5)),
    ('DANG_GIAO', 'Đang giao', Color(0xFF7C3AED)),
    ('HOAN_THANH', 'Hoàn thành', Color(0xFF059669)),
    ('DA_HUY', 'Đã hủy', Color(0xFFDC2626)),
  ];

  static const _dsVaiTro = <(String, String)>[
    ('', 'Tất cả'),
    ('KHACH_HANG', 'Khách hàng'),
    ('CHU_CUA_HANG', 'Chủ quán'),
    ('SHIPPER', 'Shipper'),
    ('QUAN_TRI_VIEN', 'Admin'),
  ];

  @override
  void initState() {
    super.initState();
    _taiHoSoAdmin();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _taiHoSoAdmin() async {
    try {
      final hs = await HoSoCaNhanApiService().layHoSo();
      if (!mounted) return;
      setState(() {
        _anhDaiDienAdmin = hs['anhDaiDien']?.toString().trim();
      });
    } catch (_) {}
  }

  Future<void> _doiAnhDaiDienAdmin() async {
    final urlMoi = await moHopThoaiDoiAnhDaiDien(
      context,
      tieuDe: 'Ảnh đại diện Quản trị viên',
      anhHienTai: _anhDaiDienAdmin,
      moTa: 'Cập nhật ảnh đại diện cho tài khoản quản trị viên.',
    );
    if (urlMoi == null || !mounted) return;
    setState(() => _anhDaiDienAdmin = urlMoi);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã cập nhật ảnh đại diện thành công.')),
    );
  }

  Future<void> _moDuyetHoSo({int tabBanDau = 0, int? maNguoiDung}) async {
    final coThayDoi = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ManHinhDuyetHoSo(
          tabBanDau: tabBanDau,
          moSanMaNguoiDung: maNguoiDung,
        ),
      ),
    );
    if (coThayDoi == true && mounted) {
      await _load();
    }
  }

  Future<void> _load() async {
    final reqId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = <String, String>{};
      if (_tab == 1) {
        if (_tuKhoa.isNotEmpty) query['tuKhoa'] = _tuKhoa;
        if (_locVaiTro.isNotEmpty) query['vaiTro'] = _locVaiTro;
      } else if (_tab == 2) {
        if (_tuKhoa.isNotEmpty) query['tuKhoa'] = _tuKhoa;
      } else if (_tab == 3) {
        if (_tuKhoa.isNotEmpty) query['maDon'] = _tuKhoa;
        if (_locTrangThaiDon.isNotEmpty) query['trangThai'] = _locTrangThaiDon;
      }

      final result = await _api.get(
        _tabs[_tab].$4,
        page: _tab == 0 ? null : _page,
        query: query.isEmpty ? null : query,
      );
      if (!mounted || reqId != _requestId) return;
      setState(() {
        if (_tab == 0) {
          _summary = Map<String, dynamic>.from(result as Map);
        } else {
          _rows = (result as List)
              .whereType<Map>()
              .map((x) => Map<String, dynamic>.from(x))
              .toList();
        }
      });
    } catch (e) {
      if (!mounted || reqId != _requestId) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted && reqId == _requestId) {
        setState(() => _loading = false);
      }
    }
  }

  void _choose(int index, {String? locDon}) {
    if (index == _tab && locDon == null) return;
    _debounce?.cancel();
    setState(() {
      _tab = index;
      _page = 1;
      _rows = [];
      _error = null;
      _tuKhoa = '';
      _searchCtrl.clear();
      _locVaiTro = '';
      _locTrangThaiDon = locDon ?? '';
    });
    _load();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      final trimmed = value.trim();
      if (trimmed == _tuKhoa) return;
      setState(() {
        _tuKhoa = trimmed;
        _page = 1;
      });
      _load();
    });
  }

  void _submitSearch() {
    _debounce?.cancel();
    final trimmed = _searchCtrl.text.trim();
    setState(() {
      _tuKhoa = trimmed;
      _page = 1;
    });
    _load();
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    if (_tuKhoa.isEmpty) {
      setState(() {});
      return;
    }
    setState(() {
      _tuKhoa = '';
      _page = 1;
    });
    _load();
  }

  String _field(Map<String, dynamic> data, String key, [String macDinh = '—']) {
    final v = data[key]?.toString().trim();
    return (v == null || v.isEmpty) ? macDinh : v;
  }

  String _maDonRieng(Map<String, dynamic> row) {
    final code = row['maDonHienThi']?.toString().trim();
    if (code != null && code.isNotEmpty) return code;
    return '#${_field(row, 'maDonHang')}';
  }

  String _tien(dynamic value) {
    final amount = value is num
        ? value.round()
        : (num.tryParse('$value')?.round() ?? 0);
    final str = amount.toString();
    final formatted = str.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    return '$formattedđ';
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

  (String, Color) _thongTinTrangThaiDon(String status) => switch (status) {
    'CHO_XAC_NHAN' => ('Chờ xác nhận', const Color(0xFFD97706)),
    'DANG_CHUAN_BI' => ('Đang chuẩn bị', const Color(0xFF2563EB)),
    'CHO_SHIPPER' => ('Chờ shipper', const Color(0xFF4F46E5)),
    'DANG_GIAO' => ('Đang giao', const Color(0xFF7C3AED)),
    'HOAN_THANH' => ('Hoàn thành', const Color(0xFF059669)),
    'DA_HUY' => ('Đã hủy', const Color(0xFFDC2626)),
    _ => (status, Colors.grey),
  };

  (String, Color) _thongTinTrangThaiChung(String status) => switch (status) {
    'HOAT_DONG' => ('Hoạt động', const Color(0xFF059669)),
    'TAM_KHOA' => ('Tạm khóa', const Color(0xFFD97706)),
    'TAM_NGUNG' => ('Tạm ngừng', const Color(0xFFD97706)),
    'DA_KHOA' || 'BI_KHOA' => ('Đã khóa', const Color(0xFFDC2626)),
    'MOI' => ('Mới', const Color(0xFFDC2626)),
    'DANG_XU_LY' => ('Đang xử lý', const Color(0xFF2563EB)),
    'DA_GIAI_QUYET' => ('Đã giải quyết', const Color(0xFF059669)),
    'TU_CHOI' => ('Từ chối', const Color(0xFF6B7280)),
    _ => (status, Colors.grey),
  };

  (String, Color, IconData) _thongTinVaiTro(String role) => switch (role) {
    'KHACH_HANG' => ('Khách hàng', const Color(0xFF2563EB), Icons.person_rounded),
    'CHU_CUA_HANG' => ('Chủ quán', const Color(0xFFD97706), Icons.storefront_rounded),
    'SHIPPER' => ('Shipper', const Color(0xFF059669), Icons.delivery_dining_rounded),
    'QUAN_TRI_VIEN' => ('Quản trị', const Color(0xFF7C3AED), Icons.admin_panel_settings_rounded),
    _ => (role, Colors.grey, Icons.badge_outlined),
  };

  Future<void> _saoChepMaDon(String maDon) async {
    await Clipboard.setData(ClipboardData(text: maDon));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép mã đơn $maDon'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _badge(String text, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.28)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  // =========================================================================
  // TAB 0: TONG QUAN (MODERN DASHBOARD)
  // =========================================================================
  Widget _overview() {
    final doanhThu = _summary['doanhThuHoanThanh'] ?? 0;
    final donHomNay = (_summary['donHomNay'] as num?)?.toInt() ?? 0;
    final baoCaoMoi = (_summary['baoCaoMoi'] as num?)?.toInt() ?? 0;
    final choDuyet =
        ((_summary['choDuyetShipper'] as num?)?.toInt() ?? 0) +
        ((_summary['choDuyetCuaHang'] as num?)?.toInt() ?? 0);

    return RefreshIndicator(
      color: _cam,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // Gradient Hero Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_cam, _camDam],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: _cam.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnhDaiDienChung(
                      url: _anhDaiDienAdmin,
                      ten: widget.tenNguoiDung,
                      radius: 23,
                      iconMacDinh: Icons.admin_panel_settings_rounded,
                      mauNen: Colors.white,
                      mauIcon: _cam,
                      hienNutSua: true,
                      onTap: _doiAnhDaiDienAdmin,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Xin chào, ${widget.tenNguoiDung}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Trung tâm điều hành hệ thống FoodGo',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Doanh thu đơn hoàn thành',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _tien(doanhThu),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '$donHomNay',
                              style: const TextStyle(
                                color: _cam,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Đơn hôm nay',
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (baoCaoMoi > 0 || choDuyet > 0) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (baoCaoMoi > 0)
                        InkWell(
                          onTap: () => _choose(4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.notifications_active_rounded,
                                  color: Colors.white,
                                  size: 15,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$baoCaoMoi báo cáo mới cần xử lý',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (choDuyet > 0)
                        InkWell(
                          onTap: () {
                            final quanCho =
                                (_summary['choDuyetCuaHang'] as num?)?.toInt() ??
                                0;
                            _moDuyetHoSo(tabBanDau: quanCho > 0 ? 0 : 1);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_user_outlined,
                                  color: Colors.white,
                                  size: 15,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$choDuyet hồ sơ chờ duyệt',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 18),
          const Text(
            'Chỉ số hệ thống',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _chuDam,
            ),
          ),
          const SizedBox(height: 10),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.48,
            children: [
              _kpiCard(
                title: 'Tài khoản',
                value: _field(_summary, 'nguoiDung', '0'),
                icon: Icons.people_alt_rounded,
                color: const Color(0xFF2563EB),
                onTap: () => _choose(1),
              ),
              _kpiCard(
                title: 'Cửa hàng',
                value: _field(_summary, 'cuaHang', '0'),
                icon: Icons.storefront_rounded,
                color: const Color(0xFFD97706),
                onTap: () => _choose(2),
              ),
              _kpiCard(
                title: 'Tổng đơn hàng',
                value: _field(_summary, 'donHang', '0'),
                icon: Icons.receipt_long_rounded,
                color: _cam,
                onTap: () => _choose(3),
              ),
              _kpiCard(
                title: 'Đang xử lý',
                value: _field(_summary, 'donDangXuLy', '0'),
                icon: Icons.local_shipping_rounded,
                color: const Color(0xFF7C3AED),
                onTap: () => _choose(3, locDon: 'DANG_GIAO'),
              ),
              _kpiCard(
                title: 'Hoàn thành',
                value: _field(_summary, 'donHoanThanh', '0'),
                icon: Icons.check_circle_rounded,
                color: const Color(0xFF059669),
                onTap: () => _choose(3, locDon: 'HOAN_THANH'),
              ),
              _kpiCard(
                title: 'Báo cáo mới',
                value: _field(_summary, 'baoCaoMoi', '0'),
                icon: Icons.flag_rounded,
                color: const Color(0xFFDC2626),
                onTap: () => _choose(4),
              ),
            ],
          ),

          const SizedBox(height: 18),
          const Text(
            'Thao tác nhanh',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _chuDam,
            ),
          ),
          const SizedBox(height: 10),

          _quickActionTile(
            icon: Icons.fact_check_rounded,
            color: const Color(0xFFD97706),
            title: 'Duyệt hồ sơ Quán ăn & Shipper',
            subtitle:
                '${_field(_summary, 'choDuyetCuaHang', '0')} quán ăn · ${_field(_summary, 'choDuyetShipper', '0')} shipper đang chờ phê duyệt',
            onTap: () {
              final quanCho =
                  (_summary['choDuyetCuaHang'] as num?)?.toInt() ?? 0;
              _moDuyetHoSo(tabBanDau: quanCho > 0 ? 0 : 1);
            },
          ),
          const SizedBox(height: 10),
          _quickActionTile(
            icon: Icons.category_rounded,
            color: const Color(0xFF0284C7),
            title: 'Quản lý danh mục hệ thống',
            subtitle: 'Thêm, sửa, sắp xếp danh mục chuẩn trên Trang chủ',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ManHinhDanhMucHeThong(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _quickActionTile(
            icon: Icons.search_rounded,
            color: _cam,
            title: 'Tra cứu đơn hàng theo mã',
            subtitle: 'Tìm nhanh theo mã đơn riêng (FG-...), khách hàng hoặc quán',
            onTap: () => _choose(3),
          ),
          const SizedBox(height: 10),
          _quickActionTile(
            icon: Icons.local_offer_rounded,
            color: const Color(0xFF7C3AED),
            title: 'Quản lý khuyến mãi hệ thống',
            subtitle: 'Tạo và điều chỉnh mã giảm giá toàn sàn FoodGo',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ManHinhKhuyenMai(maCuaHang: null),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _quickActionTile(
            icon: Icons.support_agent_rounded,
            color: const Color(0xFF059669),
            title: 'Xử lý báo cáo & khiếu nại',
            subtitle: 'Tổng ${_field(_summary, 'baoCao', '0')} báo cáo (${_field(_summary, 'baoCaoMoi', '0')} chưa xử lý)',
            onTap: () => _choose(4),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const Spacer(),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: _chuDam,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: _chuDam,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.black38),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // ACTIONS: CAP NHAT TRANG THAI, XU LY BAO CAO, XEM CHI TIET DON HANG
  // =========================================================================
  Future<void> _updateStatus(Map<String, dynamic> row, String status) async {
    if (_loading) return;
    final isUser = _tab == 1;
    final idKey = isUser ? 'maNguoiDung' : 'maCuaHang';
    final path = isUser
        ? '/nguoi-dung/${row[idKey]}/trang-thai'
        : '/cua-hang/${row[idKey]}/trang-thai';
    final label = isUser ? _field(row, 'hoTen') : _field(row, 'tenCuaHang');
    final (tenSt, _) = _thongTinTrangThaiChung(status);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Xác nhận thay đổi'),
        content: Text('Bạn muốn chuyển "$label" sang trạng thái "$tenSt"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cam),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _loading = true);
    try {
      await _api.put(path, {'trangThai': status});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cập nhật trạng thái thành công'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _handleReport(Map<String, dynamic> row) async {
    if (_loading ||
        ['DA_GIAI_QUYET', 'TU_CHOI'].contains(_field(row, 'trangThai'))) {
      return;
    }
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (ctx) => _DialogXuLyBaoCao(row: row),
    );
    if (result == null || !mounted) return;
    setState(() => _loading = true);
    try {
      await _api.put('/bao-cao/${row['maBaoCao']}/xu-ly', result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã cập nhật xử lý báo cáo'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _moChiTietDonHang(Map<String, dynamic> row) async {
    final id = (row['maDonHang'] as num?)?.toInt();
    if (id == null) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: _cam),
      ),
    );

    Map<String, dynamic> data;
    try {
      data = await _api.chiTietDonHang(id);
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();

    final maDon = _maDonRieng(data);
    final (tenSt, mauSt) = _thongTinTrangThaiDon(_field(data, 'trangThai'));
    final items = (data['chiTiet'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 10, 14),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF5F2),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  maDon,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: _cam,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _saoChepMaDon(maDon),
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                    color: _cam,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _badge(tenSt, mauSt),
                              const SizedBox(width: 8),
                              Text(
                                'ID #$id',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_field(data, 'trangThai') == 'DA_HUY' &&
                          _field(data, 'lyDoHuy', '') != '') ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFFECACA),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.cancel_outlined,
                                color: Color(0xFFDC2626),
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Lý do hủy: ${_field(data, 'lyDoHuy')}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _detailSection('Cửa hàng', [
                        Row(
                          children: [
                            AnhDaiDienChung(
                              url: data['hinhAnhCuaHang'],
                              ten: _field(data, 'tenCuaHang'),
                              radius: 18,
                              iconMacDinh: Icons.storefront_rounded,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _field(data, 'tenCuaHang'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: _chuDam,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _detailRow('Địa chỉ', _field(data, 'diaChiCuaHang')),
                        _detailRow('SĐT quán', _field(data, 'soDienThoaiCuaHang')),
                      ]),
                      const SizedBox(height: 12),
                      _detailSection('Khách hàng & Giao nhận', [
                        Row(
                          children: [
                            AnhDaiDienChung(
                              url: data['anhDaiDienKhachHang'],
                              ten: _field(data, 'tenKhachHang'),
                              radius: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _detailRow('Người đặt', _field(data, 'tenKhachHang')),
                            ),
                          ],
                        ),
                        if ((data['tenShipper']?.toString().trim() ?? '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                AnhDaiDienChung(
                                  url: data['anhDaiDienShipper'],
                                  ten: _field(data, 'tenShipper'),
                                  radius: 16,
                                  iconMacDinh: Icons.delivery_dining_rounded,
                                  mauNen: const Color(0xFFECFDF5),
                                  mauIcon: const Color(0xFF059669),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _detailRow('Shipper', _field(data, 'tenShipper')),
                                ),
                              ],
                            ),
                          ),
                        _detailRow('Người nhận', _field(data, 'tenNguoiNhan')),
                        _detailRow('SĐT nhận', _field(data, 'soDienThoaiNhan')),
                        _detailRow('Địa chỉ giao', _field(data, 'diaChiGiao')),
                        _detailRow(
                          'Shipper',
                          _field(data, 'tenShipper', 'Chưa phân công'),
                        ),
                        _detailRow('Thời gian đặt', _ngayGio(data['ngayDat'])),
                        if (_field(data, 'ghiChu', '') != '')
                          _detailRow('Ghi chú', _field(data, 'ghiChu')),
                      ]),
                      const SizedBox(height: 12),
                      const Text(
                        'Danh sách món ăn',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: _chuDam,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...items.map((item) {
                        final tuyChon = moTaTuyChon(item);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _nen,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_field(item, 'tenMonAn')} × ${_field(item, 'soLuong', '1')}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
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
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _tien(item['thanhTien']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _chuDam,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 20),
                      _priceRow('Tiền món', _tien(data['tongTienMon'])),
                      _priceRow('Phí giao hàng', _tien(data['phiGiaoHang'])),
                      if (((data['tienGiamGia'] as num?) ?? 0) > 0)
                        _priceRow(
                          'Giảm giá ${_field(data, 'maCode', '')}',
                          '-${_tien(data['tienGiamGia'])}',
                          valueColor: const Color(0xFF059669),
                        ),
                      const SizedBox(height: 6),
                      _priceRow(
                        'Tổng thanh toán (${_field(data, 'phuongThucThanhToan', 'COD')})',
                        _tien(data['tongThanhToan']),
                        bold: true,
                        valueColor: _cam,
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

  Widget _detailSection(String title, List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _nen,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: _cam,
          ),
        ),
        const SizedBox(height: 6),
        ...children,
      ],
    ),
  );

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            '$label:',
            style: const TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _chuDam,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _priceRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: bold ? 14 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              color: bold ? _chuDam : Colors.black54,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 16 : 13.5,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: valueColor ?? _chuDam,
          ),
        ),
      ],
    ),
  );

  // =========================================================================
  // SEARCH BAR & FILTER CHIPS FOR LIST TABS
  // =========================================================================
  Widget _thanhTimKiemVaLoc() {
    if (_tab == 4) return const SizedBox.shrink();

    final hint = switch (_tab) {
      1 => 'Tìm theo tên, email hoặc số điện thoại...',
      2 => 'Tìm theo tên cửa hàng, địa chỉ, chủ quán...',
      _ => 'Nhập mã đơn hàng (VD: FG-261216-...), tên khách, quán...',
    };

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  onSubmitted: (_) => _submitSearch(),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: Colors.black45,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: _cam,
                      size: 21,
                    ),
                    suffixIcon: _searchCtrl.text.isNotEmpty || _tuKhoa.isNotEmpty
                        ? IconButton(
                            tooltip: 'Xóa từ khóa',
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close_rounded, size: 19),
                          )
                        : null,
                    filled: true,
                    fillColor: _nen,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _cam, width: 1.4),
                    ),
                  ),
                ),
              ),
              if (_tab == 3) ...[
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _cam,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _loading ? null : _submitSearch,
                  child: const Text(
                    'Tìm',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
          if (_tab == 3) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _dsTrangThaiDon.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final (code, label, color) = _dsTrangThaiDon[idx];
                  final selected = _locTrangThaiDon == code;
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
                      color: selected ? color : color.withValues(alpha: 0.25),
                    ),
                    onSelected: (_) {
                      if (_locTrangThaiDon == code) return;
                      setState(() {
                        _locTrangThaiDon = code;
                        _page = 1;
                      });
                      _load();
                    },
                  );
                },
              ),
            ),
          ],
          if (_tab == 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _dsVaiTro.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) {
                  final (code, label) = _dsVaiTro[idx];
                  final selected = _locVaiTro == code;
                  return ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    label: Text(label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : _chuDam,
                    ),
                    selectedColor: _cam,
                    backgroundColor: _nen,
                    side: BorderSide(
                      color: selected ? _cam : Colors.black12,
                    ),
                    onSelected: (_) {
                      if (_locVaiTro == code) return;
                      setState(() {
                        _locVaiTro = code;
                        _page = 1;
                      });
                      _load();
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusMenu(Map<String, dynamic> row, {required bool isUser}) {
    final current = _field(row, 'trangThai');
    if ((isUser &&
            (_field(row, 'vaiTro') == 'QUAN_TRI_VIEN' ||
                current == 'DA_KHOA')) ||
        (!isUser && current == 'BI_KHOA')) {
      return const Padding(
        padding: EdgeInsets.all(6),
        child: Icon(Icons.lock_outline_rounded, color: Colors.black26, size: 20),
      );
    }
    final target = current == 'HOAT_DONG' ? 'TAM_KHOA' : 'HOAT_DONG';
    final actual = isUser
        ? target
        : (current == 'HOAT_DONG' ? 'TAM_NGUNG' : 'HOAT_DONG');
    return PopupMenuButton<String>(
      tooltip: 'Quản lý trạng thái',
      icon: const Icon(Icons.more_vert_rounded, color: Colors.black54),
      onSelected: (value) => _updateStatus(row, value),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: actual,
          child: Row(
            children: [
              Icon(
                actual == 'HOAT_DONG'
                    ? Icons.check_circle_outline_rounded
                    : Icons.pause_circle_outline_rounded,
                size: 18,
                color: actual == 'HOAT_DONG' ? Colors.green : Colors.orange,
              ),
              const SizedBox(width: 8),
              Text(
                actual == 'HOAT_DONG'
                    ? 'Cho hoạt động trở lại'
                    : (isUser ? 'Tạm khóa tài khoản' : 'Tạm ngừng cửa hàng'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // MODERN CARDS FOR EACH TAB
  // =========================================================================
  Widget _itemCard(Map<String, dynamic> row) {
    switch (_tab) {
      case 1:
        return _userCard(row);
      case 2:
        return _storeCard(row);
      case 3:
        return _orderCard(row);
      default:
        return _reportCard(row);
    }
  }

  Widget _userCard(Map<String, dynamic> row) {
    final hoTen = _field(row, 'hoTen');
    final (tenVt, mauVt, iconVt) = _thongTinVaiTro(_field(row, 'vaiTro'));
    final (tenSt, mauSt) = _thongTinTrangThaiChung(_field(row, 'trangThai'));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnhDaiDienChung(
            url: row['anhDaiDien'],
            ten: hoTen,
            radius: 22,
            iconMacDinh: iconVt,
            mauNen: mauVt.withValues(alpha: 0.14),
            mauIcon: mauVt,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hoTen,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _chuDam,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _field(row, 'email', _field(row, 'soDienThoai')),
                  style: const TextStyle(fontSize: 12.5, color: Colors.black54),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _badge(tenVt, mauVt, icon: iconVt),
                    _badge(tenSt, mauSt),
                    if (_field(row, 'trangThaiDuyet', '') == 'CHO_DUYET')
                      _badge('Chờ duyệt hồ sơ', const Color(0xFFD97706)),
                    if (_field(row, 'trangThaiDuyet', '') == 'TU_CHOI')
                      _badge('Hồ sơ bị từ chối', const Color(0xFFDC2626)),
                  ],
                ),
                if (_field(row, 'trangThaiDuyet', '') == 'CHO_DUYET' &&
                    (_field(row, 'vaiTro') == 'CHU_CUA_HANG' ||
                        _field(row, 'vaiTro') == 'SHIPPER')) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFEFE8),
                      foregroundColor: _cam,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () {
                      final uid = (row['maNguoiDung'] as num?)?.toInt();
                      if (uid == null) return;
                      _moDuyetHoSo(
                        tabBanDau:
                            _field(row, 'vaiTro') == 'CHU_CUA_HANG' ? 0 : 1,
                        maNguoiDung: uid,
                      );
                    },
                    icon: const Icon(Icons.fact_check_outlined, size: 16),
                    label: const Text(
                      'Xem & Duyệt hồ sơ',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ],
            ),
          ),
          _statusMenu(row, isUser: true),
        ],
      ),
    );
  }

  Widget _storeCard(Map<String, dynamic> row) {
    final (tenSt, mauSt) = _thongTinTrangThaiChung(_field(row, 'trangThai'));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnhDaiDienChung(
            url: row['hinhAnh'],
            ten: _field(row, 'tenCuaHang'),
            radius: 24,
            iconMacDinh: Icons.storefront_rounded,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _field(row, 'tenCuaHang'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _chuDam,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _field(row, 'diaChi'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Colors.black54),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    AnhDaiDienChung(
                      url: row['anhChu'] ?? row['hinhAnh'],
                      ten: _field(row, 'tenChu'),
                      radius: 10,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Chủ: ${_field(row, 'tenChu')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _badge(tenSt, mauSt),
              ],
            ),
          ),
          _statusMenu(row, isUser: false),
        ],
      ),
    );
  }

  Widget _orderCard(Map<String, dynamic> row) {
    final maDon = _maDonRieng(row);
    final (tenSt, mauSt) = _thongTinTrangThaiDon(_field(row, 'trangThai'));
    final pttt = _field(row, 'phuongThucThanhToan', 'COD');
    final shipper = row['tenShipper']?.toString().trim() ?? '';
    final soMon = (row['soMon'] as num?)?.toInt() ?? 0;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _moChiTietDonHang(row),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Order code badge + copy button + status pill
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _saoChepMaDon(maDon),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _cam.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.confirmation_number_outlined,
                          size: 14,
                          color: _cam,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          maDon,
                          style: const TextStyle(
                            color: _cam,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.copy_rounded, size: 13, color: _cam),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                _badge(tenSt, mauSt),
              ],
            ),
            const SizedBox(height: 11),
            // Store & Customer
            Row(
              children: [
                AnhDaiDienChung(
                  url: row['hinhAnhCuaHang'],
                  ten: _field(row, 'tenCuaHang'),
                  radius: 13,
                  iconMacDinh: Icons.storefront_rounded,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _field(row, 'tenCuaHang'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: _chuDam,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                AnhDaiDienChung(
                  url: row['anhDaiDienKhachHang'],
                  ten: _field(row, 'tenNguoiNhan'),
                  radius: 12,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_field(row, 'tenNguoiNhan')}${_field(row, 'soDienThoaiNhan', '') != '' ? ' · ${_field(row, 'soDienThoaiNhan')}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            if (shipper.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  AnhDaiDienChung(
                    url: row['anhDaiDienShipper'],
                    ten: shipper,
                    radius: 12,
                    iconMacDinh: Icons.delivery_dining_rounded,
                    mauNen: const Color(0xFFECFDF5),
                    mauIcon: const Color(0xFF059669),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Shipper: $shipper',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF059669),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_field(row, 'trangThai') == 'DA_HUY' &&
                _field(row, 'lyDoHuy', '') != '') ...[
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
                        'Lý do hủy: ${_field(row, 'lyDoHuy')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 18, color: Color(0xFFF0F1F5)),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _nen,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          pttt,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                      if (soMon > 0)
                        Text(
                          '$soMon món',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      Text(
                        _ngayGio(row['ngayDat']),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _tien(row['tongThanhToan']),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: _cam,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _reportCard(Map<String, dynamic> row) {
    final st = _field(row, 'trangThai');
    final (tenSt, mauSt) = _thongTinTrangThaiChung(st);
    final daKetThuc = st == 'DA_GIAI_QUYET' || st == 'TU_CHOI';

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(_field(row, 'tieuDe')),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _badge(tenSt, mauSt),
                const SizedBox(height: 10),
                Text(
                  'Người gửi: ${_field(row, 'tenNguoiBaoCao')}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(_field(row, 'noiDung')),
                if (_field(row, 'noiDungXuLy', '') != '') ...[
                  const Divider(height: 20),
                  Text(
                    'Nội dung xử lý:\n${_field(row, 'noiDungXuLy')}',
                    style: const TextStyle(color: Colors.black87),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Đóng'),
            ),
            if (!daKetThuc)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _cam),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _handleReport(row);
                },
                child: const Text('Xử lý ngay'),
              ),
          ],
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnhDaiDienChung(
              url: row['anhNguoiBaoCao'],
              ten: _field(row, 'tenNguoiBaoCao'),
              radius: 21,
              mauNen: mauSt.withValues(alpha: 0.12),
              mauIcon: mauSt,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _field(row, 'tieuDe'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: _chuDam,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_field(row, 'tenNguoiBaoCao')} · ${_field(row, 'loaiBaoCao')}',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 8),
                  _badge(tenSt, mauSt),
                ],
              ),
            ),
            if (!daKetThuc)
              IconButton(
                tooltip: 'Xử lý báo cáo',
                icon: const Icon(Icons.edit_note_rounded, color: _cam),
                onPressed: () => _handleReport(row),
              ),
          ],
        ),
      ),
    );
  }

  Widget _listing() {
    return Column(
      children: [
        _thanhTimKiemVaLoc(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _cam))
              : _error != null
              ? _errorView()
              : RefreshIndicator(
                  color: _cam,
                  onRefresh: _load,
                  child: _rows.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 90),
                            Icon(
                              _tab == 3
                                  ? Icons.search_off_rounded
                                  : Icons.inbox_outlined,
                              size: 60,
                              color: Colors.black26,
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Text(
                                  _tuKhoa.isNotEmpty
                                      ? 'Không tìm thấy kết quả phù hợp với "$_tuKhoa".'
                                      : 'Chưa có dữ liệu trên trang này.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                            if (_tuKhoa.isNotEmpty ||
                                _locTrangThaiDon.isNotEmpty ||
                                _locVaiTro.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Center(
                                child: OutlinedButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _tuKhoa = '';
                                      _locTrangThaiDon = '';
                                      _locVaiTro = '';
                                      _page = 1;
                                    });
                                    _load();
                                  },
                                  child: const Text('Xóa bộ lọc'),
                                ),
                              ),
                            ],
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                          itemCount: _rows.length,
                          itemBuilder: (_, i) => _itemCard(_rows[i]),
                        ),
                ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _page > 1 && !_loading
                    ? () {
                        setState(() => _page--);
                        _load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _nen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Trang $_page · ${_rows.length} mục',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              IconButton(
                onPressed: _rows.length == 50 && !_loading
                    ? () {
                        setState(() => _page++);
                        _load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _errorView() => Center(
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
          Text(_error ?? 'Đã có lỗi xảy ra', textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cam),
            onPressed: _load,
            child: const Text('Thử lại'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final demCho =
        ((_summary['choDuyetCuaHang'] as num?)?.toInt() ?? 0) +
        ((_summary['choDuyetShipper'] as num?)?.toInt() ?? 0);

    return Scaffold(
      backgroundColor: _nen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Row(
          children: [
            Tooltip(
              message: 'Đổi ảnh đại diện',
              child: AnhDaiDienChung(
                url: _anhDaiDienAdmin,
                ten: widget.tenNguoiDung,
                radius: 18,
                iconMacDinh: Icons.admin_panel_settings_rounded,
                hienNutSua: true,
                onTap: _doiAnhDaiDienAdmin,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'FoodGo Admin',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16.5,
                      color: _chuDam,
                    ),
                  ),
                  Text(
                    'Quản trị hệ thống',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Làm mới',
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu quản trị',
            color: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.more_vert_rounded, color: _chuDam),
                if (demCho > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        demCho > 99 ? '99+' : '$demCho',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            onSelected: (value) {
              switch (value) {
                case 'duyet_ho_so':
                  final quanCho =
                      (_summary['choDuyetCuaHang'] as num?)?.toInt() ?? 0;
                  _moDuyetHoSo(tabBanDau: quanCho > 0 ? 0 : 1);
                  break;
                case 'danh_muc':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ManHinhDanhMucHeThong(),
                    ),
                  );
                  break;
                case 'khuyen_mai':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ManHinhKhuyenMai(maCuaHang: null),
                    ),
                  );
                  break;
                case 'bao_mat':
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ManHinhBaoMatTaiKhoan(),
                    ),
                  );
                  break;
                case 'dang_xuat':
                  if (!widget.dangDangXuat) {
                    widget.onDangXuat();
                  }
                  break;
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'duyet_ho_so',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.fact_check_outlined,
                      color: _cam,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    const Text('Duyệt Quán & Shipper'),
                    if (demCho > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          demCho > 99 ? '99+' : '$demCho',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'danh_muc',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.category_outlined,
                      color: Color(0xFF0284C7),
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Text('Danh mục hệ thống'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'khuyen_mai',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_offer_outlined,
                      color: _cam,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Text('Khuyến mãi hệ thống'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'bao_mat',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.security_rounded,
                      color: Color(0xFF0284C7),
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Text('Bảo mật & Đăng nhập'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'dang_xuat',
                enabled: !widget.dangDangXuat,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      color: widget.dangDangXuat
                          ? Colors.black26
                          : const Color(0xFFDC2626),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      widget.dangDangXuat ? 'Đang đăng xuất...' : 'Đăng xuất',
                      style: TextStyle(
                        color: widget.dangDangXuat
                            ? Colors.black38
                            : const Color(0xFFDC2626),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _tab == 0
          ? (_loading && _summary.isEmpty
                ? const Center(child: CircularProgressIndicator(color: _cam))
                : _error != null && _summary.isEmpty
                ? _errorView()
                : _overview())
          : _listing(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => _choose(i),
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFFFE5DB),
        destinations: _tabs
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.$2),
                selectedIcon: Icon(item.$1, color: _cam),
                label: item.$3,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _DialogXuLyBaoCao extends StatefulWidget {
  const _DialogXuLyBaoCao({required this.row});
  final Map<String, dynamic> row;

  @override
  State<_DialogXuLyBaoCao> createState() => _DialogXuLyBaoCaoState();
}

class _DialogXuLyBaoCaoState extends State<_DialogXuLyBaoCao> {
  static const Color _cam = Color(0xFFFF5A2C);
  late final TextEditingController _noteCtrl;
  String? _nextStatus;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(
      text: widget.row['noiDungXuLy']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text('Xử lý báo cáo #${widget.row['maBaoCao'] ?? ''}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.row['tieuDe']?.toString() ?? '—',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(widget.row['noiDung']?.toString() ?? '—'),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _nextStatus,
              hint: const Text('Chọn trạng thái'),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF4F6FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'DANG_XU_LY',
                  child: Text('Đang xử lý'),
                ),
                DropdownMenuItem(
                  value: 'DA_GIAI_QUYET',
                  child: Text('Đã giải quyết'),
                ),
                DropdownMenuItem(value: 'TU_CHOI', child: Text('Từ chối')),
              ],
              onChanged: (value) => setState(() => _nextStatus = value),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: 'Nội dung xử lý',
                filled: true,
                fillColor: const Color(0xFFF4F6FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _cam),
          onPressed: _nextStatus == null
              ? null
              : () {
                  if (_nextStatus != 'DANG_XU_LY' &&
                      _noteCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.of(context).pop({
                    'trangThai': _nextStatus!,
                    'noiDungXuLy': _noteCtrl.text.trim(),
                  });
                },
          child: const Text('Lưu xử lý'),
        ),
      ],
    );
  }
}
