import 'dart:convert';

import 'package:http/http.dart' as http;

import 'firebase_api_service.dart';
import 'mon_an_api_service.dart';

class KhachHangApiService {
  Future<dynamic> _gui(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final jwt = await FirebaseApiService().docJwt();
    if (jwt == null || jwt.isEmpty) throw Exception('Vui lòng đăng nhập lại.');
    final request = http.Request(
      method,
      Uri.parse('${MonAnApiService.baseUrl}$path'),
    );
    request.headers.addAll({
      'Authorization': 'Bearer $jwt',
      'Content-Type': 'application/json',
    });
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(await request.send())
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 401) {
      throw Exception('Phiên đăng nhập đã hết hạn.');
    }
    if (response.statusCode == 403) {
      throw Exception('Tài khoản không có quyền thực hiện.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map ||
        response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['thanhCong'] != true) {
      throw Exception(
        data is Map
            ? data['thongBao'] ?? 'HTTP ${response.statusCode}'
            : 'HTTP ${response.statusCode}',
      );
    }
    return data['duLieu'];
  }

  Future<List<Map<String, dynamic>>> _ds(String path) async =>
      (await _gui(path) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  Future<List<Map<String, dynamic>>> monYeuThich() =>
      _ds('/api/mon-an-yeu-thich');
  Future<List<Map<String, dynamic>>> cuaHangTheoDoi() =>
      _ds('/api/theo-doi-cua-hang');
  Future<List<Map<String, dynamic>>> danhSachDiaChi() => _ds('/api/dia-chi');
  Future<void> luuMon(int id, bool luu) async {
    await _gui('/api/mon-an-yeu-thich/$id', method: luu ? 'PUT' : 'DELETE');
  }

  Future<void> luuCuaHang(int id, bool luu) async {
    await _gui('/api/theo-doi-cua-hang/$id', method: luu ? 'PUT' : 'DELETE');
  }

  Future<Map<String, dynamic>> hoSo() async =>
      Map<String, dynamic>.from(await _gui('/api/ho-so-ca-nhan') as Map);
  Future<void> capNhatHoTen(String ten) async {
    await _gui('/api/ho-so-ca-nhan', method: 'PUT', body: {'hoTen': ten});
  }
}
