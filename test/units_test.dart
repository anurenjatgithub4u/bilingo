import 'package:dmonly/services/units.dart';
import 'package:dmonly/services/vocab.dart' show kLanguageNames;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every language in the app has units, each complete', () {
    for (final lang in kLanguageNames.keys) {
      final units = unitsFor(lang);
      expect(units.length, greaterThanOrEqualTo(2), reason: lang);
      for (final u in units) {
        expect(u.title, isNotEmpty);
        expect(u.goal, isNotEmpty);
        expect(u.tip.body, isNotEmpty, reason: '$lang ${u.title}');
        // Enough phrases for a lesson's four-way choices and its pairs.
        expect(u.phrases.length, greaterThanOrEqualTo(4), reason: '$lang ${u.title}');
        final texts = u.phrases.map((p) => p.text).toSet();
        expect(texts.length, u.phrases.length, reason: 'duplicate in $lang');
        final meanings = u.phrases.map((p) => p.meaning).toSet();
        expect(meanings.length, u.phrases.length, reason: 'same meaning in $lang');
      }
    }
  });

  test('other scripts give a romanisation first, as the word list does', () {
    for (final lang in ['hi', 'ja', 'ko', 'ar']) {
      for (final u in unitsFor(lang)) {
        for (final p in u.phrases) {
          expect(p.meaning, startsWith('('), reason: '$lang ${p.text}');
        }
      }
    }
  });

  test('days map to units five at a time', () {
    expect(unitIndexForDay('en', 1), 0);
    expect(unitIndexForDay('en', 5), 0);
    expect(unitIndexForDay('en', 6), 1);
    expect(startsUnit('en', 1), isTrue);
    expect(startsUnit('en', 6), isTrue);
    expect(startsUnit('en', 7), isFalse);
    final last = unitsFor('en').length * kUnitDays;
    expect(unitIndexForDay('en', last), unitsFor('en').length - 1);
    expect(unitIndexForDay('en', last + 1), isNull);
    expect(unitIndexForDay('xx', 1), isNull);
  });
}
