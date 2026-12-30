import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/khuyen_mai_api_service.dart';
import '../theme/app_theme.dart';

class ManHinhMaGiamGia extends StatefulWidget {
  final int? maKhuyenMaiNoiBat;
  final String boLocBanDau; // 'TAT_CA' | 'SAN_PHAM' | 'PHI_GIAO_HANG' | 'DA_LUU'

  const ManHinhMaGiamGia({
    super.key,
    this.maKhuyenMaiNoiBat,
    this.boLocBanDau = 'TAT_CA',
  });

  @override
  State<ManHinhMaGiamGia> createState() => _ManHinhMaGiamGiaState();
}

class _ManHinhMaGiamGiaState extends State<ManHinhMaGiamGia> {
  static const Color _cam = FoodGoTheme.primary;
  static const Color _xanhShip = FoodGoTheme.success;
  static const Color _nen = FoodGoTheme.background;
  static const Color _chuDam = FoodGoTheme.ink;

  final _api = KhuyenMaiApiService();

  bool _dangTai = true;
  String? _loi;
  late String _boLoc;
  final Set<int> _dangXuLyIds = <int>{};

  List<Map<String, dynamic>> _dsSan = [];
  List<Map<String, dynamic>> _dsDaLuu = [];

  @override
  void initState() {
    super.initState();
    _boLoc = widget.boLocBanDau;
    _taiDuLieu();
  }

