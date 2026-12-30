import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class HoSoCaNhanApiException implements Exception {
  final String thongBao;

  const HoSoCaNhanApiException(this.thongBao);

  @override
  String toString() => thongBao;
}

/// API hồ sơ cá nhân & đổi ảnh đại diện dùng chung cho cả 4 vai trò:
/// KHACH_HANG, CHU_CUA_HANG, SHIPPER, QUAN_TRI_VIEN.
class HoSoCaNhanApiService {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/ho-so-ca-nhan';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<String> _docToken() async {
    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw const HoSoCaNhanApiException(
        'Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn.',
      );
    }
    return token;
  }

  Future<Map<String, dynamic>> layHoSo() async {
    final token = await _docToken();
    final uri = Uri.parse(_baseUrl);

    http.Response response;
    try {
      response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const HoSoCaNhanApiException(
        'Không thể kết nối Backend FoodGo để tải hồ sơ cá nhân.',
      );
    }

    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException();
      }
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw HoSoCaNhanApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['thanhCong'] != true ||
        payload['duLieu'] is! Map) {
      throw HoSoCaNhanApiException(
        payload['thongBao']?.toString() ?? 'Không tải được hồ sơ cá nhân.',
      );
    }

    return Map<String, dynamic>.from(payload['duLieu'] as Map);
  }

  Future<String> uploadAnhDaiDien(Uint8List bytes, String tenFile) async {
    if (bytes.isEmpty) {
      throw const HoSoCaNhanApiException('File ảnh đang trống.');
    }
    if (tenFile.trim().isEmpty) {
      throw const HoSoCaNhanApiException('Tên file ảnh không hợp lệ.');
    }

    final token = await _docToken();
    final uri = Uri.parse('$_baseUrl/anh-dai-dien');

    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        })
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: tenFile),
        );

      final streamed = await request.send().timeout(
        const Duration(seconds: 60),
      );
      final response = await http.Response.fromStream(streamed);

      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw HoSoCaNhanApiException(
          'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
        );
      }

      if (decoded is! Map) {
        throw const HoSoCaNhanApiException(
          'Backend trả về dữ liệu không hợp lệ.',
        );
      }

      final payload = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          payload['thanhCong'] != true) {
        throw HoSoCaNhanApiException(
          payload['thongBao']?.toString() ??
              'Tải ảnh đại diện thất bại (HTTP ${response.statusCode}).',
        );
      }

      final duLieu = payload['duLieu'];
      String? url;
      if (duLieu is Map) {
        url = duLieu['anhDaiDien']?.toString();
        if (url == null || url.trim().isEmpty) {
          url = duLieu['hinhAnh']?.toString();
        }
      }
      if (url == null || url.trim().isEmpty) {
        throw const HoSoCaNhanApiException(
          'Backend không trả về đường dẫn ảnh hợp lệ.',
        );
      }
      return url.trim();
    } on HoSoCaNhanApiException {
      rethrow;
    } catch (_) {
      throw const HoSoCaNhanApiException(
        'Không thể tải ảnh đại diện lên Backend FoodGo.',
      );
    }
  }

  Future<Map<String, dynamic>> _guiJson(
    String method,
    String subPath,
    Map<String, dynamic> body,
  ) async {
    final token = await _docToken();
    final uri = Uri.parse('$_baseUrl$subPath');

    late http.Response response;
    try {
      final headers = {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=utf-8',
        'Authorization': 'Bearer $token',
      };
      if (method == 'POST') {
        response = await http
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 25));
      } else {
        response = await http
            .put(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 25));
      }
    } catch (_) {
      throw const HoSoCaNhanApiException(
        'Không thể kết nối Backend FoodGo. Vui lòng kiểm tra mạng.',
      );
    }

    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) throw const FormatException();
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw HoSoCaNhanApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['thanhCong'] != true) {
      throw HoSoCaNhanApiException(
        payload['thongBao']?.toString() ??
            'Thao tác thất bại (HTTP ${response.statusCode}).',
      );
    }

    return payload;
  }

  Future<String> doiMatKhau({
    String? matKhauHienTai,
    required String matKhauMoi,
  }) async {
    final res = await _guiJson('PUT', '/doi-mat-khau', {
      if (matKhauHienTai != null && matKhauHienTai.isNotEmpty)
        'matKhauHienTai': matKhauHienTai,
      'matKhauMoi': matKhauMoi,
    });
    return res['thongBao']?.toString() ?? 'Cập nhật mật khẩu thành công.';
  }

  Future<String> doiSoDienThoai({
    required String idToken,
    String? matKhauHienTai,
    bool dongBoCuaHang = false,
  }) async {
    final res = await _guiJson('PUT', '/doi-so-dien-thoai', {
      'idToken': idToken,
      if (matKhauHienTai != null && matKhauHienTai.isNotEmpty)
        'matKhauHienTai': matKhauHienTai,
      'dongBoCuaHang': dongBoCuaHang,
    });
    return res['thongBao']?.toString() ?? 'Đã đổi số điện thoại thành công.';
  }

  Future<String> lienKetGoogle({
    required String idToken,
    String? matKhauHienTai,
  }) async {
    final res = await _guiJson('PUT', '/lien-ket-google', {
      'idToken': idToken,
      if (matKhauHienTai != null && matKhauHienTai.isNotEmpty)
        'matKhauHienTai': matKhauHienTai,
    });
    return res['thongBao']?.toString() ??
        'Đã cập nhật tài khoản Google thành công.';
  }

  Future<String> goLienKetGoogle({required String matKhauHienTai}) async {
    final res = await _guiJson('POST', '/go-lien-ket-google', {
      'matKhauHienTai': matKhauHienTai,
    });
    return res['thongBao']?.toString() ?? 'Đã gỡ liên kết tài khoản Google.';
  }
}
