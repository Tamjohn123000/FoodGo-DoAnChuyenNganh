import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/chu_cua_hang_api_service.dart';
import '../services/dia_chi_hanh_chinh_service.dart';
import '../services/thong_bao_don_moi_service.dart';
import '../services/tuy_chon_mon_an_api_service.dart';
import '../widgets/anh_dai_dien_chung.dart';
import '../widgets/hop_thoai_ly_do_huy.dart';
import 'man_hinh_bao_cao.dart';
import 'man_hinh_bao_mat_tai_khoan.dart';
import 'man_hinh_cau_hinh_thanh_toan.dart';
import 'man_hinh_danh_gia.dart';
import 'man_hinh_khuyen_mai.dart';
import 'man_hinh_quan_ly_tuy_chon_mon.dart';
import 'man_hinh_tin_nhan.dart';

class ManHinhChuCuaHang extends StatefulWidget {
  final String tenNguoiDung;
  final VoidCallback onDangXuat;
  final bool dangDangXuat;

  const ManHinhChuCuaHang({
    super.key,
    required this.tenNguoiDung,
    required this.onDangXuat,
    this.dangDangXuat = false,
  });

  @override
  State<ManHinhChuCuaHang> createState() => _ManHinhChuCuaHangState();
}

class _ManHinhChuCuaHangState extends State<ManHinhChuCuaHang> {
  static const Color _mauCam = Color(0xFFFF5A2C);
  static const Color _mauCamDam = Color(0xFFE04318);
  static const Color _nen = Color(0xFFF4F6FA);
  static const Color _chuDam = Color(0xFF1F2430);

  final ChuCuaHangApiService _api = ChuCuaHangApiService();
  final _tinNhanKey = GlobalKey<ManHinhDanhSachTinNhanState>();

  int _tab = 0;
  int? _maCuaHang;
  int _lanTaiDuLieu = 0;

  bool _dangTai = true;
  bool _dangLuu = false;
  String? _loi;

  Map<String, dynamic> _hoSo = {};
  Map<String, dynamic>? _cuaHang;
  List<Map<String, dynamic>> _danhMuc = [];
  List<Map<String, dynamic>> _monAn = [];
  List<Map<String, dynamic>> _donHang = [];
  String _kyThongKe = 'thang';
  String _locTrangThaiDon = '';
  Map<String, dynamic> _thongKe = {};
  final ThongBaoDonMoiService _thongBaoDonMoi = ThongBaoDonMoiService();
  Timer? _timerKiemTraDon;
  bool _dangKiemTraDonNgam = false;
  bool _batAmBaoDon = true;
  bool _dangMoPopupDonMoi = false;
  int? _maQuanDaNapLichSuBao;
  Set<int> _donDaBaoIds = <int>{};

