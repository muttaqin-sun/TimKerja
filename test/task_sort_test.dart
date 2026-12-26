import 'package:flutter_test/flutter_test.dart';
import 'package:timkerja/data/app_data.dart';

void main() {
  group('AppDataController.sortTasksCompletedLast', () {
    test('menempatkan task selesai di bawah dan mengurutkan alfabetis', () {
      final tasks = [
        {'id': '1', 'title': 'Zebra', 'isDone': true},
        {'id': '2', 'title': 'Beta', 'isDone': false},
        {'id': '3', 'title': 'Alpha', 'isDone': false},
        {'id': '4', 'title': 'Apple', 'isDone': true},
      ];

      final sorted = AppDataController.sortTasksCompletedLast(tasks);

      expect(sorted.map((t) => t['title']).toList(), [
        'Alpha',
        'Beta',
        'Apple',
        'Zebra',
      ]);
    });

    test('tidak membalik urutan task dengan judul sama (stabil)', () {
      final tasks = [
        {'id': 'first', 'title': 'Sama', 'isDone': false},
        {'id': 'second', 'title': 'Sama', 'isDone': false},
      ];

      final sorted = AppDataController.sortTasksCompletedLast(tasks);

      expect(sorted.map((t) => t['id']).toList(), ['first', 'second']);
    });
  });
}
