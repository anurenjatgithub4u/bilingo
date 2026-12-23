import 'dart:math' as math;

import 'package:dmonly/services/boo_progress.dart';
import 'package:dmonly/services/goals_store.dart';
import 'package:dmonly/services/path_plan.dart';
import 'package:dmonly/services/premium_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/tutor_questions.dart';
import 'package:dmonly/services/tutor_store.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/tutor_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _de = [
  ShownWord(word: 'Katze', meaning: 'Cat.', lang: 'de', level: 1),
  ShownWord(word: 'Hund', meaning: 'Dog.', lang: 'de', level: 1),
  ShownWord(word: 'Haus', meaning: 'House.', lang: 'de', level: 1),
  ShownWord(word: 'Schule', meaning: 'School.', lang: 'de', level: 1),
  ShownWord(word: 'Freund', meaning: 'Friend.', lang: 'de', level: 1),
  ShownWord(word: 'Heimat', meaning: 'Home, homeland.', lang: 'de', level: 2),
];

class _Words extends WordService {
  const _Words();

  @override
  Future<List<ShownWord>> pathWords(String lang, {int? limit}) async =>
      _de.where((w) => w.lang == lang).toList();

  @override
  Future<List<ShownWord>> todayWords() async => const [];

  @override
  Future<bool> speak(String text, String lang, {bool slow = false}) async =>
      true;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 700));
  }
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const TutorChatScreen(lang: 'de', service: _Words()),
    ),
  );
  await _settle(tester);
}

/// A reply button above the chat bar.
Finder _reply(String text) =>
    find.descendant(of: find.byType(Wrap).last, matching: find.text(text));

/// Taps the first reply offered.
Future<void> _tapReply(WidgetTester tester) async {
  // The reply bar is the last Wrap on screen; word cards have their own.
  final chip = find.descendant(
    of: find.byType(Wrap).last,
    matching: find.byType(InkWell),
  );
  expect(chip, findsWidgets);
  await tester.tap(chip.first);
  await _settle(tester);
}

