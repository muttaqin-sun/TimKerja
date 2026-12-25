import 'package:supabase_flutter/supabase_flutter.dart';

/// [LocalStorage] Supabase yang menghormati pilihan "Ingat saya".
///
/// - Saat [rememberSession] `true`, token sesi disimpan seperti biasa sehingga
///   pengguna tetap login setelah aplikasi ditutup.
/// - Saat `false`, token tidak disimpan (dan token lama dihapus). Sesi tetap
///   aktif selama aplikasi berjalan, tetapi hilang saat aplikasi dibuka ulang.
class RememberMeLocalStorage extends LocalStorage {
  RememberMeLocalStorage({
    required this.persistSessionKey,
    this.rememberSession = true,
  });

  final String persistSessionKey;
  bool rememberSession;

  /// Instance aktif yang dipakai `main.dart`, agar layar login bisa mengubah
  /// preferensi sebelum proses autentikasi berjalan.
  static RememberMeLocalStorage? instance;

  SharedPreferencesLocalStorage? _delegate;

  @override
  Future<void> initialize() async {
    final delegate = SharedPreferencesLocalStorage(
      persistSessionKey: persistSessionKey,
    );
    await delegate.initialize();
    _delegate = delegate;
  }

  @override
  Future<bool> hasAccessToken() async {
    if (!rememberSession) return false;
    return await _delegate?.hasAccessToken() ?? false;
  }

  @override
  Future<String?> accessToken() async {
    if (!rememberSession) return null;
    return _delegate?.accessToken();
  }

  @override
  Future<void> removePersistedSession() async {
    await _delegate?.removePersistedSession();
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    final delegate = _delegate;
    if (delegate == null) return;

    if (rememberSession) {
      await delegate.persistSession(persistSessionString);
    } else {
      await delegate.removePersistedSession();
    }
  }

  /// Ubah preferensi sekaligus bersihkan token tersimpan saat dimatikan.
  Future<void> setRememberSession(bool value) async {
    rememberSession = value;
    if (!value) {
      await removePersistedSession();
    }
  }
}
