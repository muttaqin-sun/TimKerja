import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timkerja/services/remember_me_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const persistSessionKey = 'sb-test-auth-token';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('menyimpan token saat rememberSession true', () async {
    final storage = RememberMeLocalStorage(
      persistSessionKey: persistSessionKey,
    );
    await storage.initialize();

    expect(await storage.hasAccessToken(), isFalse);

    await storage.persistSession('token-pertama');

    expect(await storage.hasAccessToken(), isTrue);
    expect(await storage.accessToken(), 'token-pertama');
  });

  test('tidak menyimpan token saat rememberSession false', () async {
    final storage = RememberMeLocalStorage(
      persistSessionKey: persistSessionKey,
      rememberSession: false,
    );
    await storage.initialize();

    await storage.persistSession('token-kedua');

    expect(await storage.hasAccessToken(), isFalse);
    expect(await storage.accessToken(), isNull);
  });

  test('mematikan remember me menghapus token lama', () async {
    final storage = RememberMeLocalStorage(
      persistSessionKey: persistSessionKey,
    );
    await storage.initialize();

    await storage.persistSession('token-lama');
    expect(await storage.hasAccessToken(), isTrue);

    await storage.setRememberSession(false);
    expect(await storage.hasAccessToken(), isFalse);

    await storage.setRememberSession(true);
    await storage.persistSession('token-baru');
    expect(await storage.accessToken(), 'token-baru');
  });
}
