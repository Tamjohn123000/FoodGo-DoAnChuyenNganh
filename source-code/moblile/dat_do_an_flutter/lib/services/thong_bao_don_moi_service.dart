import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_tts/flutter_tts.dart';

class ThongBaoDonMoiService {
  static const String cauThongBaoMacDinh = 'Bạn có đơn hàng từ Foodgo';
  static const String _keyBatAm = 'foodgo_chu_quan_bat_am_bao_don';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  final FlutterTts _tts = FlutterTts();
  bool _daKhoiTaoTts = false;

  Future<void> khoiTao() async {
    if (_daKhoiTaoTts) return;
    _daKhoiTaoTts = true;
    try {
      await _tts.setVolume(1.0);
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      try {
        final ok = await _tts.isLanguageAvailable('vi-VN');
        if (ok == true || ok == 1) {
          await _tts.setLanguage('vi-VN');
        } else {
          await _tts.setLanguage('vi');
        }
      } catch (_) {
        try {
          await _tts.setLanguage('vi-VN');
        } catch (_) {}
      }
    } catch (_) {
      // Nếu thiết bị chưa cài TTS thì vẫn giữ rung và thông báo hiển thị.
    }
  }

  Future<void> phatThongBaoDonMoi({
    String noiDung = cauThongBaoMacDinh,
    bool phatGiongNoi = true,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    if (!phatGiongNoi) return;

    await khoiTao();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    try {
      await _tts.stop();
      await _tts.speak(noiDung);
    } catch (_) {}
  }

  Future<void> dung() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<bool> docBatAmThanh() async {
    try {
      final raw = await _storage.read(key: _keyBatAm);
      if (raw == null) return true;
      return raw != '0';
    } catch (_) {
      return true;
    }
  }

  Future<void> luuBatAmThanh(bool bat) async {
    try {
      await _storage.write(key: _keyBatAm, value: bat ? '1' : '0');
    } catch (_) {}
  }

  String _keyDonDaBao(int maCuaHang) => 'foodgo_don_da_bao_$maCuaHang';

  /// Trả về null nếu cửa hàng này chưa từng lưu lịch sử báo đơn trên máy.
  Future<Set<int>?> docDonDaBao(int maCuaHang) async {
    try {
      final raw = await _storage.read(key: _keyDonDaBao(maCuaHang));
      if (raw == null) return null;
      if (raw.trim().isEmpty) return <int>{};
      return raw
          .split(',')
          .map((e) => int.tryParse(e.trim()))
          .whereType<int>()
          .toSet();
    } catch (_) {
      return null;
    }
  }

  Future<void> luuDonDaBao(int maCuaHang, Set<int> ids) async {
    try {
      final sorted = ids.toList()..sort();
      final trimmed = sorted.length > 200
          ? sorted.sublist(sorted.length - 200)
          : sorted;
      await _storage.write(
        key: _keyDonDaBao(maCuaHang),
        value: trimmed.join(','),
      );
    } catch (_) {}
  }
}
