import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'theme/app_theme.dart';

import 'screens/splash_screen.dart';
import 'screens/man_hinh_gioi_thieu.dart';
import 'screens/man_hinh_dang_nhap.dart';
import 'screens/man_hinh_dang_ky.dart';
import 'screens/man_hinh_trang_chu.dart';
import 'screens/man_hinh_chu_cua_hang.dart';
import 'screens/man_hinh_shipper.dart';
import 'screens/man_hinh_quan_tri_vien.dart';
import 'services/firebase_api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const FoodGoApp());
}

class FoodGoApp extends StatelessWidget {
  const FoodGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodGo',
      debugShowCheckedModeBanner: false,
      theme: FoodGoTheme.light(),
      home: const ManHinhKhoiDong(),
    );
  }
}

class ManHinhKhoiDong extends StatefulWidget {
  const ManHinhKhoiDong({super.key});

  @override
  State<ManHinhKhoiDong> createState() => _ManHinhKhoiDongState();
}

class _ManHinhKhoiDongState extends State<ManHinhKhoiDong> {
  final FirebaseApiService _api = FirebaseApiService();

  bool _daHienThiGioiThieu = false;
  bool _daHoanThanhGioiThieu = false;
  bool _daDangNhap = false;
  bool _dangDangXuat = false;
  bool _dangKiemTraPhien = false;

  String _tenNguoiDung = 'khách hàng';
  String _vaiTro = '';

  @override
  void initState() {
    super.initState();
    _khoiTaoUngDung();
  }

  Future<void> _khoiTaoUngDung() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;

    bool daHoanThanhGioiThieu = false;
    try {
      daHoanThanhGioiThieu = await _api.docTrangThaiGioiThieu();
    } catch (_) {
      // Nếu không đọc được trạng thái, hiển thị giới thiệu để người dùng tiếp tục.
    }

    if (!mounted) return;

    setState(() {
      _daHienThiGioiThieu = true;
      _daHoanThanhGioiThieu = daHoanThanhGioiThieu;
      _dangKiemTraPhien = daHoanThanhGioiThieu;
    });

    if (daHoanThanhGioiThieu) {
      await _kiemTraPhienDangNhap();
    }
  }

  Future<void> _kiemTraPhienDangNhap() async {
    if (_dangKiemTraPhien && !_daHienThiGioiThieu) return;

    if (mounted) {
      setState(() {
        _dangKiemTraPhien = true;
      });
    }

    try {
      final jwt = await _api.docJwt();
      if (jwt == null || jwt.isEmpty) {
        if (!mounted) return;
        setState(() {
          _dangKiemTraPhien = false;
        });
        return;
      }

      final thongTin = await _api.kiemTraPhienDangNhap();
      if (!mounted) return;

      final vaiTro = thongTin['vaiTro']?.toString().trim().toUpperCase() ?? '';

      const vaiTroHopLe = {
        'KHACH_HANG',
        'CHU_CUA_HANG',
        'SHIPPER',
        'QUAN_TRI_VIEN',
      };

      if (!vaiTroHopLe.contains(vaiTro)) {
        await _api.dangXuat();
        if (!mounted) return;
        setState(() {
          _dangKiemTraPhien = false;
        });
        return;
      }

      setState(() {
        _tenNguoiDung = thongTin['hoTen']?.toString() ?? 'Khách hàng';
        _vaiTro = vaiTro;
        _daDangNhap = true;
        _dangKiemTraPhien = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dangKiemTraPhien = false;
      });
    }
  }

  void _moDangKy() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ManHinhDangKy(
          onDangNhap: () {
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  void _dangNhapThanhCong(Map<String, dynamic> thongTin) {
    if (!mounted) return;

    final tenNguoiDung = thongTin['hoTen']?.toString() ?? 'Khách hàng';
    final vaiTro = thongTin['vaiTro']?.toString().trim().toUpperCase() ?? '';

    setState(() {
      _tenNguoiDung = tenNguoiDung;
      _vaiTro = vaiTro;
      _daDangNhap = true;
    });
  }

  Future<void> _dangXuat() async {
    if (_dangDangXuat) return;

    setState(() {
      _dangDangXuat = true;
    });

    try {
      await _api.dangXuat();

      if (!mounted) return;

      setState(() {
        _daDangNhap = false;
        _dangDangXuat = false;
        _vaiTro = '';
        _tenNguoiDung = 'khách hàng';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _dangDangXuat = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể đăng xuất. Vui lòng thử lại.')),
      );
    }
  }

  Widget _manHinhDangKiemTraPhien() {
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      body: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 36),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
          decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FoodGoLogoMark(size: 56),
              SizedBox(height: 18),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: FoodGoTheme.primary,
                ),
              ),
              SizedBox(height: 14),
              Text(
                'Đang kiểm tra phiên đăng nhập...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: FoodGoTheme.inkMuted,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _manHinhDangPhatTrien(String tenVaiTro) {
    return Scaffold(
      backgroundColor: FoodGoTheme.background,
      appBar: AppBar(
        title: Text('FoodGo - $tenVaiTro'),
        actions: [
          IconButton(
            onPressed: _dangDangXuat ? null : _dangXuat,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Đăng xuất',
          ),
        ],
      ),
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(24),
          decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: FoodGoTheme.successSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  size: 48,
                  color: FoodGoTheme.success,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Đăng nhập thành công!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: FoodGoTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Xin chào $_tenNguoiDung',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: FoodGoTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: FoodGoTheme.primarySoft,
                  borderRadius: BorderRadius.circular(FoodGoTheme.rPill),
                ),
                child: Text(
                  'Vai trò: $tenVaiTro',
                  style: const TextStyle(
                    color: FoodGoTheme.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Giao diện đang được xây dựng.',
                style: TextStyle(color: FoodGoTheme.inkSubtle, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_daHienThiGioiThieu) {
      return const SplashScreen();
    }

    if (!_daHoanThanhGioiThieu) {
      return OnboardingScreen(
        onFinish: () async {
          await _api.luuTrangThaiGioiThieu(true);
          if (!mounted) return;

          setState(() {
            _daHoanThanhGioiThieu = true;
          });

          await _kiemTraPhienDangNhap();
        },
      );
    }

    if (_dangKiemTraPhien) {
      return _manHinhDangKiemTraPhien();
    }

    if (_daDangNhap) {
      switch (_vaiTro) {
        case 'KHACH_HANG':
          return ManHinhTrangChu(
            tenNguoiDung: _tenNguoiDung,
            dangDangXuat: _dangDangXuat,
            onDangXuat: _dangXuat,
          );
        case 'CHU_CUA_HANG':
          return ManHinhChuCuaHang(
            tenNguoiDung: _tenNguoiDung,
            dangDangXuat: _dangDangXuat,
            onDangXuat: _dangXuat,
          );
        case 'SHIPPER':
          return ManHinhShipper(
            tenNguoiDung: _tenNguoiDung,
            dangDangXuat: _dangDangXuat,
            onDangXuat: _dangXuat,
          );
        case 'QUAN_TRI_VIEN':
          return ManHinhQuanTriVien(
            tenNguoiDung: _tenNguoiDung,
            dangDangXuat: _dangDangXuat,
            onDangXuat: _dangXuat,
          );
        default:
          return _manHinhDangPhatTrien('CHƯA XÁC ĐỊNH VAI TRÒ');
      }
    }

    return ManHinhDangNhap(
      onDangKy: _moDangKy,
      onDangNhapThanhCong: _dangNhapThanhCong,
    );
  }
}
