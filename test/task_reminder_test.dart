import 'package:flutter_test/flutter_test.dart';
import 'package:timkerja/data/app_data.dart';

void main() {
  group('AppDataController.reminderLeadTimeFor', () {
    test('memetakan seluruh pilihan pengingat per task', () {
      expect(
        AppDataController.reminderLeadTimeFor('Pada saat tenggat waktu'),
        Duration.zero,
      );
      expect(
        AppDataController.reminderLeadTimeFor('15 menit sebelumnya'),
        const Duration(minutes: 15),
      );
      expect(
        AppDataController.reminderLeadTimeFor('1 jam sebelumnya'),
        const Duration(hours: 1),
      );
      expect(
        AppDataController.reminderLeadTimeFor('1 hari sebelumnya'),
        const Duration(days: 1),
      );
    });

    test('nilai kosong atau tidak dikenal memakai fallback 1 hari', () {
      expect(
        AppDataController.reminderLeadTimeFor(null),
        const Duration(days: 1),
      );
      expect(
        AppDataController.reminderLeadTimeFor(''),
        const Duration(days: 1),
      );
      expect(
        AppDataController.reminderLeadTimeFor('custom tidak dikenal'),
        const Duration(days: 1),
      );
    });

    test('mendukung variasi teks bahasa Inggris', () {
      expect(
        AppDataController.reminderLeadTimeFor('At due time'),
        Duration.zero,
      );
      expect(
        AppDataController.reminderLeadTimeFor('30 minutes before'),
        const Duration(minutes: 30),
      );
      expect(
        AppDataController.reminderLeadTimeFor('2 hours before'),
        const Duration(hours: 2),
      );
    });
  });
}
