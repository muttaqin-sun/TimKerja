import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timkerja/screens/settings/faq_screen.dart';
import 'package:timkerja/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Future<void> pumpFaq(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const FaqScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('menampilkan seluruh pertanyaan FAQ', (tester) async {
    await pumpFaq(tester);

    expect(find.text('Apakah saya bisa berpindah peran?'), findsOneWidget);
    expect(
      find.text('Dari mana saya mendapatkan kode undangan?'),
      findsOneWidget,
    );
    expect(
      find.text('Apakah anggota bisa membuat task sendiri?'),
      findsOneWidget,
    );
    expect(
      find.text('Bagaimana kalau hasil kerja saya diminta revisi?'),
      findsOneWidget,
    );
    expect(
      find.text('Di mana saya bisa melihat laporan proyek?'),
      findsOneWidget,
    );
  });

  testWidgets('jawaban tersembunyi sampai pertanyaan diketuk', (tester) async {
    await pumpFaq(tester);

    expect(find.textContaining('Peran akun dipilih'), findsNothing);

    await tester.tap(find.text('Apakah saya bisa berpindah peran?'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Peran akun dipilih'), findsOneWidget);
  });

  testWidgets('membuka pertanyaan lain menutup jawaban sebelumnya', (
    tester,
  ) async {
    await pumpFaq(tester);

    await tester.tap(find.text('Apakah saya bisa berpindah peran?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peran akun dipilih'), findsOneWidget);

    await tester.tap(find.text('Dari mana saya mendapatkan kode undangan?'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Peran akun dipilih'), findsNothing);
    expect(find.textContaining('kode undangan unik'), findsOneWidget);
  });

  testWidgets('mengetuk ulang pertanyaan menutup jawabannya', (tester) async {
    await pumpFaq(tester);

    await tester.tap(find.text('Apakah saya bisa berpindah peran?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peran akun dipilih'), findsOneWidget);

    await tester.tap(find.text('Apakah saya bisa berpindah peran?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Peran akun dipilih'), findsNothing);
  });
}
