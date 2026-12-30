import 'package:material_ui/material_ui.dart';

/// Hộp thoại chọn hoặc nhập lý do hủy đơn dùng chung cho Khách hàng, Chủ quán và Shipper.
/// Trả về chuỗi lý do hợp lệ nếu người dùng xác nhận, ngược lại trả về null.
Future<String?> moHopThoaiChonLyDoHuy(
  BuildContext context, {
  required String tieuDe,
  String? moTa,
  required List<String> goiYLyDo,
  String nhanNutXacNhan = 'Xác nhận hủy',
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _HopThoaiLyDoHuy(
      tieuDe: tieuDe,
      moTa: moTa,
      goiYLyDo: goiYLyDo,
      nhanNutXacNhan: nhanNutXacNhan,
    ),
  );
}

class _HopThoaiLyDoHuy extends StatefulWidget {
  final String tieuDe;
  final String? moTa;
  final List<String> goiYLyDo;
  final String nhanNutXacNhan;

  const _HopThoaiLyDoHuy({
    required this.tieuDe,
    this.moTa,
    required this.goiYLyDo,
    required this.nhanNutXacNhan,
  });

  @override
  State<_HopThoaiLyDoHuy> createState() => _HopThoaiLyDoHuyState();
}

class _HopThoaiLyDoHuyState extends State<_HopThoaiLyDoHuy> {
  static const String _mucKhac = '__LY_DO_KHAC__';
  static const Color _mauDo = Color(0xFFDC2626);
  static const Color _mauCam = Color(0xFFFF5A2C);

  final TextEditingController _ctrl = TextEditingController();
  String? _lyDoChon;
  String? _loi;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String get _ketQuaHienTai {
    if (_lyDoChon == null) return '';
    if (_lyDoChon == _mucKhac) return _ctrl.text.trim();
    return _lyDoChon!.trim();
  }

  void _xacNhan() {
    final kq = _ketQuaHienTai;
    if (kq.length < 3) {
      setState(() {
        _loi = _lyDoChon == _mucKhac
            ? 'Vui lòng nhập lý do hủy (tối thiểu 3 ký tự).'
            : 'Vui lòng chọn một lý do hủy đơn.';
      });
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(kq);
  }

  @override
  Widget build(BuildContext context) {
    final laKhac = _lyDoChon == _mucKhac;
    final hopLe = _ketQuaHienTai.length >= 3;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.cancel_outlined,
              color: _mauDo,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.tieuDe,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.moTa != null && widget.moTa!.trim().isNotEmpty) ...[
                Text(
                  widget.moTa!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const Text(
                'Chọn lý do hủy *',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: Color(0xFF1F2430),
                ),
              ),
              const SizedBox(height: 8),
              ...widget.goiYLyDo.map((ld) => _mucChon(ld, ld)),
              _mucChon(_mucKhac, 'Lý do khác (tự nhập)'),
              if (laKhac) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  maxLines: 3,
                  maxLength: 250,
                  onChanged: (_) => setState(() => _loi = null),
                  decoration: InputDecoration(
                    hintText: 'Nhập cụ thể lý do hủy đơn...',
                    filled: true,
                    fillColor: const Color(0xFFF4F6FA),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: _mauCam, width: 1.4),
                    ),
                  ),
                ),
              ],
              if (_loi != null) ...[
                const SizedBox(height: 6),
                Text(
                  _loi!,
                  style: const TextStyle(
                    color: _mauDo,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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
          child: const Text('Đóng'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: _mauDo,
            disabledBackgroundColor: Colors.red.shade200,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: hopLe ? _xacNhan : null,
          child: Text(
            widget.nhanNutXacNhan,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _mucChon(String value, String label) {
    final dangChon = _lyDoChon == value;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        _lyDoChon = value;
        _loi = null;
      }),
      child: Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: dangChon ? const Color(0xFFFEF2F2) : const Color(0xFFF6F7FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dangChon ? _mauDo.withValues(alpha: 0.65) : Colors.black12,
            width: dangChon ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              dangChon
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: dangChon ? _mauDo : Colors.black38,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: dangChon ? FontWeight.w700 : FontWeight.w500,
                  color: dangChon ? const Color(0xFF991B1B) : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
