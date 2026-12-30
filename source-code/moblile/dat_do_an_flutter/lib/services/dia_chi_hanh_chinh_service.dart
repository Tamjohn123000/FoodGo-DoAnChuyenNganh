import 'dart:convert';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class TinhThanh {
  final int ma;
  final String ten;
  final List<String> xaPhuong;

  const TinhThanh({
    required this.ma,
    required this.ten,
    required this.xaPhuong,
  });
}

class KetQuaViTri {
  final double viDo;
  final double kinhDo;
  final String tinhThanh;
  final String xaPhuong;
  final String soNhaDuong;
  final String diaChiDayDu;

  const KetQuaViTri({
    required this.viDo,
    required this.kinhDo,
    required this.tinhThanh,
    required this.xaPhuong,
    required this.soNhaDuong,
    required this.diaChiDayDu,
  });
}

class DiaChiHanhChinhService {
  static List<TinhThanh>? _cacheTinh;

  static const _headers = {
    'Accept': 'application/json',
    'User-Agent': 'FoodGoApp/1.0 (foodgo.student.project)',
  };

  /// Tọa độ tâm các tỉnh/thành Việt Nam dùng làm lớp dự phòng khi API bản đồ không tìm thấy.
  static const Map<String, ({double viDo, double kinhDo})> _toaDoTinhThanh = {
    'ha noi': (viDo: 21.0285, kinhDo: 105.8542),
    'ho chi minh': (viDo: 10.7769, kinhDo: 106.7009),
    'hai phong': (viDo: 20.8449, kinhDo: 106.6881),
    'da nang': (viDo: 16.0544, kinhDo: 108.2022),
    'can tho': (viDo: 10.0452, kinhDo: 105.7469),
    'hue': (viDo: 16.4637, kinhDo: 107.5909),
    'thua thien hue': (viDo: 16.4637, kinhDo: 107.5909),
    'an giang': (viDo: 10.3864, kinhDo: 105.4352),
    'ba ria vung tau': (viDo: 10.5417, kinhDo: 107.2430),
    'bac giang': (viDo: 21.2819, kinhDo: 106.1975),
    'bac kan': (viDo: 22.1470, kinhDo: 105.8348),
    'bac lieu': (viDo: 9.2940, kinhDo: 105.7216),
    'bac ninh': (viDo: 21.1861, kinhDo: 106.0763),
    'ben tre': (viDo: 10.2433, kinhDo: 106.3756),
    'binh dinh': (viDo: 13.7830, kinhDo: 109.2197),
    'binh duong': (viDo: 10.9804, kinhDo: 106.6519),
    'binh phuoc': (viDo: 11.5350, kinhDo: 106.8832),
    'binh thuan': (viDo: 10.9289, kinhDo: 108.1021),
    'ca mau': (viDo: 9.1768, kinhDo: 105.1524),
    'cao bang': (viDo: 22.6667, kinhDo: 106.2500),
    'dak lak': (viDo: 12.6667, kinhDo: 108.0500),
    'dak nong': (viDo: 12.0042, kinhDo: 107.6907),
    'dien bien': (viDo: 21.3860, kinhDo: 103.0230),
    'dong nai': (viDo: 10.9465, kinhDo: 106.8427),
    'dong thap': (viDo: 10.4563, kinhDo: 105.6350),
    'gia lai': (viDo: 13.9833, kinhDo: 108.0000),
    'ha giang': (viDo: 22.8233, kinhDo: 104.9836),
    'ha nam': (viDo: 20.5411, kinhDo: 105.9229),
    'ha tinh': (viDo: 18.3428, kinhDo: 105.9057),
    'hai duong': (viDo: 20.9373, kinhDo: 106.3146),
    'hau giang': (viDo: 9.7845, kinhDo: 105.4701),
    'hoa binh': (viDo: 20.8133, kinhDo: 105.3383),
    'hung yen': (viDo: 20.6464, kinhDo: 106.0511),
    'khanh hoa': (viDo: 12.2388, kinhDo: 109.1967),
    'kien giang': (viDo: 10.0125, kinhDo: 105.0809),
    'kon tum': (viDo: 14.3497, kinhDo: 108.0005),
    'lai chau': (viDo: 22.3964, kinhDo: 103.4582),
    'lam dong': (viDo: 11.9404, kinhDo: 108.4583),
    'lang son': (viDo: 21.8537, kinhDo: 106.7615),
    'lao cai': (viDo: 22.4856, kinhDo: 103.9707),
    'long an': (viDo: 10.5359, kinhDo: 106.4137),
    'nam dinh': (viDo: 20.4388, kinhDo: 106.1621),
    'nghe an': (viDo: 18.6796, kinhDo: 105.6813),
    'ninh binh': (viDo: 20.2506, kinhDo: 105.9745),
    'ninh thuan': (viDo: 11.5643, kinhDo: 108.9886),
    'phu tho': (viDo: 21.3227, kinhDo: 105.4020),
    'phu yen': (viDo: 13.0955, kinhDo: 109.3209),
    'quang binh': (viDo: 17.4689, kinhDo: 106.6223),
    'quang nam': (viDo: 15.5736, kinhDo: 108.4740),
    'quang ngai': (viDo: 15.1214, kinhDo: 108.8044),
    'quang ninh': (viDo: 20.9599, kinhDo: 107.0425),
    'quang tri': (viDo: 16.8163, kinhDo: 107.1003),
    'soc trang': (viDo: 9.6025, kinhDo: 105.9739),
    'son la': (viDo: 21.3256, kinhDo: 103.9188),
    'tay ninh': (viDo: 11.3100, kinhDo: 106.0983),
    'thai binh': (viDo: 20.4463, kinhDo: 106.3366),
    'thai nguyen': (viDo: 21.5942, kinhDo: 105.8482),
    'thanh hoa': (viDo: 19.8067, kinhDo: 105.7852),
    'tien giang': (viDo: 10.3600, kinhDo: 106.3600),
    'tra vinh': (viDo: 9.9347, kinhDo: 106.3452),
    'tuyen quang': (viDo: 21.8236, kinhDo: 105.2142),
    'vinh long': (viDo: 10.2537, kinhDo: 105.9722),
    'vinh phuc': (viDo: 21.3089, kinhDo: 105.6049),
    'yen bai': (viDo: 21.7168, kinhDo: 104.8986),
  };

