import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timkerja/services/app_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppPreferences.resetForTest();
    await AppPreferences.init();
  });

  test('nilai default "Ingat saya" adalah true', () {
    expect(AppPreferences.rememberMe, isTrue);
  });

  test('menyimpan dan membaca bool', () async {
    await AppPreferences.setBool(AppPreferences.rememberMeKey, false);

    expect(
      await AppPreferences.getBool(
        AppPreferences.rememberMeKey,
        defaultValue: true,
      ),
      isFalse,
    );
    expect(AppPreferences.rememberMe, isFalse);
  });

  test('menyimpan, membaca, dan menghapus string', () async {
    await AppPreferences.setString(
      AppPreferences.savedEmailKey,
      'pengguna@timkerja.app',
    );

    expect(
      await AppPreferences.getString(AppPreferences.savedEmailKey),
      'pengguna@timkerja.app',
    );

    await AppPreferences.remove(AppPreferences.savedEmailKey);
    expect(
      await AppPreferences.getString(AppPreferences.savedEmailKey),
      isNull,
    );
  });

  test('getBool memakai nilai default saat key tidak ada', () async {
    expect(
      await AppPreferences.getBool('key_tidak_ada', defaultValue: true),
      isTrue,
    );
    expect(await AppPreferences.getBool('key_tidak_ada'), isFalse);
  });
}
