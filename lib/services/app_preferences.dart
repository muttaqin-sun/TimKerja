import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan preferensi lokal aplikasi (tema, "Ingat saya", email terakhir).
///
/// Semua operasi dibuat aman untuk dipanggil sebelum [init] selesai. Jika
/// SharedPreferences tidak tersedia (mis. environment test tanpa mock),
/// operasi get akan mengembalikan nilai default dan operasi set akan diabaikan.
class AppPreferences {
  AppPreferences._();

  static const String themeModeKey = 'app_theme_mode';
  static const String textSizeKey = 'app_text_size';
  static const String rememberMeKey = 'app_remember_me';
  static const String savedEmailKey = 'app_saved_email';

  static SharedPreferences? _prefs;

  /// Muat SharedPreferences lebih awal (dipanggil dari `main()`).
  static Future<void> init() async {
    _prefs ??= await _load();
  }

  /// Hapus cache agar test dapat memakai store SharedPreferences yang baru.
  @visibleForTesting
  static void resetForTest() {
    _prefs = null;
  }

  static Future<SharedPreferences?> _load() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<SharedPreferences?> _getPrefs() async {
    return _prefs ??= await _load();
  }

  /// Nilai sinkron untuk kasus yang sudah dipastikan lewat [init].
  static bool get rememberMe => _prefs?.getBool(rememberMeKey) ?? true;

  static Future<bool> getBool(String key, {bool defaultValue = false}) async {
    final prefs = await _getPrefs();
    return prefs?.getBool(key) ?? defaultValue;
  }

  static Future<String?> getString(String key) async {
    final prefs = await _getPrefs();
    return prefs?.getString(key);
  }

  static Future<void> setBool(String key, bool value) async {
    final prefs = await _getPrefs();
    await prefs?.setBool(key, value);
  }

  static Future<void> setString(String key, String value) async {
    final prefs = await _getPrefs();
    await prefs?.setString(key, value);
  }

  static Future<void> remove(String key) async {
    final prefs = await _getPrefs();
    await prefs?.remove(key);
  }
}
