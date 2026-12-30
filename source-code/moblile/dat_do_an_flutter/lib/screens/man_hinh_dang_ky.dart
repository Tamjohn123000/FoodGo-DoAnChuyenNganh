import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';

import '../theme/app_theme.dart';
import 'man_hinh_otp.dart';

class ManHinhDangKy extends StatefulWidget {
  final VoidCallback? onDangNhap;

  const ManHinhDangKy({super.key, this.onDangNhap});

  @override
  State<ManHinhDangKy> createState() => _ManHinhDangKyState();
}

class _ManHinhDangKyState extends State<ManHinhDangKy> {
  final _formKey = GlobalKey<FormState>();

  final _hoTen = TextEditingController();
  final _email = TextEditingController();
  final _soDienThoai = TextEditingController();
  final _matKhau = TextEditingController();
  final _xacNhanMatKhau = TextEditingController();
  final _tenCuaHang = TextEditingController();
  final _diaChiCuaHang = TextEditingController();
  final _maSoThue = TextEditingController();

  bool _hienMatKhau = false;
  bool _hienXacNhan = false;

  String _vaiTro = 'KHACH_HANG';
  // Hồ sơ giấy tờ dành riêng cho Shipper.
  PlatformFile? _cccdMatTruoc;
  PlatformFile? _cccdMatSau;
  PlatformFile? _giayPhepLaiXe;
  PlatformFile? _giayDangKyXe;
  // Hồ sơ chủ cửa hàng được giữ riêng với hồ sơ Shipper.
  PlatformFile? _cccdCuaHangMatTruoc;
  PlatformFile? _cccdCuaHangMatSau;
  PlatformFile? _giayPhepKinhDoanh;
  PlatformFile? _giayATTP;

  @override
  void dispose() {
    _hoTen.dispose();
    _email.dispose();
    _soDienThoai.dispose();
    _matKhau.dispose();
    _xacNhanMatKhau.dispose();
    _tenCuaHang.dispose();
    _diaChiCuaHang.dispose();
    _maSoThue.dispose();
    super.dispose();
  }

