import 'package:material_ui/material_ui.dart';

import '../services/dat_hang_api_service.dart';
import '../services/khuyen_mai_api_service.dart';
import '../services/mon_an_api_service.dart';

class ManHinhKhuyenMai extends StatefulWidget {
  final int? maCuaHang;
  const ManHinhKhuyenMai({super.key, required this.maCuaHang});

  @override
  State<ManHinhKhuyenMai> createState() => _ManHinhKhuyenMaiState();
}

class _ManHinhKhuyenMaiState extends State<ManHinhKhuyenMai> {
  static const Color _cam = Color(0xFFFF5A2C);
  static const Color _xanhShip = Color(0xFF059669);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final _api = DatHangApiService();
  final _kmApi = KhuyenMaiApiService();
  List<Map<String, dynamic>> _ds = [];
  bool _tai = true;
  bool _dangXoa = false;
  String? _loi;
  String _locPhamVi = ''; // '' | 'SAN_PHAM' | 'PHI_GIAO_HANG' | 'DON_DAU'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _tai = true;
      _loi = null;
    });
    try {
      final ds = await _api.quanLyKhuyenMai(widget.maCuaHang);
      if (mounted) setState(() => _ds = ds);
    } catch (e) {
      if (mounted) setState(() => _loi = e.toString());
    } finally {
      if (mounted) setState(() => _tai = false);
    }
  }

  String _phamViCua(Map<String, dynamic> k) {
    final pv = k['phamViApDung']?.toString().trim().toUpperCase();
    return pv == 'PHI_GIAO_HANG' ? 'PHI_GIAO_HANG' : 'SAN_PHAM';
  }

  String _dinhDangNgay(dynamic raw) {
    final dt = DateTime.tryParse(raw?.toString() ?? '');
    if (dt == null) return '—';
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mi · $dd/$mm/${dt.year}';
  }

  String? _nhanPttt(dynamic raw) {
    final v = (raw?.toString() ?? '').trim().toUpperCase();
    return switch (v) {
      'COD' => 'Chỉ tiền mặt (COD)',
      'ONLINE' => 'Chỉ thanh toán online',
      'MOMO' => 'Chỉ Ví MoMo',
      'ZALOPAY' => 'Chỉ ZaloPay',
      'VNPAY' => 'Chỉ VNPay',
      _ => null,
    };
  }

  (String, Color) _thongTinTrangThai(String st) => switch (st) {
    'HOAT_DONG' => ('Hoạt động', const Color(0xFF059669)),
    'TAM_DUNG' => ('Tạm dừng', const Color(0xFFD97706)),
    'HET_HAN' => ('Hết hạn', const Color(0xFF6B7280)),
    _ => (st, Colors.grey),
  };

  Future<void> _edit([Map<String, dynamic>? k]) async {
    final ketQua = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DialogKhuyenMai(
        api: _api,
        maCuaHang: widget.maCuaHang,
        khuyenMai: k,
      ),
    );
    if (!mounted) return;
    if (ketQua == 'LUU') {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              k == null
                  ? 'Đã tạo mã khuyến mãi mới thành công.'
                  : 'Đã cập nhật mã khuyến mãi.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else if (ketQua == 'XOA' && k != null) {
      await _xoaHoacTamDung(k);
    }
  }

  Future<void> _xoaHoacTamDung(Map<String, dynamic> k) async {
    if (_dangXoa) return;
    final id = (k['maKhuyenMai'] as num?)?.toInt() ?? 0;
    if (id <= 0) return;

    final maCode = (k['maCode']?.toString() ?? '').trim().toUpperCase();
    final st = (k['trangThai']?.toString() ?? 'HOAT_DONG').toUpperCase();
    final daGanDon = k['daGanDon'] == true;

    if (daGanDon) {
      final tamDung = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Không thể xóa mã $maCode',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
          ),
          content: Text(
            st == 'HOAT_DONG'
                ? 'Mã này đã được gắn với đơn hàng nên cần giữ lại để bảo toàn lịch sử đơn. Bạn có muốn chuyển sang trạng thái "Tạm dừng" để ẩn khỏi khách hàng và banner Trang chủ không?'
                : 'Mã này đã được gắn với đơn hàng nên không thể xóa vĩnh viễn. Hiện mã đang ở trạng thái không hoạt động nên không hiển thị trên banner Trang chủ.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Đóng'),
            ),
            if (st == 'HOAT_DONG')
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Tạm dừng mã',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
      );
      if (tamDung != true || !mounted) return;

      setState(() => _dangXoa = true);
      try {
        final body = <String, dynamic>{
          'maCuaHang': widget.maCuaHang,
          'maCode': k['maCode'],
          'tenKhuyenMai': k['tenKhuyenMai'],
          'phamViApDung': k['phamViApDung'] ?? 'SAN_PHAM',
          'chiDonDauTien': k['chiDonDauTien'] == true,
          'loaiGiamGia': k['loaiGiamGia'] ?? 'SO_TIEN',
          'giaTriGiam': k['giaTriGiam'],
          'giaTriDonToiThieu': k['giaTriDonToiThieu'] ?? 0,
          'giamToiDa': k['giamToiDa'],
          'ngayBatDau': k['ngayBatDau'],
          'ngayKetThuc': k['ngayKetThuc'],
          'soLuotSuDungToiDa': k['soLuotSuDungToiDa'],
          'soLuotMoiNguoi': k['soLuotMoiNguoi'],
          'phuongThucThanhToanApDung': k['phuongThucThanhToanApDung'],
          'dieuKienApDung': k['dieuKienApDung'],
          'trangThai': 'TAM_DUNG',
        };
        await _api.luuKhuyenMai(id, body);
        if (!mounted) return;
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Đã tạm dừng mã $maCode và ẩn khỏi Trang chủ.'),
              backgroundColor: const Color(0xFF059669),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceFirst('Exception: ', '')),
              backgroundColor: Colors.red.shade700,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _dangXoa = false);
      }
      return;
    }

    final xacNhan = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Xóa mã khuyến mãi $maCode?',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
        ),
        content: const Text(
          'Mã sẽ bị xóa vĩnh viễn và tự động gỡ khỏi kho voucher đã lưu của khách hàng (nếu có). Hành động này không thể hoàn tác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Xóa mã',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (xacNhan != true || !mounted) return;

    setState(() => _dangXoa = true);
    try {
      final msg = await _kmApi.xoaKhuyenMai(id, maCuaHang: widget.maCuaHang);
      if (!mounted) return;
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: const Color(0xFF059669),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _dangXoa = false);
    }
  }

  Widget _theKhuyenMai(Map<String, dynamic> k) {
    final phamVi = _phamViCua(k);
    final laShip = phamVi == 'PHI_GIAO_HANG';
    final mauChinh = laShip ? _xanhShip : _cam;
    final loai = k['loaiGiamGia']?.toString() ?? 'SO_TIEN';
    final giaTri = k['giaTriGiam'];
    final giamToiDa = k['giamToiDa'];
    final st = k['trangThai']?.toString() ?? 'HOAT_DONG';
    final (tenSt, mauSt) = _thongTinTrangThai(st);

    final moTaGiaTri = loai == 'PHAN_TRAM'
        ? 'Giảm $giaTri%${giamToiDa != null ? ' (tối đa ${giaTienVietNam(giamToiDa)})' : ''}'
        : 'Giảm ${giaTienVietNam(giaTri)}';

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _edit(k),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: mauChinh.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Biểu tượng phân loại mã
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: mauChinh.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                laShip
                    ? Icons.local_shipping_rounded
                    : Icons.local_offer_rounded,
                color: mauChinh,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Mã code + badge trạng thái + thao tác sửa/xóa
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: mauChinh,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                k['maCode']?.toString() ?? '',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: mauSt.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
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
                      ),
                      const SizedBox(width: 4),
                      const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: Colors.black45,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: _dangXoa ? null : () => _xoaHoacTamDung(k),
                        child: Tooltip(
                          message: k['daGanDon'] == true
                              ? 'Đã gắn đơn hàng (không thể xóa)'
                              : 'Xóa mã khuyến mãi',
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: k['daGanDon'] == true
                                  ? Colors.black26
                                  : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    k['tenKhuyenMai']?.toString() ?? 'Khuyến mãi',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: _chuDam,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: mauChinh.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          laShip ? 'Giảm phí giao hàng' : 'Giảm sản phẩm',
                          style: TextStyle(
                            color: mauChinh,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (k['chiDonDauTien'] == true)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDE9FE),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 12,
                                color: Color(0xFF7C3AED),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.maCuaHang == null
                                    ? 'Đơn đầu FoodGo'
                                    : 'Đơn đầu tại quán',
                                style: const TextStyle(
                                  color: Color(0xFF7C3AED),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        moTaGiaTri,
                        style: TextStyle(
                          color: mauChinh,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Đơn tối thiểu: ${giaTienVietNam(k['giaTriDonToiThieu'] ?? 0)}'
                    '${k['soLuotSuDungToiDa'] != null ? ' · Tổng ${k['soLuotSuDungToiDa']} lượt' : ''}'
                    '${k['soLuotMoiNguoi'] != null ? ' · ${k['soLuotMoiNguoi']} lượt/người' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  if (_nhanPttt(k['phuongThucThanhToanApDung']) != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Thanh toán: ${_nhanPttt(k['phuongThucThanhToanApDung'])}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF0369A1),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  if ((k['dieuKienApDung']?.toString() ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Điều kiện: ${k['dieuKienApDung'].toString().trim()}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF92400E),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Text(
                    'Hiệu lực: ${_dinhDangNgay(k['ngayBatDau'])} → ${_dinhDangNgay(k['ngayKetThuc'])}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.black45,
                    ),
                  ),
                  if (k['daGanDon'] == true) ...[
                    const SizedBox(height: 3),
                    const Text(
                      'Đã gắn đơn hàng · Chỉ có thể Tạm dừng hoặc Hết hạn',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.black45,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soSanPham = _ds.where((k) => _phamViCua(k) == 'SAN_PHAM').length;
    final soShip = _ds.where((k) => _phamViCua(k) == 'PHI_GIAO_HANG').length;
    final soDonDau = _ds.where((k) => k['chiDonDauTien'] == true).length;
    final dsHienThi = _locPhamVi.isEmpty
        ? _ds
        : _locPhamVi == 'DON_DAU'
        ? _ds.where((k) => k['chiDonDauTien'] == true).toList()
        : _ds.where((k) => _phamViCua(k) == _locPhamVi).toList();

    return Scaffold(
      backgroundColor: _nen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        title: Text(
          widget.maCuaHang == null
              ? 'Khuyến mãi hệ thống'
              : 'Khuyến mãi cửa hàng',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: _tai ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tải lại',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _cam,
        foregroundColor: Colors.white,
        onPressed: _tai ? null : () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Thêm mã',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _tai
          ? const Center(child: CircularProgressIndicator(color: _cam))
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
                      onPressed: _load,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                // Thanh chip lọc theo phạm vi áp dụng
                Container(
                  color: Colors.white,
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _chipLoc(
                          nhan: 'Tất cả (${_ds.length})',
                          giaTri: '',
                          mau: const Color(0xFF4B5563),
                        ),
                        const SizedBox(width: 8),
                        _chipLoc(
                          nhan: 'Giảm sản phẩm ($soSanPham)',
                          giaTri: 'SAN_PHAM',
                          mau: _cam,
                        ),
                        const SizedBox(width: 8),
                        _chipLoc(
                          nhan: 'Giảm phí giao hàng ($soShip)',
                          giaTri: 'PHI_GIAO_HANG',
                          mau: _xanhShip,
                        ),
                        const SizedBox(width: 8),
                        _chipLoc(
                          nhan: 'Đơn đầu tiên ($soDonDau)',
                          giaTri: 'DON_DAU',
                          mau: const Color(0xFF7C3AED),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: _cam,
                    onRefresh: _load,
                    child: dsHienThi.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 90),
                              const Icon(
                                Icons.confirmation_number_outlined,
                                size: 56,
                                color: Colors.black26,
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  _locPhamVi.isEmpty
                                      ? 'Chưa có mã khuyến mãi nào.'
                                      : 'Chưa có mã thuộc nhóm này.',
                                  style: const TextStyle(color: Colors.black54),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
                            itemCount: dsHienThi.length,
                            itemBuilder: (_, i) => _theKhuyenMai(dsHienThi[i]),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _chipLoc({
    required String nhan,
    required String giaTri,
    required Color mau,
  }) {
    final selected = _locPhamVi == giaTri;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      label: Text(nhan),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : mau,
      ),
      selectedColor: mau,
      backgroundColor: mau.withValues(alpha: 0.08),
      side: BorderSide(
        color: selected ? mau : mau.withValues(alpha: 0.25),
      ),
      onSelected: (_) => setState(() => _locPhamVi = giaTri),
    );
  }
}

class _DialogKhuyenMai extends StatefulWidget {
  final DatHangApiService api;
  final int? maCuaHang;
  final Map<String, dynamic>? khuyenMai;

  const _DialogKhuyenMai({
    required this.api,
    required this.maCuaHang,
    this.khuyenMai,
  });

  @override
  State<_DialogKhuyenMai> createState() => _DialogKhuyenMaiState();
}

class _DialogKhuyenMaiState extends State<_DialogKhuyenMai> {
  static const Color _cam = Color(0xFFFF5A2C);
  static const Color _xanhShip = Color(0xFF059669);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  late final TextEditingController _codeCtrl;
  late final TextEditingController _tenCtrl;
  late final TextEditingController _giaTriCtrl;
  late final TextEditingController _toiThieuCtrl;
  late final TextEditingController _toiDaCtrl;
  late final TextEditingController _luotCtrl;
  late final TextEditingController _luotMoiNguoiCtrl;
  late final TextEditingController _dieuKienCtrl;

  late String _phamViApDung;
  late bool _chiDonDauTien;
  late String _phuongThucApDung;
  late String _loaiGiamGia;
  late String _trangThai;
  late DateTime _ngayBatDau;
  late DateTime _ngayKetThuc;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final k = widget.khuyenMai;
    final now = DateTime.now();

    _codeCtrl = TextEditingController(text: k?['maCode']?.toString() ?? '');
    _tenCtrl = TextEditingController(
      text: k?['tenKhuyenMai']?.toString() ?? '',
    );
    _giaTriCtrl = TextEditingController(
      text: _formatNumberInput(k?['giaTriGiam']),
    );
    _toiThieuCtrl = TextEditingController(
      text: k != null ? _formatNumberInput(k['giaTriDonToiThieu']) : '0',
    );
    _toiDaCtrl = TextEditingController(
      text: _formatNumberInput(k?['giamToiDa']),
    );
    _luotCtrl = TextEditingController(
      text: k?['soLuotSuDungToiDa']?.toString() ?? '',
    );
    _luotMoiNguoiCtrl = TextEditingController(
      text: k?['soLuotMoiNguoi']?.toString() ?? '',
    );
    _dieuKienCtrl = TextEditingController(
      text: k?['dieuKienApDung']?.toString() ?? '',
    );

    final pv = k?['phamViApDung']?.toString().trim().toUpperCase();
    _phamViApDung = pv == 'PHI_GIAO_HANG' ? 'PHI_GIAO_HANG' : 'SAN_PHAM';
    _chiDonDauTien = k?['chiDonDauTien'] == true;
    final pttt = (k?['phuongThucThanhToanApDung']?.toString() ?? '')
        .trim()
        .toUpperCase();
    _phuongThucApDung =
        const {'COD', 'ONLINE', 'MOMO', 'ZALOPAY', 'VNPAY'}.contains(pttt)
        ? pttt
        : 'TAT_CA';
    _loaiGiamGia = k?['loaiGiamGia']?.toString() == 'PHAN_TRAM'
        ? 'PHAN_TRAM'
        : 'SO_TIEN';
    _trangThai = k?['trangThai']?.toString() ?? 'HOAT_DONG';
    _ngayBatDau =
        DateTime.tryParse(k?['ngayBatDau']?.toString() ?? '') ?? now;
    _ngayKetThuc =
        DateTime.tryParse(k?['ngayKetThuc']?.toString() ?? '') ??
        now.add(const Duration(days: 7));
  }

  String _formatNumberInput(dynamic v) {
    if (v == null) return '';
    if (v is num) {
      return v == v.roundToDouble() ? '${v.round()}' : '$v';
    }
    return v.toString();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _tenCtrl.dispose();
    _giaTriCtrl.dispose();
    _toiThieuCtrl.dispose();
    _toiDaCtrl.dispose();
    _luotCtrl.dispose();
    _luotMoiNguoiCtrl.dispose();
    _dieuKienCtrl.dispose();
    super.dispose();
  }

  String _hienNgayGio(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year} · $hh:$mi';
  }

  Future<void> _chonNgayGio({required bool laBatDau}) async {
    final goc = laBatDau ? _ngayBatDau : _ngayKetThuc;
    final date = await showDatePicker(
      context: context,
      initialDate: goc,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(goc),
    );
    if (!mounted) return;
    final ketQua = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? goc.hour,
      time?.minute ?? goc.minute,
    );
    setState(() {
      if (laBatDau) {
        _ngayBatDau = ketQua;
        if (!_ngayKetThuc.isAfter(_ngayBatDau)) {
          _ngayKetThuc = _ngayBatDau.add(const Duration(days: 1));
        }
      } else {
        _ngayKetThuc = ketQua;
      }
    });
  }

  Future<void> _luu() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final code = _codeCtrl.text.trim().toUpperCase();
      final ten = _tenCtrl.text.trim();
      if (code.isEmpty || ten.isEmpty) {
        throw const FormatException('Vui lòng nhập mã và tên khuyến mãi.');
      }
      final giaTri = num.parse(_giaTriCtrl.text.trim());
      final toiThieu = _toiThieuCtrl.text.trim().isEmpty
          ? 0
          : num.parse(_toiThieuCtrl.text.trim());
      final toiDa = _toiDaCtrl.text.trim().isEmpty
          ? null
          : num.parse(_toiDaCtrl.text.trim());
      final luot = _luotCtrl.text.trim().isEmpty
          ? null
          : int.parse(_luotCtrl.text.trim());
      final luotMoiNguoi = _luotMoiNguoiCtrl.text.trim().isEmpty
          ? null
          : int.parse(_luotMoiNguoiCtrl.text.trim());
      final dieuKien = _dieuKienCtrl.text.trim();

      if (luotMoiNguoi != null && luotMoiNguoi <= 0) {
        throw const FormatException('Giới hạn lượt/người phải lớn hơn 0.');
      }
      if (dieuKien.length > 500) {
        throw const FormatException('Mô tả điều kiện tối đa 500 ký tự.');
      }

      if (!_ngayKetThuc.isAfter(_ngayBatDau)) {
        throw const FormatException(
          'Thời gian kết thúc phải sau thời gian bắt đầu.',
        );
      }

      final body = <String, dynamic>{
        'maCuaHang': widget.maCuaHang,
        'maCode': code,
        'tenKhuyenMai': ten,
        'phamViApDung': _phamViApDung,
        'chiDonDauTien': _chiDonDauTien,
        'loaiGiamGia': _loaiGiamGia,
        'giaTriGiam': giaTri,
        'giaTriDonToiThieu': toiThieu,
        'giamToiDa': toiDa,
        'ngayBatDau': _ngayBatDau.toIso8601String(),
        'ngayKetThuc': _ngayKetThuc.toIso8601String(),
        'soLuotSuDungToiDa': luot,
        'soLuotMoiNguoi': luotMoiNguoi,
        'phuongThucThanhToanApDung':
            _phuongThucApDung == 'TAT_CA' ? null : _phuongThucApDung,
        'dieuKienApDung': dieuKien.isEmpty ? null : dieuKien,
        'trangThai': _trangThai,
      };

      await widget.api.luuKhuyenMai(
        (widget.khuyenMai?['maKhuyenMai'] as num?)?.toInt(),
        body,
      );
      if (mounted) Navigator.pop(context, 'LUU');
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message.isNotEmpty
              ? e.message
              : 'Vui lòng kiểm tra lại giá trị số đã nhập.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: _nen,
    isDense: true,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: _phamViApDung == 'PHI_GIAO_HANG' ? _xanhShip : _cam,
        width: 1.4,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final laShip = _phamViApDung == 'PHI_GIAO_HANG';
    final mauChinh = laShip ? _xanhShip : _cam;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 650),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 15, 10, 14),
              decoration: BoxDecoration(
                color: mauChinh.withValues(alpha: 0.09),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(22),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    laShip
                        ? Icons.local_shipping_rounded
                        : Icons.local_offer_rounded,
                    color: mauChinh,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.khuyenMai == null
                          ? 'Tạo mã khuyến mãi'
                          : 'Chỉnh sửa khuyến mãi',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: _chuDam,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _saving ? null : () => Navigator.pop(context, 'HUY'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Chọn phạm vi áp dụng: Sản phẩm vs Phí giao hàng
                    const Text(
                      'Phạm vi áp dụng mã',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _oPhamVi(
                            giaTri: 'SAN_PHAM',
                            tieuDe: 'Giảm sản phẩm',
                            moTa: 'Trừ vào tiền món',
                            icon: Icons.fastfood_rounded,
                            mau: _cam,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _oPhamVi(
                            giaTri: 'PHI_GIAO_HANG',
                            tieuDe: 'Giảm phí ship',
                            moTa: 'Trừ phí giao hàng',
                            icon: Icons.local_shipping_rounded,
                            mau: _xanhShip,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      laShip
                          ? 'Trừ trực tiếp vào phí giao hàng (Freeship / hỗ trợ ship). Tiền ship của tài xế vẫn giữ nguyên.'
                          : 'Trừ trực tiếp vào tổng tiền món ăn trong đơn hàng của khách.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                      ),
                    ),

                    const SizedBox(height: 14),
                    TextField(
                      controller: _codeCtrl,
                      enabled: !_saving,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _dec(
                        'Mã khuyến mãi',
                        hint: laShip ? 'VD: FREESHIP15' : 'VD: GIAM20K',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _tenCtrl,
                      enabled: !_saving,
                      decoration: _dec(
                        'Tên chương trình',
                        hint: laShip
                            ? 'VD: Miễn phí giao hàng 15.000đ'
                            : 'VD: Giảm 20% món ngon',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Cách tính giảm',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            showCheckmark: false,
                            selected: _loaiGiamGia == 'SO_TIEN',
                            selectedColor: mauChinh,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _loaiGiamGia == 'SO_TIEN'
                                  ? Colors.white
                                  : _chuDam,
                            ),
                            label: const Center(child: Text('Theo số tiền (đ)')),
                            onSelected: _saving
                                ? null
                                : (_) => setState(
                                    () => _loaiGiamGia = 'SO_TIEN',
                                  ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            showCheckmark: false,
                            selected: _loaiGiamGia == 'PHAN_TRAM',
                            selectedColor: mauChinh,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _loaiGiamGia == 'PHAN_TRAM'
                                  ? Colors.white
                                  : _chuDam,
                            ),
                            label: const Center(child: Text('Theo phần trăm (%)')),
                            onSelected: _saving
                                ? null
                                : (_) => setState(
                                    () => _loaiGiamGia = 'PHAN_TRAM',
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _giaTriCtrl,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _dec(
                              _loaiGiamGia == 'PHAN_TRAM'
                                  ? 'Mức giảm (%)'
                                  : 'Số tiền giảm (đ)',
                              hint: _loaiGiamGia == 'PHAN_TRAM'
                                  ? 'VD: 100'
                                  : 'VD: 15000',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _toiDaCtrl,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _dec(
                              'Giảm tối đa (đ)',
                              hint: 'Để trống nếu không',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: mauChinh.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.rule_folder_outlined,
                                size: 18,
                                color: mauChinh,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Điều kiện được áp dụng',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: mauChinh,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Hệ thống tự kiểm tra các điều kiện bên dưới khi khách chọn hoặc nhập mã.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _toiThieuCtrl,
                                  enabled: !_saving,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: _dec(
                                    'Đơn tối thiểu (đ)',
                                    hint: 'VD: 50000',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _luotCtrl,
                                  enabled: !_saving,
                                  keyboardType: TextInputType.number,
                                  decoration: _dec(
                                    'Tổng lượt tối đa',
                                    hint: 'Trống = vô hạn',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _luotMoiNguoiCtrl,
                            enabled: !_saving,
                            keyboardType: TextInputType.number,
                            decoration: _dec(
                              'Giới hạn lượt / mỗi khách',
                              hint: 'VD: 1 (để trống = không giới hạn)',
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _phuongThucApDung,
                            decoration: _dec('Phương thức thanh toán áp dụng'),
                            items: const [
                              DropdownMenuItem(
                                value: 'TAT_CA',
                                child: Text('Tất cả phương thức thanh toán'),
                              ),
                              DropdownMenuItem(
                                value: 'COD',
                                child: Text('Chỉ Tiền mặt (COD)'),
                              ),
                              DropdownMenuItem(
                                value: 'ONLINE',
                                child: Text('Chỉ Thanh toán online'),
                              ),
                              DropdownMenuItem(
                                value: 'MOMO',
                                child: Text('Chỉ Ví MoMo'),
                              ),
                              DropdownMenuItem(
                                value: 'ZALOPAY',
                                child: Text('Chỉ ZaloPay'),
                              ),
                              DropdownMenuItem(
                                value: 'VNPAY',
                                child: Text('Chỉ VNPay'),
                              ),
                            ],
                            onChanged: _saving
                                ? null
                                : (v) {
                                    if (v != null) {
                                      setState(() => _phuongThucApDung = v);
                                    }
                                  },
                          ),
                          const SizedBox(height: 10),
                          Container(
                            decoration: BoxDecoration(
                              color: _chiDonDauTien
                                  ? const Color(0xFFF5F3FF)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _chiDonDauTien
                                    ? const Color(
                                        0xFF7C3AED,
                                      ).withValues(alpha: 0.45)
                                    : Colors.black12,
                              ),
                            ),
                            child: SwitchListTile(
                              dense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              activeThumbColor: const Color(0xFF7C3AED),
                              title: const Text(
                                'Chỉ áp dụng đơn hàng đầu tiên',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: _chuDam,
                                ),
                              ),
                              subtitle: Text(
                                widget.maCuaHang == null
                                    ? 'Chỉ tài khoản mới chưa có đơn hợp lệ trên FoodGo.'
                                    : 'Chỉ khách chưa từng đặt đơn hợp lệ tại quán này.',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),
                              value: _chiDonDauTien,
                              onChanged: _saving
                                  ? null
                                  : (v) => setState(() => _chiDonDauTien = v),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _dieuKienCtrl,
                            enabled: !_saving,
                            maxLines: 3,
                            maxLength: 500,
                            decoration: _dec(
                              'Ghi chú điều kiện áp dụng (hiển thị cho khách)',
                              hint:
                                  'VD: Không áp dụng cùng ưu đãi khác, số lượng có hạn mỗi ngày...',
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final goiY in const [
                                'Không áp dụng cùng CTKM khác',
                                'Áp dụng giao trong bán kính 10km',
                                'Số lượng ưu đãi có hạn mỗi ngày',
                              ])
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    '+ $goiY',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () {
                                          final cur = _dieuKienCtrl.text.trim();
                                          if (cur.contains(goiY)) return;
                                          _dieuKienCtrl.text = cur.isEmpty
                                              ? goiY
                                              : '$cur. $goiY';
                                          setState(() {});
                                        },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _oNgayGio(
                            nhan: 'Bắt đầu',
                            giaTri: _hienNgayGio(_ngayBatDau),
                            onTap: _saving
                                ? null
                                : () => _chonNgayGio(laBatDau: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _oNgayGio(
                            nhan: 'Kết thúc',
                            giaTri: _hienNgayGio(_ngayKetThuc),
                            onTap: _saving
                                ? null
                                : () => _chonNgayGio(laBatDau: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _trangThai,
                      decoration: _dec('Trạng thái'),
                      items: const [
                        DropdownMenuItem(
                          value: 'HOAT_DONG',
                          child: Text('Hoạt động'),
                        ),
                        DropdownMenuItem(
                          value: 'TAM_DUNG',
                          child: Text('Tạm dừng'),
                        ),
                        DropdownMenuItem(
                          value: 'HET_HAN',
                          child: Text('Hết hạn'),
                        ),
                      ],
                      onChanged: _saving
                          ? null
                          : (v) {
                              if (v != null) setState(() => _trangThai = v);
                            },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Row(
                children: [
                  if (widget.khuyenMai != null) ...[
                    IconButton(
                      tooltip: widget.khuyenMai!['daGanDon'] == true
                          ? 'Mã đã gắn đơn (xem tùy chọn Tạm dừng)'
                          : 'Xóa mã khuyến mãi',
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, 'XOA'),
                      style: IconButton.styleFrom(
                        foregroundColor: widget.khuyenMai!['daGanDon'] == true
                            ? Colors.black45
                            : const Color(0xFFDC2626),
                        backgroundColor: widget.khuyenMai!['daGanDon'] == true
                            ? const Color(0xFFF3F4F6)
                            : const Color(0xFFFEF2F2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, 'HUY'),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: mauChinh),
                      onPressed: _saving ? null : _luu,
                      child: Text(
                        _saving ? 'Đang lưu...' : 'Lưu khuyến mãi',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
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

  Widget _oPhamVi({
    required String giaTri,
    required String tieuDe,
    required String moTa,
    required IconData icon,
    required Color mau,
  }) {
    final selected = _phamViApDung == giaTri;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _saving ? null : () => setState(() => _phamViApDung = giaTri),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? mau.withValues(alpha: 0.12) : _nen,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? mau : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? mau : Colors.black45, size: 22),
            const SizedBox(height: 5),
            Text(
              tieuDe,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? mau : _chuDam,
              ),
            ),
            Text(
              moTa,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _oNgayGio({
    required String nhan,
    required String giaTri,
    VoidCallback? onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: _nen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            nhan,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black54,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                size: 13,
                color: _cam,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  giaTri,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _chuDam,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
