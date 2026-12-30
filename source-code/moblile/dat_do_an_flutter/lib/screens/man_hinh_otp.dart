import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/firebase_api_service.dart';
import '../theme/app_theme.dart';

enum CheDoOtp { dangKy, dangNhap, quenMatKhau }

class ManHinhOtp extends StatefulWidget {
  final CheDoOtp cheDo;
  final String? soDienThoaiBanDau;
  final String? hoTen;
  final String? matKhau;
  final String vaiTro;
  final PlatformFile? cccdMatTruoc;
  final PlatformFile? cccdMatSau;
  final PlatformFile? giayPhepLaiXe;
  final PlatformFile? giayDangKyXe;
  final String? tenCuaHang;
  final String? diaChiCuaHang;
  final String? maSoThue;
  final PlatformFile? giayPhepKinhDoanh;
  final PlatformFile? giayATTP;

  const ManHinhOtp({
    super.key,
    required this.cheDo,
    this.soDienThoaiBanDau,
    this.hoTen,
    this.matKhau,
    this.vaiTro = 'KHACH_HANG',
    this.cccdMatTruoc,
    this.cccdMatSau,
    this.giayPhepLaiXe,
    this.giayDangKyXe,
    this.tenCuaHang,
    this.diaChiCuaHang,
    this.maSoThue,
    this.giayPhepKinhDoanh,
    this.giayATTP,
  });

  @override
  State<ManHinhOtp> createState() => _ManHinhOtpState();
}

class _ManHinhOtpState extends State<ManHinhOtp> {
  final _api = FirebaseApiService();
  final _phone = TextEditingController();
  final _otp = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  Timer? _timer;
  int _giayChoGuiLai = 0;
  int _giayHieuLucConLai = 0;

  bool _daGuiOtp = false;
  bool _busy = false;
  bool _verified = false;
  bool _hienMatKhauMoi = false;
  bool _hienXacNhan = false;

  String? _idToken;
  String? _maOtpGiaLapHienTai;
  String? _sdtDaGui;

  String get _mucDichApi => switch (widget.cheDo) {
    CheDoOtp.dangKy => 'DANG_KY',
    CheDoOtp.dangNhap => 'DANG_NHAP',
    CheDoOtp.quenMatKhau => 'QUEN_MAT_KHAU',
  };

  @override
  void initState() {
    super.initState();
    _phone.text = widget.soDienThoaiBanDau ?? '';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _otp.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String? _chuanHoaSdtVn(String input) {
    final stripped = input.replaceAll(RegExp(r'[\s-]'), '');
    if (RegExp(r'^0[0-9]{9}$').hasMatch(stripped)) return stripped;
    if (RegExp(r'^\+84[0-9]{9}$').hasMatch(stripped)) {
      return '0${stripped.substring(3)}';
    }
    return null;
  }

  String _dinhDangPhutGiay(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  void _batDemNguoc({required int choGuiLai, required int hieuLuc}) {
    _timer?.cancel();
    setState(() {
      _giayChoGuiLai = choGuiLai;
      _giayHieuLucConLai = hieuLuc;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_giayChoGuiLai <= 0 && _giayHieuLucConLai <= 0) {
        t.cancel();
        return;
      }
      setState(() {
        if (_giayChoGuiLai > 0) _giayChoGuiLai--;
        if (_giayHieuLucConLai > 0) _giayHieuLucConLai--;
      });
    });
  }

  void _message(String value, {bool laThanhCong = false, bool laLoi = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
        backgroundColor: laLoi
            ? FoodGoTheme.danger
            : (laThanhCong ? FoodGoTheme.success : null),
      ),
    );
  }

  void _doiSoDienThoai() {
    _timer?.cancel();
    setState(() {
      _daGuiOtp = false;
      _verified = false;
      _idToken = null;
      _maOtpGiaLapHienTai = null;
      _sdtDaGui = null;
      _giayChoGuiLai = 0;
      _giayHieuLucConLai = 0;
      _otp.clear();
    });
  }

