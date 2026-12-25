import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timkerja/services/app_preferences.dart';
import 'package:timkerja/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppPreferences.resetForTest();
  });

  test('memulihkan mode gelap yang tersimpan', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.themeModeKey: 'dark',
    });
    AppPreferences.resetForTest();
    await AppPreferences.init();

    await AppThemeController.instance.loadSavedThemeMode();

    expect(AppThemeController.instance.themeMode, ThemeMode.dark);
    expect(AppThemeController.instance.isDarkMode, isTrue);
  });

  test('memulihkan mode system yang tersimpan', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.themeModeKey: 'system',
    });
    AppPreferences.resetForTest();
    await AppPreferences.init();

    await AppThemeController.instance.loadSavedThemeMode();

    expect(AppThemeController.instance.themeMode, ThemeMode.system);
  });

  test('nilai tidak dikenal kembali ke mode terang', () async {
    AppThemeController.instance.setThemeMode(ThemeMode.dark);
    await pumpEventQueue();

    SharedPreferences.setMockInitialValues({
      AppPreferences.themeModeKey: 'nilai-tidak-dikenal',
    });
    AppPreferences.resetForTest();
    await AppPreferences.init();

    await AppThemeController.instance.loadSavedThemeMode();

    expect(AppThemeController.instance.themeMode, ThemeMode.light);
  });

  test('setThemeMode menyimpan pilihan ke SharedPreferences', () async {
    await AppPreferences.init();

    AppThemeController.instance.setThemeMode(ThemeMode.dark);
    await pumpEventQueue();

    expect(await AppPreferences.getString(AppPreferences.themeModeKey), 'dark');
  });
}