void main() {
  var now = DateTime(2026, 12, 22, 10);
  setUp(() async {
    SharedPreferences.setMockInitialValues({'name': 'Anu'});
    now = DateTime(2026, 12, 22, 10);
    BooProgress.clock = () => now;
    BooProgress.instance.resetForTest();
    await BooProgress.instance.load();
    TutorStore.instance.resetForTest();
    await TutorStore.instance.load();
    await ProfileStore.instance.load();
    await GoalsStore.instance.load();
    PremiumStore.instance.resetForTest();
  });

  group('BooProgress', () {
    final store = BooProgress.instance;

    test('a right answer spaces a word out; a wrong one brings it back', () {
      store.recordAnswer('de|Katze', correct: true);
      store.recordAnswer('de|Hund', correct: false);
      // The missed word is due the next day; the known one after two.
      now = now.add(const Duration(days: 1));
      expect(store.dueWords('de'), ['de|Hund']);
      now = now.add(const Duration(days: 1));
      expect(store.dueWords('de'), ['de|Hund', 'de|Katze']);
      store.recordAnswer('de|Katze', correct: true);
      expect(store.dueWords('de'), ['de|Hund']);
      expect(store.weakWords('de'), ['de|Hund']);
      expect(store.dueWords('fr'), isEmpty);
    });

    test('lessons, tests and accuracy add up per language', () {
      store.lessonTaught('de', 5);
      store.recordAnswer('de|Katze', correct: true);
      store.recordAnswer('de|Hund', correct: false);
      store.testTaken('de', right: 8, total: 10);
      store.testTaken('de', right: 5, total: 10);
      final s = store.statsOf('de');
      expect(s.lessons, 1);
      expect(s.wordsTaught, 5);
      expect(s.accuracy, 50);
      expect((s.tests, s.testsPassed, s.bestTest), (2, 1, 80));
      expect(store.statsOf('fr').lessons, 0);
    });

    test('survives a restart and merges the cloud copy', () async {
      store.lessonTaught('de', 5);
      store.recordAnswer('de|Katze', correct: false);
      store.resetForTest();
      await store.load();
      expect(store.statsOf('de').lessons, 1);
      expect(store.weakWords('de'), ['de|Katze']);

      final cloud = store.toCloud();
      store.resetForTest();
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.mergeCloud(cloud.cast<String, dynamic>());
      expect(store.statsOf('de').lessons, 1);
      expect(store.weakWords('de'), ['de|Katze']);
    });
  });

  group('path plan', () {
    test('lessons, a chest per day and a test per level', () {
      final stops = buildPathStops(_de);
      expect(
        [
          for (final s in stops)
            s.checkpoint
                ? 'test${s.level}'
                : s.chest
                ? 'chest${s.day}'
                : 'lesson${s.day}.${s.number}',
        ],
        ['lesson1.1', 'chest1', 'test1', 'lesson2.1', 'chest2', 'test2'],
      );
      expect(stops.first.words, hasLength(5));
    });

    test('the current stop moves on as words are learned', () async {
      final stops = buildPathStops(_de);
      expect(currentStop(stops, 'de'), 0);
      await ProfileStore.instance.markLearned(stops[0].words.map((w) => w.key));
      expect(currentStop(stops, 'de'), 1);
      await ProfileStore.instance.claimChest('de', 1);
      expect(currentStop(stops, 'de'), 2);
    });
  });

  test('lesson questions cover each new word, with the answer offered', () {
    final maker = TutorQuestions(random: math.Random(3));
    final words = _de.take(5).toList();
    final round = maker.lesson(words: words, pool: _de, lang: 'de');
    expect(round.length, greaterThanOrEqualTo(words.length));
    expect({
      for (final q in round) q.wordKey,
    }, containsAll(words.map((w) => w.key)));
    for (final q in round) {
      expect(q.options[q.answer], isNotEmpty);
      expect(q.isRight(q.options[q.answer]), isTrue);
    }
    final test = maker.mixed(words: _de, pool: _de, lang: 'de', count: 4);
    expect(test, hasLength(4));
  });

  testWidgets('Boo teaches the next lesson: cards, a quiz, words learned', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('YOUR NEXT LESSON'), findsOneWidget);
    await tester.tap(find.text('Day 1 \u00b7 Lesson 1'));
    await _settle(tester);
    // A new unit opens with its grammar tip, then the first word card.
    expect(find.text('du or Sie?'), findsOneWidget);
    expect(find.text('die Katze'), findsOneWidget);

    // Five word cards, each with a Got it.
    for (var i = 0; i < 5; i++) {
      expect(_reply('Got it'), findsOneWidget, reason: 'card ${i + 1}');
      expect(find.text('Listen'), findsWidgets);
      await tester.tap(_reply('Got it'));
      await _settle(tester);
    }
    expect(
      find.textContaining('Now let\u2019s see if they stuck'),
      findsOneWidget,
    );

    // Answer until the lesson ends; missed words come back once.
    for (var i = 0; i < 25 && _reply('Next lesson').evaluate().isEmpty; i++) {
      if (_reply('Open my reward').evaluate().isNotEmpty) break;
      await _tapReply(tester);
    }
    expect(find.textContaining('Lesson done!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    for (final w in _de.take(5)) {
      expect(ProfileStore.instance.isLearned(w.key), isTrue);
    }
    expect(BooProgress.instance.statsOf('de').lessons, 1);
    expect(BooProgress.instance.statsOf('de').answers, greaterThan(0));

    // Next on the path: the day's chest, then the level test.
    await tester.tap(_reply('Open my reward'));
    await _settle(tester);
    expect(find.textContaining('reward chest'), findsOneWidget);
    expect(ProfileStore.instance.chestClaimed('de', 1), isTrue);
    expect(_reply('Take the level test'), findsOneWidget);
  });

  testWidgets('the Revise tab can hand the next lesson to Boo', (tester) async {
    await _open(tester);
    booTeachRequest.value++;
    await _settle(tester);
    expect(find.textContaining('Day 1, lesson 1'), findsOneWidget);
    expect(_reply('Got it'), findsOneWidget);
  });
}