  Future<void> _guiOtp() async {
    if (_busy || _giayChoGuiLai > 0) return;

    final phone = _chuanHoaSdtVn(_phone.text);
    if (phone == null) {
      _message(
        'Vui lòng nhập số điện thoại Việt Nam gồm 10 chữ số bắt đầu bằng 0.',
        laLoi: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _verified = false;
      _idToken = null;
    });

    try {
      final duLieu = await _api.guiMaOtpGiaLap(
        soDienThoai: phone,
        mucDich: _mucDichApi,
      );
      if (!mounted) return;

      final maGiaLap = duLieu['maOtpGiaLap']?.toString().trim();
      final choGuiLai = (duLieu['choGuiLaiGiay'] as num?)?.toInt() ?? 30;
      final hieuLuc = (duLieu['hieuLucGiay'] as num?)?.toInt() ?? 300;

      setState(() {
        _phone.text = phone;
        _sdtDaGui = phone;
        _daGuiOtp = true;
        _maOtpGiaLapHienTai =
            (maGiaLap != null && maGiaLap.isNotEmpty) ? maGiaLap : null;
        _otp.clear();
        _busy = false;
      });

      _batDemNguoc(choGuiLai: choGuiLai, hieuLuc: hieuLuc);
      _message(
        _maOtpGiaLapHienTai != null
            ? 'Đã gửi mã OTP giả lập tới số $phone.'
            : 'Đã gửi mã OTP. Vui lòng nhập 6 chữ số để xác minh.',
        laThanhCong: true,
      );
    } on FirebaseApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _message(e.thongBao, laLoi: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _message('Không thể gửi mã OTP. Vui lòng thử lại.', laLoi: true);
    }
  }

