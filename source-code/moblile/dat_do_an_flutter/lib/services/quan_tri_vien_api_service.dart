import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class QuanTriVienApiService {
  static String get _base => '${ApiConfig.baseUrl}/api/quan-tri-vien';
  static const _storage = FlutterSecureStorage();

  Future<String> _docToken() async {
    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw Exception('Phiên đăng nhập không hợp lệ. Hãy đăng nhập lại.');
    }
    return token;
  }

  dynamic _xuLyPhanHoi(http.Response response) {
    Map<String, dynamic> result;
    try {
      result = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw Exception(
        'Backend trả dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception(
        'Tài khoản không có quyền quản trị hoặc phiên đã hết hạn.',
      );
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        result['thanhCong'] != true) {
      throw Exception(
        result['thongBao']?.toString() ??
            'Yêu cầu thất bại (HTTP ${response.statusCode}).',
      );
    }
    return result['duLieu'];
  }

  Future<dynamic> get(
    String path, {
    int? page,
    Map<String, String>? query,
  }) async {
    final token = await _docToken();

    final params = <String, String>{};
    if (page != null) {
      params['page'] = '$page';
    }
    if (query != null) {
      for (final entry in query.entries) {
        final v = entry.value.trim();
        if (v.isNotEmpty) {
          params[entry.key] = v;
        }
      }
    }

    final uri = Uri.parse('$_base$path')
        .replace(queryParameters: params.isEmpty ? null : params);

    late http.Response response;
    try {
      response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw Exception('Không thể kết nối máy chủ Backend. Kiểm tra mạng và thử lại.');
    }

    return _xuLyPhanHoi(response);
  }

  Future<dynamic> post(String path, Map<String, dynamic> data) async {
    final token = await _docToken();
    late http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$_base$path'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw Exception('Không thể kết nối máy chủ Backend. Kiểm tra mạng và thử lại.');
    }
    return _xuLyPhanHoi(response);
  }

  Future<dynamic> put(String path, Map<String, dynamic> data) async {
    final token = await _docToken();
    late http.Response response;
    try {
      response = await http
          .put(
            Uri.parse('$_base$path'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw Exception('Không thể kết nối máy chủ Backend. Kiểm tra mạng và thử lại.');
    }
    return _xuLyPhanHoi(response);
  }

  Future<dynamic> delete(String path) async {
    final token = await _docToken();
    late http.Response response;
    try {
      response = await http
          .delete(
            Uri.parse('$_base$path'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw Exception('Không thể kết nối máy chủ Backend. Kiểm tra mạng và thử lại.');
    }
    return _xuLyPhanHoi(response);
  }

  // =========================================================================
  // QUAN LY DANH MUC HE THONG (MaCuaHang = NULL)
  // =========================================================================
  Future<List<Map<String, dynamic>>> danhSachDanhMucHeThong() async {
    final res = await get('/danh-muc');
    return (res as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> themDanhMucHeThong({
    required String tenDanhMuc,
    String? moTa,
    int? thuTu,
  }) async {
    final res = await post('/danh-muc', {
      'tenDanhMuc': tenDanhMuc.trim(),
      'moTa': moTa?.trim(),
      if (thuTu != null) 'thuTu': thuTu,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  Future<Map<String, dynamic>> suaDanhMucHeThong(
    int maDanhMuc, {
    required String tenDanhMuc,
    String? moTa,
    int? thuTu,
  }) async {
    final res = await put('/danh-muc/$maDanhMuc', {
      'tenDanhMuc': tenDanhMuc.trim(),
      'moTa': moTa?.trim(),
      if (thuTu != null) 'thuTu': thuTu,
    });
    return res is Map ? Map<String, dynamic>.from(res) : {};
  }

  Future<void> xoaDanhMucHeThong(int maDanhMuc) async {
    await delete('/danh-muc/$maDanhMuc');
  }

  Future<Map<String, dynamic>> chiTietDonHang(int maDonHang) async {
    final res = await get('/don-hang/$maDonHang');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    throw Exception('Dữ liệu chi tiết đơn hàng không hợp lệ.');
  }

  Future<List<Map<String, dynamic>>> danhSachHoSoCuaHang({
    int page = 1,
    String trangThai = 'CHO_DUYET',
  }) async {
    final res = await get(
      '/cua-hang/cho-duyet',
      page: page,
      query: {'trangThai': trangThai},
    );
    return (res as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> chiTietHoSoCuaHang(int maNguoiDung) async {
    final res = await get('/cua-hang/$maNguoiDung');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    throw Exception('Dữ liệu hồ sơ cửa hàng không hợp lệ.');
  }

  Future<void> duyetHoSoCuaHang(
    int maNguoiDung, {
    required String trangThai,
    String? lyDoTuChoi,
  }) async {
    await put('/cua-hang/$maNguoiDung/duyet', {
      'trangThai': trangThai,
      if (lyDoTuChoi != null && lyDoTuChoi.trim().isNotEmpty)
        'lyDoTuChoi': lyDoTuChoi.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> danhSachHoSoShipper({
    int page = 1,
    String trangThai = 'CHO_DUYET',
  }) async {
    final res = await get(
      '/shipper/cho-duyet',
      page: page,
      query: {'trangThai': trangThai},
    );
    return (res as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> chiTietHoSoShipper(int maNguoiDung) async {
    final res = await get('/shipper/$maNguoiDung');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    throw Exception('Dữ liệu hồ sơ Shipper không hợp lệ.');
  }

  Future<void> duyetHoSoShipper(
    int maNguoiDung, {
    required String trangThai,
    String? lyDoTuChoi,
  }) async {
    await put('/shipper/$maNguoiDung/duyet', {
      'trangThai': trangThai,
      if (lyDoTuChoi != null && lyDoTuChoi.trim().isNotEmpty)
        'lyDoTuChoi': lyDoTuChoi.trim(),
    });
  }

  Future<({Uint8List bytes, String contentType})> taiGiayTo({
    required bool laCuaHang,
    required int maNguoiDung,
    required String loai,
  }) async {
    final token = await _docToken();
    final nhom = laCuaHang ? 'cua-hang' : 'shipper';
    final uri = Uri.parse('$_base/$nhom/$maNguoiDung/giay-to/$loai');

    late http.Response response;
    try {
      response = await http
          .get(uri, headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 25));
    } catch (_) {
      throw Exception('Không thể tải tệp giấy tờ từ Backend.');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception('Không có quyền xem giấy tờ hoặc phiên đã hết hạn.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String msg = 'Không tải được giấy tờ (HTTP ${response.statusCode}).';
      try {
        final j = jsonDecode(utf8.decode(response.bodyBytes));
        if (j is Map && j['thongBao'] != null) {
          msg = j['thongBao'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }

    final contentType =
        (response.headers['content-type'] ?? 'application/octet-stream')
            .toLowerCase();
    return (bytes: response.bodyBytes, contentType: contentType);
  }
}
