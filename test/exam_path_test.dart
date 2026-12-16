import 'dart:convert';
import 'dart:io';

import 'package:dmonly/services/content_packs.dart';
import 'package:dmonly/ui/exam_path.dart';
import 'package:flutter_test/flutter_test.dart';

List<ContentItem> _bank(String path) => [
  for (final j in jsonDecode(File(path).readAsStringSync()) as List)
    ?ContentItem.tryParse((j as Map).cast<String, dynamic>()),
];

void main() {
  for (final exam in ['psc', 'ssc']) {
    test('$exam lessons: five questions each, easy first, same every time', () {
      final items = _bank('assets/generated/$exam.json');
      final a = examLessons(exam, items);
      final b = examLessons(exam, [...items.reversed]);
      expect(a, isNotEmpty);
      expect(a.every((l) => l.items.length == kExamLessonSize), isTrue);
      // Levels never go back down.
      for (var i = 1; i < a.length; i++) {
        expect(a[i].level, greaterThanOrEqualTo(a[i - 1].level));
      }
      expect(a.first.level, 1);
      // The order does not depend on how the bank was read.
      expect(
        [for (final l in a) for (final i in l.items) examKey(i)],
        [for (final l in b) for (final i in l.items) examKey(i)],
      );
      // No question twice.
      final keys = [for (final l in a) for (final i in l.items) examKey(i)];
      expect(keys.toSet(), hasLength(keys.length));
      expect(keys.every((k) => k.startsWith('$exam|q')), isTrue);
    });
  }
}
