import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class GioHangApiException implements Exception {
  final String thongBao;
  GioHangApiException(this.thongBao);
  @override
  String toString() => thongBao;
}

class GioHangApiService {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/gio-hang';
  static const _storage = FlutterSecureStorage();

  Future<dynamic> _request(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw GioHangApiException('Bạn cần đăng nhập để sử dụng giỏ hàng.');
    }
    http.Response response;
    final uri = Uri.parse('$_baseUrl$path');
    final headers = <String, String>{
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    try {
      if (method == 'GET') {
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 25));
      } else if (method == 'POST') {
        response = await http
            .post(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 25));
      } else if (method == 'PUT') {
        response = await http
            .put(uri, headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 25));
      } else if (method == 'DELETE') {
        response = await http
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 25));
      } else {
        throw GioHangApiException('Phương thức không hợp lệ.');
      }
    } on GioHangApiException {
      rethrow;
    } catch (_) {
      throw GioHangApiException(
        'Không kết nối được Backend FoodGo. Kiểm tra API và USB.',
      );
    }
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw GioHangApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['thanhCong'] != true) {
      if (response.statusCode == 401) {
        throw GioHangApiException(
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng xuất và đăng nhập lại.',
        );
      }
      if (response.statusCode == 403) {
        throw GioHangApiException(
          'Tài khoản hiện tại không có quyền sử dụng giỏ hàng khách hàng.',
        );
      }
      throw GioHangApiException(
        decoded['thongBao']?.toString() ?? 'Không thể xử lý yêu cầu.',
      );
    }
    return decoded['duLieu'];
  }

  Future<List<Map<String, dynamic>>> layGioHang() async {
    final result = await _request('GET', '');
    if (result is! List) {
      throw GioHangApiException('Dữ liệu giỏ hàng không hợp lệ.');
    }
    return result
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> themMon(
    int maMonAn,
    int soLuong, {
    String? ghiChu,
    int? maKhauPhan,
    List<int> maToppings = const [],
    Map<int, int>? toppings,
  }) async {
    await _request('POST', '/them-mon', {
      'maMonAn': maMonAn,
      'soLuong': soLuong,
      'ghiChu': ghiChu,
      'maKhauPhan': maKhauPhan,
      'maToppings': maToppings,
      if (toppings != null)
        'toppings': toppings.entries
            .map((e) => {'maTopping': e.key, 'soLuong': e.value})
            .toList(),
    });
  }

  Future<void> capNhat(int maChiTietGio, int soLuong) async {
    await _request('PUT', '/chi-tiet/$maChiTietGio', {'soLuong': soLuong});
  }


  Future<void> capNhatTuyChon(
    int maChiTietGio, {
    int? maKhauPhan,
    List<int> maToppings = const [],
    Map<int, int>? toppings,
    String? ghiChu,
    int? soLuong,
  }) async {
    await _request('PUT', '/chi-tiet/$maChiTietGio/tuy-chon', {
      'maKhauPhan': maKhauPhan,
      'maToppings': maToppings,
      if (toppings != null)
        'toppings': toppings.entries
            .map((e) => {'maTopping': e.key, 'soLuong': e.value})
            .toList(),
      'ghiChu': ghiChu,
      if (soLuong != null) 'soLuong': soLuong,
    });
  }

  Future<void> xoaMon(int maChiTietGio) async {
    await _request('DELETE', '/chi-tiet/$maChiTietGio');
  }

  Future<void> xoaGioHang(int maGioHang) async {
    await _request('DELETE', '/$maGioHang');
  }
}
