/// Cấu hình địa chỉ máy chủ Backend FoodGo tập trung tại một chỗ duy nhất.
///
/// - Mặc định trỏ tới máy chủ trực tuyến để build APK dùng độc lập 24/7 trên điện thoại.
/// - Nếu cần chạy debug cục bộ qua USB + `adb reverse tcp:5224 tcp:5224`,
///   chạy kèm tham số:
///   `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:5224`
class ApiConfig {
  ApiConfig._();

  static const String _defaultBaseUrl = 'https://hieutam-001-site1.itempurl.com';

  static const String _rawBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: _defaultBaseUrl,
  );

  /// URL gốc không có dấu `/` ở cuối (VD: `https://hieutam-001-site1.itempurl.com`).
  static String get baseUrl {
    final trimmed = _rawBaseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// Ghép đường dẫn tương đối thành URL đầy đủ (VD: `ApiConfig.url('/api/don-hang')`).
  static String url(String path) {
    if (path.isEmpty) return baseUrl;
    return path.startsWith('/') ? '$baseUrl$path' : '$baseUrl/$path';
  }
}
