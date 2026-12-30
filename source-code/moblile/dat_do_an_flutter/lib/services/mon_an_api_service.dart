import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

/// Chỉ dùng cho Android debug qua USB + adb reverse tcp:5224 tcp:5224.
/// Khi triển khai thực tế, đổi sang URL HTTPS của Backend.
class MonAnApiService {
  static String get baseUrl => ApiConfig.baseUrl;

  Future<List<Map<String, dynamic>>> layDanhMuc() async {
    return _layDanhSach('/api/danh-muc');
  }

  String _ghepQuery(String path, Map<String, String> params) {
    if (params.isEmpty) return path;
    final query = Uri(queryParameters: params).query;
    return '$path?$query';
  }

  Future<List<Map<String, dynamic>>> layCuaHang({
    double? viDo,
    double? kinhDo,
    double banKinhKm = 10,
    int? kichThuocTrang,
  }) async {
    final params = <String, String>{};
    if (viDo != null && kinhDo != null) {
      params['viDo'] = viDo.toStringAsFixed(6);
      params['kinhDo'] = kinhDo.toStringAsFixed(6);
      params['banKinhKm'] = banKinhKm.toString();
    }
    if (kichThuocTrang != null) {
      params['kichThuocTrang'] = kichThuocTrang.toString();
    }
    return _layDanhSach(_ghepQuery('/api/cua-hang', params));
  }

  Future<List<Map<String, dynamic>>> layMonAn({
    double? viDo,
    double? kinhDo,
    double banKinhKm = 10,
    int? kichThuocTrang,
  }) async {
    final params = <String, String>{};
    if (viDo != null && kinhDo != null) {
      params['viDo'] = viDo.toStringAsFixed(6);
      params['kinhDo'] = kinhDo.toStringAsFixed(6);
      params['banKinhKm'] = banKinhKm.toString();
    }
    if (kichThuocTrang != null) {
      params['kichThuocTrang'] = kichThuocTrang.toString();
    }
    return _layDanhSach(_ghepQuery('/api/mon-an', params));
  }

  Future<List<Map<String, dynamic>>> timMonAn(
    String tuKhoa, {
    double? viDo,
    double? kinhDo,
    double banKinhKm = 10,
    int? kichThuocTrang,
  }) async {
    final params = <String, String>{'tuKhoa': tuKhoa};
    if (viDo != null && kinhDo != null) {
      params['viDo'] = viDo.toStringAsFixed(6);
      params['kinhDo'] = kinhDo.toStringAsFixed(6);
      params['banKinhKm'] = banKinhKm.toString();
    }
    if (kichThuocTrang != null) {
      params['kichThuocTrang'] = kichThuocTrang.toString();
    }
    return _layDanhSach(_ghepQuery('/api/mon-an/tim-kiem', params));
  }

  Future<Map<String, dynamic>> layChiTietMonAn(int id) async {
    final payload = await _get('/api/mon-an/$id');
    final data = payload['duLieu'];
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const MonAnApiException('Dữ liệu chi tiết món ăn không hợp lệ.');
  }

  Future<List<Map<String, dynamic>>> _layDanhSach(String path) async {
    final payload = await _get(path);
    final data = payload['duLieu'];
    if (data is! List) {
      throw const MonAnApiException('Backend trả về danh sách không hợp lệ.');
    }
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> _get(String path) async {
    late http.Response response;
    try {
      response = await http
          .get(Uri.parse('$baseUrl$path'))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const MonAnApiException(
        'Không kết nối được Backend FoodGo. Kiểm tra API cổng 5224 và USB.',
      );
    }
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) throw const FormatException('JSON không hợp lệ');
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw const MonAnApiException('Backend trả về dữ liệu không hợp lệ.');
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['thanhCong'] != true) {
      throw MonAnApiException(
        payload['thongBao']?.toString() ??
            'Không tải được dữ liệu (HTTP ${response.statusCode}).',
      );
    }
    return payload;
  }
}

class MonAnApiException implements Exception {
  final String message;
  const MonAnApiException(this.message);
  @override
  String toString() => message;
}

String giaTienVietNam(dynamic value) {
  final num amount = value is num
      ? value
      : num.tryParse(value?.toString() ?? '') ?? 0;
  final digits = amount.round().toString();
  final output = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) output.write('.');
    output.write(digits[i]);
  }
  return '${output.toString()}đ';
}
