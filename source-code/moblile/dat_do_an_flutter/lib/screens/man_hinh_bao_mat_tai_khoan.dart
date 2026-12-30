import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import '../services/firebase_api_service.dart';
import '../services/ho_so_ca_nhan_api_service.dart';
import '../theme/app_theme.dart';

class ManHinhBaoMatTaiKhoan extends StatefulWidget {
  const ManHinhBaoMatTaiKhoan({super.key});

  @override
  State<ManHinhBaoMatTaiKhoan> createState() => _ManHinhBaoMatTaiKhoanState();
}

class _ManHinhBaoMatTaiKhoanState extends State<ManHinhBaoMatTaiKhoan> {
  static const Color _mauCam = FoodGoTheme.primary;
  static const Color _nen = FoodGoTheme.background;
  static const Color _chuDam = FoodGoTheme.ink;

  final _hoSoApi = HoSoCaNhanApiService();
  final _fbApi = FirebaseApiService();

  bool _dangTai = true;
  bool _dangXuLy = false;
  String? _loi;
  Map<String, dynamic> _hoSo = {};

  @override
  void initState() {
    super.initState();
    _taiHoSo();
  }

  Future<void> _taiHoSo() async {
    setState(() {
      _dangTai = true;
      _loi = null;
    });
    try {
      final data = await _hoSoApi.layHoSo();
      if (!mounted) return;
      setState(() {
        _hoSo = data;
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

  void _thongBao(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  bool get _coMatKhau => _hoSo['coMatKhau'] == true;
  bool get _daLienKetGoogle => _hoSo['daLienKetGoogle'] == true;
  String get _vaiTro => _hoSo['vaiTro']?.toString().trim() ?? '';
  String get _soDienThoai => _hoSo['soDienThoai']?.toString().trim() ?? '';
  String get _email => _hoSo['email']?.toString().trim() ?? '';

  String _tenVaiTroDep(String vt) => switch (vt) {
    'KHACH_HANG' => 'Khách hàng',
    'CHU_CUA_HANG' => 'Chủ cửa hàng',
    'SHIPPER' => 'Shipper',
    'QUAN_TRI_VIEN' => 'Quản trị viên',
    _ => vt,
  };

  Future<void> _moDoiMatKhau() async {
    final mkCuCtrl = TextEditingController();
    final mkMoiCtrl = TextEditingController();
    final xacNhanCtrl = TextEditingController();

    final ketQua = await showDialog<({String cu, String moi})>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_coMatKhau ? 'Đổi mật khẩu' : 'Thiết lập mật khẩu'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_coMatKhau) ...[
                TextField(
                  controller: mkCuCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Mật khẩu hiện tại *',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: mkMoiCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mật khẩu mới (tối thiểu 8 ký tự) *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: xacNhanCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nhập lại mật khẩu mới *',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _mauCam),
            onPressed: () {
              final cu = mkCuCtrl.text;
              final moi = mkMoiCtrl.text;
              if (_coMatKhau && cu.isEmpty) {
                _thongBao('Vui lòng nhập mật khẩu hiện tại.');
                return;
              }
              if (moi.length < 8) {
                _thongBao('Mật khẩu mới phải có ít nhất 8 ký tự.');
                return;
              }
              if (moi != xacNhanCtrl.text) {
                _thongBao('Mật khẩu nhập lại không khớp.');
                return;
              }
              Navigator.pop(ctx, (cu: cu, moi: moi));
            },
            child: const Text('Lưu mật khẩu'),
          ),
        ],
      ),
    );

    mkCuCtrl.dispose();
    mkMoiCtrl.dispose();
    xacNhanCtrl.dispose();

    if (ketQua == null || !mounted) return;
    setState(() => _dangXuLy = true);
    try {
      final msg = await _hoSoApi.doiMatKhau(
        matKhauHienTai: _coMatKhau ? ketQua.cu : null,
        matKhauMoi: ketQua.moi,
      );
      _thongBao(msg);
      await _taiHoSo();
    } catch (e) {
      _thongBao(e.toString());
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _moDoiSoDienThoai() async {
    final sdtCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final mkCtrl = TextEditingController();
    var daGuiOtp = false;
    var dangGuiOtp = false;
    var dongBoQuan = _vaiTro == 'CHU_CUA_HANG';
    String? maOtpGiaLap;

    final ketQua =
        await showDialog<
          ({String sdt, String otp, String mk, bool dongBoQuan})
        >(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, setDlg) => AlertDialog(
              title: const Text('Đổi số điện thoại đăng nhập'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_soDienThoai.isNotEmpty) ...[
                      Text(
                        'Số hiện tại: $_soDienThoai',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black54,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: sdtCtrl,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: 'Số điện thoại mới (10 số) *',
                        hintText: '09xxxxxxxx',
                        counterText: '',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: dangGuiOtp
                            ? null
                            : () async {
                                final sdt = sdtCtrl.text.trim();
                                if (!RegExp(r'^0[0-9]{9}$').hasMatch(sdt)) {
                                  _thongBao(
                                    'Số điện thoại phải gồm 10 chữ số bắt đầu bằng 0.',
                                  );
                                  return;
                                }
                                setDlg(() => dangGuiOtp = true);
                                try {
                                  final res = await _fbApi.guiMaOtpGiaLap(
                                    soDienThoai: sdt,
                                    mucDich: 'DOI_SDT',
                                  );
                                  setDlg(() {
                                    daGuiOtp = true;
                                    maOtpGiaLap = res['maOtpGiaLap']
                                        ?.toString();
                                  });
                                } catch (e) {
                                  _thongBao(e.toString());
                                } finally {
                                  setDlg(() => dangGuiOtp = false);
                                }
                              },
                        icon: const Icon(Icons.sms_outlined, size: 18),
                        label: Text(
                          dangGuiOtp
                              ? 'Đang gửi mã OTP...'
                              : (daGuiOtp ? 'Gửi lại mã OTP' : 'Gửi mã OTP'),
                        ),
                      ),
                    ),
                    if (maOtpGiaLap != null && maOtpGiaLap!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFED7AA)),
                        ),
                        child: Text(
                          'Mã OTP xác minh: $maOtpGiaLap',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _mauCam,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: 'Mã OTP 6 chữ số *',
                        counterText: '',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (_coMatKhau) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: mkCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Mật khẩu hiện tại *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                    if (_vaiTro == 'CHU_CUA_HANG') ...[
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: dongBoQuan,
                        onChanged: (v) => setDlg(() => dongBoQuan = v ?? false),
                        title: const Text(
                          'Đồng bộ luôn số điện thoại liên hệ của cửa hàng',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _mauCam),
                  onPressed: () {
                    final sdt = sdtCtrl.text.trim();
                    final otp = otpCtrl.text.trim();
                    final mk = mkCtrl.text;
                    if (!RegExp(r'^0[0-9]{9}$').hasMatch(sdt)) {
                      _thongBao('Số điện thoại mới không hợp lệ.');
                      return;
                    }
                    if (!RegExp(r'^[0-9]{6}$').hasMatch(otp)) {
                      _thongBao('Vui lòng nhập đủ 6 chữ số mã OTP.');
                      return;
                    }
                    if (_coMatKhau && mk.isEmpty) {
                      _thongBao('Vui lòng nhập mật khẩu hiện tại.');
                      return;
                    }
                    Navigator.pop(ctx, (
                      sdt: sdt,
                      otp: otp,
                      mk: mk,
                      dongBoQuan: dongBoQuan,
                    ));
                  },
                  child: const Text('Xác nhận đổi'),
                ),
              ],
            ),
          ),
        );

