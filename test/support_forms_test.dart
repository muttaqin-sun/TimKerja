import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:timkerja/screens/settings/contact_support_screen.dart';
import 'package:timkerja/screens/settings/report_problem_screen.dart';
import 'package:timkerja/services/support_service.dart';
import 'package:timkerja/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget wrap(Widget child) =>
      MaterialApp(theme: AppTheme.lightTheme, home: child);

  // Form "Laporkan Masalah" lebih tinggi dari layar uji default (800x600),
  // sehingga tombol kirim belum dibangun oleh ListView. Perbesar viewport agar
  // seluruh field dan tombol tersedia tanpa perlu scroll manual.
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Hubungi Kami', () {
    testWidgets('menampilkan pesan validasi untuk field kosong', (
      tester,
    ) async {
      var senderDipanggil = false;
      await tester.pumpWidget(
        wrap(
          ContactSupportScreen(
            sender: (_) async {
              senderDipanggil = true;
              return true;
            },
          ),
        ),
      );

      await tester.ensureVisible(find.text('Kirim Pesan'));
      await tester.tap(find.text('Kirim Pesan'));
      await tester.pumpAndSettle();

      expect(senderDipanggil, isFalse);
      expect(find.text('Judul pesan wajib diisi.'), findsOneWidget);
      expect(find.text('Pesan wajib diisi.'), findsOneWidget);
    });

    testWidgets('mengirim tiket dan menampilkan konfirmasi', (tester) async {
      SupportTicketDraft? tiket;
      await tester.pumpWidget(
        wrap(
          ContactSupportScreen(
            sender: (draft) async {
              tiket = draft;
              return true;
            },
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Kendala masuk ke akun',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Saya tidak bisa masuk ke akun saya sejak pagi.',
      );

      await tester.ensureVisible(find.text('Kirim Pesan'));
      await tester.tap(find.text('Kirim Pesan'));
      await tester.pumpAndSettle();

      expect(find.text('Pesan terkirim!'), findsOneWidget);
      expect(tiket, isNotNull);
      expect(tiket!.type, 'contact');
      expect(tiket!.subject, 'Kendala masuk ke akun');
      expect(tiket!.message, contains('tidak bisa masuk'));
    });

    testWidgets('menampilkan snackbar saat pengiriman gagal', (tester) async {
      await tester.pumpWidget(
        wrap(ContactSupportScreen(sender: (_) async => false)),
      );

      await tester.enterText(find.byType(TextFormField).at(0), 'Pertanyaan');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Mohon bantuannya untuk masalah ini.',
      );

      await tester.ensureVisible(find.text('Kirim Pesan'));
      await tester.tap(find.text('Kirim Pesan'));
      await tester.pumpAndSettle();

      expect(find.text('Pesan terkirim!'), findsNothing);
      expect(
        find.text('Pesan gagal dikirim. Periksa koneksi Anda lalu coba lagi.'),
        findsOneWidget,
      );
    });
  });

  group('Laporkan Masalah', () {
    testWidgets('menampilkan pesan validasi untuk field kosong', (
      tester,
    ) async {
      useTallSurface(tester);
      await tester.pumpWidget(
        wrap(ReportProblemScreen(sender: (_) async => true)),
      );

      await tester.ensureVisible(find.text('Kirim Laporan'));
      await tester.tap(find.text('Kirim Laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan masalah wajib diisi.'), findsOneWidget);
      expect(find.text('Detail masalah wajib diisi.'), findsOneWidget);
    });

    testWidgets('mengirim laporan bug beserta langkah reproduksi', (
      tester,
    ) async {
      useTallSurface(tester);
      SupportTicketDraft? tiket;
      await tester.pumpWidget(
        wrap(
          ReportProblemScreen(
            sender: (draft) async {
              tiket = draft;
              return true;
            },
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Tombol simpan tidak merespons',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Saat menekan simpan, tidak terjadi apa-apa.',
      );
      await tester.enterText(
        find.byType(TextFormField).at(2),
        '1. Buka board\n2. Ketuk task\n3. Tekan simpan',
      );

      await tester.ensureVisible(find.text('Kirim Laporan'));
      await tester.tap(find.text('Kirim Laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Laporan terkirim!'), findsOneWidget);
      expect(tiket, isNotNull);
      expect(tiket!.type, 'bug');
      expect(tiket!.steps, contains('Tekan simpan'));
    });
  });
}