  Widget _nhan(String noiDung) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        noiDung,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: FoodGoTheme.ink,
        ),
      ),
    );
  }

  Widget _theVaiTro({
    required String value,
    required String title,
    required IconData icon,
  }) {
    final active = _vaiTro == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
        onTap: () => setState(() => _vaiTro = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? FoodGoTheme.primarySoft : FoodGoTheme.surfaceAlt,
            borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
            border: Border.all(
              color: active ? FoodGoTheme.primary : FoodGoTheme.border,
              width: active ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: active ? FoodGoTheme.primary : Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: active ? Colors.white : FoodGoTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? FoodGoTheme.primary : FoodGoTheme.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _chonGiayTo({
    required List<String> dinhDang,
    required String tenGiayTo,
    required void Function(PlatformFile) onSelected,
  }) async {
    try {
      // file_picker 13.x: pickFile() trả về PlatformFile? trực tiếp.
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: dinhDang,
      );

      if (file == null) return;

      final int? kichThuoc = file.lengthSync() ?? await file.length();

      if (kichThuoc == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể xác định dung lượng $tenGiayTo.')),
        );
        return;
      }

      if (kichThuoc <= 0 || kichThuoc > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$tenGiayTo phải có dung lượng lớn hơn 0 và tối đa 5 MB.',
            ),
          ),
        );
        return;
      }

      if (!mounted) return;

      setState(() {
        onSelected(file);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể chọn $tenGiayTo.')));
    }
  }

  Widget _oChonGiayTo({
    required String tieuDe,
    required String moTa,
    required PlatformFile? file,
    required VoidCallback onPressed,
  }) {
    final daChon = file != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: daChon ? FoodGoTheme.successSoft : FoodGoTheme.surfaceAlt,
        borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
        border: Border.all(
          color: daChon
              ? FoodGoTheme.success.withValues(alpha: 0.45)
              : FoodGoTheme.border,
          width: daChon ? 1.3 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: daChon
                  ? FoodGoTheme.success.withValues(alpha: 0.14)
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              daChon
                  ? Icons.check_circle_rounded
                  : Icons.upload_file_rounded,
              color: daChon ? FoodGoTheme.success : FoodGoTheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tieuDe,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: FoodGoTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  file?.name ?? moTa,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: daChon
                        ? FoodGoTheme.success
                        : FoodGoTheme.inkMuted,
                    fontWeight: daChon ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: daChon
                  ? Colors.white
                  : FoodGoTheme.primarySoft,
              foregroundColor: daChon
                  ? FoodGoTheme.success
                  : FoodGoTheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              daChon ? 'Đổi tệp' : 'Chọn tệp',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tieuDePhan(IconData icon, String tieuDe, {String? moTa}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: FoodGoTheme.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: FoodGoTheme.primary, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tieuDe,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: FoodGoTheme.ink,
                  ),
                ),
                if (moTa != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    moTa,
                    style: const TextStyle(
                      fontSize: 12,
                      color: FoodGoTheme.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _dangKy() async {
    if (!_formKey.currentState!.validate()) return;

    if (_soDienThoai.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đăng ký cần số điện thoại để xác minh OTP.'),
        ),
      );
      return;
    }
    if (_vaiTro == 'SHIPPER') {
      if (_cccdMatTruoc == null ||
          _cccdMatSau == null ||
          _giayPhepLaiXe == null ||
          _giayDangKyXe == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng chọn đầy đủ 4 giấy tờ của Shipper.'),
          ),
        );
        return;
      }
    }
    if (_vaiTro == 'CHU_CUA_HANG' &&
        (_cccdCuaHangMatTruoc == null ||
            _cccdCuaHangMatSau == null ||
            _giayPhepKinhDoanh == null ||
            _giayATTP == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn đủ 4 giấy tờ cửa hàng.')),
      );
      return;
    }
    final ketQua = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ManHinhOtp(
          cheDo: CheDoOtp.dangKy,
          soDienThoaiBanDau: _soDienThoai.text.trim(),
          hoTen: _hoTen.text.trim(),
          matKhau: _matKhau.text,
          vaiTro: _vaiTro,
          cccdMatTruoc: _vaiTro == 'SHIPPER'
              ? _cccdMatTruoc
              : _vaiTro == 'CHU_CUA_HANG'
              ? _cccdCuaHangMatTruoc
              : null,
          cccdMatSau: _vaiTro == 'SHIPPER'
              ? _cccdMatSau
              : _vaiTro == 'CHU_CUA_HANG'
              ? _cccdCuaHangMatSau
              : null,
          giayPhepLaiXe: _vaiTro == 'SHIPPER' ? _giayPhepLaiXe : null,
          giayDangKyXe: _vaiTro == 'SHIPPER' ? _giayDangKyXe : null,
          tenCuaHang: _vaiTro == 'CHU_CUA_HANG'
              ? _tenCuaHang.text.trim()
              : null,
          diaChiCuaHang: _vaiTro == 'CHU_CUA_HANG'
              ? _diaChiCuaHang.text.trim()
              : null,
          maSoThue: _vaiTro == 'CHU_CUA_HANG' ? _maSoThue.text.trim() : null,
          giayPhepKinhDoanh: _vaiTro == 'CHU_CUA_HANG'
              ? _giayPhepKinhDoanh
              : null,
          giayATTP: _vaiTro == 'CHU_CUA_HANG' ? _giayATTP : null,
        ),
      ),
    );

    if (!mounted || ketQua == null) return;

    final choDuyet = ketQua['choDuyet'] == true;
    final thongBao =
        ketQua['thongBao']?.toString() ??
        (choDuyet
            ? 'Tài khoản đang chờ Admin phê duyệt.'
            : 'Đăng ký thành công. Bạn có thể đăng nhập.');

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          choDuyet ? Icons.hourglass_top_rounded : Icons.check_circle_rounded,
          color: choDuyet ? FoodGoTheme.warning : FoodGoTheme.success,
          size: 40,
        ),
        title: Text(
          choDuyet ? 'Đăng ký đang chờ duyệt' : 'Đăng ký thành công',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(thongBao, textAlign: TextAlign.center),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );

    if (mounted) widget.onDangNhap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final laKhach = _vaiTro == 'KHACH_HANG';

    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 220,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    FoodGoTheme.primary.withValues(alpha: 0.11),
                    FoodGoTheme.background.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: FoodGoTheme.cardDecoration(radius: 12),
                            child: const Icon(
                              Icons.arrow_back_rounded,
                              color: FoodGoTheme.ink,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        const FoodGoLogoMark(
                          size: 36,
                          showBadge: false,
                          showShadow: false,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'FoodGo',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: FoodGoTheme.primary,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Tạo tài khoản mới',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: FoodGoTheme.ink,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Tham gia FoodGo để đặt món nhanh hoặc trở thành đối tác giao hàng.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: FoodGoTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Card 1: Chọn vai trò
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: FoodGoTheme.cardDecoration(
                        radius: FoodGoTheme.rXl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _nhan('Bạn đăng ký với vai trò nào?'),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              _theVaiTro(
                                value: 'KHACH_HANG',
                                title: 'Khách hàng',
                                icon: Icons.person_rounded,
                              ),
                              const SizedBox(width: 8),
                              _theVaiTro(
                                value: 'CHU_CUA_HANG',
                                title: 'Chủ quán',
                                icon: Icons.storefront_rounded,
                              ),
                              const SizedBox(width: 8),
                              _theVaiTro(
                                value: 'SHIPPER',
                                title: 'Shipper',
                                icon: Icons.delivery_dining_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: laKhach
                                  ? FoodGoTheme.successSoft
                                  : FoodGoTheme.warningSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: (laKhach
                                        ? FoodGoTheme.success
                                        : FoodGoTheme.warning)
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  laKhach
                                      ? Icons.check_circle_rounded
                                      : Icons.info_outline_rounded,
                                  size: 18,
                                  color: laKhach
                                      ? FoodGoTheme.success
                                      : FoodGoTheme.warning,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    laKhach
                                        ? 'Khách hàng có thể sử dụng FoodGo ngay sau khi xác minh OTP.'
                                        : 'Tài khoản sẽ được gửi đến Admin xét duyệt. Bạn chỉ sử dụng chức năng sau khi được phê duyệt.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                      color: laKhach
                                          ? const Color(0xFF065F46)
                                          : const Color(0xFF92400E),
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

                    // Card 2: Thông tin tài khoản
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: FoodGoTheme.cardDecoration(
                        radius: FoodGoTheme.rXl,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _tieuDePhan(
                            Icons.badge_outlined,
                            'Thông tin cá nhân',
                            moTa: 'Dùng để đăng nhập và xác minh OTP qua SĐT.',
                          ),
                          _nhan('Họ và tên'),
                          TextFormField(
                            controller: _hoTen,
                            textCapitalization: TextCapitalization.words,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập họ và tên',
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                                size: 20,
                                color: FoodGoTheme.primary,
                              ),
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.length < 2) {
                                return 'Họ và tên cần ít nhất 2 ký tự.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _nhan('Email (tùy chọn)'),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập địa chỉ email',
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                                size: 20,
                                color: FoodGoTheme.primary,
                              ),
                            ),
                            validator: (value) {
                              final email = value?.trim() ?? '';
                              if (email.isNotEmpty &&
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(email)) {
                                return 'Email không hợp lệ.';
                              }
                              if (email.isEmpty &&
                                  _soDienThoai.text.trim().isEmpty) {
                                return 'Vui lòng nhập email hoặc số điện thoại.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _nhan('Số điện thoại (nhận mã OTP)'),
                          TextFormField(
                            controller: _soDienThoai,
                            keyboardType: TextInputType.phone,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập 10 chữ số (VD: 09xxxxxxxx)',
                              prefixIcon: const Icon(
                                Icons.phone_outlined,
                                size: 20,
                                color: FoodGoTheme.primary,
                              ),
                            ),
                            validator: (value) {
                              final phone = (value ?? '').replaceAll(
                                RegExp(r'[\s-]'),
                                '',
                              );
                              if (phone.isEmpty) {
                                return 'Vui lòng nhập số điện thoại để xác minh OTP.';
                              }
                              if (!RegExp(r'^(?:0[0-9]{9}|\+84[0-9]{9})$')
                                  .hasMatch(phone)) {
                                return 'Số điện thoại VN phải gồm 10 chữ số bắt đầu bằng 0.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _nhan('Mật khẩu'),
                          TextFormField(
                            controller: _matKhau,
                            obscureText: !_hienMatKhau,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập mật khẩu',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                size: 20,
                                color: FoodGoTheme.primary,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _hienMatKhau = !_hienMatKhau,
                                ),
                                icon: Icon(
                                  _hienMatKhau
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: FoodGoTheme.inkSubtle,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Vui lòng nhập mật khẩu.';
                              }
                              if (value.length < 8) {
                                return 'Mật khẩu cần ít nhất 8 ký tự.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          _nhan('Xác nhận mật khẩu'),
                          TextFormField(
                            controller: _xacNhanMatKhau,
                            obscureText: !_hienXacNhan,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập lại mật khẩu',
                              prefixIcon: const Icon(
                                Icons.lock_reset_rounded,
                                size: 20,
                                color: FoodGoTheme.primary,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _hienXacNhan = !_hienXacNhan,
                                ),
                                icon: Icon(
                                  _hienXacNhan
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: FoodGoTheme.inkSubtle,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Vui lòng xác nhận mật khẩu.';
                              }
                              if (value != _matKhau.text) {
                                return 'Mật khẩu xác nhận không khớp.';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),

                    if (_vaiTro == 'CHU_CUA_HANG') ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: FoodGoTheme.cardDecoration(
                          radius: FoodGoTheme.rXl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _tieuDePhan(
                              Icons.storefront_rounded,
                              'Thông tin cửa hàng',
                              moTa: 'Cửa hàng sẽ tự động tạo khi Admin duyệt.',
                            ),
                            _nhan('Tên cửa hàng'),
                            TextFormField(
                              controller: _tenCuaHang,
                              decoration: FoodGoTheme.inputDecoration(
                                hintText: 'Nhập tên cửa hàng',
                                prefixIcon: const Icon(
                                  Icons.store_outlined,
                                  size: 20,
                                  color: FoodGoTheme.primary,
                                ),
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.length < 2 || text.length > 150) {
                                  return 'Tên cửa hàng cần từ 2 đến 150 ký tự.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            _nhan('Địa chỉ cửa hàng'),
                            TextFormField(
                              controller: _diaChiCuaHang,
                              decoration: FoodGoTheme.inputDecoration(
                                hintText: 'Nhập địa chỉ cửa hàng',
                                prefixIcon: const Icon(
                                  Icons.location_on_outlined,
                                  size: 20,
                                  color: FoodGoTheme.primary,
                                ),
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.length < 5 || text.length > 300) {
                                  return 'Địa chỉ cửa hàng cần từ 5 đến 300 ký tự.';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            _nhan('Mã số thuế'),
                            TextFormField(
                              controller: _maSoThue,
                              decoration: FoodGoTheme.inputDecoration(
                                hintText: 'Nhập mã số thuế (10 hoặc 12 số)',
                                prefixIcon: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 20,
                                  color: FoodGoTheme.primary,
                                ),
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (!RegExp(
                                  r'^(?:[0-9]{10}|[0-9]{12}|[0-9]{10}-[0-9]{3})$',
                                ).hasMatch(text)) {
                                  return 'Mã số thuế không đúng định dạng.';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: FoodGoTheme.cardDecoration(
                          radius: FoodGoTheme.rXl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _tieuDePhan(
                              Icons.folder_shared_outlined,
                              'Hồ sơ pháp lý cửa hàng',
                              moTa: 'Bắt buộc đủ 4 tệp (tối đa 5 MB / tệp).',
                            ),
                            _oChonGiayTo(
                              tieuDe: '1. CCCD mặt trước',
                              moTa: 'Ảnh JPG, JPEG hoặc PNG',
                              file: _cccdCuaHangMatTruoc,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png'],
                                tenGiayTo: 'CCCD mặt trước',
                                onSelected: (file) =>
                                    _cccdCuaHangMatTruoc = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '2. CCCD mặt sau',
                              moTa: 'Ảnh JPG, JPEG hoặc PNG',
                              file: _cccdCuaHangMatSau,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png'],
                                tenGiayTo: 'CCCD mặt sau',
                                onSelected: (file) => _cccdCuaHangMatSau = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '3. Giấy phép kinh doanh',
                              moTa: 'Ảnh JPG, JPEG, PNG hoặc PDF',
                              file: _giayPhepKinhDoanh,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png', 'pdf'],
                                tenGiayTo: 'Giấy phép kinh doanh',
                                onSelected: (file) => _giayPhepKinhDoanh = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '4. Giấy chứng nhận ATTP',
                              moTa: 'Ảnh JPG, JPEG, PNG hoặc PDF',
                              file: _giayATTP,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png', 'pdf'],
                                tenGiayTo: 'Giấy chứng nhận ATTP',
                                onSelected: (file) => _giayATTP = file,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    if (_vaiTro == 'SHIPPER') ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: FoodGoTheme.cardDecoration(
                          radius: FoodGoTheme.rXl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _tieuDePhan(
                              Icons.delivery_dining_rounded,
                              'Hồ sơ đăng ký Shipper',
                              moTa: 'Bắt buộc đủ 4 tệp (tối đa 5 MB / tệp).',
                            ),
                            _oChonGiayTo(
                              tieuDe: '1. CCCD mặt trước',
                              moTa: 'Ảnh JPG, JPEG hoặc PNG',
                              file: _cccdMatTruoc,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png'],
                                tenGiayTo: 'CCCD mặt trước',
                                onSelected: (file) => _cccdMatTruoc = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '2. CCCD mặt sau',
                              moTa: 'Ảnh JPG, JPEG hoặc PNG',
                              file: _cccdMatSau,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png'],
                                tenGiayTo: 'CCCD mặt sau',
                                onSelected: (file) => _cccdMatSau = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '3. Giấy phép lái xe',
                              moTa: 'Ảnh JPG, JPEG, PNG hoặc PDF',
                              file: _giayPhepLaiXe,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png', 'pdf'],
                                tenGiayTo: 'Giấy phép lái xe',
                                onSelected: (file) => _giayPhepLaiXe = file,
                              ),
                            ),
                            _oChonGiayTo(
                              tieuDe: '4. Giấy đăng ký xe',
                              moTa: 'Ảnh JPG, JPEG, PNG hoặc PDF',
                              file: _giayDangKyXe,
                              onPressed: () => _chonGiayTo(
                                dinhDang: ['jpg', 'jpeg', 'png', 'pdf'],
                                tenGiayTo: 'Giấy đăng ký xe',
                                onSelected: (file) => _giayDangKyXe = file,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 22),
                    FoodGoGradientButton(
                      label: 'Đăng ký ngay',
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: _dangKy,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Đã có tài khoản?',
                          style: TextStyle(
                            fontSize: 14,
                            color: FoodGoTheme.inkMuted,
                          ),
                        ),
                        TextButton(
                          onPressed: widget.onDangNhap,
                          child: const Text(
                            'Đăng nhập',
                            style: TextStyle(
                              color: FoodGoTheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