  /// Chuyển chuỗi tiếng Việt sang không dấu để tìm kiếm nhanh.
  static String boDau(String input) {
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(map[ch] ?? ch);
    }
    return sb.toString();
  }

  /// Tải danh sách Tỉnh/Thành phố và Xã/Phường (ưu tiên API hành chính 2 cấp v2).
  Future<List<TinhThanh>> layDanhSachTinhThanh() async {
    if (_cacheTinh != null && _cacheTinh!.isNotEmpty) {
      return _cacheTinh!;
    }

    try {
      final res = await http
          .get(
        Uri.parse('https://provinces.open-api.vn/api/v2/?depth=2'),
        headers: _headers,
      )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is List && decoded.isNotEmpty) {
          final list = <TinhThanh>[];
          for (final item in decoded.whereType()) {
            final ten = item['name']?.toString().trim() ?? '';
            final ma = (item['code'] as num?)?.toInt() ?? 0;
            final wardsRaw = item['wards'];
            final xas = <String>[];
            if (wardsRaw is List) {
              for (final w in wardsRaw.whereType()) {
                final wName = w['name']?.toString().trim() ?? '';
                if (wName.isNotEmpty) {
                  xas.add(wName);
                }
              }
            }
            if (ten.isNotEmpty) {
              xas.sort();
              list.add(TinhThanh(ma: ma, ten: ten, xaPhuong: xas));
            }
          }
          if (list.isNotEmpty) {
            list.sort((a, b) => a.ten.compareTo(b.ten));
            _cacheTinh = list;
            return list;
          }
        }
      }
    } catch (_) {}

    try {
      final res = await http
          .get(
        Uri.parse('https://provinces.open-api.vn/api/v1/?depth=3'),
        headers: _headers,
      )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is List && decoded.isNotEmpty) {
          final list = <TinhThanh>[];
          for (final item in decoded.whereType()) {
            final ten = item['name']?.toString().trim() ?? '';
            final ma = (item['code'] as num?)?.toInt() ?? 0;
            final xas = <String>{};
            final districts = item['districts'];
            if (districts is List) {
              for (final d in districts.whereType()) {
                final wards = d['wards'];
                if (wards is List) {
                  for (final w in wards.whereType()) {
                    final wName = w['name']?.toString().trim() ?? '';
                    if (wName.isNotEmpty) {
                      xas.add(wName);
                    }
                  }
                }
              }
            }
            if (ten.isNotEmpty) {
              final sorted = xas.toList()..sort();
              list.add(TinhThanh(ma: ma, ten: ten, xaPhuong: sorted));
            }
          }
          if (list.isNotEmpty) {
            list.sort((a, b) => a.ten.compareTo(b.ten));
            _cacheTinh = list;
            return list;
          }
        }
      }
    } catch (_) {}

    return const [
      TinhThanh(
        ma: 86,
        ten: 'Tỉnh Vĩnh Long',
        xaPhuong: [
          'Phường Trà Vinh',
          'Phường Nguyệt Hóa',
          'Phường Long Đức',
          'Phường Hòa Thuận',
          'Phường Long Châu',
          'Phường Phước Hậu',
          'Phường Tân Ngãi',
          'Phường Bình Minh',
          'Xã Châu Thành',
          'Xã Càng Long',
          'Xã Cầu Kè',
          'Xã Tiểu Cần',
          'Xã Cầu Ngang',
          'Xã Trà Cú',
          'Xã Duyên Hải',
        ],
      ),
      TinhThanh(
        ma: 92,
        ten: 'Thành phố Cần Thơ',
        xaPhuong: [
          'Phường Ninh Kiều',
          'Phường Cái Khế',
          'Phường Tân An',
          'Phường An Bình',
          'Phường Bình Thủy',
          'Phường Cái Răng',
          'Phường Ô Môn',
          'Phường Thốt Nốt',
          'Xã Phong Điền',
        ],
      ),
      TinhThanh(
        ma: 79,
        ten: 'Thành phố Hồ Chí Minh',
        xaPhuong: [
          'Phường Sài Gòn',
          'Phường Bến Thành',
          'Phường Bến Nghé',
          'Phường Tân Định',
          'Phường Đa Kao',
          'Phường Võ Thị Sáu',
          'Phường Thủ Đức',
          'Phường Bình Thạnh',
          'Phường Tân Bình',
          'Phường Gò Vấp',
        ],
      ),
      TinhThanh(
        ma: 1,
        ten: 'Thành phố Hà Nội',
        xaPhuong: [
          'Phường Hoàn Kiếm',
          'Phường Ba Đình',
          'Phường Đống Đa',
          'Phường Hai Bà Trưng',
          'Phường Cầu Giấy',
          'Phường Thanh Xuân',
          'Phường Tây Hồ',
        ],
      ),
      TinhThanh(
        ma: 48,
        ten: 'Thành phố Đà Nẵng',
        xaPhuong: [
          'Phường Hải Châu',
          'Phường Thanh Khê',
          'Phường Sơn Trà',
          'Phường Ngũ Hành Sơn',
          'Phường Liên Chiểu',
          'Phường Cẩm Lệ',
        ],
      ),
    ];
  }

  String _layTruong(Map addr, List<String> keys) {
    for (final k in keys) {
      final val = addr[k]?.toString().trim() ?? '';
      if (val.isNotEmpty) {
        return val;
      }
    }
    return '';
  }

  /// Lấy nhanh tọa độ GPS hiện tại (không gọi dịch địa chỉ) để lọc quán trong bán kính.
  Future<({double viDo, double kinhDo})?> layToaDoGpsNhanh({
    bool yeuCauQuyen = true,
  }) async {
    try {
      final batGps = await Geolocator.isLocationServiceEnabled();
      if (!batGps) return null;

      var quyen = await Geolocator.checkPermission();
      if (quyen == LocationPermission.denied && yeuCauQuyen) {
        quyen = await Geolocator.requestPermission();
      }
      if (quyen == LocationPermission.denied ||
          quyen == LocationPermission.deniedForever) {
        return null;
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) return null;
      if (pos.latitude.abs() < 0.0001 && pos.longitude.abs() < 0.0001) {
        return null;
      }
      return (viDo: pos.latitude, kinhDo: pos.longitude);
    } catch (_) {
      return null;
    }
  }

  /// Lấy vị trí hiện tại bằng GPS và dịch sang địa chỉ tiếng Việt.
  Future<KetQuaViTri> layViTriHienTai() async {
    final batGps = await Geolocator.isLocationServiceEnabled();
    if (!batGps) {
      throw Exception(
        'Điện thoại đang tắt định vị (GPS). Hãy bật Vị trí trong Cài đặt rồi thử lại.',
      );
    }

    var quyen = await Geolocator.checkPermission();
    if (quyen == LocationPermission.denied) {
      quyen = await Geolocator.requestPermission();
    }
    if (quyen == LocationPermission.denied) {
      throw Exception('Bạn chưa cấp quyền truy cập vị trí cho FoodGo.');
    }
    if (quyen == LocationPermission.deniedForever) {
      throw Exception(
        'Quyền vị trí đã bị từ chối vĩnh viễn. Hãy mở Cài đặt ứng dụng để cấp quyền Vị trí.',
      );
    }

    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    String tinh = '';
    String xa = '';
    String duong = '';
    String dayDu = '';

    // 1. Thử OpenStreetMap Nominatim
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': pos.latitude.toString(),
        'lon': pos.longitude.toString(),
        'accept-language': 'vi',
        'addressdetails': '1',
      });
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is Map) {
          dayDu = data['display_name']?.toString() ?? '';
          final addr = data['address'];
          if (addr is Map) {
            final soNha = addr['house_number']?.toString().trim() ?? '';
            final tenDuong = _layTruong(addr, [
              'road',
              'pedestrian',
              'street',
              'hamlet',
              'neighbourhood',
            ]);
            duong = [soNha, tenDuong].where((e) => e.isNotEmpty).join(' ');

            xa = _layTruong(addr, [
              'suburb',
              'quarter',
              'village',
              'hamlet',
              'town',
              'city_district',
              'municipality',
              'county',
            ]);

            tinh = _layTruong(addr, [
              'state',
              'city',
              'province',
              'region',
            ]);
          }
        }
      }
    } catch (_) {}

    // 2. Nếu còn thiếu Xã/Phường hoặc Tỉnh/TP thì bổ sung qua BigDataCloud reverse geocoding
    if (xa.isEmpty || tinh.isEmpty) {
      try {
        final uri = Uri.https(
          'api.bigdatacloud.net',
          '/data/reverse-geocode-client',
          {
            'latitude': pos.latitude.toString(),
            'longitude': pos.longitude.toString(),
            'localityLanguage': 'vi',
          },
        );
        final res = await http
            .get(uri, headers: {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes));
          if (data is Map) {
            if (tinh.isEmpty) {
              tinh = data['principalSubdivision']?.toString().trim() ?? '';
            }
            if (xa.isEmpty) {
              final loc = data['locality']?.toString().trim() ?? '';
              final city = data['city']?.toString().trim() ?? '';
              xa = loc.isNotEmpty ? loc : city;
            }
            if (duong.isEmpty) {
              final inf = data['localityInfo'];
              if (inf is Map && inf['informative'] is List) {
                for (final item
                in (inf['informative'] as List).whereType()) {
                  final desc = boDau(item['description']?.toString() ?? '');
                  final name = item['name']?.toString().trim() ?? '';
                  if (name.isNotEmpty &&
                      (desc.contains('road') ||
                          desc.contains('street') ||
                          desc.contains('hamlet') ||
                          boDau(name).contains('duong') ||
                          boDau(name).contains('ap'))) {
                    duong = name;
                    break;
                  }
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    // 3. Nếu vẫn thiếu Xã/Phường và có display_name thì tách phần tử sát trước Tỉnh/TP
    if (xa.isEmpty && dayDu.isNotEmpty) {
      final parts = dayDu
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && !RegExp(r'^\d{5,6}$').hasMatch(e))
          .toList();
      if (parts.length >= 2) {
        final tail = parts[parts.length - 1];
        if (boDau(tail).contains('viet nam') && parts.length >= 3) {
          if (tinh.isEmpty) {
            tinh = parts[parts.length - 2];
          }
          if (parts.length >= 3) {
            final cand = parts[parts.length - 3];
            if (boDau(cand).contains('phuong') ||
                boDau(cand).contains('xa') ||
                boDau(cand).contains('thi tran')) {
              xa = cand;
            }
          }
        }
      }
    }

    return KetQuaViTri(
      viDo: pos.latitude,
      kinhDo: pos.longitude,
      tinhThanh: tinh,
      xaPhuong: xa,
      soNhaDuong: duong,
      diaChiDayDu: dayDu,
    );
  }

  static String _chuanHoaTenTinh(String input) {
    return boDau(input)
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\b(thanh pho|tinh|tp\.?)\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static ({double viDo, double kinhDo})? _timToaDoTinhOffline(String text) {
    final key = _chuanHoaTenTinh(text);
    if (key.isEmpty) {
      return null;
    }
    final exact = _toaDoTinhThanh[key];
    if (exact != null) {
      return exact;
    }
    for (final entry in _toaDoTinhThanh.entries) {
      if (key.contains(entry.key) || entry.key.contains(key)) {
        return entry.value;
      }
    }
    return null;
  }

  static double _khoangCachKm(
      double lat1,
      double lon1,
      double lat2,
      double lon2,
      ) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
            math.cos(lat1 * math.pi / 180.0) *
                math.cos(lat2 * math.pi / 180.0) *
                math.sin(dLon / 2) *
                math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// Danh sách tên tỉnh trước sáp nhập 2025 để tìm đúng xã/phường trên OpenStreetMap & Photon.
  static const Map<String, List<String>> _cacTinhTruocSapNhap = {
    'vinh long': ['Vĩnh Long', 'Trà Vinh', 'Bến Tre'],
    'can tho': ['Cần Thơ', 'Hậu Giang', 'Sóc Trăng'],
    'ca mau': ['Cà Mau', 'Bạc Liêu'],
    'an giang': ['An Giang', 'Kiên Giang'],
    'dong thap': ['Đồng Tháp', 'Tiền Giang'],
    'tay ninh': ['Tây Ninh', 'Long An'],
    'ho chi minh': ['Hồ Chí Minh', 'Bình Dương', 'Bà Rịa - Vũng Tàu'],
    'dong nai': ['Đồng Nai', 'Bình Phước'],
    'lam dong': ['Lâm Đồng', 'Đắk Nông', 'Bình Thuận'],
    'dak lak': ['Đắk Lắk', 'Phú Yên'],
    'gia lai': ['Gia Lai', 'Bình Định'],
    'khanh hoa': ['Khánh Hòa', 'Ninh Thuận'],
    'quang ngai': ['Quảng Ngãi', 'Kon Tum'],
    'da nang': ['Đà Nẵng', 'Quảng Nam'],
    'quang tri': ['Quảng Trị', 'Quảng Bình'],
    'ninh binh': ['Ninh Bình', 'Hà Nam', 'Nam Định'],
    'hung yen': ['Hưng Yên', 'Thái Bình'],
    'hai phong': ['Hải Phòng', 'Hải Dương'],
    'bac ninh': ['Bắc Ninh', 'Bắc Giang'],
    'phu tho': ['Phú Thọ', 'Vĩnh Phúc', 'Hòa Bình'],
    'thai nguyen': ['Thái Nguyên', 'Bắc Kạn'],
    'tuyen quang': ['Tuyên Quang', 'Hà Giang'],
    'lao cai': ['Lào Cai', 'Yên Bái'],
  };

  static bool _laToaDoVietNam(double lat, double lon) {
    return lat >= 8.0 && lat <= 23.6 && lon >= 102.0 && lon <= 110.0;
  }

  static String _boTienToXa(String xa) {
    return xa
        .trim()
        .replaceFirst(
          RegExp(r'^(xã|phường|thị\s*trấn|xa|phuong|thi\s*tran)\s+', caseSensitive: false),
          '',
        )
        .trim();
  }

  static List<String> _cacTenTinhLienQuan(String tinh) {
    final key = _chuanHoaTenTinh(tinh);
    if (key.isEmpty) return const [];
    final ds = _cacTinhTruocSapNhap[key];
    if (ds != null && ds.isNotEmpty) {
      return ds;
    }
    return [tinh.trim()];
  }

  static List<({double viDo, double kinhDo})> _cacTamTinhLienQuan(String tinh) {
    final res = <({double viDo, double kinhDo})>[];
    for (final ten in _cacTenTinhLienQuan(tinh)) {
      final td = _timToaDoTinhOffline(ten);
      if (td != null) res.add(td);
    }
    return res;
  }

  static ({double viDo, double kinhDo})? _chonDiemGanTinhNhat(
    List<({double viDo, double kinhDo})> candidates,
    List<({double viDo, double kinhDo})> tamTinhs, {
    double maxKm = 130,
  }) {
    if (candidates.isEmpty) return null;
    if (tamTinhs.isEmpty) return candidates.first;

    ({double viDo, double kinhDo})? best;
    var bestDist = double.infinity;
    for (final p in candidates) {
      for (final tam in tamTinhs) {
        final d = _khoangCachKm(p.viDo, p.kinhDo, tam.viDo, tam.kinhDo);
        if (d < bestDist) {
          bestDist = d;
          best = p;
        }
      }
    }
    return (best != null && bestDist <= maxKm) ? best : null;
  }

  Future<List<({double viDo, double kinhDo})>> _timNominatim(
    String query, {
    int limit = 3,
  }) async {
    final q = query.trim();
    if (q.isEmpty) {
      return const [];
    }
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'q': '$q, Việt Nam',
        'limit': '$limit',
        'countrycodes': 'vn',
      });
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is List) {
          final kq = <({double viDo, double kinhDo})>[];
          for (final item in decoded.whereType<Map>()) {
            final lat = double.tryParse(item['lat']?.toString() ?? '');
            final lon = double.tryParse(item['lon']?.toString() ?? '');
            if (lat != null && lon != null && _laToaDoVietNam(lat, lon)) {
              kq.add((viDo: lat, kinhDo: lon));
            }
          }
          return kq;
        }
      }
    } catch (_) {}
    return const [];
  }

  /// Nguồn dự phòng miễn phí (Photon / Komoot) khi Nominatim giới hạn tần suất hoặc chưa cập nhật tên tỉnh mới.
  Future<List<({double viDo, double kinhDo})>> _timPhoton(
    String query, {
    int limit = 5,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': '$q, Vietnam',
        'limit': '$limit',
      });
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map && decoded['features'] is List) {
          final kq = <({double viDo, double kinhDo})>[];
          for (final feat in (decoded['features'] as List).whereType<Map>()) {
            final geom = feat['geometry'];
            if (geom is Map && geom['coordinates'] is List) {
              final coords = geom['coordinates'] as List;
              if (coords.length >= 2) {
                final lon = (coords[0] as num?)?.toDouble();
                final lat = (coords[1] as num?)?.toDouble();
                if (lat != null && lon != null && _laToaDoVietNam(lat, lon)) {
                  kq.add((viDo: lat, kinhDo: lon));
                }
              }
            }
          }
          return kq;
        }
      }
    } catch (_) {}
    return const [];
  }

  /// Tìm tọa độ từ chuỗi địa chỉ với hỗ trợ sáp nhập tỉnh 2025 và nhiều lớp dự phòng:
  /// (Địa chỉ đầy đủ -> Địa chỉ theo tỉnh cũ -> Xã/Phường + các tỉnh liên quan -> Photon -> Tâm tỉnh).
  Future<({double viDo, double kinhDo})?> timToaDoTheoDiaChi(
    String diaChi, {
    String? xaPhuong,
    String? tinhThanh,
  }) async {
    final raw = diaChi.trim();
    if (raw.isEmpty) {
      return null;
    }

    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final tinh = (tinhThanh?.trim().isNotEmpty == true)
        ? tinhThanh!.trim()
        : (parts.isNotEmpty ? parts.last : '');
    final xa = (xaPhuong?.trim().isNotEmpty == true)
        ? xaPhuong!.trim()
        : (parts.length >= 2 ? parts[parts.length - 2] : '');
    final chiTietDuong = parts.length >= 3
        ? parts.sublist(0, parts.length - 2).join(', ')
        : '';

    final cacTenTinh = _cacTenTinhLienQuan(tinh);
    final cacTamTinh = _cacTamTinhLienQuan(tinh);
    ({double viDo, double kinhDo})? toaDoTinh = _timToaDoTinhOffline(tinh);
    if (toaDoTinh == null) {
      for (final p in parts.reversed) {
        toaDoTinh = _timToaDoTinhOffline(p);
        if (toaDoTinh != null) break;
      }
    }

    final daThu = <String>{};

    Future<({double viDo, double kinhDo})?> thuTruyVan(String q) async {
      final clean = q.trim();
      if (clean.isEmpty || !daThu.add(boDau(clean))) return null;

      final kqNom = await _timNominatim(clean, limit: 5);
      final chonNom = _chonDiemGanTinhNhat(kqNom, cacTamTinh);
      if (chonNom != null) return chonNom;

      final kqPho = await _timPhoton(clean, limit: 5);
      final chonPho = _chonDiemGanTinhNhat(kqPho, cacTamTinh);
      if (chonPho != null) return chonPho;

      return null;
    }

    // 1. Thử tìm theo toàn bộ địa chỉ đầy đủ
    final p1 = await thuTruyVan(raw);
    if (p1 != null) return p1;

    // 2. Thử ghép tên đường + Xã/Phường + từng tỉnh liên quan (tỉnh mới + tỉnh trước sáp nhập)
    if (chiTietDuong.isNotEmpty && xa.isNotEmpty) {
      for (final tenTinh in cacTenTinh) {
        final p = await thuTruyVan('$chiTietDuong, $xa, $tenTinh');
        if (p != null) return p;
      }
    }

    // 3. Thử Xã/Phường + từng tỉnh liên quan (ví dụ: "Xã Hưng Mỹ, Trà Vinh")
    if (xa.isNotEmpty) {
      final xaKhongTienTo = _boTienToXa(xa);
      for (final tenTinh in cacTenTinh) {
        final p = await thuTruyVan('$xa, $tenTinh');
        if (p != null) return p;
        if (xaKhongTienTo.isNotEmpty && xaKhongTienTo != xa) {
          final p2 = await thuTruyVan('$xaKhongTienTo, $tenTinh');
          if (p2 != null) return p2;
        }
      }

      // 4. Thử riêng tên Xã/Phường và lọc kết quả gần các tâm tỉnh liên quan nhất
      final pXa = await thuTruyVan(xa);
      if (pXa != null) return pXa;
    }

    // 5. Dự phòng cuối cùng: tìm theo Tỉnh hoặc bảng tọa độ offline
    if (tinh.isNotEmpty) {
      final pTinh = await thuTruyVan(tinh);
      if (pTinh != null) return pTinh;
    }

    return toaDoTinh;
  }
}
