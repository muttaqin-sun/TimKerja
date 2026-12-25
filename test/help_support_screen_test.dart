import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timkerja/screens/settings/contact_support_screen.dart';
import 'package:timkerja/screens/settings/faq_screen.dart';
import 'package:timkerja/screens/settings/help_support_screen.dart';
import 'package:timkerja/screens/settings/report_problem_screen.dart';
import 'package:timkerja/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<void> pumpHelp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const HelpSupportScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menu FAQ membuka halaman FAQ', (tester) async {
    await pumpHelp(tester);

    await tester.ensureVisible(find.text('FAQ'));
    await tester.tap(find.text('FAQ'));
    await tester.pumpAndSettle();

    expect(find.byType(FaqScreen), findsOneWidget);
  });

  testWidgets('menu Hubungi Kami membuka formulir kontak', (tester) async {
    await pumpHelp(tester);

    await tester.ensureVisible(find.text('Hubungi Kami'));
    await tester.tap(find.text('Hubungi Kami'));
    await tester.pumpAndSettle();

    expect(find.byType(ContactSupportScreen), findsOneWidget);
    expect(find.text('Kirim Pesan'), findsOneWidget);
  });

  testWidgets('menu Laporkan Masalah membuka formulir laporan', (tester) async {
    await pumpHelp(tester);

    await tester.ensureVisible(find.text('Laporkan Masalah'));
    await tester.tap(find.text('Laporkan Masalah'));
    await tester.pumpAndSettle();

    expect(find.byType(ReportProblemScreen), findsOneWidget);
    expect(find.text('Kirim Laporan'), findsOneWidget);
  });
}
