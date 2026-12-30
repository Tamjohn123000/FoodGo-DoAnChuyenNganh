import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class ShipperApiException implements Exception {
  final String thongBao;
  const ShipperApiException(this.thongBao);
  @override
  String toString() => thongBao;
}

class ShipperApiService {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/shipper';
  static const _storage = FlutterSecureStorage();

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw const ShipperApiException(
        'Bạn cần đăng nhập tài khoản shipper để sử dụng chức năng này.',
      );
    }

    final uri = Uri.parse('$_baseUrl$path');
    final headers = <String, String>{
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
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 25));
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 25));
        default:
          throw const ShipperApiException('Phương thức API không hợp lệ.');
      }
    } on ShipperApiException {
      rethrow;
    } catch (_) {
      throw const ShipperApiException(
        'Không thể kết nối Backend FoodGo. Kiểm tra API và cáp USB.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw ShipperApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['thanhCong'] != true) {
      throw ShipperApiException(
        decoded['thongBao']?.toString() ??
            'Yêu cầu không thành công (HTTP ${response.statusCode}).',
      );
    }

    return decoded['duLieu'];
  }

  List<Map<String, dynamic>> _toMapList(dynamic raw) {
    if (raw is! List) {
      return [];
    }
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> capNhatViTri({
    double? viDo,
    double? kinhDo,
    bool? dangTrucTuyen,
  }) async {
    final res = await _request(
      'PUT',
      '/vi-tri',
      body: {
        if (viDo != null) 'viDo': viDo,
        if (kinhDo != null) 'kinhDo': kinhDo,
        if (dangTrucTuyen != null) 'dangTrucTuyen': dangTrucTuyen,
      },
    );
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return {};
  }

  Future<List<Map<String, dynamic>>> donCho({
    double? viDo,
    double? kinhDo,
  }) async {
    final q = (viDo != null && kinhDo != null)
        ? '?viDo=$viDo&kinhDo=$kinhDo'
        : '';
    return _toMapList(await _request('GET', '/don-cho$q'));
  }

  Future<Map<String, dynamic>> donGoiY({
    double? viDo,
    double? kinhDo,
  }) async {
    final q = (viDo != null && kinhDo != null)
        ? '?viDo=$viDo&kinhDo=$kinhDo'
        : '';
    final res = await _request('GET', '/don-goi-y$q');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return {
      'deXuatUuTien': <Map<String, dynamic>>[],
      'goiYDon': <Map<String, dynamic>>[],
      'nhomGhep': <Map<String, dynamic>>[],
    };
  }

  Future<void> nhanDeXuat(int maDeXuat) async {
    await _request('POST', '/de-xuat/$maDeXuat/nhan');
  }

  Future<void> tuChoiDeXuat(int maDeXuat) async {
    await _request('POST', '/de-xuat/$maDeXuat/tu-choi');
  }

  Future<List<Map<String, dynamic>>> donCuaToi() async {
    return _toMapList(await _request('GET', '/don-cua-toi?lichSu=false'));
  }

  Future<List<Map<String, dynamic>>> lichSu() async {
    return _toMapList(await _request('GET', '/don-cua-toi?lichSu=true'));
  }

  Future<Map<String, dynamic>> chiTiet(int maDonHang) async {
    final res = await _request('GET', '/don-hang/$maDonHang');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    throw const ShipperApiException('Chi tiết đơn hàng không hợp lệ.');
  }

  Future<void> nhanDon(int maDonHang) async {
    await _request('POST', '/don-hang/$maDonHang/nhan');
  }

  Future<void> nhanNhom(List<int> maDonHangs) async {
    await _request(
      'POST',
      '/don-hang/nhan-nhom',
      body: {'maDonHangs': maDonHangs},
    );
  }

  Future<void> huyNhanDon(int maDonHang, {required String lyDo}) async {
    await _request(
      'POST',
      '/don-hang/$maDonHang/huy-nhan',
      body: {'lyDo': lyDo.trim()},
    );
  }

  Future<void> layMon(int maDonHang) async {
    await _request('PUT', '/don-hang/$maDonHang/lay-mon');
  }

  Future<String> uploadAnhXacNhan(
    int maDonHang,
    Uint8List bytes,
    String fileName,
  ) async {
    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw const ShipperApiException(
        'Bạn cần đăng nhập tài khoản shipper để sử dụng chức năng này.',
      );
    }

    final uri = Uri.parse('$_baseUrl/don-hang/$maDonHang/anh-xac-nhan');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName.trim().isEmpty ? 'giao_hang.jpg' : fileName,
        ),
      );

    late http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 35));
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw const ShipperApiException(
        'Không thể tải ảnh xác nhận lên máy chủ. Kiểm tra kết nối mạng.',
      );
    }

    Map<String, dynamic> decoded;
    try {
      decoded = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map,
      );
    } catch (_) {
      throw ShipperApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['thanhCong'] != true) {
      throw ShipperApiException(
        decoded['thongBao']?.toString() ??
            'Tải ảnh xác nhận thất bại (HTTP ${response.statusCode}).',
      );
    }

    final duLieu = decoded['duLieu'];
    final url = duLieu is Map ? duLieu['hinhAnh']?.toString().trim() ?? '' : '';
    if (url.isEmpty) {
      throw const ShipperApiException(
        'Máy chủ không trả về đường dẫn ảnh xác nhận.',
      );
    }
    return url;
  }

  Future<Map<String, dynamic>> hoanThanh(
    int maDonHang, {
    required String anhXacNhanGiao,
  }) async {
    final res = await _request(
      'PUT',
      '/don-hang/$maDonHang/hoan-thanh',
      body: {'anhXacNhanGiao': anhXacNhanGiao},
    );
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> thongKe({
    String cheDo = 'ngay',
    String? ngay,
    int? thang,
    int? nam,
  }) async {
    final params = <String, String>{'cheDo': cheDo};
    if (ngay != null && ngay.trim().isNotEmpty) {
      params['ngay'] = ngay.trim();
    }
    if (thang != null) {
      params['thang'] = '$thang';
    }
    if (nam != null) {
      params['nam'] = '$nam';
    }
    final q = Uri(queryParameters: params).query;
    final res = await _request('GET', '/thong-ke?$q');
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return <String, dynamic>{};
  }
}