  @override
  void initState() {
    super.initState();
    _khoiTaoAmBao();
    _taiDuLieu();
    // Tự động kiểm tra đơn mới & hạn chờ shipper 30 phút mỗi 5 giây
    _timerKiemTraDon = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _dangTai || _dangLuu || _maCuaHang == null) return;
      _taiLaiDonImLang();
    });
  }

  @override
  void dispose() {
    _timerKiemTraDon?.cancel();
    _thongBaoDonMoi.dung();
    super.dispose();
  }

  bool _coUrlHopLe(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  }

  String get _anhDaiDienChuQuan {
    final anhQuan = _chuoi(_cuaHang?['hinhAnh']).trim();
    if (_coUrlHopLe(anhQuan)) return anhQuan;
    final anhChu = _chuoi(_hoSo['anhDaiDien']).trim();
    if (_coUrlHopLe(anhChu)) return anhChu;
    return anhQuan.isNotEmpty ? anhQuan : anhChu;
  }

  String get _tenHienThiChuQuan {
    final tenHoSo = _chuoi(_hoSo['hoTen']).trim();
    return tenHoSo.isNotEmpty ? tenHoSo : widget.tenNguoiDung;
  }

  Future<({Uint8List bytes, String tenFile})?> _chonFileAnhHopLe() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return null;

      final duoiFile = (file.extension ?? '').toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(duoiFile)) {
        _thongBao('Chỉ chấp nhận ảnh JPG, JPEG, PNG hoặc WEBP.');
        return null;
      }

      final kichThuoc = await file.length();
      if (kichThuoc == null || kichThuoc <= 0) {
        _thongBao('Không đọc được dữ liệu ảnh đã chọn.');
        return null;
      }
      if (kichThuoc > 5 * 1024 * 1024) {
        _thongBao('Ảnh không được vượt quá 5 MB.');
        return null;
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _thongBao('Không đọc được dữ liệu ảnh đã chọn.');
        return null;
      }

      return (bytes: bytes, tenFile: file.name);
    } catch (e) {
      _thongBao('Không thể chọn ảnh: $e');
      return null;
    }
  }

  Future<void> _moDoiAnhDaiDien() async {
    if (_dangLuu) return;

    Uint8List? bytesDaChon;
    String? tenFileDaChon;
    final urlHienTai = _anhDaiDienChuQuan;

    final ketQua = await showDialog<({Uint8List bytes, String tenFile})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Ảnh đại diện chủ quán & cửa hàng',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 54,
                backgroundColor: const Color(0xFFFFEFE8),
                backgroundImage: bytesDaChon != null
                    ? MemoryImage(bytesDaChon!)
                    : (_coUrlHopLe(urlHienTai)
                    ? NetworkImage(urlHienTai) as ImageProvider
                    : null),
                child: bytesDaChon == null && !_coUrlHopLe(urlHienTai)
                    ? const Icon(
                  Icons.person_rounded,
                  size: 52,
                  color: _mauCam,
                )
                    : null,
              ),
              const SizedBox(height: 14),
              Text(
                tenFileDaChon ??
                    'Ảnh dùng chung cho cả chủ quán và cửa hàng (JPG, PNG, WEBP tối đa 5 MB).',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final daChon = await _chonFileAnhHopLe();
                  if (daChon == null) return;
                  setDlgState(() {
                    bytesDaChon = daChon.bytes;
                    tenFileDaChon = daChon.tenFile;
                  });
                },
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  bytesDaChon == null ? 'Chọn ảnh từ máy' : 'Chọn ảnh khác',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _mauCam),
              onPressed: bytesDaChon == null || tenFileDaChon == null
                  ? null
                  : () => Navigator.pop(dialogContext, (
              bytes: bytesDaChon!,
              tenFile: tenFileDaChon!,
              )),
              child: const Text('Lưu ảnh đại diện'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || ketQua == null) return;

    await _thucHien(() async {
      final urlMoi = await _api.uploadAnhDaiDien(
        ketQua.bytes,
        ketQua.tenFile,
      );
      if (mounted) {
        setState(() {
          _hoSo = {..._hoSo, 'anhDaiDien': urlMoi};
          if (_cuaHang != null) {
            _cuaHang = {..._cuaHang!, 'hinhAnh': urlMoi};
          }
        });
      }
    }, thanhCong: 'Đã cập nhật ảnh đại diện chủ quán & cửa hàng.');
  }

  Widget _avatarChuQuan({
    double radius = 19,
    bool hienNutSua = false,
    VoidCallback? onTap,
  }) {
    final url = _anhDaiDienChuQuan;
    final coAnh = _coUrlHopLe(url);

    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: const Color(0xFFFFEFE8),
          child: coAnh
              ? ClipOval(
            child: Image.network(
              url,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(
                Icons.person_rounded,
                color: _mauCam,
                size: radius * 1.1,
              ),
            ),
          )
              : Icon(
            Icons.person_rounded,
            color: _mauCam,
            size: radius * 1.1,
          ),
        ),
        if (hienNutSua)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _mauCam,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.8),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 12,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return avatar;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius + 6),
      child: avatar,
    );
  }

  Future<void> _khoiTaoAmBao() async {
    final bat = await _thongBaoDonMoi.docBatAmThanh();
    await _thongBaoDonMoi.khoiTao();
    if (mounted) {
      setState(() => _batAmBaoDon = bat);
    }
  }

  Future<void> _doiBatAmBaoDon(bool value) async {
    setState(() => _batAmBaoDon = value);
    await _thongBaoDonMoi.luuBatAmThanh(value);
    if (!mounted) return;
    _thongBao(
      value
          ? 'Đã bật âm thanh thông báo đơn hàng mới.'
          : 'Đã tắt giọng nói thông báo (vẫn hiện popup khi có đơn mới).',
    );
  }

  Future<void> _ngheThuThongBao() async {
    await _thongBaoDonMoi.phatThongBaoDonMoi(
      noiDung: ThongBaoDonMoiService.cauThongBaoMacDinh,
      phatGiongNoi: true,
    );
    if (!mounted) return;
    _thongBao('Đã phát thử: "${ThongBaoDonMoiService.cauThongBaoMacDinh}"');
  }

  Future<void> _taiLaiDonImLang() async {
    final maQuan = _maCuaHang;
    if (maQuan == null || _dangKiemTraDonNgam) return;
    _dangKiemTraDonNgam = true;
    try {
      final don = await _api.layDonHang(maCuaHang: maQuan);
      if (!mounted || _maCuaHang != maQuan) return;
      setState(() => _donHang = don);
      await _kiemTraVaPhatDonMoi(maQuan, don, lanDauTai: false);
    } catch (_) {
    } finally {
      _dangKiemTraDonNgam = false;
    }
  }

  Future<void> _kiemTraVaPhatDonMoi(
      int maCuaHang,
      List<Map<String, dynamic>> dsDon, {
        required bool lanDauTai,
      }) async {
    bool lanDauCuaQuanTrenMay = false;
    if (_maQuanDaNapLichSuBao != maCuaHang) {
      final daLuu = await _thongBaoDonMoi.docDonDaBao(maCuaHang);
      if (!mounted || _maCuaHang != maCuaHang) return;
      _maQuanDaNapLichSuBao = maCuaHang;
      if (daLuu == null) {
        lanDauCuaQuanTrenMay = true;
        _donDaBaoIds = <int>{};
      } else {
        _donDaBaoIds = daLuu;
      }
    }

    final donChoXacNhan = dsDon
        .where((d) => d['trangThai'] == 'CHO_XAC_NHAN')
        .toList();

    final donChuaBao = <Map<String, dynamic>>[];
    for (final d in donChoXacNhan) {
      final id = _id(d['maDonHang']);
      if (id != null && !_donDaBaoIds.contains(id)) {
        donChuaBao.add(d);
      }
    }

    if (donChuaBao.isEmpty) {
      if (lanDauCuaQuanTrenMay) {
        await _thongBaoDonMoi.luuDonDaBao(maCuaHang, _donDaBaoIds);
      }
      return;
    }

    for (final d in donChuaBao) {
      final id = _id(d['maDonHang']);
      if (id != null) {
        _donDaBaoIds.add(id);
      }
    }
    await _thongBaoDonMoi.luuDonDaBao(maCuaHang, _donDaBaoIds);

    if (!mounted || _maCuaHang != maCuaHang) return;

    final donMoiNhat = donChuaBao.first;
    final soLuongDonMoi = lanDauCuaQuanTrenMay ? 1 : donChuaBao.length;

    await _thongBaoDonMoi.phatThongBaoDonMoi(
      noiDung: ThongBaoDonMoiService.cauThongBaoMacDinh,
      phatGiongNoi: _batAmBaoDon,
    );

    if (!mounted) return;
    _hienPopupDonMoi(donMoiNhat, soLuongDonMoi: soLuongDonMoi);
  }

  Future<void> _hienPopupDonMoi(
      Map<String, dynamic> don, {
        int soLuongDonMoi = 1,
      }) async {
    if (_dangMoPopupDonMoi || !mounted) return;
    _dangMoPopupDonMoi = true;

    final id = _id(don['maDonHang']);
    final maHienThi =
    (don['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? don['maDonHienThi'].toString().trim()
        : '#${id ?? ''}';
    final tenKhach = _chuoi(
      don['tenNguoiNhan'],
      _chuoi(don['tenKhachHang'], 'Khách hàng'),
    );

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEFE8),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _mauCam.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    color: _mauCam,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  ThongBaoDonMoiService.cauThongBaoMacDinh,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w900,
                    color: _mauCam,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  soLuongDonMoi > 1
                      ? 'Cửa hàng vừa nhận $soLuongDonMoi đơn hàng mới chờ xác nhận.'
                      : 'Khách hàng vừa đặt đơn mới, hãy xác nhận sớm nhé!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFAF7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFFDFD1)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Mã đơn: ',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.black54,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              maHienThi,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: _mauCam,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Khách hàng: $tenKhach',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tổng thanh toán: ${_gia(don['tongThanhToan'])}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _mauCam,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _mauCam,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() => _tab = 4);
                      if (id != null) {
                        Future<void>.delayed(
                          const Duration(milliseconds: 180),
                              () {
                            if (mounted) _moChiTietDonHang(id);
                          },
                        );
                      }
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 19),
                    label: const Text(
                      'Xem & Xác nhận ngay',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _thongBaoDonMoi.phatThongBaoDonMoi(
                          noiDung: ThongBaoDonMoiService.cauThongBaoMacDinh,
                          phatGiongNoi: true,
                        ),
                        icon: const Icon(Icons.volume_up_rounded, size: 17),
                        label: const Text('Phát lại'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Để sau'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      _dangMoPopupDonMoi = false;
    }
  }

  int? _id(dynamic value) => int.tryParse(value?.toString() ?? '');

  String _chuoi(dynamic value, [String macDinh = '']) {
    return value?.toString() ?? macDinh;
  }

  String _gia(dynamic value) {
    final amount = value is num
        ? value
        : num.tryParse(value?.toString() ?? '') ?? 0;
    final digits = amount.round().toString();
    final output = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        output.write('.');
      }
      output.write(digits[i]);
    }
    return '$outputđ';
  }

  Future<void> _taiDuLieu() async {
    final request = ++_lanTaiDuLieu;

    if (mounted) {
      setState(() {
        _dangTai = true;
        _loi = null;
      });
    }

    try {
      Map<String, dynamic> hoSo = _hoSo;
      try {
        hoSo = await _api.layHoSo();
      } catch (_) {}

      final dsCuaHang = await _api.layCuaHang();
      final cuaHangDuyNhat = dsCuaHang.isEmpty ? null : dsCuaHang.first;
      final maCuaHang = cuaHangDuyNhat == null
          ? null
          : _id(cuaHangDuyNhat['maCuaHang']);

      if (cuaHangDuyNhat == null || maCuaHang == null) {
        if (!mounted || request != _lanTaiDuLieu) return;
        setState(() {
          _hoSo = hoSo;
          _cuaHang = null;
          _maCuaHang = null;
          _danhMuc = [];
          _monAn = [];
          _donHang = [];
          _dangTai = false;
        });
        return;
      }

      final ketQua = await Future.wait<List<Map<String, dynamic>>>([
        _api.layDanhMuc(maCuaHang: maCuaHang),
        _api.layMonAn(maCuaHang: maCuaHang),
        _api.layDonHang(maCuaHang: maCuaHang),
      ]);
      Map<String, dynamic> tk = {};
      try {
        tk = await _api.layThongKe(maCuaHang: maCuaHang, ky: _kyThongKe);
      } catch (_) {}

      if (!mounted || request != _lanTaiDuLieu) return;

      setState(() {
        _hoSo = hoSo;
        _cuaHang = cuaHangDuyNhat;
        _maCuaHang = maCuaHang;
        _danhMuc = ketQua[0];
        _monAn = ketQua[1];
        _donHang = ketQua[2];
        _thongKe = tk;
        _dangTai = false;
      });

      unawaited(_kiemTraVaPhatDonMoi(maCuaHang, ketQua[2], lanDauTai: true));
    } catch (e) {
      if (!mounted || request != _lanTaiDuLieu) return;
      setState(() {
        _loi = e.toString();
        _dangTai = false;
      });
    }
  }

  void _thongBao(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _thucHien(
      Future<void> Function() thaoTac, {
        required String thanhCong,
      }) async {
    if (_dangLuu) return;

    setState(() => _dangLuu = true);

    try {
      await thaoTac();
      if (!mounted) return;
      _thongBao(thanhCong);
      await _taiDuLieu();
    } catch (e) {
      _thongBao(e.toString());
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
  }

  String _tenTrangThaiCuaHang(String trangThai) => switch (trangThai) {
    'HOAT_DONG' => 'Đang mở cửa bán hàng',
    'TAM_NGUNG' => 'Đang đóng cửa (tạm ngừng nhận đơn)',
    'BI_KHOA' => 'Bị quản trị viên khóa',
    _ => trangThai,
  };

  String _chuoiConLaiChoShipper(Map<String, dynamic> don) {
    final giay = (don['giayConLaiTimShipper'] as num?)?.toInt();
    if (giay == null) return 'Tự hủy sau 30 phút nếu chưa có shipper';
    if (giay <= 0) return 'Đã quá 30 phút · Đang tự động hủy...';
    final phut = (giay / 60).ceil();
    return 'Tự hủy sau $phut phút nếu không có shipper';
  }

  Future<void> _doiMoDongCuaHang(Map<String, dynamic> cuaHang) async {
    if (_dangLuu) return;
    final maQuan = _id(cuaHang['maCuaHang']);
    if (maQuan == null) return;

    final trangThaiHienTai = _chuoi(cuaHang['trangThai'], 'HOAT_DONG');
    if (trangThaiHienTai == 'BI_KHOA') {
      _thongBao('Cửa hàng đang bị quản trị viên khóa, không thể tự mở cửa.');
      return;
    }

    final dangMo = trangThaiHienTai == 'HOAT_DONG';
    final tenQuan = _chuoi(cuaHang['tenCuaHang'], 'Cửa hàng');

    if (dangMo) {
      String lyDoChon = 'Quá tải đơn hàng';
      const cacLyDo = [
        'Quá tải đơn hàng',
        'Hết hàng / hết nguyên liệu',
        'Tạm nghỉ đột xuất',
      ];

      final xacNhan = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(Icons.store_mall_directory_outlined, color: Colors.red),
                SizedBox(width: 8),
                Expanded(child: Text('Đóng cửa tạm thời?')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Khi đóng "$tenQuan", khách hàng sẽ không thể đặt đơn mới. Các đơn đang xử lý vẫn tiếp tục giao bình thường.',
                    style: const TextStyle(fontSize: 13.5, color: Colors.black87),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Lý do đóng cửa:',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: cacLyDo.map((ld) {
                      final chon = lyDoChon == ld;
                      return ChoiceChip(
                        label: Text(ld),
                        selected: chon,
                        selectedColor: const Color(0xFFFFE5DC),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: chon ? _mauCam : Colors.black87,
                        ),
                        onSelected: (_) => setDlgState(() => lyDoChon = ld),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Đóng cửa ngay'),
              ),
            ],
          ),
        ),
      );

      if (xacNhan != true || !mounted) return;
      await _thucHien(
            () => _api.doiTrangThaiMoDongCua(
          maQuan,
          dangMoCua: false,
          lyDo: lyDoChon,
        ),
        thanhCong: 'Đã đóng cửa "$tenQuan" ($lyDoChon).',
      );
    } else {
      final xacNhan = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(Icons.storefront_rounded, color: Color(0xFF059669)),
              SizedBox(width: 8),
              Expanded(child: Text('Mở cửa bán hàng lại?')),
            ],
          ),
          content: Text(
            'Mở lại "$tenQuan" để khách hàng có thể đặt món ngay lập tức.',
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
              child: const Text('Mở cửa ngay'),
            ),
          ],
        ),
      );

      if (xacNhan != true || !mounted) return;
      await _thucHien(
            () => _api.doiTrangThaiMoDongCua(maQuan, dangMoCua: true),
        thanhCong: 'Đã mở cửa "$tenQuan". Sẵn sàng nhận đơn!',
      );
    }
  }

  Widget _theTrangThaiMoDongCua(Map<String, dynamic> cuaHang) {
    if (cuaHang.isEmpty) return const SizedBox.shrink();
    final trangThai = _chuoi(cuaHang['trangThai'], 'HOAT_DONG');
    final dangMo = trangThai == 'HOAT_DONG';
    final biKhoa = trangThai == 'BI_KHOA';

    final Color mauChinh = biKhoa
        ? Colors.red
        : (dangMo ? const Color(0xFF059669) : const Color(0xFFD97706));
    final Color mauNen = biKhoa
        ? const Color(0xFFFEF2F2)
        : (dangMo ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: mauNen,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: mauChinh.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: mauChinh.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  biKhoa
                      ? Icons.lock_outline_rounded
                      : (dangMo
                      ? Icons.storefront_rounded
                      : Icons.store_mall_directory_outlined),
                  color: mauChinh,
                  size: 22,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tenTrangThaiCuaHang(trangThai),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: mauChinh,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      biKhoa
                          ? 'Liên hệ quản trị viên để được hỗ trợ mở lại.'
                          : (dangMo
                          ? 'Khách có thể đặt món. Tắt nếu quán quá tải hoặc hết hàng.'
                          : 'Đang ngừng nhận đơn mới. Bật lại khi sẵn sàng bán hàng.'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: dangMo,
                activeThumbColor: const Color(0xFF059669),
                onChanged: (biKhoa || _dangLuu)
                    ? null
                    : (_) => _doiMoDongCuaHang(cuaHang),
              ),
            ],
          ),
          if (!biKhoa) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: dangMo
                      ? Colors.red.shade600
                      : const Color(0xFF059669),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _dangLuu ? null : () => _doiMoDongCuaHang(cuaHang),
                icon: Icon(
                  dangMo
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                  size: 19,
                ),
                label: Text(
                  dangMo
                      ? 'Đóng cửa (Quá tải / Hết hàng)'
                      : 'Mở cửa bán hàng ngay',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _theAmBaoDonMoi() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE1D5)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _batAmBaoDon
                  ? const Color(0xFFFFEFE8)
                  : Colors.grey.shade200,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _batAmBaoDon
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              color: _batAmBaoDon ? _mauCam : Colors.black45,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Thông báo giọng nói đơn mới',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                Text(
                  _batAmBaoDon
                      ? 'Phát: "Bạn có đơn hàng từ Foodgo"'
                      : 'Đang tắt giọng nói (chỉ hiện thông báo)',
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: _mauCam,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _ngheThuThongBao,
            child: const Text(
              'Nghe thử',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          Switch(
            value: _batAmBaoDon,
            activeThumbColor: _mauCam,
            onChanged: _doiBatAmBaoDon,
          ),
        ],
      ),
    );
  }

  Widget _iconDonHangCoBadge({required bool chon}) {
    final soMoi = _donHang
        .where((e) => e['trangThai'] == 'CHO_XAC_NHAN')
        .length;
    final baseIcon = Icon(
      chon ? Icons.receipt_long : Icons.receipt_long_outlined,
    );
    if (soMoi <= 0) return baseIcon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        baseIcon,
        Positioned(
          right: -8,
          top: -5,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              soMoi > 99 ? '99+' : '$soMoi',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
              child: _avatarChuQuan(
                radius: 19,
                hienNutSua: true,
                onTap: _dangLuu ? null : _moDoiAnhDaiDien,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FoodGo Partner',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16.5,
                      color: _chuDam,
                    ),
                  ),
                  Text(
                    'Quản lý cửa hàng',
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
            tooltip: 'Tải lại dữ liệu',
            onPressed: _dangTai ? null : _taiDuLieu,
            icon: const Icon(Icons.refresh_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: 'Tiện ích quán',
            icon: const Icon(Icons.apps_rounded, color: _mauCam),
            onSelected: (value) {
              if (value == 'avatar') {
                _moDoiAnhDaiDien();
              } else if (value == 'baomat') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ManHinhBaoMatTaiKhoan(),
                  ),
                );
              } else if (value == 'km' && _maCuaHang != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ManHinhKhuyenMai(maCuaHang: _maCuaHang),
                  ),
                );
              } else if (value == 'tt' && _maCuaHang != null) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('Cấu hình thanh toán'),
                        backgroundColor: Colors.white,
                        foregroundColor: _mauCam,
                      ),
                      body: ManHinhCauHinhThanhToan(maCuaHang: _maCuaHang!),
                    ),
                  ),
                );
              } else if (value == 'dg') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ManHinhQuanLyDanhGia(maCuaHang: _maCuaHang),
                  ),
                );
              } else if (value == 'bc') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ManHinhBaoCao(
                      laChuQuan: true,
                      maCuaHangMacDinh: _maCuaHang,
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'avatar',
                child: Row(
                  children: [
                    Icon(Icons.account_circle_outlined, size: 19, color: _mauCam),
                    SizedBox(width: 10),
                    Text('Đổi ảnh đại diện'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'baomat',
                child: Row(
                  children: [
                    Icon(Icons.security_rounded, size: 19, color: Color(0xFF0284C7)),
                    SizedBox(width: 10),
                    Text('Bảo mật & Đăng nhập'),
                  ],
                ),
              ),
              if (_maCuaHang != null)
                const PopupMenuItem(
                  value: 'km',
                  child: Row(
                    children: [
                      Icon(Icons.local_offer_outlined, size: 19, color: _mauCam),
                      SizedBox(width: 10),
                      Text('Khuyến mãi'),
                    ],
                  ),
                ),
              if (_maCuaHang != null)
                const PopupMenuItem(
                  value: 'tt',
                  child: Row(
                    children: [
                      Icon(Icons.payment_outlined, size: 19, color: Color(0xFF2563EB)),
                      SizedBox(width: 10),
                      Text('Phương thức thanh toán'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'dg',
                child: Row(
                  children: [
                    Icon(Icons.star_outline_rounded, size: 19, color: Color(0xFFD97706)),
                    SizedBox(width: 10),
                    Text('Đánh giá khách hàng'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'bc',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 19, color: Colors.red),
                    SizedBox(width: 10),
                    Text('Báo cáo & Khiếu nại'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: widget.dangDangXuat ? null : widget.onDangXuat,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: _dangTai
            ? const Center(child: CircularProgressIndicator(color: _mauCam))
            : _loi != null
            ? _manHinhLoi()
            : _cuaHang == null
            ? _manHinhChuaCoCuaHang()
            : IndexedStack(
          index: _tab,
          children: [
            _trangTongQuan(),
            _trangCuaHang(),
            _trangDanhMuc(),
            _trangMonAn(),
            _trangDonHang(),
            ManHinhDanhSachTinNhan(
              key: _tinNhanKey,
              laChuQuan: true,
              vaiTro: 'CHU_CUA_HANG',
              hienAppBar: false,
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  _mucTabDay(
                    index: 0,
                    nhan: 'Tổng quan',
                    icon: const Icon(Icons.dashboard_outlined),
                    selectedIcon: const Icon(Icons.dashboard_rounded),
                  ),
                  _mucTabDay(
                    index: 1,
                    nhan: 'Cửa hàng',
                    icon: const Icon(Icons.storefront_outlined),
                    selectedIcon: const Icon(Icons.storefront_rounded),
                  ),
                  _mucTabDay(
                    index: 2,
                    nhan: 'Danh mục',
                    icon: const Icon(Icons.category_outlined),
                    selectedIcon: const Icon(Icons.category_rounded),
                  ),
                  _mucTabDay(
                    index: 3,
                    nhan: 'Món ăn',
                    icon: const Icon(Icons.restaurant_menu_outlined),
                    selectedIcon: const Icon(Icons.restaurant_menu_rounded),
                  ),
                  _mucTabDay(
                    index: 4,
                    nhan: 'Đơn hàng',
                    icon: _iconDonHangCoBadge(chon: false),
                    selectedIcon: _iconDonHangCoBadge(chon: true),
                  ),
                  _mucTabDay(
                    index: 5,
                    nhan: 'Tin nhắn',
                    icon: const Icon(Icons.chat_bubble_outline),
                    selectedIcon: const Icon(Icons.chat_bubble_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mucTabDay({
    required int index,
    required String nhan,
    required Widget icon,
    required Widget selectedIcon,
  }) {
    final chon = _tab == index;
    final mau = chon ? _mauCam : _chuDam.withValues(alpha: 0.72);

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _tab = index);
          if (index == 5) {
            _tinNhanKey.currentState?.taiLai();
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: chon ? const Color(0xFFFFE5DB) : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: IconTheme(
                  data: IconThemeData(size: 21, color: mau),
                  child: chon ? selectedIcon : icon,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: double.infinity,
                height: 15,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    nhan,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      letterSpacing: -0.2,
                      fontWeight: chon ? FontWeight.w800 : FontWeight.w500,
                      color: mau,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _manHinhLoi() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, color: _mauCam, size: 52),
            const SizedBox(height: 12),
            const Text(
              'Không tải được dữ liệu cửa hàng',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(_loi ?? '', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _taiDuLieu,
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _manHinhChuaCoCuaHang() {
    return RefreshIndicator(
      onRefresh: _taiDuLieu,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 100),
          const Icon(
            Icons.store_mall_directory_outlined,
            color: _mauCam,
            size: 76,
          ),
          const SizedBox(height: 18),
          const Text(
            'Tài khoản chưa có cửa hàng',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hiện chưa tìm thấy cửa hàng nào được liên kết với tài khoản Chủ cửa hàng này.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _taiDuLieu,
            icon: const Icon(Icons.refresh),
            label: const Text('Kiểm tra lại'),
          ),
        ],
      ),
    );
  }

  Widget _khungTrang({
    required String tieuDe,
    String? moTa,
    required List<Widget> children,
  }) {
    return RefreshIndicator(
      onRefresh: _taiDuLieu,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Text(
            tieuDe,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w900,
              color: Color(0xFF28211E),
            ),
          ),
          if (moTa != null) ...[
            const SizedBox(height: 5),
            Text(moTa, style: const TextStyle(color: Colors.black54)),
          ],
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _trangTongQuan() {
    final choXacNhan = _donHang
        .where((e) => e['trangThai'] == 'CHO_XAC_NHAN')
        .length;
    final choShipper = _donHang
        .where((e) => e['trangThai'] == 'CHO_SHIPPER')
        .length;
    final cuaHang = _cuaHang ?? <String, dynamic>{};
    final tenQuan = _chuoi(cuaHang['tenCuaHang'], 'Cửa hàng của bạn');
    final anhQuan = _anhDaiDienChuQuan;
    final topMons = (_thongKe['topMonBanChay'] as List? ?? [])
        .whereType<Map>()
        .toList();

    return _khungTrang(
      tieuDe: 'Xin chào, $_tenHienThiChuQuan!',
      moTa: 'Theo dõi hoạt động và doanh thu của $tenQuan.',
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_mauCam, _mauCamDam],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: _mauCam.withValues(alpha: 0.28),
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 48,
                      height: 48,
                      color: Colors.white.withValues(alpha: 0.2),
                      child: _coUrlHopLe(anhQuan)
                          ? Image.network(
                        anhQuan,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.storefront_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      )
                          : const Icon(
                        Icons.storefront_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'FOODGO PARTNER',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(
                          tenQuan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sửa thông tin quán',
                    onPressed: cuaHang.isEmpty
                        ? null
                        : () => _moFormCuaHang(cuaHang),
                    icon: const Icon(Icons.edit_outlined, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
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
                            'Doanh thu kỳ đang xem',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _gia(_thongKe['doanhThu'] ?? 0),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _tab = 4;
                        _locTrangThaiDon = choXacNhan > 0 ? 'CHO_XAC_NHAN' : '';
                      }),
                      child: Container(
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
                              '$choXacNhan',
                              style: TextStyle(
                                color: choXacNhan > 0 ? Colors.red : _mauCam,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const Text(
                              'Chờ xác nhận',
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _theTrangThaiMoDongCua(cuaHang),
        const SizedBox(height: 10),
        _theAmBaoDonMoi(),
        const SizedBox(height: 16),

        const Text(
          'Tiện ích quản lý',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: _chuDam,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _phimTatQuan(
                icon: Icons.local_offer_rounded,
                mau: _mauCam,
                nhan: 'Khuyến mãi',
                onTap: _maCuaHang == null
                    ? null
                    : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ManHinhKhuyenMai(maCuaHang: _maCuaHang),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _phimTatQuan(
                icon: Icons.payments_rounded,
                mau: const Color(0xFF2563EB),
                nhan: 'Thanh toán',
                onTap: _maCuaHang == null
                    ? null
                    : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('Cấu hình thanh toán'),
                        backgroundColor: Colors.white,
                        foregroundColor: _mauCam,
                      ),
                      body: ManHinhCauHinhThanhToan(
                        maCuaHang: _maCuaHang!,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _phimTatQuan(
                icon: Icons.star_rounded,
                mau: const Color(0xFFD97706),
                nhan: 'Đánh giá',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ManHinhQuanLyDanhGia(maCuaHang: _maCuaHang),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _phimTatQuan(
                icon: Icons.flag_rounded,
                mau: const Color(0xFFDC2626),
                nhan: 'Báo cáo',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ManHinhBaoCao(
                      laChuQuan: true,
                      maCuaHangMacDinh: _maCuaHang,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Thống kê doanh thu',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  color: _chuDam,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black12),
              ),
              child: DropdownButton<String>(
                value: _kyThongKe,
                underline: const SizedBox.shrink(),
                isDense: true,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: _chuDam,
                ),
                items: const [
                  DropdownMenuItem(value: 'ngay', child: Text('Hôm nay')),
                  DropdownMenuItem(value: 'tuan', child: Text('7 ngày')),
                  DropdownMenuItem(value: 'thang', child: Text('30 ngày')),
                  DropdownMenuItem(value: 'tat_ca', child: Text('Tất cả')),
                ],
                onChanged: (v) async {
                  if (v == null || v == _kyThongKe) return;
                  setState(() => _kyThongKe = v);
                  if (_maCuaHang != null) {
                    try {
                      final tk = await _api.layThongKe(
                        maCuaHang: _maCuaHang,
                        ky: v,
                      );
                      if (mounted) {
                        setState(() => _thongKe = tk);
                      }
                    } catch (_) {}
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _theThongKe(
              'Doanh thu',
              _gia(_thongKe['doanhThu'] ?? 0),
              Icons.payments_rounded,
              mau: const Color(0xFF059669),
            ),
            _theThongKe(
              'Đơn hoàn thành',
              '${_thongKe['donHoanThanh'] ?? 0}',
              Icons.check_circle_rounded,
              mau: const Color(0xFF2563EB),
            ),
            _theThongKe(
              'Đơn đã hủy',
              '${_thongKe['donDaHuy'] ?? 0}',
              Icons.cancel_rounded,
              mau: const Color(0xFFDC2626),
            ),
            _theThongKe(
              'Đánh giá TB',
              '${_thongKe['diemDanhGiaTrungBinh'] ?? 0} ★ (${_thongKe['tongDanhGia'] ?? 0})',
              Icons.star_rounded,
              mau: const Color(0xFFD97706),
            ),
          ],
        ),
        if (topMons.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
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
                const Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, color: Color(0xFFD97706), size: 20),
                    SizedBox(width: 7),
                    Text(
                      'Top món bán chạy',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: _chuDam,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...topMons.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final m = entry.value;
                  final badgeColor = switch (idx) {
                    0 => const Color(0xFFD97706),
                    1 => const Color(0xFF64748B),
                    2 => const Color(0xFFB45309),
                    _ => _mauCam,
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${idx + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: badgeColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${m['tenMonAn']} (×${m['tongSoLuong']})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                              color: _chuDam,
                            ),
                          ),
                        ),
                        Text(
                          _gia(m['doanhThuMon']),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _mauCam,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Text(
          'Tổng quan vận hành',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w900,
            color: _chuDam,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _theThongKe(
              'Danh mục',
              '${_danhMuc.length}',
              Icons.category_rounded,
              mau: const Color(0xFF7C3AED),
              onTap: () => setState(() => _tab = 2),
            ),
            _theThongKe(
              'Món ăn',
              '${_monAn.length}',
              Icons.restaurant_menu_rounded,
              mau: _mauCam,
              onTap: () => setState(() => _tab = 3),
            ),
            _theThongKe(
              'Chờ xác nhận',
              '$choXacNhan',
              Icons.notifications_active_rounded,
              mau: const Color(0xFFD97706),
              onTap: () => setState(() {
                _tab = 4;
                _locTrangThaiDon = 'CHO_XAC_NHAN';
              }),
            ),
            _theThongKe(
              'Đang tìm shipper',
              '$choShipper',
              Icons.person_search_rounded,
              mau: const Color(0xFF4F46E5),
              onTap: () => setState(() {
                _tab = 4;
                _locTrangThaiDon = 'CHO_SHIPPER';
              }),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Đơn hàng gần đây',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  color: _chuDam,
                ),
              ),
            ),
            if (_donHang.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => _tab = 4),
                style: TextButton.styleFrom(foregroundColor: _mauCam),
                child: const Text(
                  'Xem tất cả',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (_donHang.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Center(
              child: Text(
                'Chưa có đơn hàng nào.',
                style: TextStyle(color: Colors.black54),
              ),
            ),
          )
        else
          ..._donHang.take(3).map(_theDonHang),
      ],
    );
  }

  Widget _phimTatQuan({
    required IconData icon,
    required Color mau,
    required String nhan,
    VoidCallback? onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: mau.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: mau, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            nhan,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: _chuDam,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _theThongKe(
      String nhan,
      String so,
      IconData icon, {
        Color mau = _mauCam,
        VoidCallback? onTap,
      }) {
    final width = (MediaQuery.of(context).size.width - 42) / 2;
    return SizedBox(
      width: width,
      child: InkWell(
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
                  color: mau.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: mau, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      so,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w900,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      nhan,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _theHoSoChuQuan() {
    final email = _chuoi(_hoSo['email']).trim();
    final sdt = _chuoi(_hoSo['soDienThoai']).trim();
    final phuDe = [
      if (sdt.isNotEmpty) sdt,
      if (email.isNotEmpty) email,
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFFE1D5)),
      ),
      child: Row(
        children: [
          _avatarChuQuan(
            radius: 30,
            hienNutSua: true,
            onTap: _dangLuu ? null : _moDoiAnhDaiDien,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tài khoản chủ cửa hàng',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _mauCam,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _tenHienThiChuQuan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _chuDam,
                  ),
                ),
                if (phuDe.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phuDe,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFFEFE8),
              foregroundColor: _mauCam,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _dangLuu ? null : _moDoiAnhDaiDien,
            icon: const Icon(Icons.camera_alt_outlined, size: 16),
            label: const Text(
              'Đổi ảnh',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _trangCuaHang() {
    final cuaHang = _cuaHang;
    if (cuaHang == null) {
      return _manHinhChuaCoCuaHang();
    }

    final tt = _chuoi(cuaHang['trangThai'], 'HOAT_DONG');
    final dangMo = tt == 'HOAT_DONG';
    final biKhoa = tt == 'BI_KHOA';
    final anhQuan = _anhDaiDienChuQuan;
    final coGps = cuaHang['viDo'] != null && cuaHang['kinhDo'] != null;
    final sdt = _chuoi(cuaHang['soDienThoai']).trim();
    final moTa = _chuoi(cuaHang['moTa']).trim();
    final gioMo = _chuoi(cuaHang['gioMoCua']).trim();
    final gioDong = _chuoi(cuaHang['gioDongCua']).trim();
    final khungGio = (gioMo.isNotEmpty || gioDong.isNotEmpty)
        ? '${gioMo.isNotEmpty ? gioMo : '--:--'} - ${gioDong.isNotEmpty ? gioDong : '--:--'}'
        : 'Chưa thiết lập giờ mở cửa';

    return _khungTrang(
      tieuDe: 'Cửa hàng của tôi',
      moTa: 'Quản lý hồ sơ chủ quán, thông tin và địa chỉ cửa hàng.',
      children: [
        _theHoSoChuQuan(),
        Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _mauCam.withValues(alpha: 0.35)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                height: 165,
                child: _coUrlHopLe(anhQuan)
                    ? Image.network(
                  anhQuan,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: const Color(0xFFFFE8DE),
                    child: const Center(
                      child: Icon(
                        Icons.storefront_rounded,
                        color: _mauCam,
                        size: 52,
                      ),
                    ),
                  ),
                )
                    : Container(
                  color: const Color(0xFFFFE8DE),
                  child: const Center(
                    child: Icon(
                      Icons.storefront_rounded,
                      color: _mauCam,
                      size: 52,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            _chuoi(cuaHang['tenCuaHang'], 'Cửa hàng'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                              color: _chuDam,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Sửa thông tin & địa chỉ quán',
                          icon: const Icon(Icons.edit_outlined, color: _mauCam),
                          onPressed: _dangLuu
                              ? null
                              : () => _moFormCuaHang(cuaHang),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (biKhoa
                                ? Colors.red
                                : (dangMo
                                ? const Color(0xFF059669)
                                : const Color(0xFFD97706)))
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _tenTrangThaiCuaHang(tt),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: biKhoa
                                  ? Colors.red
                                  : (dangMo
                                  ? const Color(0xFF059669)
                                  : const Color(0xFFD97706)),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: coGps
                                ? const Color(0xFFE7F8EF)
                                : const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                coGps
                                    ? Icons.my_location
                                    : Icons.location_off_outlined,
                                size: 12,
                                color: coGps
                                    ? const Color(0xFF159A6E)
                                    : const Color(0xFFC2410C),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                coGps ? 'Đã định vị GPS' : 'Chưa có tọa độ GPS',
                                style: TextStyle(
                                  color: coGps
                                      ? const Color(0xFF159A6E)
                                      : const Color(0xFFC2410C),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 22, color: Color(0xFFF0F0F0)),
                    _dongThongTinQuan(
                      Icons.location_on_outlined,
                      'Địa chỉ',
                      _chuoi(cuaHang['diaChi'], 'Chưa có địa chỉ'),
                    ),
                    _dongThongTinQuan(
                      Icons.phone_outlined,
                      'Số điện thoại',
                      sdt.isNotEmpty ? sdt : 'Chưa cập nhật',
                    ),
                    _dongThongTinQuan(
                      Icons.schedule_outlined,
                      'Giờ hoạt động',
                      khungGio,
                    ),
                    if (moTa.isNotEmpty)
                      _dongThongTinQuan(
                        Icons.notes_outlined,
                        'Mô tả',
                        moTa,
                      ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _mauCam,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _dangLuu
                            ? null
                            : () => _moFormCuaHang(cuaHang),
                        icon: const Icon(Icons.edit_location_alt_outlined, size: 19),
                        label: const Text(
                          'Chỉnh sửa thông tin & địa chỉ quán',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _theTrangThaiMoDongCua(cuaHang),
      ],
    );
  }

  Widget _dongThongTinQuan(IconData icon, String nhan, String giaTri) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: _mauCam),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nhan,
                  style: const TextStyle(fontSize: 11.5, color: Colors.black45),
                ),
                const SizedBox(height: 1),
                Text(
                  giaTri,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _chuDam,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _trangDanhMuc() {
    return _khungTrang(
      tieuDe: 'Quản lý danh mục',
      moTa: 'Tạo và sắp xếp các nhóm món ăn của cửa hàng.',
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _dangLuu ? null : () => _moFormDanhMuc(),
            icon: const Icon(Icons.add),
            label: const Text('Thêm danh mục'),
          ),
        ),
        const SizedBox(height: 10),
        if (_danhMuc.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('Cửa hàng chưa có danh mục nào.'),
            ),
          )
        else
          ..._danhMuc.map((item) {
            final id = _id(item['maDanhMuc']);
            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFFE8DE),
                  child: Icon(Icons.category, color: _mauCam),
                ),
                title: Text(
                  _chuoi(item['tenDanhMuc'], 'Danh mục'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(_chuoi(item['moTa'], 'Chưa có mô tả')),
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'sua') _moFormDanhMuc(item);
                    if (value == 'xoa' && id != null) _xoaDanhMuc(id);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'sua', child: Text('Chỉnh sửa')),
                    PopupMenuItem(value: 'xoa', child: Text('Xóa danh mục')),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _trangMonAn() {
    return _khungTrang(
      tieuDe: 'Quản lý món ăn',
      moTa: 'Thêm món mới, cập nhật giá và trạng thái kinh doanh.',
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _dangLuu || _danhMuc.isEmpty
                ? null
                : () => _moFormMonAn(),
            icon: const Icon(Icons.add),
            label: const Text('Thêm món ăn'),
          ),
        ),
        if (_danhMuc.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Bạn cần tạo danh mục trước khi thêm món ăn.'),
          ),
        const SizedBox(height: 10),
        if (_monAn.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text('Cửa hàng chưa có món ăn nào.'),
            ),
          )
        else
          ..._monAn.map(_theMonAn),
      ],
    );
  }

  Widget _theMonAn(Map<String, dynamic> mon) {
    final id = _id(mon['maMonAn']);
    final dangBan = mon['trangThai'] == 'DANG_BAN';
    final anh = _chuoi(mon['hinhAnh']);
    final coAnh = _coUrlHopLe(anh);
    final soAnh = mon['danhSachAnh'] is List
        ? (mon['danhSachAnh'] as List).length
        : (coAnh ? 1 : 0);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(12),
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
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 82,
              height: 82,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: const Color(0xFFFFEFE8),
                    child: coAnh
                        ? Image.network(
                      anh,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.restaurant_rounded,
                        color: _mauCam,
                        size: 32,
                      ),
                    )
                        : const Icon(
                      Icons.restaurant_rounded,
                      color: _mauCam,
                      size: 32,
                    ),
                  ),
                  if (soAnh > 1)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_library_rounded,
                              size: 10,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '$soAnh',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _chuoi(mon['tenMonAn'], 'Món ăn'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _chuDam,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _chuoi(mon['tenDanhMuc'], 'Chưa phân loại'),
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      _gia(mon['gia']),
                      style: const TextStyle(
                        color: _mauCam,
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: dangBan
                            ? const Color(0xFFECFDF5)
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        dangBan ? 'Đang bán' : 'Ngừng bán',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: dangBan
                              ? const Color(0xFF059669)
                              : Colors.black54,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.black54),
            onSelected: (value) {
              if (value == 'sua') _moFormMonAn(mon);
              if (value == 'ngung' && id != null) _ngungBanMonAn(id);
              if (value == 'tuychon' && id != null) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ManHinhQuanLyTuyChonMon(
                      maMonAn: id,
                      tenMon: _chuoi(mon['tenMonAn']),
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'sua', child: Text('Chỉnh sửa món')),
              const PopupMenuItem(
                value: 'tuychon',
                child: Text('Khẩu phần và topping'),
              ),
              if (dangBan)
                const PopupMenuItem(value: 'ngung', child: Text('Ngừng bán')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trangDonHang() {
    final coDonChuanBi = _donHang.any((d) => d['trangThai'] == 'DANG_CHUAN_BI');
    final boLoc = <(String, String, Color)>[
      ('', 'Tất cả', const Color(0xFF4B5563)),
      ('CHO_XAC_NHAN', 'Chờ xác nhận', const Color(0xFFD97706)),
      if (coDonChuanBi)
        ('DANG_CHUAN_BI', 'Đang chuẩn bị', const Color(0xFF2563EB)),
      ('CHO_SHIPPER', 'Tìm shipper', const Color(0xFF4F46E5)),
      ('DANG_GIAO', 'Đang giao', const Color(0xFF7C3AED)),
      ('HOAN_THANH', 'Hoàn thành', const Color(0xFF059669)),
      ('DA_HUY', 'Đã hủy', const Color(0xFFDC2626)),
    ];

    final dsLoc = _locTrangThaiDon.isEmpty
        ? _donHang
        : _donHang.where((d) => d['trangThai'] == _locTrangThaiDon).toList();

    return _khungTrang(
      tieuDe: 'Quản lý đơn hàng',
      moTa: 'Theo dõi và xử lý đơn đặt hàng của cửa hàng.',
      children: [
        _theAmBaoDonMoi(),
        const SizedBox(height: 12),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: boLoc.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final (code, label, color) = boLoc[idx];
              final selected = _locTrangThaiDon == code;
              final count = code.isEmpty
                  ? _donHang.length
                  : _donHang.where((d) => d['trangThai'] == code).length;
              return ChoiceChip(
                selected: selected,
                showCheckmark: false,
                label: Text('$label ($count)'),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : color,
                ),
                selectedColor: color,
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: selected ? color : color.withValues(alpha: 0.28),
                ),
                onSelected: (_) => setState(() => _locTrangThaiDon = code),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (dsLoc.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 46,
                  color: Colors.black26,
                ),
                const SizedBox(height: 10),
                Text(
                  _locTrangThaiDon.isEmpty
                      ? 'Hiện chưa có đơn hàng nào.'
                      : 'Không có đơn hàng nào ở trạng thái này.',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          )
        else
          ...dsLoc.map(_theDonHang),
      ],
    );
  }

  Widget _theDonHang(Map<String, dynamic> don) {
    final id = _id(don['maDonHang']);
    final trangThai = _chuoi(don['trangThai'], 'KHONG_RO');
    final maHienThi =
    (don['maDonHienThi']?.toString().trim().isNotEmpty == true)
        ? don['maDonHienThi'].toString().trim()
        : 'Đơn #${id ?? ''}';
    final pttt = _chuoi(don['phuongThucThanhToan'], 'COD');

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: id == null ? null : () => _moChiTietDonHang(id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: trangThai == 'CHO_XAC_NHAN'
                ? _mauCam.withValues(alpha: 0.45)
                : Colors.black.withValues(alpha: 0.05),
            width: trangThai == 'CHO_XAC_NHAN' ? 1.4 : 1,
          ),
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
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1EC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.confirmation_number_outlined,
                        size: 14,
                        color: _mauCam,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        maHienThi,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: _mauCam,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                _nhanTrangThai(trangThai),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                AnhDaiDienChung(
                  url: don['anhDaiDienKhachHang'],
                  ten: _chuoi(
                    don['tenNguoiNhan'],
                    _chuoi(don['tenKhachHang'], 'K'),
                  ),
                  radius: 14,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _chuoi(
                      don['tenNguoiNhan'],
                      _chuoi(don['tenKhachHang'], 'Khách hàng'),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: _chuDam,
                    ),
                  ),
                ),
                Text(
                  _gia(don['tongThanhToan']),
                  style: const TextStyle(
                    color: _mauCam,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            if (_chuoi(don['tenShipper']).trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  AnhDaiDienChung(
                    url: don['anhDaiDienShipper'],
                    ten: _chuoi(don['tenShipper']),
                    radius: 11,
                    iconMacDinh: Icons.delivery_dining,
                    mauNen: const Color(0xFFECFDF5),
                    mauIcon: const Color(0xFF059669),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Shipper: ${_chuoi(don['tenShipper'])}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_chuoi(don['diaChiGiao']).isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: Colors.black45,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _chuoi(don['diaChiGiao']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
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
                    color: _nen,
                    borderRadius: BorderRadius.circular(8),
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
                if (trangThai == 'CHO_SHIPPER')
                  Builder(
                    builder: (_) {
                      final giay =
                      (don['giayConLaiTimShipper'] as num?)?.toInt();
                      final sapHet = giay != null && giay <= 300;
                      final mau = sapHet
                          ? Colors.red
                          : const Color(0xFFD97706);
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: mau.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.timer_outlined, size: 13, color: mau),
                            const SizedBox(width: 4),
                            Text(
                              _chuoiConLaiChoShipper(don),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: mau,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
            if (trangThai == 'DA_HUY') ...[
              Builder(
                builder: (_) {
                  final lyDo = _chuoi(don['lyDoHuy']).trim();
                  final hienThi = lyDo.isNotEmpty
                      ? lyDo
                      : (_chuoi(don['ghiChu']).contains('Quá 30 phút')
                      ? 'Tự động hủy: Quá 30 phút không có shipper nhận đơn'
                      : '');
                  if (hienThi.isEmpty) return const SizedBox.shrink();
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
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
                          color: Colors.red,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Lý do hủy: $hienThi',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFB91C1C),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nhanTrangThai(String trangThai) {
    final mau = switch (trangThai) {
      'CHO_XAC_NHAN' => Colors.orange,
      'DANG_CHUAN_BI' => Colors.blue,
      'CHO_SHIPPER' => Colors.indigo,
      'DANG_GIAO' => Colors.deepPurple,
      'HOAN_THANH' => Colors.green,
      'DA_HUY' => Colors.red,
      _ => Colors.grey,
    };

    final ten = switch (trangThai) {
      'CHO_XAC_NHAN' => 'Chờ xác nhận',
      'DANG_CHUAN_BI' => 'Đang chuẩn bị',
      'CHO_SHIPPER' => 'Chờ shipper',
      'DANG_GIAO' => 'Đang giao',
      'HOAN_THANH' => 'Hoàn thành',
      'DA_HUY' => 'Đã hủy',
      _ => trangThai,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: mau.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        ten,
        style: TextStyle(color: mau, fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  Future<void> _moFormCuaHang(Map<String, dynamic> cuaHang) async {
    final id = _id(cuaHang['maCuaHang']);
    if (id == null) return;

    final cuaHangVoiAnhChung = {
      ...cuaHang,
      'hinhAnh': _anhDaiDienChuQuan,
    };

    final duLieu = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _ManHinhCapNhatCuaHang(cuaHang: cuaHangVoiAnhChung),
      ),
    );

    if (!mounted || duLieu == null) return;

    final bytesAnh = duLieu.remove('__anhBytes');
    final tenFileAnh = duLieu.remove('__tenFileAnh')?.toString();

    await _thucHien(() async {
      if (bytesAnh is Uint8List && tenFileAnh != null) {
        final urlAnh = await _api.uploadAnhCuaHang(id, bytesAnh, tenFileAnh);
        duLieu['hinhAnh'] = urlAnh;
      }
      await _api.capNhatCuaHang(id, duLieu);
      final anhMoi = duLieu['hinhAnh']?.toString().trim() ?? '';
      if (mounted) {
        setState(() {
          _hoSo = {..._hoSo, 'anhDaiDien': anhMoi};
          if (_cuaHang != null) {
            _cuaHang = {..._cuaHang!, 'hinhAnh': anhMoi};
          }
        });
      }
    }, thanhCong: 'Đã cập nhật thông tin, địa chỉ & ảnh đại diện.');
  }

  Widget _oNhap(
      String giaTriBanDau,
      String nhan,
      ValueChanged<String> khiThayDoi, {
        int maxLines = 1,
        TextInputType? keyboardType,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: giaTriBanDau,
        onChanged: khiThayDoi,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: nhan,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }

  Future<void> _moFormDanhMuc([Map<String, dynamic>? danhMuc]) async {
    var ten = _chuoi(danhMuc?['tenDanhMuc']);
    var moTa = _chuoi(danhMuc?['moTa']);

    final duLieu = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(danhMuc == null ? 'Thêm danh mục' : 'Sửa danh mục'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _oNhap(ten, 'Tên danh mục *', (v) => ten = v),
            _oNhap(moTa, 'Mô tả', (v) => moTa = v),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (ten.trim().isEmpty) {
                _thongBao('Vui lòng nhập tên danh mục.');
                return;
              }
              Navigator.pop(dialogContext, {
                'tenDanhMuc': ten.trim(),
                'moTa': moTa.trim().isEmpty ? null : moTa.trim(),
              });
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );

    if (!mounted || duLieu == null) return;

    final id = _id(danhMuc?['maDanhMuc']);
    await _thucHien(
          () async {
        if (id == null) {
          final maCuaHang = _maCuaHang;
          if (maCuaHang == null) {
            throw const ChuCuaHangApiException('Chưa chọn cửa hàng.');
          }
          await _api.themDanhMuc(maCuaHang, duLieu);
        } else {
          await _api.capNhatDanhMuc(id, duLieu);
        }
      },
      thanhCong: danhMuc == null
          ? 'Đã thêm danh mục.'
          : 'Đã cập nhật danh mục.',
    );
  }

  Future<void> _xoaDanhMuc(int id) async {
    final dongY = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa danh mục?'),
        content: const Text(
          'Bạn có chắc muốn xóa danh mục này? Nếu danh mục còn món ăn, Backend sẽ từ chối thao tác để bảo vệ dữ liệu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Không'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (!mounted || dongY != true) return;

    await _thucHien(() => _api.xoaDanhMuc(id), thanhCong: 'Đã xóa danh mục.');
  }

  Future<void> _moFormMonAn([Map<String, dynamic>? monAn]) async {
    if (_danhMuc.isEmpty) {
      _thongBao('Bạn cần tạo danh mục trước.');
      return;
    }

    const toiDaAnh = 5;
    var ten = _chuoi(monAn?['tenMonAn']);
    var moTa = _chuoi(monAn?['moTa']);
    var gia = _chuoi(monAn?['gia']);

    final dsAnhTam = <_AnhMonTam>[];
    final rawDsAnh = monAn?['danhSachAnh'];
    if (rawDsAnh is List) {
      for (final item in rawDsAnh) {
        final url = item is Map
            ? _chuoi(item['duongDanAnh']).trim()
            : item.toString().trim();
        if (url.isNotEmpty && dsAnhTam.length < toiDaAnh) {
          dsAnhTam.add(_AnhMonTam.tuUrl(url));
        }
      }
    }
    final hinhAnhCu = _chuoi(monAn?['hinhAnh']).trim();
    if (dsAnhTam.isEmpty && hinhAnhCu.isNotEmpty) {
      dsAnhTam.add(_AnhMonTam.tuUrl(hinhAnhCu));
    }

    int? maDanhMuc =
        _id(monAn?['maDanhMuc']) ?? _id(_danhMuc.first['maDanhMuc']);
    String trangThai = _chuoi(monAn?['trangThai'], 'DANG_BAN');

    Future<void> chonThemAnh(StateSetter setDialogState) async {
      final conLai = toiDaAnh - dsAnhTam.length;
      if (conLai <= 0) {
        _thongBao('Mỗi món ăn chỉ được tối đa $toiDaAnh ảnh.');
        return;
      }

      try {
        final picker = ImagePicker();
        final List<XFile> picked;
        if (conLai == 1) {
          final f = await picker.pickImage(source: ImageSource.gallery);
          picked = f == null ? [] : [f];
        } else {
          picked = await picker.pickMultiImage(limit: conLai);
        }
        if (picked.isEmpty) return;

        const duoiHopLe = {'jpg', 'jpeg', 'png', 'webp'};
        var biBoQua = 0;

        for (final xfile in picked) {
          if (dsAnhTam.length >= toiDaAnh) break;
          final tenGoc = xfile.name.trim().isNotEmpty
              ? xfile.name.trim()
              : xfile.path.split(RegExp(r'[/\\]')).last;
          var duoi = tenGoc.contains('.')
              ? tenGoc.split('.').last.toLowerCase()
              : '';
          var tenFile = tenGoc;
          if (duoi.isEmpty) {
            final mime = (xfile.mimeType ?? '').toLowerCase();
            if (mime.contains('png')) {
              duoi = 'png';
              tenFile = '$tenGoc.png';
            } else if (mime.contains('webp')) {
              duoi = 'webp';
              tenFile = '$tenGoc.webp';
            } else {
              duoi = 'jpg';
              tenFile = '$tenGoc.jpg';
            }
          }
          if (!duoiHopLe.contains(duoi)) {
            biBoQua++;
            continue;
          }
          final bytes = await xfile.readAsBytes();
          if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
            biBoQua++;
            continue;
          }
          dsAnhTam.add(_AnhMonTam.tuFile(bytes: bytes, tenFile: tenFile));
        }

        setDialogState(() {});
        if (biBoQua > 0) {
          _thongBao(
            'Đã bỏ qua $biBoQua ảnh không hợp lệ (chỉ JPG/PNG/WEBP ≤ 5 MB).',
          );
        }
      } catch (e) {
        _thongBao('Không thể chọn ảnh: $e');
      }
    }

    final duLieu = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(monAn == null ? 'Thêm món ăn' : 'Cập nhật món ăn'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: maDanhMuc,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Danh mục *',
                      border: OutlineInputBorder(),
                    ),
                    items: _danhMuc
                        .map((item) {
                      final id = _id(item['maDanhMuc']);
                      return DropdownMenuItem<int>(
                        value: id,
                        child: Text(
                          _chuoi(item['tenDanhMuc']),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    })
                        .where((item) => item.value != null)
                        .toList(),
                    onChanged: (value) {
                      setDialogState(() => maDanhMuc = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  _oNhap(ten, 'Tên món ăn *', (v) => ten = v),
                  _oNhap(moTa, 'Mô tả', (v) => moTa = v, maxLines: 3),
                  _oNhap(
                    gia,
                    'Giá bán (VNĐ) *',
                        (v) => gia = v,
                    keyboardType: TextInputType.number,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Ảnh món ăn (${dsAnhTam.length}/$toiDaAnh)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextButton.icon(
                        onPressed: dsAnhTam.length >= toiDaAnh
                            ? null
                            : () => chonThemAnh(setDialogState),
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 18,
                        ),
                        label: const Text('Thêm ảnh'),
                      ),
                    ],
                  ),
                  if (dsAnhTam.isEmpty)
                    InkWell(
                      onTap: () => chonThemAnh(setDialogState),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        height: 112,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE8DE),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFFD2C1)),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              color: _mauCam,
                              size: 36,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Chạm để chọn tối đa 5 ảnh món ăn',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 108,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: dsAnhTam.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final item = dsAnhTam[idx];
                          final laAnhChinh = idx == 0;
                          return GestureDetector(
                            onTap: laAnhChinh
                                ? null
                                : () {
                              setDialogState(() {
                                final chon = dsAnhTam.removeAt(idx);
                                dsAnhTam.insert(0, chon);
                              });
                            },
                            child: Stack(
                              children: [
                                Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: laAnhChinh
                                          ? _mauCam
                                          : const Color(0xFFFFD2C1),
                                      width: laAnhChinh ? 2.2 : 1,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: item.laFileMoi
                                      ? Image.memory(
                                    item.bytes!,
                                    fit: BoxFit.cover,
                                  )
                                      : Image.network(
                                    item.url!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                    const Center(
                                      child: Icon(
                                        Icons.restaurant,
                                        color: _mauCam,
                                      ),
                                    ),
                                  ),
                                ),
                                if (laAnhChinh)
                                  Positioned(
                                    left: 4,
                                    bottom: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _mauCam,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Ảnh chính',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: InkWell(
                                    onTap: () {
                                      setDialogState(
                                            () => dsAnhTam.removeAt(idx),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chạm vào ảnh phụ để đặt làm Ảnh chính. Tối đa 5 ảnh (JPG/PNG/WEBP ≤ 5 MB).',
                    style: TextStyle(fontSize: 11.5, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: trangThai,
                    decoration: const InputDecoration(
                      labelText: 'Trạng thái',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'DANG_BAN',
                        child: Text('Đang bán'),
                      ),
                      DropdownMenuItem(
                        value: 'NGUNG_BAN',
                        child: Text('Ngừng bán'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => trangThai = value);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final giaTri = num.tryParse(gia.trim());
                if (maDanhMuc == null ||
                    ten.trim().isEmpty ||
                    giaTri == null ||
                    giaTri <= 0) {
                  _thongBao('Vui lòng kiểm tra danh mục, tên món và giá bán.');
                  return;
                }
                Navigator.pop(dialogContext, {
                  'maDanhMuc': maDanhMuc,
                  'tenMonAn': ten.trim(),
                  'moTa': moTa.trim().isEmpty ? null : moTa.trim(),
                  'gia': giaTri,
                  'trangThai': trangThai,
                  '__dsAnhTam': List<_AnhMonTam>.from(dsAnhTam),
                });
              },
              child: const Text('Lưu món ăn'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || duLieu == null) return;

    final id = _id(monAn?['maMonAn']);
    final dsTam = (duLieu.remove('__dsAnhTam') as List<_AnhMonTam>?) ?? [];

    await _thucHien(() async {
      final maCuaHang = _maCuaHang;
      if (maCuaHang == null) {
        throw const ChuCuaHangApiException('Chưa chọn cửa hàng.');
      }

      final fileMoi = dsTam
          .where((e) => e.laFileMoi)
          .map((e) => (bytes: e.bytes!, tenFile: e.tenFile!))
          .toList();

      final urlMoi = fileMoi.isEmpty
          ? <String>[]
          : await _api.uploadNhieuAnhMonAn(maCuaHang, fileMoi);

      var chiSoMoi = 0;
      final dsUrlCuoi = <String>[];
      for (final item in dsTam) {
        if (item.laFileMoi) {
          if (chiSoMoi < urlMoi.length) {
            dsUrlCuoi.add(urlMoi[chiSoMoi++]);
          }
        } else if (item.url != null && item.url!.trim().isNotEmpty) {
          dsUrlCuoi.add(item.url!.trim());
        }
      }

      duLieu['hinhAnh'] = dsUrlCuoi.isEmpty ? null : dsUrlCuoi.first;
      duLieu['danhSachAnh'] = dsUrlCuoi;

      if (id == null) {
        await _api.themMonAn(maCuaHang, duLieu);
      } else {
        await _api.capNhatMonAn(id, duLieu);
      }
    }, thanhCong: monAn == null ? 'Đã thêm món ăn.' : 'Đã cập nhật món ăn.');
  }

  Future<void> _ngungBanMonAn(int id) async {
    final dongY = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ngừng bán món ăn?'),
        content: const Text(
          'Món ăn sẽ được chuyển sang trạng thái NGUNG_BAN. Dữ liệu các đơn hàng cũ vẫn được giữ nguyên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ngừng bán'),
          ),
        ],
      ),
    );

    if (!mounted || dongY != true) return;

    await _thucHien(
          () => _api.ngungBanMonAn(id),
      thanhCong: 'Đã ngừng bán món ăn.',
    );
  }

  Future<void> _moChiTietDonHang(int id) async {
    try {
      final don = await _api.chiTietDonHang(id);
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final chiTiet = don['chiTiet'] is List
              ? (don['chiTiet'] as List)
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
              : <Map<String, dynamic>>[];

          final trangThai = _chuoi(don['trangThai']);

          return AlertDialog(
            title: Text(
              (don['maDonHienThi']?.toString().trim().isNotEmpty == true)
                  ? 'Đơn ${don['maDonHienThi']}'
                  : 'Chi tiết đơn #$id',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        AnhDaiDienChung(
                          url: don['anhDaiDienKhachHang'],
                          ten: _chuoi(don['tenKhachHang']),
                          radius: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Khách hàng: ${_chuoi(don['tenKhachHang'])}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text('Người nhận: ${_chuoi(don['tenNguoiNhan'])}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_chuoi(don['tenShipper']).trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          AnhDaiDienChung(
                            url: don['anhDaiDienShipper'],
                            ten: _chuoi(don['tenShipper']),
                            radius: 16,
                            iconMacDinh: Icons.delivery_dining,
                            mauNen: const Color(0xFFECFDF5),
                            mauIcon: const Color(0xFF059669),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Shipper: ${_chuoi(don['tenShipper'])}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text('Số điện thoại: ${_chuoi(don['soDienThoaiNhan'])}'),
                    Text('Địa chỉ: ${_chuoi(don['diaChiGiao'])}'),
                    const SizedBox(height: 8),
                    _nhanTrangThai(trangThai),
                    if (trangThai == 'DA_HUY' &&
                        _chuoi(don['lyDoHuy']).trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.cancel_outlined,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Lý do hủy: ${_chuoi(don['lyDoHuy']).trim()}',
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
                    ],
                    if (trangThai == 'CHO_SHIPPER') ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 18,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _chuoiConLaiChoShipper(don),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Divider(height: 22),
                    const Text(
                      'Món đã đặt',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    ...chiTiet.map((item) {
                      final soLuong = _chuoi(item['soLuong'], '1');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_chuoi(item['tenMonAn'], 'Món ăn')} x$soLuong\n${moTaTuyChon(item)}',
                              ),
                            ),
                            Text(_gia(item['thanhTien'])),
                          ],
                        ),
                      );
                    }),
                    const Divider(height: 22),
                    _dongTien('Tiền món', don['tongTienMon']),
                    _dongTien('Phí giao hàng', don['phiGiaoHang']),
                    _dongTien(
                      'Giảm giá ${don['maCode'] ?? ''}',
                      -(don['tienGiamGia'] as num? ?? 0),
                    ),
                    _dongTien(
                      'Tổng thanh toán',
                      don['tongThanhToan'],
                      inDam: true,
                    ),
                    const SizedBox(height: 6),
                    Text('Ghi chú: ${_chuoi(don['ghiChu'], 'Không có')}'),
                  ],
                ),
              ),
            ),
            actions: [
              if (_maCuaHang != null && _id(don['maKhachHang']) != null)
                TextButton.icon(
                  onPressed: () {
                    final maKhach = _id(don['maKhachHang'])!;
                    final tenKhach = _chuoi(don['tenKhachHang'], 'Khách hàng');
                    Navigator.pop(dialogContext);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManHinhPhongChat(
                          maCuaHang: _maCuaHang!,
                          tieuDe: '$tenKhach (Khách hàng)',
                          maDoiTac: maKhach,
                          maDonHang: id,
                          laChuQuan: true,
                          anhDoiTac: don['anhDaiDienKhachHang']?.toString(),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Nhắn khách'),
                ),
              if (_maCuaHang != null && _id(don['maShipper']) != null)
                TextButton.icon(
                  onPressed: () {
                    final maShipper = _id(don['maShipper'])!;
                    final tenShipper = _chuoi(don['tenShipper'], 'Shipper');
                    Navigator.pop(dialogContext);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ManHinhPhongChat(
                          maCuaHang: _maCuaHang!,
                          tieuDe: '$tenShipper (Shipper)',
                          maDoiTac: maShipper,
                          maDonHang: id,
                          laChuQuan: true,
                          anhDoiTac: don['anhDaiDienShipper']?.toString(),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.delivery_dining_outlined, size: 18),
                  label: const Text('Nhắn shipper'),
                ),
              if (trangThai == 'CHO_XAC_NHAN' || trangThai == 'DANG_CHUAN_BI')
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () {
                    final maHienThi =
                    (don['maDonHienThi']?.toString().trim().isNotEmpty == true)
                        ? don['maDonHienThi'].toString().trim()
                        : '#$id';
                    Navigator.pop(dialogContext);
                    _huyDonCuaHang(id, maHienThi: maHienThi);
                  },
                  child: const Text('Hủy đơn'),
                ),
              if (trangThai == 'CHO_XAC_NHAN')
                FilledButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _xuLyDonHang(
                      id,
                      _api.xacNhanDonHang,
                      'Đã xác nhận đơn và bắt đầu tìm shipper. Tự động hủy nếu sau 30 phút không có shipper nhận.',
                    );
                  },
                  child: const Text('Xác nhận & Tìm shipper'),
                ),
              if (trangThai == 'DANG_CHUAN_BI')
                FilledButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _xuLyDonHang(
                      id,
                      _api.sanSangGiao,
                      'Đơn đã sẵn sàng giao. Tự động hủy nếu sau 30 phút không có shipper nhận.',
                    );
                  },
                  child: const Text('Sẵn sàng giao'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Đóng'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      _thongBao(e.toString());
    }
  }

  Widget _dongTien(String nhan, dynamic giaTri, {bool inDam = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              nhan,
              style: TextStyle(
                fontWeight: inDam ? FontWeight.w900 : FontWeight.normal,
              ),
            ),
          ),
          Text(
            _gia(giaTri),
            style: TextStyle(
              color: inDam ? _mauCam : null,
              fontWeight: inDam ? FontWeight.w900 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _huyDonCuaHang(int id, {String? maHienThi}) async {
    final nhanDon = (maHienThi != null && maHienThi.trim().isNotEmpty)
        ? maHienThi.trim()
        : '#$id';
    final lyDo = await moHopThoaiChonLyDoHuy(
      context,
      tieuDe: 'Hủy đơn $nhanDon',
      moTa: 'Khách hàng và quản trị viên sẽ thấy lý do hủy đơn này.',
      goiYLyDo: const [
        'Hết món hoặc hết nguyên liệu',
        'Quán đang quá tải đơn hàng',
        'Khách hàng liên hệ yêu cầu hủy',
        'Quán sắp đóng cửa / tạm nghỉ đột xuất',
        'Không liên hệ được với khách hàng',
      ],
      nhanNutXacNhan: 'Xác nhận hủy đơn',
    );
    if (lyDo == null || !mounted) return;
    await _thucHien(
          () => _api.huyDonHang(id, lyDo: lyDo),
      thanhCong: 'Đã hủy đơn hàng ($lyDo).',
    );
  }

  Future<void> _xuLyDonHang(
      int id,
      Future<void> Function(int) thaoTac,
      String thongBaoThanhCong,
      ) async {
    await _thucHien(() => thaoTac(id), thanhCong: thongBaoThanhCong);
  }
}

// =============================================================================
// MÀN HÌNH CẬP NHẬT THÔNG TIN & ĐỊA CHỈ CỬA HÀNG (ĐỒNG BỘ GPS & TỈNH/XÃ)
// =============================================================================

class _ManHinhCapNhatCuaHang extends StatefulWidget {
  final Map<String, dynamic> cuaHang;

  const _ManHinhCapNhatCuaHang({required this.cuaHang});

  @override
  State<_ManHinhCapNhatCuaHang> createState() => _ManHinhCapNhatCuaHangState();
}

class _ManHinhCapNhatCuaHangState extends State<_ManHinhCapNhatCuaHang> {
  static const _mauCam = Color(0xFFFF5A2C);
  static const _mauCamNhat = Color(0xFFFFF1EC);
  static const _mauNen = Color(0xFFF6F6F8);

  final _formKey = GlobalKey<FormState>();
  final _hanhChinhService = DiaChiHanhChinhService();

  late final TextEditingController _tenCtrl;
  late final TextEditingController _sdtCtrl;
  late final TextEditingController _moTaCtrl;
  late final TextEditingController _soNhaDuongCtrl;
  late final TextEditingController _gioMoCtrl;
  late final TextEditingController _gioDongCtrl;

  String _hinhAnhHienTai = '';
  Uint8List? _anhBytesDaChon;
  String? _tenFileAnhDaChon;

  List<TinhThanh> _dsTinh = [];
  bool _dangTaiTinh = true;
  bool _dangLayGps = false;
  bool _dangLuu = false;
  bool _dungViTriGps = false;

  TinhThanh? _tinhDaChon;
  String? _tenTinhHienThi;
  String? _xaDaChon;
  String _duongTuGps = '';
  String _diaChiDayDuGps = '';
  double? _viDo;
  double? _kinhDo;

  @override
  void initState() {
    super.initState();
    final c = widget.cuaHang;
    _tenCtrl = TextEditingController(text: c['tenCuaHang']?.toString() ?? '');
    _sdtCtrl = TextEditingController(text: c['soDienThoai']?.toString() ?? '');
    _moTaCtrl = TextEditingController(text: c['moTa']?.toString() ?? '');
    _soNhaDuongCtrl = TextEditingController(
      text: c['diaChi']?.toString() ?? '',
    );
    _gioMoCtrl = TextEditingController(text: c['gioMoCua']?.toString() ?? '');
    _gioDongCtrl = TextEditingController(
      text: c['gioDongCua']?.toString() ?? '',
    );
    _hinhAnhHienTai = c['hinhAnh']?.toString().trim() ?? '';
    _viDo = (c['viDo'] as num?)?.toDouble();
    _kinhDo = (c['kinhDo'] as num?)?.toDouble();

    _taiDanhSachTinh();
  }

  @override
  void dispose() {
    _tenCtrl.dispose();
    _sdtCtrl.dispose();
    _moTaCtrl.dispose();
    _soNhaDuongCtrl.dispose();
    _gioMoCtrl.dispose();
    _gioDongCtrl.dispose();
    super.dispose();
  }

  bool _coUrlHopLe(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  }

  Future<void> _taiDanhSachTinh() async {
    final ds = await _hanhChinhService.layDanhSachTinhThanh();
    if (!mounted) return;
    setState(() {
      _dsTinh = ds;
      _dangTaiTinh = false;
    });
  }

  Future<void> _chonAnhCuaHang() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;

      final duoiFile = (file.extension ?? '').toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(duoiFile)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Chỉ chấp nhận ảnh JPG, JPEG, PNG hoặc WEBP.'),
            ),
          );
        }
        return;
      }

      final kichThuoc = await file.length();
      if (kichThuoc == null || kichThuoc <= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không đọc được dữ liệu ảnh đã chọn.')),
          );
        }
        return;
      }
      if (kichThuoc > 5 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ảnh không được vượt quá 5 MB.')),
          );
        }
        return;
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không đọc được dữ liệu ảnh đã chọn.')),
          );
        }
        return;
      }

      if (mounted) {
        setState(() {
          _anhBytesDaChon = bytes;
          _tenFileAnhDaChon = file.name;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không thể chọn ảnh: $e')));
      }
    }
  }

  Future<void> _chonGio(TextEditingController ctrl) async {
    FocusManager.instance.primaryFocus?.unfocus();
    TimeOfDay initial = const TimeOfDay(hour: 8, minute: 0);
    final parts = ctrl.text.trim().split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        initial = TimeOfDay(hour: h, minute: m);
      }
    }
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() {
        ctrl.text = '$hh:$mm:00';
      });
    }
  }

  String _ghepDiaChi() {
    if (_dungViTriGps) {
      final phan = <String>[];
      final boSung = _soNhaDuongCtrl.text.trim();
      if (boSung.isNotEmpty) {
        phan.add(boSung);
      } else if (_duongTuGps.isNotEmpty) {
        phan.add(_duongTuGps);
      }
      if (_xaDaChon != null && _xaDaChon!.trim().isNotEmpty) {
        phan.add(_xaDaChon!.trim());
      }
      if (_tenTinhHienThi != null && _tenTinhHienThi!.trim().isNotEmpty) {
        phan.add(_tenTinhHienThi!.trim());
      }
      if (phan.isEmpty && _diaChiDayDuGps.isNotEmpty) {
        return _diaChiDayDuGps;
      }
      return phan.join(', ');
    }

    final phan = <String>[];
    final duong = _soNhaDuongCtrl.text.trim();
    if (duong.isNotEmpty) {
      phan.add(duong);
    }
    if (_xaDaChon != null && _xaDaChon!.trim().isNotEmpty) {
      final xa = _xaDaChon!.trim();
      if (!DiaChiHanhChinhService.boDau(duong).contains(
        DiaChiHanhChinhService.boDau(xa),
      )) {
        phan.add(xa);
      }
    }
    if (_tenTinhHienThi != null && _tenTinhHienThi!.trim().isNotEmpty) {
      final tinh = _tenTinhHienThi!.trim();
      if (!DiaChiHanhChinhService.boDau(duong).contains(
        DiaChiHanhChinhService.boDau(tinh),
      )) {
        phan.add(tinh);
      }
    }
    return phan.join(', ');
  }

  TinhThanh? _khopTinh(String tenCanTim) {
    if (tenCanTim.trim().isEmpty || _dsTinh.isEmpty) return null;
    final key = DiaChiHanhChinhService.boDau(tenCanTim)
        .replaceAll('thanh pho ', '')
        .replaceAll('tinh ', '')
        .trim();
    for (final t in _dsTinh) {
      final tKey = DiaChiHanhChinhService.boDau(t.ten)
          .replaceAll('thanh pho ', '')
          .replaceAll('tinh ', '')
          .trim();
      if (tKey == key || tKey.contains(key) || key.contains(tKey)) {
        return t;
      }
    }
    return null;
  }

  String? _khopXa(TinhThanh tinh, String xaCanTim) {
    if (xaCanTim.trim().isEmpty) return null;
    final key = DiaChiHanhChinhService.boDau(xaCanTim)
        .replaceAll('phuong ', '')
        .replaceAll('xa ', '')
        .replaceAll('thi tran ', '')
        .trim();
    for (final x in tinh.xaPhuong) {
      final xKey = DiaChiHanhChinhService.boDau(x)
          .replaceAll('phuong ', '')
          .replaceAll('xa ', '')
          .replaceAll('thi tran ', '')
          .trim();
      if (xKey == key || xKey.contains(key) || key.contains(xKey)) {
        return x;
      }
    }
    return null;
  }

  Future<void> _chuyenCheDo(bool dungGps) async {
    if (_dungViTriGps == dungGps) {
      if (dungGps && _viDo == null) {
        await _dungViTriHienTai();
      }
      return;
    }
    setState(() {
      _dungViTriGps = dungGps;
      if (!dungGps) {
        _viDo = null;
        _kinhDo = null;
      }
    });
    if (dungGps) {
      await _dungViTriHienTai();
    }
  }

  Future<void> _dungViTriHienTai() async {
    if (_dangLayGps) return;
    setState(() => _dangLayGps = true);
    try {
      final kq = await _hanhChinhService.layViTriHienTai();
      if (!mounted) return;
      final tinhKhop = _khopTinh(kq.tinhThanh);
      final xaKhop = tinhKhop != null ? _khopXa(tinhKhop, kq.xaPhuong) : null;

      setState(() {
        _viDo = kq.viDo;
        _kinhDo = kq.kinhDo;
        _duongTuGps = kq.soNhaDuong;
        _diaChiDayDuGps = kq.diaChiDayDu;

        if (tinhKhop != null) {
          _tinhDaChon = tinhKhop;
          _tenTinhHienThi = tinhKhop.ten;
        } else if (kq.tinhThanh.isNotEmpty) {
          _tinhDaChon = null;
          _tenTinhHienThi = kq.tinhThanh;
        } else {
          _tinhDaChon = null;
          _tenTinhHienThi = null;
        }

        if (xaKhop != null) {
          _xaDaChon = xaKhop;
        } else if (kq.xaPhuong.isNotEmpty) {
          _xaDaChon = kq.xaPhuong;
        } else {
          _xaDaChon = tinhKhop != null ? '(Chưa rõ xã - chạm để chọn)' : null;
        }

        _soNhaDuongCtrl.text = kq.soNhaDuong;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã định vị GPS và tự động điền Tỉnh/Xã thành công.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _dangLayGps = false);
    }
  }

  Future<void> _chonTinhThanh() async {
    if (_dangTaiTinh) return;
    final chon = await _moBangTimKiem<TinhThanh>(
      tieuDe: 'Chọn Tỉnh / Thành phố',
      danhSach: _dsTinh,
      layTen: (t) => t.ten,
      dangChon: _tenTinhHienThi,
    );
    if (chon != null && mounted) {
      setState(() {
        if (_tinhDaChon?.ma != chon.ma) {
          _xaDaChon = null;
          _viDo = null;
          _kinhDo = null;
        }
        _tinhDaChon = chon;
        _tenTinhHienThi = chon.ten;
      });
    }
  }

  Future<void> _chonXaPhuong() async {
    if (_tinhDaChon == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn Tỉnh / Thành phố trước.')),
      );
      return;
    }
    final chon = await _moBangTimKiem<String>(
      tieuDe: 'Chọn Xã / Phường (${_tinhDaChon!.ten})',
      danhSach: _tinhDaChon!.xaPhuong,
      layTen: (x) => x,
      dangChon: _xaDaChon,
    );
    if (chon != null && mounted) {
      setState(() {
        _xaDaChon = chon;
        _viDo = null;
        _kinhDo = null;
      });
    }
  }

  Future<T?> _moBangTimKiem<T>({
    required String tieuDe,
    required List<T> danhSach,
    required String Function(T) layTen,
    String? dangChon,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _BangTimKiemDiaChiQuanSheet<T>(
        tieuDe: tieuDe,
        danhSach: danhSach,
        layTen: layTen,
        dangChon: dangChon,
      ),
    );
  }

  Future<void> _luu() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_dungViTriGps && (_viDo == null || _kinhDo == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa lấy được tọa độ GPS. Hãy bấm "Lấy lại" hoặc chuyển sang chọn Tỉnh / Xã.',
          ),
        ),
      );
      return;
    }

    final diaChiDayDu = _ghepDiaChi();
    if (diaChiDayDu.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng định vị GPS hoặc chọn Tỉnh/Xã và nhập địa chỉ quán (tối thiểu 5 ký tự).',
          ),
        ),
      );
      return;
    }
    if (diaChiDayDu.length > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Địa chỉ tối đa 300 ký tự.')),
      );
      return;
    }

    setState(() => _dangLuu = true);
    var lat = _viDo;
    var lon = _kinhDo;
    try {
      if (lat == null || lon == null) {
        final toaDo = await _hanhChinhService.timToaDoTheoDiaChi(
          diaChiDayDu,
          xaPhuong: _xaDaChon,
          tinhThanh: _tenTinhHienThi,
        );
        lat = toaDo?.viDo;
        lon = toaDo?.kinhDo;
      }
    } finally {
      if (mounted) setState(() => _dangLuu = false);
    }
    if (!mounted) return;

    Navigator.pop(context, {
      'tenCuaHang': _tenCtrl.text.trim(),
      'diaChi': diaChiDayDu,
      'moTa': _moTaCtrl.text.trim().isEmpty ? null : _moTaCtrl.text.trim(),
      'soDienThoai': _sdtCtrl.text.trim().isEmpty ? null : _sdtCtrl.text.trim(),
      'hinhAnh': _hinhAnhHienTai.isEmpty ? null : _hinhAnhHienTai,
      '__anhBytes': _anhBytesDaChon,
      '__tenFileAnh': _tenFileAnhDaChon,
      'viDo': lat == null ? null : double.parse(lat.toStringAsFixed(6)),
      'kinhDo': lon == null ? null : double.parse(lon.toStringAsFixed(6)),
      'gioMoCua': _gioMoCtrl.text.trim().isEmpty ? null : _gioMoCtrl.text.trim(),
      'gioDongCua': _gioDongCtrl.text.trim().isEmpty
          ? null
          : _gioDongCtrl.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final xemTruoc = _ghepDiaChi();

    return Scaffold(
      backgroundColor: _mauNen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF221E1D),
        elevation: 0,
        title: const Text(
          'Cập nhật cửa hàng',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            // Ảnh cửa hàng
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ảnh đại diện chủ quán & cửa hàng',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Ảnh này được đồng bộ chung cho tài khoản chủ quán và cửa hàng.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    height: 165,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE8DE),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFFD2C1)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _anhBytesDaChon != null
                        ? Image.memory(_anhBytesDaChon!, fit: BoxFit.cover)
                        : _coUrlHopLe(_hinhAnhHienTai)
                        ? Image.network(
                      _hinhAnhHienTai,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.storefront_rounded,
                          color: _mauCam,
                          size: 46,
                        ),
                      ),
                    )
                        : const Center(
                      child: Icon(
                        Icons.add_photo_alternate_outlined,
                        color: _mauCam,
                        size: 46,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _dangLuu ? null : _chonAnhCuaHang,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(
                            _anhBytesDaChon == null && _hinhAnhHienTai.isEmpty
                                ? 'Chọn ảnh đại diện'
                                : 'Đổi ảnh đại diện',
                          ),
                        ),
                      ),
                      if (_anhBytesDaChon != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Bỏ ảnh mới chọn',
                          onPressed: () {
                            setState(() {
                              _anhBytesDaChon = null;
                              _tenFileAnhDaChon = null;
                            });
                          },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    _tenFileAnhDaChon ??
                        'Giữ nguyên ảnh hiện tại hoặc chọn ảnh mới (JPG, PNG, WEBP tối đa 5 MB).',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Thông tin cửa hàng
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thông tin cửa hàng',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tenCtrl,
                    maxLength: 150,
                    decoration: InputDecoration(
                      labelText: 'Tên cửa hàng *',
                      prefixIcon: const Icon(Icons.storefront_outlined),
                      filled: true,
                      fillColor: _mauNen,
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    validator: (v) => (v?.trim().length ?? 0) < 2
                        ? 'Tên cửa hàng phải có ít nhất 2 ký tự'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _sdtCtrl,
                    maxLength: 15,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Số điện thoại quán',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      filled: true,
                      fillColor: _mauNen,
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _moTaCtrl,
                    maxLines: 3,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: 'Mô tả cửa hàng',
                      prefixIcon: const Icon(Icons.notes_outlined),
                      filled: true,
                      fillColor: _mauNen,
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _gioMoCtrl,
                          readOnly: true,
                          onTap: () => _chonGio(_gioMoCtrl),
                          decoration: InputDecoration(
                            labelText: 'Giờ mở cửa',
                            hintText: '08:00:00',
                            prefixIcon: const Icon(Icons.schedule_outlined),
                            filled: true,
                            fillColor: _mauNen,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _gioDongCtrl,
                          readOnly: true,
                          onTap: () => _chonGio(_gioDongCtrl),
                          decoration: InputDecoration(
                            labelText: 'Giờ đóng cửa',
                            hintText: '22:00:00',
                            prefixIcon: const Icon(Icons.access_time_filled_outlined),
                            filled: true,
                            fillColor: _mauNen,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Địa chỉ cửa hàng (y hệt phần chỉnh sửa địa chỉ của khách hàng)
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Địa chỉ cửa hàng',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Tọa độ cửa hàng dùng để tính phí ship và phạm vi giao 10 km.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: _mauNen,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _nutCheDo(
                            dangChon: _dungViTriGps,
                            icon: Icons.my_location,
                            nhan: 'Vị trí hiện tại',
                            onTap: _dangLayGps || _dangLuu
                                ? null
                                : () => _chuyenCheDo(true),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _nutCheDo(
                            dangChon: !_dungViTriGps,
                            icon: Icons.edit_location_alt_outlined,
                            nhan: 'Chọn Tỉnh / Xã',
                            onTap: _dangLayGps || _dangLuu
                                ? null
                                : () => _chuyenCheDo(false),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_dungViTriGps) ...[
                    if (_dangLayGps)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        decoration: BoxDecoration(
                          color: _mauCamNhat,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Column(
                          children: [
                            CircularProgressIndicator(color: _mauCam),
                            SizedBox(height: 10),
                            Text(
                              'Đang định vị GPS và tự động điền Tỉnh, Xã...',
                              style: TextStyle(
                                color: _mauCam,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7F8EF),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFB7EBD1)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.my_location,
                                  size: 18,
                                  color: Color(0xFF159A6E),
                                ),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    'Tự động điền từ vị trí hiện tại',
                                    style: TextStyle(
                                      color: Color(0xFF106B4D),
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _dangLuu ? null : _dungViTriHienTai,
                                  style: TextButton.styleFrom(
                                    foregroundColor: _mauCam,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: const Text('Lấy lại'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            _dongTuDong('Tỉnh / Thành phố', _tenTinhHienThi),
                            InkWell(
                              onTap: _tinhDaChon != null ? _chonXaPhuong : null,
                              child: _dongTuDong(
                                'Xã / Phường',
                                _xaDaChon,
                                goiYChon: _tinhDaChon != null,
                              ),
                            ),
                            if (_viDo != null && _kinhDo != null)
                              Text(
                                'Tọa độ: ${_viDo!.toStringAsFixed(5)}, ${_kinhDo!.toStringAsFixed(5)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF159A6E),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _soNhaDuongCtrl,
                        maxLength: 200,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText:
                          'Số nhà / tên đường (tự điền, có thể bổ sung)',
                          hintText: 'Ví dụ: Số 12, đường Nguyễn Thiện Thành...',
                          prefixIcon: const Icon(Icons.home_outlined),
                          filled: true,
                          fillColor: _mauNen,
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
                    _oChonHanhChinh(
                      nhan: 'Tỉnh / Thành phố',
                      giaTri: _tenTinhHienThi,
                      dangTai: _dangTaiTinh,
                      icon: Icons.location_city_outlined,
                      onTap: _chonTinhThanh,
                    ),
                    const SizedBox(height: 10),
                    _oChonHanhChinh(
                      nhan: 'Xã / Phường / Đặc khu',
                      giaTri: _xaDaChon,
                      dangTai: false,
                      icon: Icons.map_outlined,
                      onTap: _chonXaPhuong,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _soNhaDuongCtrl,
                      maxLength: 200,
                      maxLines: 2,
                      onChanged: (_) => setState(() {
                        _viDo = null;
                        _kinhDo = null;
                      }),
                      decoration: InputDecoration(
                        labelText: 'Số nhà, tên đường, ấp/khóm',
                        hintText: 'Ví dụ: 126 Nguyễn Thiện Thành',
                        prefixIcon: const Icon(Icons.home_outlined),
                        filled: true,
                        fillColor: _mauNen,
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      validator: (v) {
                        if (!_dungViTriGps &&
                            (v?.trim().isEmpty ?? true) &&
                            (_tenTinhHienThi == null || _xaDaChon == null)) {
                          return 'Vui lòng chọn Tỉnh, Xã và nhập số nhà/đường';
                        }
                        return null;
                      },
                    ),
                  ],

                  if (xemTruoc.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFAF8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF3DDD5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Địa chỉ cửa hàng sẽ lưu:',
                            style: TextStyle(
                              fontSize: 12,
                              color: _mauCam,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            xemTruoc,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_viDo != null && _kinhDo != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Tọa độ: ${_viDo!.toStringAsFixed(5)}, ${_kinhDo!.toStringAsFixed(5)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF159A6E),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _dangLuu || _dangLayGps ? null : _luu,
              style: FilledButton.styleFrom(
                backgroundColor: _mauCam,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _dangLuu
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
                  : const Text(
                'Lưu thay đổi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nutCheDo({
    required bool dangChon,
    required IconData icon,
    required String nhan,
    required VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(11),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
      decoration: BoxDecoration(
        color: dangChon ? _mauCam : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 17,
            color: dangChon ? Colors.white : Colors.black54,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              nhan,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: dangChon ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _dongTuDong(
      String nhan,
      String? giaTri, {
        bool goiYChon = false,
      }) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Text(
          '$nhan: ',
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
        Expanded(
          child: Text(
            (giaTri != null && giaTri.isNotEmpty) ? giaTri : 'Đang xác định...',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ),
        if (goiYChon)
          const Text(
            'Đổi',
            style: TextStyle(
              fontSize: 12,
              color: _mauCam,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
  );

  Widget _oChonHanhChinh({
    required String nhan,
    required String? giaTri,
    required bool dangTai,
    required IconData icon,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: dangTai ? null : onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: _mauNen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: _mauCam, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nhan,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 2),
                Text(
                  dangTai
                      ? 'Đang tải danh sách...'
                      : (giaTri ?? 'Chạm để chọn'),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: giaTri != null
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: giaTri != null ? Colors.black87 : Colors.black45,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, color: Colors.black45),
        ],
      ),
    ),
  );
}

class _BangTimKiemDiaChiQuanSheet<T> extends StatefulWidget {
  final String tieuDe;
  final List<T> danhSach;
  final String Function(T) layTen;
  final String? dangChon;

  const _BangTimKiemDiaChiQuanSheet({
    required this.tieuDe,
    required this.danhSach,
    required this.layTen,
    this.dangChon,
  });

  @override
  State<_BangTimKiemDiaChiQuanSheet<T>> createState() =>
      _BangTimKiemDiaChiQuanSheetState<T>();
}

class _BangTimKiemDiaChiQuanSheetState<T>
    extends State<_BangTimKiemDiaChiQuanSheet<T>> {
  static const _mauCam = Color(0xFFFF5A2C);
  static const _mauNen = Color(0xFFF6F6F8);

  final _searchCtrl = TextEditingController();
  bool _daDong = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _dong([T? ketQua]) {
    if (_daDong) return;
    _daDong = true;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop(ketQua);
  }

  @override
  Widget build(BuildContext context) {
    final query = DiaChiHanhChinhService.boDau(_searchCtrl.text.trim());
    final dsLoc = query.isEmpty
        ? widget.danhSach
        : widget.danhSach
        .where(
          (item) => DiaChiHanhChinhService.boDau(
        widget.layTen(item),
      ).contains(query),
    )
        .toList();

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (_, scrollCtrl) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.tieuDe,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _dong(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm nhanh (không cần gõ dấu)...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: _mauNen,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: dsLoc.isEmpty
                ? const Center(
              child: Text(
                'Không tìm thấy kết quả phù hợp.',
                style: TextStyle(color: Colors.black54),
              ),
            )
                : ListView.separated(
              controller: scrollCtrl,
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.only(bottom: bottomInset + 16),
              itemCount: dsLoc.length,
              separatorBuilder: (_, _) =>
              const Divider(height: 1, indent: 16),
              itemBuilder: (_, i) {
                final item = dsLoc[i];
                final ten = widget.layTen(item);
                final selected = ten == widget.dangChon;
                return ListTile(
                  title: Text(
                    ten,
                    style: TextStyle(
                      fontWeight: selected
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: selected ? _mauCam : Colors.black87,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(Icons.check, color: _mauCam)
                      : null,
                  onTap: () => _dong(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AnhMonTam {
  final String? url;
  final Uint8List? bytes;
  final String? tenFile;

  const _AnhMonTam.tuUrl(this.url) : bytes = null, tenFile = null;
  const _AnhMonTam.tuFile({required this.bytes, required this.tenFile})
      : url = null;

  bool get laFileMoi => bytes != null && tenFile != null;
}