    sdtCtrl.dispose();
    otpCtrl.dispose();
    mkCtrl.dispose();

    if (ketQua == null || !mounted) return;
    setState(() => _dangXuLy = true);
    try {
      final otpToken = await _fbApi.xacMinhMaOtpGiaLap(
        soDienThoai: ketQua.sdt,
        maOtp: ketQua.otp,
        mucDich: 'DOI_SDT',
      );
      final msg = await _hoSoApi.doiSoDienThoai(
        idToken: otpToken,
        matKhauHienTai: _coMatKhau ? ketQua.mk : null,
        dongBoCuaHang: ketQua.dongBoQuan,
      );
      _thongBao(msg);
      await _taiHoSo();
    } catch (e) {
      _thongBao(e.toString());
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<String?> _hoiMatKhauXacNhan(String tieuDe, String moTa) async {
    final ctrl = TextEditingController();
    final kq = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tieuDe),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              moTa,
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Mật khẩu hiện tại *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _mauCam),
            onPressed: () {
              if (ctrl.text.isEmpty) {
                _thongBao('Vui lòng nhập mật khẩu hiện tại.');
                return;
              }
              Navigator.pop(ctx, ctrl.text);
            },
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return kq;
  }

  Future<void> _lienKetHoacDoiGoogle() async {
    String? matKhau;
    final canMatKhau =
        (_daLienKetGoogle || _vaiTro == 'QUAN_TRI_VIEN') && _coMatKhau;
    if (canMatKhau) {
      matKhau = await _hoiMatKhauXacNhan(
        _daLienKetGoogle ? 'Đổi tài khoản Google' : 'Liên kết Google',
        'Nhập mật khẩu hiện tại trước khi chọn tài khoản Google.',
      );
      if (matKhau == null || !mounted) return;
    }

    setState(() => _dangXuLy = true);
    try {
      await GoogleSignIn.instance.initialize();
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}

      final account = await GoogleSignIn.instance.authenticate();
      final googleIdToken = account.authentication.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        throw Exception('Không lấy được mã xác thực từ Google.');
      }

      final cred = GoogleAuthProvider.credential(idToken: googleIdToken);
      final userCred = await FirebaseAuth.instance.signInWithCredential(cred);
      final firebaseIdToken = await userCred.user?.getIdToken(true);
      if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
        throw Exception('Không lấy được Firebase ID Token.');
      }

      final msg = await _hoSoApi.lienKetGoogle(
        idToken: firebaseIdToken,
        matKhauHienTai: matKhau,
      );
      _thongBao(msg);
      await _taiHoSo();
    } catch (e) {
      _thongBao(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  Future<void> _goLienKetGoogle() async {
    if (!_coMatKhau) {
      _thongBao(
        'Bạn cần thiết lập mật khẩu đăng nhập trước khi gỡ liên kết Google.',
      );
      return;
    }

    final matKhau = await _hoiMatKhauXacNhan(
      'Gỡ liên kết Google',
      'Sau khi gỡ, bạn sẽ đăng nhập bằng số điện thoại/email và mật khẩu.',
    );
    if (matKhau == null || !mounted) return;

    setState(() => _dangXuLy = true);
    try {
      final msg = await _hoSoApi.goLienKetGoogle(matKhauHienTai: matKhau);
      _thongBao(msg);
      await _taiHoSo();
    } catch (e) {
      _thongBao(e.toString());
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _nen,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _chuDam,
        elevation: 0,
        title: const Text(
          'Bảo mật & Đăng nhập',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _dangTai
          ? const Center(child: CircularProgressIndicator(color: _mauCam))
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
                      style: FilledButton.styleFrom(backgroundColor: _mauCam),
                      onPressed: _taiHoSo,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: _mauCam,
              onRefresh: _taiHoSo,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: FoodGoTheme.cardDecoration(
                      radius: FoodGoTheme.rXl,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: FoodGoTheme.primarySoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.verified_user_rounded,
                            color: _mauCam,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _hoSo['hoTen']?.toString() ?? 'Tài khoản FoodGo',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: _chuDam,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Vai trò: ${_tenVaiTroDep(_vaiTro)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: FoodGoTheme.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _theMucBaoMat(
                    icon: Icons.phone_android_rounded,
                    mau: const Color(0xFF0284C7),
                    tieuDe: 'Số điện thoại đăng nhập',
                    giaTri: _soDienThoai.isNotEmpty
                        ? _soDienThoai
                        : 'Chưa gắn số điện thoại',
                    moTa: _vaiTro == 'SHIPPER'
                        ? 'Xác minh OTP cho số mới. Không thể đổi khi đang giao đơn.'
                        : 'Dùng để đăng nhập bằng mật khẩu hoặc mã OTP.',
                    hanhDong: FilledButton.tonal(
                      onPressed: _dangXuLy ? null : _moDoiSoDienThoai,
                      child: Text(
                        _soDienThoai.isNotEmpty ? 'Đổi SĐT' : 'Thêm SĐT',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _theMucBaoMat(
                    icon: Icons.g_mobiledata_rounded,
                    mau: const Color(0xFFDC2626),
                    tieuDe: 'Tài khoản Google',
                    giaTri: _daLienKetGoogle
                        ? (_email.isNotEmpty
                              ? 'Đã liên kết · $_email'
                              : 'Đã liên kết Google')
                        : 'Chưa liên kết Google',
                    moTa:
                        'Liên kết hoặc đổi sang tài khoản Google khác để đăng nhập nhanh.',
                    hanhDong: Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.tonal(
                          onPressed: _dangXuLy ? null : _lienKetHoacDoiGoogle,
                          child: Text(
                            _daLienKetGoogle ? 'Đổi Google' : 'Liên kết Google',
                          ),
                        ),
                        if (_daLienKetGoogle)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            onPressed: _dangXuLy ? null : _goLienKetGoogle,
                            child: const Text('Gỡ'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _theMucBaoMat(
                    icon: Icons.lock_outline_rounded,
                    mau: const Color(0xFF059669),
                    tieuDe: 'Mật khẩu đăng nhập',
                    giaTri: _coMatKhau ? 'Đã thiết lập mật khẩu' : 'Chưa đặt mật khẩu',
                    moTa: _coMatKhau
                        ? 'Nên dùng mật khẩu mạnh tối thiểu 8 ký tự.'
                        : 'Đặt mật khẩu để đăng nhập bằng SĐT/Email hoặc đổi Google an toàn.',
                    hanhDong: FilledButton.tonal(
                      onPressed: _dangXuLy ? null : _moDoiMatKhau,
                      child: Text(_coMatKhau ? 'Đổi mật khẩu' : 'Đặt mật khẩu'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _theMucBaoMat({
    required IconData icon,
    required Color mau,
    required String tieuDe,
    required String giaTri,
    required String moTa,
    required Widget hanhDong,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: FoodGoTheme.cardDecoration(radius: FoodGoTheme.rLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: mau.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: mau, size: 22),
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
                        fontSize: 15,
                        color: _chuDam,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      giaTri,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: mau,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            moTa,
            style: const TextStyle(fontSize: 12.5, color: FoodGoTheme.inkMuted),
          ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: hanhDong),
        ],
      ),
    );
  }
}
