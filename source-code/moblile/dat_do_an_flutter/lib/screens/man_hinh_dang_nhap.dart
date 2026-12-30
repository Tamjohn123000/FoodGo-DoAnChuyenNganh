import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/firebase_api_service.dart';
import '../theme/app_theme.dart';
import 'man_hinh_otp.dart';

class ManHinhDangNhap extends StatefulWidget {
  final VoidCallback? onDangKy;
  final ValueChanged<Map<String, dynamic>>? onDangNhapThanhCong;

  const ManHinhDangNhap({super.key, this.onDangKy, this.onDangNhapThanhCong});

  @override
  State<ManHinhDangNhap> createState() => _ManHinhDangNhapState();
}

class _ManHinhDangNhapState extends State<ManHinhDangNhap> {
  final _formKey = GlobalKey<FormState>();

  final _taiKhoanController = TextEditingController();
  final _matKhauController = TextEditingController();

  bool _hienMatKhau = false;
  bool _dangXuLyGoogle = false;
  bool _dangXuLyMatKhau = false;

  static Future<void>? _khoiTaoGoogle;

  Future<void> _dangNhapGoogle() async {
    if (_dangXuLyGoogle) return;

    setState(() {
      _dangXuLyGoogle = true;
    });

    try {
      final googleSignIn = GoogleSignIn.instance;

      _khoiTaoGoogle ??= googleSignIn.initialize();
      await _khoiTaoGoogle;

      final googleUser = await googleSignIn.authenticate();

      final googleAuth = googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);

      // Xac thuc Firebase ID Token voi Backend FoodGo de nhan JWT.
      final thongTinFoodGo = await FirebaseApiService().dangNhapFirebase();

      if (!mounted) return;

      // Truyen day du thong tin tai khoan, bao gom vaiTro, ve main.dart.
      widget.onDangNhapThanhCong?.call(thongTinFoodGo);
    } on GoogleSignInException catch (e) {
      if (!mounted) return;

      if (e.code != GoogleSignInExceptionCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể đăng nhập Google. '
              'Vui lòng kiểm tra cấu hình và thử lại.',
            ),
          ),
        );
      }
    } on FirebaseApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.thongBao)));
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth error: ${e.code}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Firebase không thể xác thực tài khoản Google.'),
        ),
      );
    } catch (e) {
      debugPrint('Google sign-in error: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đăng nhập Google gặp lỗi. Vui lòng thử lại.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _dangXuLyGoogle = false;
        });
      }
    }
  }

  String? _laySdtTuONhap() {
    final raw = _taiKhoanController.text.replaceAll(RegExp(r'[\s-]'), '');
    if (RegExp(r'^0[0-9]{9}$').hasMatch(raw)) return raw;
    if (RegExp(r'^\+84[0-9]{9}$').hasMatch(raw)) {
      return '0${raw.substring(3)}';
    }
    return null;
  }

  Future<void> _dangNhapOtp() async {
    if (_dangXuLyGoogle || _dangXuLyMatKhau) return;
    final ketQua = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ManHinhOtp(
          cheDo: CheDoOtp.dangNhap,
          soDienThoaiBanDau: _laySdtTuONhap(),
        ),
      ),
    );
    if (!mounted || ketQua == null) return;
    widget.onDangNhapThanhCong?.call(ketQua);
  }

  @override
  void dispose() {
    _taiKhoanController.dispose();
    _matKhauController.dispose();
    super.dispose();
  }

  Future<void> _dangNhap() async {
    if (_dangXuLyMatKhau || !_formKey.currentState!.validate()) return;
    setState(() => _dangXuLyMatKhau = true);
    try {
      final nguoiDung = await FirebaseApiService().dangNhapMatKhau(
        taiKhoan: _taiKhoanController.text.trim(),
        matKhau: _matKhauController.text,
      );
      if (!mounted) return;
      widget.onDangNhapThanhCong?.call(nguoiDung);
    } on FirebaseApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.thongBao)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đăng nhập thất bại, vui lòng thử lại.')),
      );
    } finally {
      if (mounted) setState(() => _dangXuLyMatKhau = false);
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      body: Stack(
        children: [
          // Soft ambient top header gradient
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 290,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    FoodGoTheme.primary.withValues(alpha: 0.13),
                    FoodGoTheme.primarySoft.withValues(alpha: 0.45),
                    FoodGoTheme.background.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -70,
            right: -60,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: FoodGoTheme.primary.withValues(alpha: 0.08),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Brand Row
                    Row(
                      children: [
                        const FoodGoLogoMark(size: 46),
                        const SizedBox(width: 14),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FoodGo',
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                color: FoodGoTheme.primary,
                                letterSpacing: -0.6,
                                height: 1.05,
                              ),
                            ),
                            Text(
                              'Đặt món ngon • Giao siêu tốc',
                              style: TextStyle(
                                fontSize: 12,
                                color: FoodGoTheme.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Chào mừng trở lại!',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: FoodGoTheme.ink,
                        letterSpacing: -0.7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Đăng nhập để tiếp tục hành trình ẩm thực của bạn cùng FoodGo.',
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: FoodGoTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Elevated Login Card
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
                      decoration: FoodGoTheme.cardDecoration(
                        radius: FoodGoTheme.rXl,
                      ).copyWith(boxShadow: FoodGoTheme.cardShadow),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _nhan('Email hoặc số điện thoại'),
                          TextFormField(
                            controller: _taiKhoanController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập email hoặc số điện thoại',
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                                color: FoodGoTheme.primary,
                                size: 21,
                              ),
                            ),
                            validator: (giaTri) {
                              if (giaTri == null || giaTri.trim().isEmpty) {
                                return 'Vui lòng nhập tài khoản.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _nhan('Mật khẩu'),
                          TextFormField(
                            controller: _matKhauController,
                            obscureText: !_hienMatKhau,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _dangNhap(),
                            decoration: FoodGoTheme.inputDecoration(
                              hintText: 'Nhập mật khẩu',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                                color: FoodGoTheme.primary,
                                size: 21,
                              ),
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    _hienMatKhau = !_hienMatKhau;
                                  });
                                },
                                icon: Icon(
                                  _hienMatKhau
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: FoodGoTheme.inkSubtle,
                                  size: 21,
                                ),
                              ),
                            ),
                            validator: (giaTri) {
                              if (giaTri == null || giaTri.isEmpty) {
                                return 'Vui lòng nhập mật khẩu.';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ManHinhOtp(
                                    cheDo: CheDoOtp.quenMatKhau,
                                    soDienThoaiBanDau: _laySdtTuONhap(),
                                  ),
                                ),
                              ),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 8,
                                ),
                              ),
                              child: const Text(
                                'Quên mật khẩu?',
                                style: TextStyle(
                                  color: FoodGoTheme.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FoodGoGradientButton(
                            label: 'Đăng nhập',
                            loading: _dangXuLyMatKhau,
                            trailingIcon: Icons.arrow_forward_rounded,
                            onPressed: _dangXuLyGoogle ? null : _dangNhap,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'hoặc tiếp tục với',
                            style: TextStyle(
                              color: FoodGoTheme.inkSubtle,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Đăng nhập nhanh bằng mã OTP số điện thoại
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed:
                            (_dangXuLyGoogle || _dangXuLyMatKhau)
                                ? null
                                : _dangNhapOtp,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: FoodGoTheme.primarySoft,
                          foregroundColor: FoodGoTheme.primary,
                          side: const BorderSide(
                            color: FoodGoTheme.primaryBorder,
                            width: 1.3,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
                          ),
                        ),
                        icon: const Icon(Icons.sms_outlined, size: 20),
                        label: const Text(
                          'Đăng nhập bằng mã OTP (SĐT)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Full-width centered Google Sign-In button (fixed alignment bug)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton(
                        onPressed:
                            (_dangXuLyGoogle || _dangXuLyMatKhau)
                                ? null
                                : _dangNhapGoogle,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: FoodGoTheme.ink,
                          side: const BorderSide(
                            color: FoodGoTheme.border,
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(FoodGoTheme.rMd),
                          ),
                        ),
                        child: _dangXuLyGoogle
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: FoodGoTheme.primary,
                                ),
                              )
                            : const Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  GoogleGLogo(size: 20),
                                  SizedBox(width: 10),
                                  Text(
                                    'Tiếp tục với Google',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: FoodGoTheme.ink,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(height: 26),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Chưa có tài khoản?',
                          style: TextStyle(
                            color: FoodGoTheme.inkMuted,
                            fontSize: 14,
                          ),
                        ),
                        TextButton(
                          onPressed: widget.onDangKy,
                          child: const Text(
                            'Đăng ký ngay',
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
