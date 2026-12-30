import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/ho_so_ca_nhan_api_service.dart';

bool coUrlAnhHopLe(dynamic raw) {
  final url = raw?.toString().trim() ?? '';
  if (url.isEmpty) return false;
  final uri = Uri.tryParse(url);
  return uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
}

/// Widget ảnh đại diện tròn dùng chung trên toàn bộ app (Khách hàng, Shipper, Chủ quán, Admin).
class AnhDaiDienChung extends StatelessWidget {
  final dynamic url;
  final String? ten;
  final double radius;
  final IconData iconMacDinh;
  final Color mauNen;
  final Color mauIcon;
  final bool hienNutSua;
  final VoidCallback? onTap;

  const AnhDaiDienChung({
    super.key,
    required this.url,
    this.ten,
    this.radius = 20,
    this.iconMacDinh = Icons.person_rounded,
    this.mauNen = const Color(0xFFFFEFE8),
    this.mauIcon = const Color(0xFFFF5A2C),
    this.hienNutSua = false,
    this.onTap,
  });

  Widget _fallback() {
    final t = ten?.trim() ?? '';
    if (t.isNotEmpty && iconMacDinh == Icons.person_rounded) {
      return Center(
        child: Text(
          t[0].toUpperCase(),
          style: TextStyle(
            color: mauIcon,
            fontWeight: FontWeight.w900,
            fontSize: radius * 0.85,
          ),
        ),
      );
    }
    return Icon(iconMacDinh, color: mauIcon, size: radius * 1.05);
  }

  @override
  Widget build(BuildContext context) {
    final urlStr = url?.toString().trim() ?? '';
    final coAnh = coUrlAnhHopLe(urlStr);

    final widgetAnh = Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: mauNen,
          child: coAnh
              ? ClipOval(
                  child: Image.network(
                    urlStr,
                    width: radius * 2,
                    height: radius * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallback(),
                  ),
                )
              : _fallback(),
        ),
        if (hienNutSua)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFFF5A2C),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.8),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 11,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return widgetAnh;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius + 6),
      child: widgetAnh,
    );
  }
}

/// Hộp thoại chọn & tải ảnh đại diện dùng chung cho Khách hàng, Shipper, Admin, Chủ quán.
/// Trả về URL ảnh mới nếu cập nhật thành công, ngược lại trả về null.
Future<String?> moHopThoaiDoiAnhDaiDien(
  BuildContext context, {
  String tieuDe = 'Đổi ảnh đại diện',
  String? anhHienTai,
  String? moTa,
}) async {
  const mauCam = Color(0xFFFF5A2C);
  Uint8List? bytesDaChon;
  String? tenFileDaChon;
  String? loi;
  bool dangTaiLen = false;

  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (ctx, setDlgState) {
        Future<void> chonAnh() async {
          if (dangTaiLen) return;
          try {
            final file = await FilePicker.pickFile(type: FileType.image);
            if (file == null) return;
            final duoi = (file.extension ?? '').toLowerCase();
            if (!['jpg', 'jpeg', 'png', 'webp'].contains(duoi)) {
              setDlgState(
                () => loi = 'Chỉ chấp nhận ảnh JPG, JPEG, PNG hoặc WEBP.',
              );
              return;
            }
            final size = await file.length();
            if (size == null || size <= 0) {
              setDlgState(() => loi = 'Không đọc được dữ liệu ảnh đã chọn.');
              return;
            }
            if (size > 5 * 1024 * 1024) {
              setDlgState(() => loi = 'Ảnh không được vượt quá 5 MB.');
              return;
            }
            final bytes = await file.readAsBytes();
            if (bytes.isEmpty) {
              setDlgState(() => loi = 'Không đọc được dữ liệu ảnh đã chọn.');
              return;
            }
            setDlgState(() {
              bytesDaChon = bytes;
              tenFileDaChon = file.name;
              loi = null;
            });
          } catch (e) {
            setDlgState(() => loi = 'Không thể chọn ảnh: $e');
          }
        }

        Future<void> luuAnh() async {
          if (dangTaiLen || bytesDaChon == null || tenFileDaChon == null) {
            return;
          }
          setDlgState(() {
            dangTaiLen = true;
            loi = null;
          });
          try {
            final urlMoi = await HoSoCaNhanApiService().uploadAnhDaiDien(
              bytesDaChon!,
              tenFileDaChon!,
            );
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop(urlMoi);
            }
          } catch (e) {
            if (dialogContext.mounted) {
              setDlgState(() {
                dangTaiLen = false;
                loi = e.toString().replaceFirst('HoSoCaNhanApiException: ', '');
              });
            }
          }
        }

        final urlCu = anhHienTai?.trim() ?? '';
        final coAnhCu = coUrlAnhHopLe(urlCu);

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            tieuDe,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 54,
                backgroundColor: const Color(0xFFFFEFE8),
                backgroundImage: bytesDaChon != null
                    ? MemoryImage(bytesDaChon!)
                    : (coAnhCu ? NetworkImage(urlCu) as ImageProvider : null),
                child: bytesDaChon == null && !coAnhCu
                    ? const Icon(
                        Icons.person_rounded,
                        size: 52,
                        color: mauCam,
                      )
                    : null,
              ),
              const SizedBox(height: 12),
              Text(
                tenFileDaChon ??
                    moTa ??
                    'Chọn ảnh JPG, PNG hoặc WEBP (tối đa 5 MB).',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: Colors.black54),
              ),
              if (loi != null) ...[
                const SizedBox(height: 8),
                Text(
                  loi!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: dangTaiLen ? null : chonAnh,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  bytesDaChon == null ? 'Chọn ảnh từ máy' : 'Chọn ảnh khác',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: dangTaiLen
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: mauCam),
              onPressed: (dangTaiLen || bytesDaChon == null) ? null : luuAnh,
              child: dangTaiLen
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Lưu ảnh'),
            ),
          ],
        );
      },
    ),
  );
}
