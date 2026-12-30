import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class ChuCuaHangApiException implements Exception {
  final String thongBao;

  const ChuCuaHangApiException(this.thongBao);

  @override
  String toString() => thongBao;
}

/// API riêng cho tài khoản CHU_CUA_HANG.
///
/// Khi chạy Android debug qua USB:
/// adb reverse tcp:5224 tcp:5224
///
/// Khi triển khai thật, đổi baseUrl sang HTTPS của máy chủ.
class ChuCuaHangApiService {
  static String get _baseUrl => '${ApiConfig.baseUrl}/api/chu-cua-hang';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final token = await _storage.read(key: 'foodgo_jwt');

    if (token == null || token.isEmpty) {
      throw const ChuCuaHangApiException(
        'Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn.',
      );
    }

    final uri = Uri.parse(
      '$_baseUrl$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
      'Authorization': 'Bearer $token',
    };

    late http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 25));
          break;
        case 'POST':
          response = await http
              .post(uri, headers: headers, body: jsonEncode(body))
              .timeout(const Duration(seconds: 25));
          break;
        case 'PUT':
          response = await http
              .put(uri, headers: headers, body: jsonEncode(body))
              .timeout(const Duration(seconds: 25));
          break;
        case 'DELETE':
          response = await http
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 25));
          break;
        default:
          throw const ChuCuaHangApiException(
            'Phương thức gọi API không hợp lệ.',
          );
      }
    } on ChuCuaHangApiException {
      rethrow;
    } catch (_) {
      throw const ChuCuaHangApiException(
        'Không thể kết nối Backend FoodGo. Hãy kiểm tra API cổng 5224 và kết nối USB.',
      );
    }

    Map<String, dynamic> payload;

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('JSON response is not an object.');
      }
      payload = Map<String, dynamic>.from(decoded);
    } catch (_) {
      throw ChuCuaHangApiException(
        'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        payload['thanhCong'] != true) {
      if (response.statusCode == 401) {
        throw const ChuCuaHangApiException(
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng xuất và đăng nhập lại.',
        );
      }
      if (response.statusCode == 403) {
        throw const ChuCuaHangApiException(
          'Tài khoản hiện tại không có quyền quản lý cửa hàng.',
        );
      }

      throw ChuCuaHangApiException(
        payload['thongBao']?.toString() ??
            'Yêu cầu không thành công (HTTP ${response.statusCode}).',
      );
    }

    return payload['duLieu'];
  }

  Future<String> _uploadAnh(
    String path,
    Uint8List bytes,
    String tenFile, {
    String primaryKey = 'hinhAnh',
    String? fallbackKey,
  }) async {
    if (bytes.isEmpty) {
      throw const ChuCuaHangApiException('File ảnh đang trống.');
    }
    if (tenFile.trim().isEmpty) {
      throw const ChuCuaHangApiException('Tên file ảnh không hợp lệ.');
    }

    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw const ChuCuaHangApiException(
        'Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn.',
      );
    }

    final uri = Uri.parse('$_baseUrl$path');

    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        })
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: tenFile),
        );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 60),
      );
      final response = await http.Response.fromStream(streamedResponse);

      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw ChuCuaHangApiException(
          'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
        );
      }

      if (decoded is! Map) {
        throw const ChuCuaHangApiException(
          'Backend trả về dữ liệu không hợp lệ.',
        );
      }

      final payload = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          payload['thanhCong'] != true) {
        if (response.statusCode == 401) {
          throw const ChuCuaHangApiException(
            'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          );
        }
        if (response.statusCode == 403) {
          throw const ChuCuaHangApiException(
            'Tài khoản hiện tại không có quyền tải ảnh này.',
          );
        }
        throw ChuCuaHangApiException(
          payload['thongBao']?.toString() ??
              'Tải ảnh thất bại (HTTP ${response.statusCode}).',
        );
      }

      final duLieu = payload['duLieu'];
      String? url;
      if (duLieu is Map) {
        url = duLieu[primaryKey]?.toString();
        if ((url == null || url.trim().isEmpty) && fallbackKey != null) {
          url = duLieu[fallbackKey]?.toString();
        }
      }

      if (url == null || url.trim().isEmpty) {
        throw const ChuCuaHangApiException(
          'Backend không trả về đường dẫn ảnh hợp lệ.',
        );
      }

      return url.trim();
    } on ChuCuaHangApiException {
      rethrow;
    } catch (_) {
      throw const ChuCuaHangApiException(
        'Không thể tải ảnh lên Backend FoodGo. Hãy kiểm tra kết nối và API.',
      );
    }
  }

  List<Map<String, dynamic>> _asList(dynamic data, String tenDanhSach) {
    if (data is! List) {
      throw ChuCuaHangApiException(
        'Dữ liệu $tenDanhSach từ Backend không hợp lệ.',
      );
    }

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _asMap(dynamic data, String tenDuLieu) {
    if (data is! Map) {
      throw ChuCuaHangApiException(
        'Dữ liệu $tenDuLieu từ Backend không hợp lệ.',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  // -------------------- HO SO & ANH DAI DIEN CHU CUA HANG --------------------

  Future<Map<String, dynamic>> layHoSo() async {
    final data = await _request('GET', '/ho-so');
    return _asMap(data, 'hồ sơ chủ cửa hàng');
  }

  Future<String> uploadAnhDaiDien(Uint8List bytes, String tenFile) {
    return _uploadAnh(
      '/ho-so/anh-dai-dien',
      bytes,
      tenFile,
      primaryKey: 'anhDaiDien',
      fallbackKey: 'hinhAnh',
    );
  }

  // -------------------- CUA HANG --------------------

  Future<List<Map<String, dynamic>>> layCuaHang() async {
    final data = await _request('GET', '/cua-hang');
    return _asList(data, 'cửa hàng');
  }

  Future<Map<String, dynamic>> chiTietCuaHang(int maCuaHang) async {
    final data = await _request('GET', '/cua-hang/$maCuaHang');
    return _asMap(data, 'chi tiết cửa hàng');
  }

  Future<String> uploadAnhCuaHang(
    int maCuaHang,
    Uint8List bytes,
    String tenFile,
  ) {
    if (maCuaHang <= 0) {
      throw const ChuCuaHangApiException('Mã cửa hàng không hợp lệ.');
    }
    return _uploadAnh('/cua-hang/$maCuaHang/upload-anh', bytes, tenFile);
  }

  Future<void> capNhatCuaHang(
    int maCuaHang,
    Map<String, dynamic> duLieu,
  ) async {
    await _request('PUT', '/cua-hang/$maCuaHang', body: duLieu);
  }

  Future<Map<String, dynamic>> doiTrangThaiMoDongCua(
    int maCuaHang, {
    required bool dangMoCua,
    String? lyDo,
  }) async {
    final data = await _request(
      'PUT',
      '/cua-hang/$maCuaHang/trang-thai',
      body: {
        'dangMoCua': dangMoCua,
        'trangThai': dangMoCua ? 'HOAT_DONG' : 'TAM_NGUNG',
        if (lyDo != null && lyDo.trim().isNotEmpty) 'lyDo': lyDo.trim(),
      },
    );
    return _asMap(data, 'trạng thái cửa hàng');
  }

  // -------------------- DANH MUC --------------------

  Future<List<Map<String, dynamic>>> layDanhMuc({int? maCuaHang}) async {
    final data = await _request(
      'GET',
      '/danh-muc',
      query: maCuaHang == null ? null : {'maCuaHang': maCuaHang.toString()},
    );
    return _asList(data, 'danh mục');
  }

  Future<void> themDanhMuc(int maCuaHang, Map<String, dynamic> duLieu) async {
    await _request('POST', '/cua-hang/$maCuaHang/danh-muc', body: duLieu);
  }

  Future<void> capNhatDanhMuc(
    int maDanhMuc,
    Map<String, dynamic> duLieu,
  ) async {
    await _request('PUT', '/danh-muc/$maDanhMuc', body: duLieu);
  }

  Future<void> xoaDanhMuc(int maDanhMuc) async {
    await _request('DELETE', '/danh-muc/$maDanhMuc');
  }

  // -------------------- MON AN --------------------

  /// Upload ảnh món ăn lên Backend FoodGo bằng multipart/form-data.
  /// Dùng bytes để tương thích với file_picker trên Android và các nền tảng khác.
  Future<String> uploadAnhMonAn(
    int maCuaHang,
    Uint8List bytes,
    String tenFile,
  ) {
    if (maCuaHang <= 0) {
      throw const ChuCuaHangApiException('Mã cửa hàng không hợp lệ.');
    }
    return _uploadAnh(
      '/cua-hang/$maCuaHang/mon-an/upload-anh',
      bytes,
      tenFile,
    );
  }

  Future<List<String>> uploadNhieuAnhMonAn(
    int maCuaHang,
    List<({Uint8List bytes, String tenFile})> files,
  ) async {
    if (maCuaHang <= 0) {
      throw const ChuCuaHangApiException('Mã cửa hàng không hợp lệ.');
    }
    if (files.isEmpty) return [];

    final token = await _storage.read(key: 'foodgo_jwt');
    if (token == null || token.isEmpty) {
      throw const ChuCuaHangApiException(
        'Bạn chưa đăng nhập hoặc phiên đăng nhập đã hết hạn.',
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/cua-hang/$maCuaHang/mon-an/upload-nhieu-anh',
    );

    try {
      final request = http.MultipartRequest('POST', uri)
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        });

      for (final f in files) {
        request.files.add(
          http.MultipartFile.fromBytes('files', f.bytes, filename: f.tenFile),
        );
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 90),
      );
      final response = await http.Response.fromStream(streamedResponse);

      dynamic decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw ChuCuaHangApiException(
          'Backend trả về dữ liệu không hợp lệ (HTTP ${response.statusCode}).',
        );
      }

      if (decoded is! Map) {
        throw const ChuCuaHangApiException(
          'Backend trả về dữ liệu không hợp lệ.',
        );
      }

      final payload = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          payload['thanhCong'] != true) {
        if (response.statusCode == 401) {
          throw const ChuCuaHangApiException(
            'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
          );
        }
        if (response.statusCode == 403) {
          throw const ChuCuaHangApiException(
            'Tài khoản hiện tại không có quyền tải ảnh này.',
          );
        }
        throw ChuCuaHangApiException(
          payload['thongBao']?.toString() ??
              'Tải nhiều ảnh thất bại (HTTP ${response.statusCode}).',
        );
      }

      final duLieu = payload['duLieu'];
      final ds = duLieu is Map ? duLieu['danhSachAnh'] : null;
      if (ds is! List) return [];

      return ds
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } on ChuCuaHangApiException {
      rethrow;
    } catch (_) {
      throw const ChuCuaHangApiException(
        'Không thể tải nhiều ảnh lên Backend FoodGo. Hãy kiểm tra kết nối và API.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> layMonAn({
    int? maCuaHang,
    int? maDanhMuc,
  }) async {
    final query = <String, String>{};
    if (maCuaHang != null) {
      query['maCuaHang'] = maCuaHang.toString();
    }
    if (maDanhMuc != null) {
      query['maDanhMuc'] = maDanhMuc.toString();
    }

    final data = await _request('GET', '/mon-an', query: query);
    return _asList(data, 'món ăn');
  }

  Future<void> themMonAn(int maCuaHang, Map<String, dynamic> duLieu) async {
    await _request('POST', '/cua-hang/$maCuaHang/mon-an', body: duLieu);
  }

  Future<void> capNhatMonAn(int maMonAn, Map<String, dynamic> duLieu) async {
    await _request('PUT', '/mon-an/$maMonAn', body: duLieu);
  }

  Future<void> ngungBanMonAn(int maMonAn) async {
    await _request('DELETE', '/mon-an/$maMonAn');
  }

  // -------------------- DON HANG --------------------

  Future<List<Map<String, dynamic>>> layDonHang({
    int? maCuaHang,
    String? trangThai,
  }) async {
    final query = <String, String>{};
    if (maCuaHang != null) {
      query['maCuaHang'] = maCuaHang.toString();
    }
    if (trangThai != null && trangThai.isNotEmpty) {
      query['trangThai'] = trangThai;
    }

    final data = await _request('GET', '/don-hang', query: query);
    return _asList(data, 'đơn hàng');
  }

  Future<Map<String, dynamic>> chiTietDonHang(int maDonHang) async {
    final data = await _request('GET', '/don-hang/$maDonHang');
    return _asMap(data, 'chi tiết đơn hàng');
  }

  Future<void> xacNhanDonHang(int maDonHang) async {
    await _request('PUT', '/don-hang/$maDonHang/xac-nhan');
  }

  Future<void> sanSangGiao(int maDonHang) async {
    await _request('PUT', '/don-hang/$maDonHang/san-sang-giao');
  }

  Future<void> huyDonHang(int maDonHang, {required String lyDo}) async {
    await _request(
      'PUT',
      '/don-hang/$maDonHang/huy',
      body: {'lyDo': lyDo.trim()},
    );
  }

  // -------------------- CAU HINH THANH TOAN --------------------

  Future<Map<String, dynamic>> layCauHinhThanhToan(int maCuaHang) async {
    if (maCuaHang <= 0) {
      throw const ChuCuaHangApiException('Mã cửa hàng không hợp lệ.');
    }

    final data = await _request('GET', '/cua-hang/$maCuaHang/thanh-toan');

    return _asMap(data, 'cấu hình thanh toán');
  }

  Future<Map<String, dynamic>> capNhatCauHinhThanhToan(
    int maCuaHang,
    Map<String, dynamic> duLieu,
  ) async {
    if (maCuaHang <= 0) {
      throw const ChuCuaHangApiException('Mã cửa hàng không hợp lệ.');
    }

    final data = await _request(
      'PUT',
      '/cua-hang/$maCuaHang/thanh-toan',
      body: duLieu,
    );

    return _asMap(data, 'kết quả cập nhật thanh toán');
  }

  // -------------------- THONG KE DOANH THU --------------------

  Future<Map<String, dynamic>> layThongKe({
    int? maCuaHang,
    String ky = 'thang',
  }) async {
    final query = <String, String>{'ky': ky};
    if (maCuaHang != null) {
      query['maCuaHang'] = maCuaHang.toString();
    }
    final data = await _request('GET', '/thong-ke', query: query);
    return _asMap(data, 'thống kê doanh thu');
  }
}
