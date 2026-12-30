import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class KhuyenMaiApiService {
  static String get _base => '${ApiConfig.baseUrl}/api/khuyen-mai';
  static const _storage = FlutterSecureStorage();

  Future<String?> _docToken() => _storage.read(key: 'foodgo_jwt');

  Future<Map<String, dynamic>> _guiDayDu(
    String method,
    String path, {
    bool batBuocDangNhap = false,
    String? thongBao403,
  }) async {
    final token = await _docToken();
    if (batBuocDangNhap && (token == null || token.isEmpty)) {
      throw Exception('Bạn cần đăng nhập để thực hiện thao tác này.');
    }

    final uri = Uri.parse('$_base$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    late http.Response res;
    try {
      switch (method) {
        case 'GET':
          res = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
        case 'POST':
          res = await http
              .post(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
        case 'DELETE':
          res = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
        default:
          throw Exception('Phương thức không hỗ trợ.');
      }
    } catch (_) {
      throw Exception('Không thể kết nối Backend FoodGo. Kiểm tra API và cáp USB.');
    }

    Map<String, dynamic> json;
    try {
      json = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(res.bodyBytes)) as Map,
      );
    } catch (_) {
      throw Exception('Backend trả dữ liệu không hợp lệ (HTTP ${res.statusCode}).');
    }

    if (res.statusCode == 401) {
      throw Exception('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.');
    }
    if (res.statusCode == 403) {
      throw Exception(
        thongBao403 ?? 'Chức năng lưu mã chỉ áp dụng cho tài khoản khách hàng.',
      );
    }
    if (res.statusCode < 200 ||
        res.statusCode >= 300 ||
        json['thanhCong'] != true) {
      throw Exception(
        json['thongBao']?.toString() ??
            'Yêu cầu không thành công (HTTP ${res.statusCode}).',
      );
    }
    return json;
  }

  Future<dynamic> _gui(
    String method,
    String path, {
    bool batBuocDangNhap = false,
  }) async {
    final json = await _guiDayDu(
      method,
      path,
      batBuocDangNhap: batBuocDangNhap,
    );
    return json['duLieu'];
  }

  List<Map<String, dynamic>> _epDanhSach(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> danhSachVoucherSan({
    bool baoGomCuaHang = false,
  }) async {
    final path = baoGomCuaHang ? '/san?baoGomCuaHang=true' : '/san';
    final data = await _gui('GET', path, batBuocDangNhap: false);
    return _epDanhSach(data);
  }

  Future<List<Map<String, dynamic>>> danhSachVoucherDaLuu() async {
    final data = await _gui('GET', '/da-luu', batBuocDangNhap: true);
    return _epDanhSach(data);
  }

  Future<void> luuVoucher(int maKhuyenMai) async {
    await _gui('POST', '/$maKhuyenMai/luu', batBuocDangNhap: true);
  }

  Future<void> boLuuVoucher(int maKhuyenMai) async {
    await _gui('DELETE', '/$maKhuyenMai/luu', batBuocDangNhap: true);
  }

  Future<String> xoaKhuyenMai(int maKhuyenMai, {int? maCuaHang}) async {
    final query = maCuaHang == null ? '' : '?maCuaHang=$maCuaHang';
    final json = await _guiDayDu(
      'DELETE',
      '/quan-ly/$maKhuyenMai$query',
      batBuocDangNhap: true,
      thongBao403: 'Bạn không có quyền xóa mã khuyến mãi này.',
    );
    return json['thongBao']?.toString() ?? 'Đã xóa mã khuyến mãi.';
  }
}
