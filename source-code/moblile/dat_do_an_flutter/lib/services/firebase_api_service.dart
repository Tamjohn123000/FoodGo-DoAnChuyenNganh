import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';

import '../config/api_config.dart';

class FirebaseApiException implements Exception {
  final int? statusCode;
  final String thongBao;
  final String? maLoi;

  FirebaseApiException({this.statusCode, required this.thongBao, this.maLoi});
  @override
  String toString() => thongBao;
}

class FirebaseApiService {
  // Chỉ cho Android debug qua USB + adb reverse. Production cần HTTPS.
  static String get _baseUrl => ApiConfig.baseUrl;
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    int expectedStatus = 200,
    Set<int>? acceptedStatuses,
    bool luuJwt = false,
    bool jwtKhongBatBuoc = false,
    bool traEnvelope = false,
  }) async {
    http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$_baseUrl/api/tai-khoan/$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 25));
    } catch (e, stackTrace) {
      print('===== FOODGO API CONNECTION ERROR =====');
      print('URL: $_baseUrl/api/tai-khoan/$path');
      print('ERROR TYPE: ${e.runtimeType}');
      print('ERROR: $e');
      print(stackTrace);

      throw FirebaseApiException(
        thongBao: 'Không thể kết nối Backend FoodGo: ${e.toString()}',
      );
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        thongBao: 'Backend trả về dữ liệu không hợp lệ.',
      );
    }
    final statusHopLe =
        acceptedStatuses?.contains(response.statusCode) ??
        response.statusCode == expectedStatus;

    if (!statusHopLe || data['thanhCong'] != true) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        maLoi: data['maLoi']?.toString(),
        thongBao: data['thongBao']?.toString() ?? 'Yêu cầu không thành công.',
      );
    }
    final result = data['duLieu'];
    if (luuJwt) {
      final coJwt =
          result is Map<String, dynamic> &&
          result['token'] is String &&
          (result['token'] as String).isNotEmpty;

      if (!coJwt) {
        if (!jwtKhongBatBuoc) {
          throw FirebaseApiException(
            thongBao: 'Backend chưa trả về JWT hợp lệ.',
          );
        }
      } else {
        final vaiTro = result['vaiTro']?.toString().trim();

        if (vaiTro == null || vaiTro.isEmpty) {
          throw FirebaseApiException(
            thongBao: 'Backend chưa trả về vai trò tài khoản.',
          );
        }

        await _storage.write(
          key: 'foodgo_jwt',
          value: result['token'] as String,
        );

        await _storage.write(
          key: 'foodgo_user_id',
          value: '${result['maNguoiDung']}',
        );

        await _storage.write(key: 'foodgo_role', value: vaiTro);
      }
    }

    if (traEnvelope) return data;

    return result is Map<String, dynamic> ? result : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> dangNhapFirebase() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw FirebaseApiException(thongBao: 'Bạn chưa đăng nhập Firebase.');
    }
    final idToken = await user.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw FirebaseApiException(
        thongBao: 'Không lấy được mã xác thực Firebase.',
      );
    }
    return _post('dang-nhap-firebase', {'idToken': idToken}, luuJwt: true);
  }

  Future<Map<String, dynamic>> dangNhapMatKhau({
    required String taiKhoan,
    required String matKhau,
  }) async {
    return _post('dang-nhap', {
      'taiKhoan': taiKhoan,
      'matKhau': matKhau,
    }, luuJwt: true);
  }

  /// Gửi mã OTP giả lập 6 chữ số về số điện thoại theo mục đích:
  /// DANG_KY | DANG_NHAP | QUEN_MAT_KHAU.
  Future<Map<String, dynamic>> guiMaOtpGiaLap({
    required String soDienThoai,
    required String mucDich,
  }) async {
    return _post('otp/gui', {
      'soDienThoai': soDienThoai,
      'mucDich': mucDich,
    });
  }

  /// Xác minh mã OTP giả lập 6 chữ số và nhận token xác minh OTP (hiệu lực 15 phút).
  Future<String> xacMinhMaOtpGiaLap({
    required String soDienThoai,
    required String maOtp,
    required String mucDich,
  }) async {
    final res = await _post('otp/xac-minh', {
      'soDienThoai': soDienThoai,
      'maOtp': maOtp,
      'mucDich': mucDich,
    });
    final token = res['idToken']?.toString() ?? '';
    if (token.isEmpty) {
      throw FirebaseApiException(
        thongBao: 'Backend không trả về mã phiên xác minh OTP hợp lệ.',
      );
    }
    return token;
  }

  /// Đăng nhập tài khoản FoodGo bằng token đã xác minh OTP số điện thoại.
  Future<Map<String, dynamic>> dangNhapOtp({required String idToken}) async {
    return _post('dang-nhap-otp', {'idToken': idToken}, luuJwt: true);
  }

  Future<Map<String, dynamic>> dangKyOtp({
    required String idToken,
    required String hoTen,
    required String matKhau,
    required String vaiTro,
  }) async {
    return _post(
      'dang-ky-otp',
      {
        'idToken': idToken,
        'hoTen': hoTen,
        'matKhau': matKhau,
        'vaiTro': vaiTro,
      },
      acceptedStatuses: {201, 202},
      luuJwt: true,
      jwtKhongBatBuoc: true,
      traEnvelope: true,
    );
  }

  Future<Map<String, dynamic>> dangKyShipper({
    required String idToken,
    required String hoTen,
    required String matKhau,
    required PlatformFile cccdMatTruoc,
    required PlatformFile cccdMatSau,
    required PlatformFile giayPhepLaiXe,
    required PlatformFile giayDangKyXe,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/api/tai-khoan/dang-ky-shipper'),
    );

    request.headers['Accept'] = 'application/json';

    request.fields.addAll({
      'IdToken': idToken,
      'HoTen': hoTen,
      'MatKhau': matKhau,
    });

    final danhSachFile = <String, PlatformFile>{
      'CCCDMatTruoc': cccdMatTruoc,
      'CCCDMatSau': cccdMatSau,
      'GiayPhepLaiXe': giayPhepLaiXe,
      'GiayDangKyXe': giayDangKyXe,
    };

    for (final item in danhSachFile.entries) {
      final file = item.value;
      final bytes = await file.readAsBytes();

      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw FirebaseApiException(
          thongBao: 'Dung lượng tệp ${file.name} không hợp lệ.',
        );
      }

      request.files.add(
        http.MultipartFile.fromBytes(item.key, bytes, filename: file.name),
      );
    }

    final client = http.Client();
    late http.Response response;

    try {
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 90));
    } catch (_) {
      throw FirebaseApiException(
        thongBao:
            'Không nhận được phản hồi từ Backend. '
            'Hãy kiểm tra kết nối và trạng thái hồ sơ trước khi thử lại.',
      );
    } finally {
      client.close();
    }

    Map<String, dynamic> data;

    try {
      data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        thongBao: 'Backend trả về dữ liệu không hợp lệ.',
      );
    }

    if (response.statusCode != 202 ||
        data['thanhCong'] != true ||
        data['choDuyet'] != true) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        maLoi: data['maLoi']?.toString(),
        thongBao: data['thongBao']?.toString() ?? 'Đăng ký Shipper thất bại.',
      );
    }

    // Shipper chưa được duyệt nên không lưu JWT.
    await _storage.delete(key: 'foodgo_jwt');
    await _storage.delete(key: 'foodgo_user_id');
    await _storage.delete(key: 'foodgo_role');

    return data;
  }

  Future<Map<String, dynamic>> dangKyChuCuaHang({
    required String idToken,
    required String hoTen,
    required String matKhau,
    required String tenCuaHang,
    required String diaChi,
    required String maSoThue,
    required PlatformFile cccdMatTruoc,
    required PlatformFile cccdMatSau,
    required PlatformFile giayPhepKinhDoanh,
    required PlatformFile giayATTP,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/api/tai-khoan/dang-ky-chu-cua-hang'),
    );

    request.headers['Accept'] = 'application/json';

    request.fields.addAll({
      'IdToken': idToken,
      'HoTen': hoTen,
      'MatKhau': matKhau,
      'TenCuaHang': tenCuaHang,
      'DiaChi': diaChi,
      'MaSoThue': maSoThue,
    });

    final danhSachFile = <String, PlatformFile>{
      'CCCDMatTruoc': cccdMatTruoc,
      'CCCDMatSau': cccdMatSau,
      'GiayPhepKinhDoanh': giayPhepKinhDoanh,
      'GiayATTP': giayATTP,
    };

    for (final item in danhSachFile.entries) {
      final file = item.value;
      final bytes = await file.readAsBytes();

      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw FirebaseApiException(
          thongBao: 'Dung lượng tệp ${file.name} không hợp lệ.',
        );
      }

      request.files.add(
        http.MultipartFile.fromBytes(item.key, bytes, filename: file.name),
      );
    }

    final client = http.Client();
    late http.Response response;

    try {
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 90));
    } catch (_) {
      throw FirebaseApiException(
        thongBao:
            'Không nhận được phản hồi từ Backend. '
            'Hãy kiểm tra kết nối và trạng thái hồ sơ trước khi thử lại.',
      );
    } finally {
      client.close();
    }

    Map<String, dynamic> data;

    try {
      data = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        thongBao: 'Backend trả về dữ liệu không hợp lệ.',
      );
    }

    if (response.statusCode != 202 ||
        data['thanhCong'] != true ||
        data['choDuyet'] != true) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        maLoi: data['maLoi']?.toString(),
        thongBao:
            data['thongBao']?.toString() ?? 'Đăng ký chủ cửa hàng thất bại.',
      );
    }

    // chủ cửa hàng chưa được duyệt nên không lưu JWT.
    await _storage.delete(key: 'foodgo_jwt');
    await _storage.delete(key: 'foodgo_user_id');
    await _storage.delete(key: 'foodgo_role');

    return data;
  }

  Future<void> datLaiMatKhauOtp({
    required String idToken,
    required String matKhauMoi,
  }) async {
    await _post('dat-lai-mat-khau-otp', {
      'idToken': idToken,
      'matKhauMoi': matKhauMoi,
    });
    await _storage.delete(key: 'foodgo_jwt');
    await _storage.delete(key: 'foodgo_user_id');
  }

  Future<String?> docJwt() => _storage.read(key: 'foodgo_jwt');

  // Lưu trạng thái onboarding để chỉ hiển thị ở lần mở ứng dụng đầu tiên.
  Future<bool> docTrangThaiGioiThieu() async {
    return await _storage.read(key: 'foodgo_onboarding_done') == 'true';
  }

  Future<void> luuTrangThaiGioiThieu(bool daHoanThanh) async {
    await _storage.write(
      key: 'foodgo_onboarding_done',
      value: daHoanThanh ? 'true' : 'false',
    );
  }

  Future<Map<String, dynamic>> kiemTraPhienDangNhap() async {
    final token = await docJwt();

    if (token == null || token.isEmpty) {
      throw FirebaseApiException(thongBao: 'Chưa có phiên đăng nhập.');
    }

    late http.Response response;

    try {
      response = await http
          .get(
            Uri.parse('$_baseUrl/api/kiem-tra-phan-quyen/thong-tin'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw FirebaseApiException(
        thongBao: 'Không thể kết nối Backend để kiểm tra đăng nhập.',
      );
    }

    if (response.statusCode == 401) {
      await _storage.delete(key: 'foodgo_jwt');
      await _storage.delete(key: 'foodgo_user_id');
      await _storage.delete(key: 'foodgo_role');

      throw FirebaseApiException(
        statusCode: 401,
        thongBao: 'Phiên đăng nhập đã hết hạn.',
      );
    }

    if (response.statusCode != 200) {
      throw FirebaseApiException(
        statusCode: response.statusCode,
        thongBao: 'Không thể xác minh phiên đăng nhập.',
      );
    }

    final data = Map<String, dynamic>.from(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map,
    );

    if (data['thanhCong'] != true || data['duLieu'] is! Map) {
      throw FirebaseApiException(
        thongBao: 'Thông tin phiên đăng nhập không hợp lệ.',
      );
    }

    final result = Map<String, dynamic>.from(data['duLieu']);
    final vaiTro = result['vaiTro']?.toString().trim().toUpperCase();
    final maNguoiDung = result['maNguoiDung']?.toString();

    const vaiTroHopLe = {
      'KHACH_HANG',
      'CHU_CUA_HANG',
      'SHIPPER',
      'QUAN_TRI_VIEN',
    };

    if (vaiTro == null ||
        !vaiTroHopLe.contains(vaiTro) ||
        maNguoiDung == null ||
        maNguoiDung.isEmpty) {
      throw FirebaseApiException(
        thongBao: 'Thông tin tài khoản hoặc vai trò không hợp lệ.',
      );
    }

    await _storage.write(key: 'foodgo_role', value: vaiTro);
    await _storage.write(key: 'foodgo_user_id', value: maNguoiDung);

    return result;
  }

  Future<void> dangXuat() async {
    await _storage.delete(key: 'foodgo_jwt');
    await _storage.delete(key: 'foodgo_user_id');
    await _storage.delete(key: 'foodgo_role');
    await FirebaseAuth.instance.signOut();
  }
}
