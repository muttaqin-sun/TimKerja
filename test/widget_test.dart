import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timkerja/screens/settings/appearance_screen.dart';
import 'package:timkerja/services/app_preferences.dart';
import 'package:timkerja/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    // Persistensi tema diuji terpisah di `theme_persistence_test.dart` (plain
    // test). Di widget test ini kita hanya memverifikasi interaksi UI dan
    // perubahan state, sehingga tidak perlu menunggu SharedPreferences.
    SharedPreferences.setMockInitialValues({});
    AppPreferences.resetForTest();
    AppThemeController.instance.setThemeMode(ThemeMode.light);
  });

  testWidgets('AppearanceScreen mengubah tema terang/gelap', (
    WidgetTester tester,
  ) async {
    expect(AppThemeController.instance.isDarkMode, isFalse);
    expect(AppColors.background, const Color(0xFFFFFFFF));

    await tester.pumpWidget(const MaterialApp(home: AppearanceScreen()));

    // Aktifkan mode gelap.
    await tester.tap(find.text('Gelap'));
    await tester.pump();

    expect(AppThemeController.instance.isDarkMode, isTrue);
    expect(AppColors.isDarkMode, isTrue);
    expect(AppColors.background, const Color(0xFF0F172A));
    expect(AppColors.surface, const Color(0xFF1E293B));

    // Kembali ke mode terang.
    await tester.tap(find.text('Terang'));
    await tester.pump();

    expect(AppThemeController.instance.isDarkMode, isFalse);
    expect(AppColors.isDarkMode, isFalse);
    expect(AppColors.background, const Color(0xFFFFFFFF));
  });
}
