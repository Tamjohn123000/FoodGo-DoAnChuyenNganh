import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'mon_an_api_service.dart';

class TuongTacApiException implements Exception {
  final String thongBao;

  const TuongTacApiException(this.thongBao);

  @override
  String toString() => thongBao;
}

class TuongTacApiService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<dynamic> _gui(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool canJwt = true,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
    };

    if (canJwt) {
      final token = await _storage.read(key: 'foodgo_jwt');
      if (token == null || token.isEmpty) {
        throw const TuongTacApiException(
          'Phiên đăng nhập không hợp lệ. Vui lòng đăng nhập lại.',
        );
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = Uri.parse('${MonAnApiService.baseUrl}$path');
    late http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
          break;
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 20));
          break;
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 20));
          break;
        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 20));
          break;
        default:
          throw const TuongTacApiException('Phương thức API không hợp lệ.');
      }
    } on TuongTacApiException {
      rethrow;
    } catch (_) {
      throw const TuongTacApiException(
        'Không kết nối được Backend FoodGo. Kiểm tra API cổng 5224 và USB.',
      );
    }

    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('JSON không hợp lệ');
      }
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw TuongTacApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['thanhCong'] != true) {
      if (response.statusCode == 401) {
        throw const TuongTacApiException(
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        );
      }
      if (response.statusCode == 403) {
        throw const TuongTacApiException(
          'Tài khoản không có quyền thực hiện thao tác này.',
        );
      }
      throw TuongTacApiException(
        payload['thongBao']?.toString() ??
            'Yêu cầu không thành công (HTTP ${response.statusCode}).',
      );
    }

    return payload['duLieu'];
  }

  List<Map<String, dynamic>> _asList(dynamic raw) {
    if (raw is! List) {
      return [];
    }
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is! Map) {
      return {};
    }
    return Map<String, dynamic>.from(raw);
  }

  // ==================== DANH GIA ====================

  Future<Map<String, dynamic>> danhGiaCuaHang(
    int maCuaHang, {
    bool baoGomMon = true,
  }) async {
    final data = await _gui(
      'GET',
      '/api/danh-gia/cua-hang/$maCuaHang?baoGomMon=$baoGomMon',
      canJwt: false,
    );
    return _asMap(data);
  }

  Future<Map<String, dynamic>> danhGiaMonAn(int maMonAn) async {
    final data = await _gui(
      'GET',
      '/api/danh-gia/mon-an/$maMonAn',
      canJwt: false,
    );
    return _asMap(data);
  }

  Future<Map<String, dynamic>> trangThaiDanhGiaDon(int maDonHang) async {
    final data = await _gui('GET', '/api/danh-gia/don-hang/$maDonHang');
    return _asMap(data);
  }

  Future<void> guiDanhGia({
    required int maDonHang,
    required String loaiDanhGia,
    int? maMonAn,
    required int soSao,
    String? noiDung,
  }) async {
    await _gui(
      'POST',
      '/api/danh-gia',
      body: {
        'maDonHang': maDonHang,
        'loaiDanhGia': loaiDanhGia,
        'maMonAn': maMonAn,
        'soSao': soSao,
        'noiDung': noiDung,
      },
    );
  }

  Future<List<Map<String, dynamic>>> danhGiaCuaQuanToi({int? maCuaHang}) async {
    final q = maCuaHang == null ? '' : '?maCuaHang=$maCuaHang';
    final data = await _gui('GET', '/api/danh-gia/chu-cua-hang$q');
    return _asList(data);
  }

  Future<void> phanHoiDanhGia(int maDanhGia, String phanHoi) async {
    await _gui(
      'PUT',
      '/api/danh-gia/$maDanhGia/phan-hoi',
      body: {'phanHoi': phanHoi},
    );
  }

  // ==================== TIN NHAN ====================

  Future<List<Map<String, dynamic>>> danhSachHoiThoai() async {
    final data = await _gui('GET', '/api/tin-nhan/hoi-thoai');
    return _asList(data);
  }

  Future<Map<String, dynamic>> lichSuTinNhan(
    int maCuaHang, {
    int? maDoiTac,
    int? maDonHang,
  }) async {
    final params = <String, String>{};
    if (maDoiTac != null) params['maDoiTac'] = '$maDoiTac';
    if (maDonHang != null) params['maDonHang'] = '$maDonHang';
    final q = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final data = await _gui('GET', '/api/tin-nhan/cua-hang/$maCuaHang$q');
    return _asMap(data);
  }

  Future<Map<String, dynamic>> guiTinNhan({
    required int maCuaHang,
    int? maNguoiNhan,
    int? maDonHang,
    required String noiDung,
  }) async {
    final data = await _gui(
      'POST',
      '/api/tin-nhan',
      body: {
        'maCuaHang': maCuaHang,
        'maNguoiNhan': maNguoiNhan,
        'maDonHang': maDonHang,
        'noiDung': noiDung,
      },
    );
    return _asMap(data);
  }

  // ==================== BAO CAO & KHIEU NAI ====================

  Future<List<Map<String, dynamic>>> baoCaoCuaToi() async {
    final data = await _gui('GET', '/api/bao-cao/cua-toi');
    return _asList(data);
  }

  Future<List<Map<String, dynamic>>> baoCaoLienQuan() async {
    final data = await _gui('GET', '/api/bao-cao/lien-quan');
    return _asList(data);
  }

  Future<void> guiBaoCao({
    required String loaiBaoCao,
    required String tieuDe,
    required String noiDung,
    int? maCuaHang,
    int? maDonHang,
    int? maDanhGia,
    int? maBaoCaoGoc,
  }) async {
    await _gui(
      'POST',
      '/api/bao-cao',
      body: {
        'loaiBaoCao': loaiBaoCao,
        'tieuDe': tieuDe,
        'noiDung': noiDung,
        'maCuaHang': maCuaHang,
        'maDonHang': maDonHang,
        'maDanhGia': maDanhGia,
        'maBaoCaoGoc': maBaoCaoGoc,
      },
    );
  }
}
