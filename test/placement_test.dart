import 'dart:math' as math;

import 'package:dmonly/services/placement.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:flutter_test/flutter_test.dart';

final _words = [
  for (var level = 1; level <= 3; level++)
    for (var i = 0; i < 8; i++)
      ShownWord(
        word: 'w$level$i',
        meaning: 'Meaning $level $i.',
        lang: 'en',
        level: level,
      ),
];

/// Answers right [rightPerLevel] times of four at each level in turn.
int run(PlacementTest t, List<int> rightPerLevel) {
  var n = 0;
  while (!t.done) {
    final right = rightPerLevel[t.level - 1];
    final askedHere = n % PlacementTest.perLevel;
    final pick = askedHere < right
        ? t.question
        : t.options.firstWhere((o) => o.key != t.question.key);
    t.answer(pick);
    n++;
  }
  return n;
}

void main() {
  test('four choices, the answer among them, all from the same level', () {
    final t = PlacementTest(_words, random: math.Random(1));
    expect(t.available, isTrue);
    expect(t.options, hasLength(4));
    expect(t.options.map((o) => o.key), contains(t.question.key));
    expect(t.options.every((o) => o.level == t.question.level), isTrue);
  });

  test('a beginner stops after the first level', () {
    final t = PlacementTest(_words, random: math.Random(2));
    expect(run(t, [1, 4, 4]), 4);
    expect(t.startLevel, 1);
  });

  test('passing a level starts the learner at the next one', () {
    final t = PlacementTest(_words, random: math.Random(3));
    expect(run(t, [3, 2, 4]), 8);
    expect(t.startLevel, 2);
  });

  test('passing everything starts at Advanced', () {
    final t = PlacementTest(_words, random: math.Random(4));
    expect(run(t, [4, 4, 4]), 12);
    expect(t.startLevel, 3);
  });

  test('a level with too few words is skipped', () {
    final words = _words.where((w) => w.level != 2).toList();
    final t = PlacementTest(words, random: math.Random(5));
    run(t, [4, 0, 4]);
    expect(t.startLevel, 3);
  });

  test('nothing to ask: not available', () {
    final t = PlacementTest(_words.take(3).toList());
    expect(t.available, isFalse);
    expect(t.done, isTrue);
    expect(t.startLevel, 1);
  });
}
