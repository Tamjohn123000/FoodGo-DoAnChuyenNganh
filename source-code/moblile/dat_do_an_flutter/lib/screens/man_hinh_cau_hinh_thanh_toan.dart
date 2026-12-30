import 'package:material_ui/material_ui.dart';

import '../services/chu_cua_hang_api_service.dart';

class ManHinhCauHinhThanhToan extends StatefulWidget {
  final int maCuaHang;

  const ManHinhCauHinhThanhToan({super.key, required this.maCuaHang});

  @override
  State<ManHinhCauHinhThanhToan> createState() =>
      _ManHinhCauHinhThanhToanState();
}

class _ManHinhCauHinhThanhToanState extends State<ManHinhCauHinhThanhToan> {
  static const Color mauCam = Color(0xFFFF6B35);

  final ChuCuaHangApiService _api = ChuCuaHangApiService();

  bool _choPhepCOD = true;
  bool _choPhepMoMo = false;
  bool _choPhepZaloPay = false;
  bool _choPhepVNPay = false;

  bool _dangTai = true;
  bool _dangLuu = false;

  String? _loi;

  @override
  void initState() {
    super.initState();
    _taiCauHinh();
  }

  @override
  void didUpdateWidget(covariant ManHinhCauHinhThanhToan oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.maCuaHang != widget.maCuaHang) {
      _taiCauHinh();
    }
  }

  Future<void> _taiCauHinh() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });

    try {
      final data = await _api.layCauHinhThanhToan(widget.maCuaHang);

      if (!mounted) return;

      setState(() {
        _choPhepCOD = data['choPhepCOD'] == true;
        _choPhepMoMo = data['choPhepMoMo'] == true;
        _choPhepZaloPay = data['choPhepZaloPay'] == true;
        _choPhepVNPay = data['choPhepVNPay'] == true;
        _dangTai = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  Future<void> _luuCauHinh() async {
    if (_dangLuu) return;

    if (!_choPhepCOD && !_choPhepMoMo && !_choPhepZaloPay && !_choPhepVNPay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãy chọn ít nhất một phương thức thanh toán.'),
        ),
      );
      return;
    }

    setState(() => _dangLuu = true);

    try {
      await _api.capNhatCauHinhThanhToan(widget.maCuaHang, {
        'choPhepCOD': _choPhepCOD,
        'choPhepMoMo': _choPhepMoMo,
        'choPhepZaloPay': _choPhepZaloPay,
        'choPhepVNPay': _choPhepVNPay,
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu cấu hình thanh toán thành công.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => _dangLuu = false);
      }
    }
  }

  Widget _phuongThuc({
    required String ten,
    required String moTa,
    required IconData icon,
    required bool giaTri,
    required ValueChanged<bool> onChanged,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: SwitchListTile(
        value: giaTri,
        onChanged: _dangLuu ? null : onChanged,
        activeThumbColor: mauCam,
        secondary: CircleAvatar(
          backgroundColor: const Color(0xFFFFF0E9),
          child: Icon(icon, color: mauCam),
        ),
        title: Text(ten, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(moTa),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_dangTai) {
      return const Center(child: CircularProgressIndicator(color: mauCam));
    }

    if (_loi != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 45),
              const SizedBox(height: 12),
              Text(_loi!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _taiCauHinh,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Phương thức thanh toán',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          'Chọn những phương thức thanh toán mà cửa hàng '
          'muốn hỗ trợ khách hàng.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 20),

        _phuongThuc(
          ten: 'Tiền mặt khi nhận hàng (COD)',
          moTa: 'Khách hàng thanh toán trực tiếp cho shipper.',
          icon: Icons.payments_outlined,
          giaTri: _choPhepCOD,
          onChanged: (v) => setState(() => _choPhepCOD = v),
        ),

        _phuongThuc(
          ten: 'MoMo',
          moTa: 'Thanh toán qua ví điện tử MoMo.',
          icon: Icons.account_balance_wallet_outlined,
          giaTri: _choPhepMoMo,
          onChanged: (v) => setState(() => _choPhepMoMo = v),
        ),

        _phuongThuc(
          ten: 'ZaloPay',
          moTa: 'Thanh toán qua ví điện tử ZaloPay.',
          icon: Icons.wallet_outlined,
          giaTri: _choPhepZaloPay,
          onChanged: (v) => setState(() => _choPhepZaloPay = v),
        ),

        _phuongThuc(
          ten: 'VNPay',
          moTa: 'Thanh toán qua cổng VNPay.',
          icon: Icons.account_balance_outlined,
          giaTri: _choPhepVNPay,
          onChanged: (v) => setState(() => _choPhepVNPay = v),
        ),

        const SizedBox(height: 16),

        FilledButton.icon(
          onPressed: _dangLuu ? null : _luuCauHinh,
          style: FilledButton.styleFrom(
            backgroundColor: mauCam,
            minimumSize: const Size.fromHeight(52),
          ),
          icon: _dangLuu
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_dangLuu ? 'Đang lưu...' : 'Lưu cấu hình'),
        ),

        const SizedBox(height: 16),

        const Text(
          'Lưu ý: Hiện tại đây là chức năng cấu hình '
          'phương thức. Việc xử lý thanh toán trực tuyến '
          'sẽ được triển khai ở giai đoạn sau.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ],
    );
  }
}
