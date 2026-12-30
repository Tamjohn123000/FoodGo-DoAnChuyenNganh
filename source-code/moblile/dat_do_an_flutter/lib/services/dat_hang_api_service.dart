import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class DatHangApiException implements Exception {
  final String thongBao;

  const DatHangApiException(this.thongBao);

  @override
  String toString() => thongBao;
}

class DatHangApiService {
  static String get _url => '${ApiConfig.baseUrl}/api';
  static const _storage = FlutterSecureStorage();

  Future<dynamic> _goi(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await _storage.read(key: 'foodgo_jwt');

    if (token == null || token.isEmpty) {
      throw const DatHangApiException(
        'Bạn cần đăng nhập để sử dụng chức năng này.',
      );
    }

    final uri = Uri.parse('$_url$path');

    final headers = {
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json; charset=utf-8',
    };

    late http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 25));
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: jsonEncode(body))
              .timeout(const Duration(seconds: 25));
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: jsonEncode(body))
              .timeout(const Duration(seconds: 25));
        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 25));
        default:
          throw const DatHangApiException('Phương thức API không hợp lệ.');
      }
    } on DatHangApiException {
      rethrow;
    } catch (_) {
      throw const DatHangApiException(
        'Không thể kết nối Backend FoodGo. Kiểm tra API và cáp USB.',
      );
    }

    Map<String, dynamic> json;

    try {
      json = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw DatHangApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        json['thanhCong'] != true) {
      if (response.statusCode == 401) {
        throw const DatHangApiException(
          'Phiên đăng nhập hết hạn. Hãy đăng xuất và đăng nhập lại.',
        );
      }

      if (response.statusCode == 403) {
        throw const DatHangApiException(
          'Tài khoản này không có quyền sử dụng chức năng.',
        );
      }

      throw DatHangApiException(
        json['thongBao']?.toString() ??
            'Yêu cầu không thành công (HTTP ${response.statusCode}).',
      );
    }

    return json['duLieu'];
  }

  List<Map<String, dynamic>> _danhSach(dynamic data) {
    if (data is! List) {
      throw const DatHangApiException('Danh sách từ Backend không hợp lệ.');
    }

    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  // ==============================
  // ĐỊA CHỈ
  // ==============================

  Future<List<Map<String, dynamic>>> layDiaChi() async {
    return _danhSach(await _goi('GET', '/dia-chi'));
  }

  Future<void> themDiaChi(Map<String, dynamic> data) async {
    await _goi('POST', '/dia-chi', body: data);
  }

  Future<void> suaDiaChi(int id, Map<String, dynamic> data) async {
    await _goi('PUT', '/dia-chi/$id', body: data);
  }

  Future<void> xoaDiaChi(int id) async {
    await _goi('DELETE', '/dia-chi/$id');
  }

  Future<void> datMacDinh(int id) async {
    await _goi('PUT', '/dia-chi/$id/mac-dinh');
  }

  // ==============================
  // CẤU HÌNH THANH TOÁN CỬA HÀNG
  // ==============================

  Future<Map<String, dynamic>> layCauHinhThanhToan(int maCuaHang) async {
    if (maCuaHang <= 0) {
      throw const DatHangApiException('Mã cửa hàng không hợp lệ.');
    }

    final result = await _goi('GET', '/cua-hang/$maCuaHang/thanh-toan');

    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    throw const DatHangApiException(
      'Dữ liệu cấu hình thanh toán của cửa hàng không hợp lệ.',
    );
  }

  // ==============================
  // ĐẶT HÀNG
  // ==============================

  Future<Map<String, dynamic>> datHang({
    required int maGioHang,
    required int maDiaChi,
    required String phuongThucThanhToan,
    String? ghiChu,
    String? maCode,
    String? maCodeSanPham,
    String? maCodeVanChuyen,
    num? tongThanhToanDuKien,
  }) async {
    final result = await _goi(
      'POST',
      '/don-hang',
      body: {
        'maGioHang': maGioHang,
        'maDiaChi': maDiaChi,
        'ghiChu': ghiChu,
        'maCode': maCode,
        'maCodeSanPham': maCodeSanPham,
        'maCodeVanChuyen': maCodeVanChuyen,
        'tongThanhToanDuKien': tongThanhToanDuKien,
        'phuongThucThanhToan': phuongThucThanhToan,
      },
    );

    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    throw const DatHangApiException('Dữ liệu đơn vừa đặt không hợp lệ.');
  }

  // ==============================
  // KHUYEN MAI VA BAO GIA
  Future<List<Map<String, dynamic>>> khuyenMai(int id) async =>
      _danhSach(await _goi('GET', '/khuyen-mai/cua-hang/$id'));

  Future<List<Map<String, dynamic>>> quanLyKhuyenMai(int? id) async =>
      _danhSach(
        await _goi(
          'GET',
          '/khuyen-mai/quan-ly${id == null ? '' : '?maCuaHang=$id'}',
        ),
      );

  Future<void> luuKhuyenMai(int? id, Map<String, dynamic> data) async {
    await _goi(
      id == null ? 'POST' : 'PUT',
      '/khuyen-mai/quan-ly${id == null ? '' : '/$id'}',
      body: data,
    );
  }

  Future<Map<String, dynamic>> xemTruoc({
    required int maGioHang,
    required int maDiaChi,
    required String phuongThucThanhToan,
    String? maCode,
    String? maCodeSanPham,
    String? maCodeVanChuyen,
  }) async => Map<String, dynamic>.from(
    await _goi(
      'POST',
      '/don-hang/xem-truoc',
      body: {
        'maGioHang': maGioHang,
        'maDiaChi': maDiaChi,
        'phuongThucThanhToan': phuongThucThanhToan,
        'maCode': maCode,
        'maCodeSanPham': maCodeSanPham,
        'maCodeVanChuyen': maCodeVanChuyen,
      },
    ) as Map,
  );

  // QUẢN LÝ ĐƠN HÀNG
  // ==============================

  Future<List<Map<String, dynamic>>> layDonHang() async {
    return _danhSach(await _goi('GET', '/don-hang'));
  }

  Future<Map<String, dynamic>> chiTietDonHang(int id) async {
    final result = await _goi('GET', '/don-hang/$id');

    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    throw const DatHangApiException('Chi tiết đơn hàng không hợp lệ.');
  }

  Future<void> huyDonHang(int maDonHang, {required String lyDo}) async {
    await _goi(
      'PUT',
      '/don-hang/$maDonHang/huy',
      body: {'lyDo': lyDo.trim()},
    );
  }

  Future<Map<String, dynamic>> datLaiDonHang(int maDonHang) async {
    final result = await _goi('POST', '/don-hang/$maDonHang/dat-lai');
    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }
    return {};
  }
}
