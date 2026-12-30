import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

List<Map<String, dynamic>> dsTuyChon(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : [];
String moTaTuyChon(Map item) => [
  if ((item['tenKhauPhan'] ?? '').toString().isNotEmpty)
    item['tenKhauPhan'].toString(),
  ...dsTuyChon(item['topping'])
      .map((t) => '${t['tenTopping']} × ${t['soLuong'] ?? 1}'),
  if ((item['ghiChu'] ?? '').toString().isNotEmpty)
    'Ghi chú: ${item['ghiChu']}',
].join(' · ');

class TuyChonMonAnApiService {
  Future<Map<String, dynamic>> goi(
    int mon, {
    bool quanLy = false,
    String path = '',
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/api/tuy-chon-mon-an/${quanLy ? 'quan-ly/' : ''}$mon$path',
    );
    final headers = {'Content-Type': 'application/json; charset=utf-8'};
    if (quanLy) {
      final jwt = await const FlutterSecureStorage().read(key: 'foodgo_jwt');
      if (jwt == null || jwt.isEmpty) {
        throw Exception('Cần đăng nhập lại.');
      }
      headers['Authorization'] = 'Bearer $jwt';
    }
    final r =
        await (body == null
                ? http.get(uri, headers: headers)
                : http.put(uri, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 25));
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw Exception('Không có quyền hoặc phiên đăng nhập hết hạn.');
    }
    if (r.statusCode == 404) {
      throw Exception('Không tìm thấy món hoặc tùy chọn.');
    }
    final data = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode < 200 ||
        r.statusCode >= 300 ||
        data['thanhCong'] != true) {
      throw Exception(data['thongBao'] ?? 'Không thể xử lý tùy chọn.');
    }
    return Map<String, dynamic>.from(data['duLieu'] as Map);
  }
}