  Future<void> _xacMinh() async {
    if (_busy || !_daGuiOtp) return;

    final phone = _sdtDaGui ?? _chuanHoaSdtVn(_phone.text);
    final code = _otp.text.trim();
    if (phone == null) {
      _message('Số điện thoại không hợp lệ.', laLoi: true);
      return;
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      _message('Vui lòng nhập đủ mã OTP gồm 6 chữ số.', laLoi: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _busy = true);

    try {
      final token = await _api.xacMinhMaOtpGiaLap(
        soDienThoai: phone,
        maOtp: code,
        mucDich: _mucDichApi,
      );
      if (!mounted) return;

      if (widget.cheDo == CheDoOtp.dangNhap) {
        final thongTin = await _api.dangNhapOtp(idToken: token);
        if (!mounted) return;
        _timer?.cancel();
        Navigator.of(context).pop(thongTin);
        return;
      }

      _timer?.cancel();
      setState(() {
        _idToken = token;
        _verified = true;
        _busy = false;
      });
      _message('Xác minh số điện thoại thành công!', laThanhCong: true);
    } on FirebaseApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _message(e.thongBao, laLoi: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _message('Không thể xác minh mã OTP.', laLoi: true);
    }
  }

  Future<void> _hoanTat() async {
    if (_busy || !_verified || _idToken == null) return;

    final password = widget.cheDo == CheDoOtp.dangKy
        ? widget.matKhau ?? ''
        : _newPassword.text;

    if (password.length < 8) {
      _message('Mật khẩu cần ít nhất 8 ký tự.', laLoi: true);
      return;
    }

    if (widget.cheDo == CheDoOtp.quenMatKhau &&
        password != _confirmPassword.text) {
      _message('Mật khẩu xác nhận không khớp.', laLoi: true);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _busy = true);

    try {
      if (widget.cheDo == CheDoOtp.dangKy) {
        late Map<String, dynamic> ketQua;

        if (widget.vaiTro == 'SHIPPER') {
          if (widget.cccdMatTruoc == null ||
              widget.cccdMatSau == null ||
              widget.giayPhepLaiXe == null ||
              widget.giayDangKyXe == null) {
            _message('Hồ sơ Shipper chưa đầy đủ giấy tờ.', laLoi: true);
            return;
          }

          ketQua = await _api.dangKyShipper(
            idToken: _idToken!,
            hoTen: widget.hoTen ?? '',
            matKhau: password,
            cccdMatTruoc: widget.cccdMatTruoc!,
            cccdMatSau: widget.cccdMatSau!,
            giayPhepLaiXe: widget.giayPhepLaiXe!,
            giayDangKyXe: widget.giayDangKyXe!,
          );
          try {
            await FirebaseAuth.instance.signOut();
          } catch (_) {}
        } else if (widget.vaiTro == 'CHU_CUA_HANG') {
          if (widget.tenCuaHang == null ||
              widget.diaChiCuaHang == null ||
              widget.maSoThue == null ||
              widget.cccdMatTruoc == null ||
              widget.cccdMatSau == null ||
              widget.giayPhepKinhDoanh == null ||
              widget.giayATTP == null) {
            _message('Hồ sơ chủ cửa hàng chưa đầy đủ.', laLoi: true);
            return;
          }

          ketQua = await _api.dangKyChuCuaHang(
            idToken: _idToken!,
            hoTen: widget.hoTen ?? '',
            matKhau: password,
            tenCuaHang: widget.tenCuaHang!,
            diaChi: widget.diaChiCuaHang!,
            maSoThue: widget.maSoThue!,
            cccdMatTruoc: widget.cccdMatTruoc!,
            cccdMatSau: widget.cccdMatSau!,
            giayPhepKinhDoanh: widget.giayPhepKinhDoanh!,
            giayATTP: widget.giayATTP!,
          );
          try {
            await FirebaseAuth.instance.signOut();
          } catch (_) {}
        } else {
          ketQua = await _api.dangKyOtp(
            idToken: _idToken!,
            hoTen: widget.hoTen ?? '',
            matKhau: password,
            vaiTro: widget.vaiTro,
          );
        }

        if (mounted) {
          Navigator.of(context).pop(ketQua);
        }
        return;
      }

      await _api.datLaiMatKhauOtp(
        idToken: _idToken!,
        matKhauMoi: password,
      );
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}

      if (mounted) {
        _message(
          'Đổi mật khẩu thành công. Hãy đăng nhập lại với mật khẩu mới.',
          laThanhCong: true,
        );
        Navigator.of(context).pop(true);
      }
    } on FirebaseApiException catch (e) {
      if (e.statusCode == 401 && mounted) {
        setState(() {
          _verified = false;
          _idToken = null;
          _daGuiOtp = false;
          _maOtpGiaLapHienTai = null;
        });
        _message(
          'Phiên OTP đã hết hạn. Vui lòng gửi lại mã OTP mới.',
          laLoi: true,
        );
      } else {
        _message(e.thongBao, laLoi: true);
      }
    } catch (_) {
      _message('Không thể hoàn thành yêu cầu.', laLoi: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buoc(
    int so,
    String nhan, {
    required bool hoanThanh,
    required bool hienTai,
  }) {
    final active = hoanThanh || hienTai;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hoanThanh
                ? FoodGoTheme.success
                : (hienTai ? FoodGoTheme.primary : FoodGoTheme.surfaceAlt),
            shape: BoxShape.circle,
            border: hienTai
                ? Border.all(
                    color: FoodGoTheme.primary.withValues(alpha: 0.3),
                    width: 3.5,
                  )
                : null,
          ),
          child: hoanThanh
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Text(
                  '$so',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: active ? Colors.white : FoodGoTheme.inkSubtle,
                  ),
                ),
        ),
        const SizedBox(height: 5),
        Text(
          nhan,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            color: active ? FoodGoTheme.ink : FoodGoTheme.inkSubtle,
          ),
        ),
      ],
    );
  }

  Widget _hopTinNhanSmsGiaLap() {
    final ma = _maOtpGiaLapHienTai;
    if (ma == null || !_daGuiOtp || _verified) return const SizedBox.shrink();

    final hetHan = _giayHieuLucConLai <= 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hetHan ? FoodGoTheme.dangerSoft : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (hetHan ? FoodGoTheme.danger : FoodGoTheme.warning)
              .withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: (hetHan ? FoodGoTheme.danger : FoodGoTheme.warning)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.sms_rounded,
                  size: 18,
                  color: hetHan ? FoodGoTheme.danger : FoodGoTheme.warning,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tin nhắn SMS giả lập · FoodGo',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                    Text(
                      hetHan
                          ? 'Mã OTP đã hết hạn — hãy bấm gửi lại mã mới'
                          : 'Gửi tới ${_sdtDaGui ?? _phone.text} · Hiệu lực ${_dinhDangPhutGiay(_giayHieuLucConLai)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: hetHan
                            ? FoodGoTheme.danger
                            : const Color(0xFF92400E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: FoodGoTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    ma.split('').join(' '),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: FoodGoTheme.primary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: hetHan
                      ? null
                      : () {
                          _otp.text = ma;
                          setState(() {});
                        },
                  style: TextButton.styleFrom(
                    backgroundColor: FoodGoTheme.primarySoft,
                    foregroundColor: FoodGoTheme.primary,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                  label: const Text(
                    'Điền nhanh',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Sao chép mã',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: ma));
                    _message('Đã sao chép mã OTP $ma.');
                  },
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: FoodGoTheme.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final register = widget.cheDo == CheDoOtp.dangKy;
    final login = widget.cheDo == CheDoOtp.dangNhap;
    final buocHienTai = _verified ? 2 : (_daGuiOtp ? 1 : 0);

    final tenVaiTro = widget.vaiTro == 'KHACH_HANG'
        ? 'Khách hàng'
        : widget.vaiTro == 'CHU_CUA_HANG'
        ? 'Chủ cửa hàng'
        : 'Shipper';

    final appBarTitle = switch (widget.cheDo) {
      CheDoOtp.dangKy => 'Xác minh đăng ký',
      CheDoOtp.dangNhap => 'Đăng nhập bằng OTP',
      CheDoOtp.quenMatKhau => 'Khôi phục mật khẩu',
    };

    final heroTitle = switch (widget.cheDo) {
      CheDoOtp.dangKy => 'Xác thực số điện thoại',
      CheDoOtp.dangNhap => 'Đăng nhập nhanh qua SMS',
      CheDoOtp.quenMatKhau => 'Đặt lại mật khẩu qua OTP',
    };

    final heroSubtitle = switch (widget.cheDo) {
      CheDoOtp.dangKy => 'Vai trò đăng ký: $tenVaiTro',
      CheDoOtp.dangNhap =>
        'Nhập số điện thoại đã đăng ký để nhận mã OTP 6 chữ số.',
      CheDoOtp.quenMatKhau =>
        'Nhập số điện thoại tài khoản để xác minh và tạo mật khẩu mới.',
    };

    final heroIcon = switch (widget.cheDo) {
      CheDoOtp.dangKy => Icons.verified_user_rounded,
      CheDoOtp.dangNhap => Icons.phonelink_lock_rounded,
      CheDoOtp.quenMatKhau => Icons.lock_reset_rounded,
    };

    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(title: Text(appBarTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: FoodGoTheme.brandGradient,
                borderRadius: BorderRadius.circular(FoodGoTheme.rXl),
                boxShadow: FoodGoTheme.brandShadow(alpha: 0.24),
              ),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(heroIcon, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          heroTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          heroSubtitle,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Step indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
              child: Row(
                children: [
                  _buoc(
                    1,
                    'Gửi mã',
                    hoanThanh: buocHienTai > 0,
                    hienTai: buocHienTai == 0,
                  ),
                  Expanded(
                    child: Container(
                      height: 2.5,
                      margin: const EdgeInsets.only(
                        bottom: 18,
                        left: 6,
                        right: 6,
                      ),
                      color: buocHienTai > 0
                          ? FoodGoTheme.success
                          : FoodGoTheme.border,
                    ),
                  ),
                  _buoc(
                    2,
                    login ? 'Đăng nhập' : 'Xác minh',
                    hoanThanh: buocHienTai > 1,
                    hienTai: buocHienTai == 1,
                  ),
                  if (!login) ...[
                    Expanded(
                      child: Container(
                        height: 2.5,
                        margin: const EdgeInsets.only(
                          bottom: 18,
                          left: 6,
                          right: 6,
                        ),
                        color: buocHienTai > 1
                            ? FoodGoTheme.success
                            : FoodGoTheme.border,
                      ),
                    ),
                    _buoc(
                      3,
                      'Hoàn tất',
                      hoanThanh: false,
                      hienTai: buocHienTai == 2,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Simulated SMS notification banner (when OTP is sent)
            _hopTinNhanSmsGiaLap(),

            // Main Action Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Số điện thoại Việt Nam',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: FoodGoTheme.ink,
                          ),
                        ),
                      ),
                      if (!register && _daGuiOtp && !_verified)
                        TextButton(
                          onPressed: _busy ? null : _doiSoDienThoai,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          child: const Text(
                            'Đổi số',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    readOnly: register || _daGuiOtp,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
                      LengthLimitingTextInputFormatter(15),
                    ],
                    decoration: FoodGoTheme.inputDecoration(
                      hintText: '09xxxxxxxx',
                      prefixIcon: const Icon(
                        Icons.phone_android_rounded,
                        color: FoodGoTheme.primary,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (!_verified)
                    _daGuiOtp
                        ? OutlinedButton.icon(
                            onPressed:
                                (_busy || _giayChoGuiLai > 0) ? null : _guiOtp,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(
                              _giayChoGuiLai > 0
                                  ? 'Gửi lại mã OTP sau ${_giayChoGuiLai}s'
                                  : 'Gửi lại mã OTP mới',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                        : FoodGoGradientButton(
                            label: 'Gửi mã OTP',
                            icon: Icons.sms_outlined,
                            loading: _busy,
                            onPressed: _busy ? null : _guiOtp,
                          ),

                  if (_daGuiOtp && !_verified) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(),
                    ),
                    const Text(
                      'Nhập mã OTP gồm 6 chữ số',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _otp,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 10,
                        color: FoodGoTheme.ink,
                      ),
                      decoration: FoodGoTheme.inputDecoration(
                        hintText: '• • • • • •',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                      ).copyWith(counterText: ''),
                      onSubmitted: (_) => _xacMinh(),
                    ),
                    const SizedBox(height: 14),
                    FoodGoGradientButton(
                      label: login ? 'Xác minh & Đăng nhập' : 'Xác minh OTP',
                      icon: login
                          ? Icons.login_rounded
                          : Icons.check_circle_outline_rounded,
                      loading: _busy,
                      onPressed: _busy ? null : _xacMinh,
                    ),
                  ],

                  if (_verified && register) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: FoodGoTheme.successSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: FoodGoTheme.success.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: FoodGoTheme.success,
                            size: 22,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Số điện thoại đã được xác minh thành công.',
                              style: TextStyle(
                                color: Color(0xFF065F46),
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FoodGoGradientButton(
                      label: 'Hoàn tất đăng ký',
                      icon: Icons.how_to_reg_rounded,
                      loading: _busy,
                      onPressed: _busy ? null : _hoanTat,
                    ),
                  ],

                  if (_verified && widget.cheDo == CheDoOtp.quenMatKhau) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: FoodGoTheme.successSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            color: FoodGoTheme.success,
                            size: 19,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Đã xác minh OTP · Tạo mật khẩu mới bên dưới',
                              style: TextStyle(
                                color: Color(0xFF065F46),
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Mật khẩu mới (ít nhất 8 ký tự)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _newPassword,
                      obscureText: !_hienMatKhauMoi,
                      decoration: FoodGoTheme.inputDecoration(
                        hintText: 'Nhập mật khẩu mới',
                        prefixIcon: const Icon(
                          Icons.lock_outline_rounded,
                          size: 20,
                          color: FoodGoTheme.primary,
                        ),
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _hienMatKhauMoi = !_hienMatKhauMoi,
                          ),
                          icon: Icon(
                            _hienMatKhauMoi
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                            color: FoodGoTheme.inkSubtle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Xác nhận mật khẩu mới',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: FoodGoTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _confirmPassword,
                      obscureText: !_hienXacNhan,
                      decoration: FoodGoTheme.inputDecoration(
                        hintText: 'Nhập lại mật khẩu mới',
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
                            size: 20,
                            color: FoodGoTheme.inkSubtle,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FoodGoGradientButton(
                      label: 'Cập nhật mật khẩu',
                      icon: Icons.save_rounded,
                      loading: _busy,
                      onPressed: _busy ? null : _hoanTat,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: FoodGoTheme.infoSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 19,
                    color: FoodGoTheme.info,
                  ),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Đang bật chế độ OTP giả lập cho môi trường phát triển. Không chia sẻ mã OTP với người khác.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF1E40AF),
                        fontWeight: FontWeight.w600,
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
}