  Future<void> _taiDuLieu() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    try {
      final sanFuture = _api.danhSachVoucherSan(baoGomCuaHang: true);
      final luuFuture = _api.danhSachVoucherDaLuu().catchError(
        (_) => <Map<String, dynamic>>[],
      );
      final res = await Future.wait([sanFuture, luuFuture]);
      if (!mounted) return;

      final dsSan = List<Map<String, dynamic>>.from(res[0]);
      final dsLuu = List<Map<String, dynamic>>.from(res[1]);

      // Đưa voucher người dùng vừa chạm trên banner lên đầu để dễ thấy & lưu ngay.
      if (widget.maKhuyenMaiNoiBat != null) {
        final idx = dsSan.indexWhere(
          (k) => (k['maKhuyenMai'] as num?)?.toInt() == widget.maKhuyenMaiNoiBat,
        );
        if (idx > 0) {
          final item = dsSan.removeAt(idx);
          dsSan.insert(0, item);
        }
      }

      setState(() {
        _dsSan = dsSan;
        _dsDaLuu = dsLuu;
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loi = e.toString().replaceFirst('Exception: ', '');
        _dangTai = false;
      });
    }
  }

  String _tien(dynamic val) {
    final n = val is num ? val.round() : (num.tryParse('$val')?.round() ?? 0);
    final s = n.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    return '${s}đ';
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

  String _ngay(dynamic raw) {
    final dt = DateTime.tryParse(raw?.toString() ?? '');
    if (dt == null) return 'Không giới hạn';
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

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

  Future<void> _chuyenTrangThaiLuu(Map<String, dynamic> km) async {
    final id = (km['maKhuyenMai'] as num?)?.toInt() ?? 0;
    if (id <= 0 || _dangXuLyIds.contains(id)) return;

    final daLuu = km['daLuu'] == true;
    final maCode = (km['maCode']?.toString() ?? '').trim().toUpperCase();

    setState(() => _dangXuLyIds.add(id));
    try {
      if (daLuu) {
        await _api.boLuuVoucher(id);
        _thongBao('Đã bỏ lưu mã $maCode.');
      } else {
        await _api.luuVoucher(id);
        _thongBao('Đã lưu mã $maCode vào kho voucher của bạn.');
      }

      if (!mounted) return;
      // Cập nhật nhanh tại chỗ rồi đồng bộ lại kho đã lưu.
      setState(() {
        for (final item in _dsSan) {
          if ((item['maKhuyenMai'] as num?)?.toInt() == id) {
            item['daLuu'] = !daLuu;
          }
        }
        if (daLuu) {
          _dsDaLuu.removeWhere(
            (item) => (item['maKhuyenMai'] as num?)?.toInt() == id,
          );
        } else {
          final tonTai = _dsDaLuu.any(
            (item) => (item['maKhuyenMai'] as num?)?.toInt() == id,
          );
          if (!tonTai) {
            final banSao = Map<String, dynamic>.from(km);
            banSao['daLuu'] = true;
            banSao['conHieuLuc'] = true;
            _dsDaLuu.insert(0, banSao);
          }
        }
      });
    } catch (e) {
      _thongBao(e.toString().replaceFirst('Exception: ', ''), loi: true);
    } finally {
      if (mounted) {
        setState(() => _dangXuLyIds.remove(id));
      }
    }
  }

  Future<void> _saoChepMa(String maCode) async {
    if (maCode.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: maCode));
    _thongBao('Đã sao chép mã $maCode.');
  }

  Future<void> _dungNgay(Map<String, dynamic> km) async {
    final id = (km['maKhuyenMai'] as num?)?.toInt() ?? 0;
    final maCode = (km['maCode']?.toString() ?? '').trim().toUpperCase();
    // Tự động lưu mã nếu chưa lưu để khách thấy ngay ở màn đặt hàng.
    if (id > 0 && km['daLuu'] != true) {
      try {
        await _api.luuVoucher(id);
      } catch (_) {}
    }
    if (maCode.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: maCode));
    }
    if (!mounted) return;
    Navigator.of(context).pop('DUNG_NGAY:$maCode');
  }

  List<Map<String, dynamic>> _danhSachHienThi() {
    if (_boLoc == 'DA_LUU') {
      return _dsDaLuu;
    }
    if (_boLoc == 'SAN_PHAM' || _boLoc == 'PHI_GIAO_HANG') {
      return _dsSan.where((k) {
        final pv =
            (k['phamViApDung']?.toString() ?? 'SAN_PHAM').trim().toUpperCase();
        return pv == _boLoc;
      }).toList();
    }
    return _dsSan;
  }

  Widget _chipLoc(String code, String nhan, Color mau) {
    final chon = _boLoc == code;
    return ChoiceChip(
      selected: chon,
      showCheckmark: false,
      label: Text(nhan),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: chon ? Colors.white : mau,
      ),
      selectedColor: mau,
      backgroundColor: mau.withValues(alpha: 0.09),
      side: BorderSide(color: chon ? mau : mau.withValues(alpha: 0.25)),
      onSelected: (_) => setState(() => _boLoc = code),
    );
  }

  Widget _theVoucher(Map<String, dynamic> km) {
    final id = (km['maKhuyenMai'] as num?)?.toInt() ?? 0;
    final maCode = (km['maCode']?.toString() ?? '').trim().toUpperCase();
    final ten = (km['tenKhuyenMai']?.toString() ?? '').trim();
    final phamVi =
        (km['phamViApDung']?.toString() ?? 'SAN_PHAM').trim().toUpperCase();
    final laShip = phamVi == 'PHI_GIAO_HANG';
    final mauChinh = laShip ? _xanhShip : _cam;
    final loai = (km['loaiGiamGia']?.toString() ?? 'SO_TIEN').toUpperCase();
    final giaTri = (km['giaTriGiam'] as num?) ?? 0;
    final giamToiDa = (km['giamToiDa'] as num?) ?? 0;
    final donMin = (km['giaTriDonToiThieu'] as num?) ?? 0;
    final chiDonDau = km['chiDonDauTien'] == true;
    final duDieuKienDonDau = km['duDieuKienDonDau'] != false;
    final daHetLuotCuaBan = km['daHetLuotCuaBan'] == true;
    final conHieuLuc = km['conHieuLuc'] != false && !daHetLuotCuaBan;
    final daLuu = km['daLuu'] == true;
    final dangXuLy = _dangXuLyIds.contains(id);
    final noiBat =
        widget.maKhuyenMaiNoiBat != null && widget.maKhuyenMaiNoiBat == id;
    final conLai = (km['soLuotConLai'] as num?)?.toInt();
    final luotMoiNguoi = (km['soLuotMoiNguoi'] as num?)?.toInt();
    final nhanPttt = _nhanPttt(km['phuongThucThanhToanApDung']);
    final dieuKienText = (km['dieuKienApDung']?.toString() ?? '').trim();
    final tenCuaHang = (km['tenCuaHang']?.toString() ?? '').trim();

    final moTaGiam = loai == 'PHAN_TRAM'
        ? 'Giảm ${giaTri.toStringAsFixed(giaTri % 1 == 0 ? 0 : 1)}%${giamToiDa > 0 ? ' (tối đa ${_tien(giamToiDa)})' : ''}'
        : 'Giảm ${_tien(giaTri)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: FoodGoTheme.cardDecoration(
        radius: FoodGoTheme.rLg,
        borderColor: noiBat
            ? mauChinh
            : daLuu
            ? mauChinh.withValues(alpha: 0.38)
            : FoodGoTheme.border,
        borderWidth: noiBat ? 1.8 : 1,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Cuống vé bên trái
              Container(
                width: 96,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: conHieuLuc
                        ? (laShip
                              ? const [Color(0xFF10B981), Color(0xFF059669), Color(0xFF047857)]
                              : const [Color(0xFFFF7A45), Color(0xFFFF5A2C), Color(0xFFD93B14)])
                        : const [Color(0xFF9CA3AF), Color(0xFF6B7280)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      laShip
                          ? Icons.local_shipping_rounded
                          : Icons.confirmation_number_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      laShip ? 'FREESHIP' : 'GIẢM GIÁ',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        maCode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Nội dung bên phải
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              moTaGiam,
                              style: TextStyle(
                                color: conHieuLuc ? mauChinh : Colors.black45,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _saoChepMa(maCode),
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.copy_rounded,
                                size: 17,
                                color: Colors.black45,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (ten.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          ten,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _chuDam,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _nhanNho(
                            tenCuaHang.isNotEmpty
                                ? 'Quán: $tenCuaHang'
                                : 'Toàn sàn FoodGo',
                            tenCuaHang.isNotEmpty
                                ? const Color(0xFF0F766E)
                                : _cam,
                          ),
                          _nhanNho(
                            'Đơn từ ${_tien(donMin)}',
                            const Color(0xFF334155),
                          ),
                          _nhanNho(
                            'HSD: ${_ngay(km['ngayKetThuc'])}',
                            const Color(0xFF475569),
                          ),
                          if (chiDonDau)
                            _nhanNho(
                              tenCuaHang.isNotEmpty
                                  ? 'Đơn đầu tại quán'
                                  : 'Đơn đầu FoodGo',
                              const Color(0xFF7C3AED),
                            ),
                          if (luotMoiNguoi != null)
                            _nhanNho(
                              'Tối đa $luotMoiNguoi lượt/người',
                              const Color(0xFF2563EB),
                            ),
                          if (nhanPttt != null)
                            _nhanNho(nhanPttt, const Color(0xFF0369A1)),
                          if (conLai != null)
                            _nhanNho(
                              'Còn $conLai lượt',
                              const Color(0xFFD97706),
                            ),
                          if (daHetLuotCuaBan)
                            _nhanNho(
                              'Bạn đã dùng hết lượt',
                              const Color(0xFFDC2626),
                            )
                          else if (!conHieuLuc)
                            _nhanNho('Hết hiệu lực', const Color(0xFFDC2626)),
                        ],
                      ),
                      if (dieuKienText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'Điều kiện áp dụng: $dieuKienText',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      if (chiDonDau && !duDieuKienDonDau) ...[
                        const SizedBox(height: 5),
                        const Text(
                          'Tài khoản đã có đơn trước đó (chỉ áp dụng cho đơn đầu tiên).',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (daLuu) ...[
                            OutlinedButton.icon(
                              onPressed: dangXuLy
                                  ? null
                                  : () => _chuyenTrangThaiLuu(km),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.black54,
                                side: const BorderSide(color: Colors.black26),
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: dangXuLy
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.bookmark_added_rounded,
                                      size: 16,
                                      color: Color(0xFF059669),
                                    ),
                              label: const Text(
                                'Đã lưu',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (conHieuLuc)
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _dungNgay(km),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: mauChinh,
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Dùng ngay',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ),
                          ] else ...[
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: (!conHieuLuc || dangXuLy)
                                    ? null
                                    : () => _chuyenTrangThaiLuu(km),
                                style: FilledButton.styleFrom(
                                  backgroundColor: mauChinh,
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                icon: dangXuLy
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.bookmark_add_outlined,
                                        size: 17,
                                      ),
                                label: const Text(
                                  'Lưu mã',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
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

  Widget _nhanNho(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ds = _danhSachHienThi();

    return Scaffold(
      backgroundColor: _nen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: const Text(
          'Kho mã giảm giá FoodGo',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17.5),
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _dangTai ? null : _taiDuLieu,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    gradient: FoodGoTheme.brandGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: FoodGoTheme.brandShadow(alpha: 0.22, blur: 12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_offer_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${_dsSan.length} ưu đãi đang mở · Bạn đã lưu ${_dsDaLuu.length} mã',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _chipLoc('TAT_CA', 'Tất cả (${_dsSan.length})', _chuDam),
                      const SizedBox(width: 8),
                      _chipLoc('SAN_PHAM', 'Giảm tiền hàng', _cam),
                      const SizedBox(width: 8),
                      _chipLoc('PHI_GIAO_HANG', 'Giảm phí ship', _xanhShip),
                      const SizedBox(width: 8),
                      _chipLoc(
                        'DA_LUU',
                        'Đã lưu (${_dsDaLuu.length})',
                        const Color(0xFF2563EB),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _dangTai
                ? const Center(child: CircularProgressIndicator(color: _cam))
                : _loi != null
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
                          Text(_loi!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _cam,
                            ),
                            onPressed: _taiDuLieu,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: _cam,
                    onRefresh: _taiDuLieu,
                    child: ds.isEmpty
                        ? ListView(
                            children: [
                              const SizedBox(height: 100),
                              const Icon(
                                Icons.confirmation_number_outlined,
                                size: 60,
                                color: Colors.black26,
                              ),
                              const SizedBox(height: 12),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Text(
                                  _boLoc == 'DA_LUU'
                                      ? 'Bạn chưa lưu mã giảm giá nào. Bấm "Lưu mã" ở danh sách ưu đãi để dùng khi đặt món!'
                                      : 'Hiện chưa có mã giảm giá nào khả dụng trong mục này.',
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
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                            itemCount: ds.length,
                            itemBuilder: (_, i) => _theVoucher(ds[i]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
