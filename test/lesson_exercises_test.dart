import 'package:dmonly/services/answer_check.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/units.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/word_extras.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/lesson_celebration.dart';
import 'package:dmonly/ui/lesson_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');

/// Five English words that all have example sentences.
const _words = [
  ShownWord(
    word: 'empathy',
    meaning: 'Sharing feelings.',
    lang: 'en',
    level: 1,
  ),
  ShownWord(
    word: 'humble',
    meaning: 'Modest about oneself.',
    lang: 'en',
    level: 1,
  ),
  ShownWord(word: 'reluctant', meaning: 'Unwilling.', lang: 'en', level: 1),
  ShownWord(
    word: 'hindsight',
    meaning: 'Seeing it afterwards.',
    lang: 'en',
    level: 1,
  ),
  ShownWord(word: 'integrity', meaning: 'Being honest.', lang: 'en', level: 1),
];

final _pool = [
  ..._words,
  for (var i = 0; i < 12; i++)
    ShownWord(
      word: 'filler$i',
      meaning: 'Filler meaning $i.',
      lang: 'en',
      level: 1,
    ),
];

bool _has(String text) => find.text(text).evaluate().isNotEmpty;

String _example(ShownWord w) => kWordExtras[w.key]!.example;

Future<void> _settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder, warnIfMissed: false);
  await _settle(tester);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en', 'level': 1});
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
    // No native side: no voice, so listening shows the word in writing.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('a lesson mixes every exercise kind and fits a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: LessonScreen(
          words: _words,
          pool: _pool,
          color: const Color(0xFF2F80FF),
        ),
      ),
    );
    await _settle(tester);

    final seen = <String>{};
    for (var turn = 0; turn < 80; turn++) {
      if (find.byType(LessonCelebration).evaluate().isNotEmpty) break;
      expect(tester.takeException(), isNull, reason: 'turn $turn');
      if (_has('CONTINUE')) {
        await _tap(tester, find.text('CONTINUE'));
      } else if (_has('GOT IT')) {
        seen.add('intro');
        await _tap(tester, find.text('GOT IT'));
      } else if (_has('Match the pairs')) {
        seen.add('pairs');
        for (final w in _words) {
          await _tap(tester, find.text(w.word));
          await _tap(tester, find.text(w.meaning));
        }
        await _settle(tester);
      } else if (_has('Type the word')) {
        seen.add('typing');
        final w = _words.firstWhere(
          (w) => _has(
            '${[w.word[0], for (var i = 1; i < w.word.length; i++) '_'].join(' ')}'
            '   (${w.word.length} letters)',
          ),
        );
        await tester.enterText(find.byType(TextField), w.word);
        await _settle(tester);
        await _tap(tester, find.text('CHECK'));
      } else if (_has('Say this word')) {
        seen.add('speak');
        await _tap(tester, find.text("Can't speak now"));
      } else if (_has('Put the words in order')) {
        seen.add('build');
        final chips = _words
            .map((w) => sentenceChips(_example(w)))
            .firstWhere((c) => c.every(_has));
        for (final c in chips) {
          // The bank comes after the sentence so far: tap the bank's copy.
          await _tap(tester, find.text(c).last);
        }
        await _tap(tester, find.text('CHECK'));
      } else if (_has('Fill in the blank')) {
        seen.add('fill');
        final w = _words.firstWhere((w) {
          final (before, _, after) = splitExample(_example(w), w.word)!;
          return find
              .byWidgetPredicate(
                (x) =>
                    x is RichText &&
                    x.text.toPlainText().contains('$before _______ $after'),
              )
              .evaluate()
              .isNotEmpty;
        });
        await _tap(tester, find.text(w.word));
      } else if (_has('Tap what you hear')) {
        seen.add('listen');
        final w = _words.firstWhere(
          (w) => _has('No voice on this phone. The word is: ${w.word}'),
        );
        await _tap(tester, find.text(w.word).last);
      } else if (_has('What does this mean?')) {
        seen.add('choice');
        final w = _words.firstWhere((w) => _has(w.word));
        await _tap(tester, find.text(w.meaning));
      } else if (_has('Which word means this?')) {
        seen.add('reverse');
        final w = _words.firstWhere((w) => _has(w.meaning));
        await _tap(tester, find.text(w.word));
      } else {
        fail('Unknown screen on turn $turn');
      }
    }
    expect(find.byType(LessonCelebration), findsOneWidget);
    // Five practice words rotate through listen, type, fill, speak and the
    // reverse choice, around the intros, the pairs and the sentence.
    expect(
      seen,
      containsAll([
        'intro',
        'choice',
        'pairs',
        'listen',
        'typing',
        'fill',
        'speak',
        'reverse',
        'build',
      ]),
    );
    // Let the celebration's timers run out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a unit\'s phrases make a lesson of their own', (tester) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final phrases = [
      for (final p in unitsFor('en').first.phrases)
        ShownWord(word: p.text, meaning: p.meaning, lang: 'en'),
    ];
    final pool = [
      for (final u in unitsFor('en'))
        for (final p in u.phrases)
          ShownWord(word: p.text, meaning: p.meaning, lang: 'en'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: LessonScreen(
          words: phrases,
          pool: pool,
          color: const Color(0xFF2F80FF),
          phrases: true,
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('NEW PHRASE'), findsOneWidget);
    for (var turn = 0; turn < 80; turn++) {
      if (find.byType(LessonCelebration).evaluate().isNotEmpty) break;
      expect(tester.takeException(), isNull, reason: 'turn $turn');
      ShownWord shown(String Function(ShownWord) text) =>
          phrases.firstWhere((p) => _has(text(p)));
      if (_has('CONTINUE')) {
        await _tap(tester, find.text('CONTINUE'));
      } else if (_has('GOT IT')) {
        await _tap(tester, find.text('GOT IT'));
      } else if (_has('Match the pairs')) {
        for (final p in phrases) {
          if (!_has(p.word)) continue;
          await _tap(tester, find.text(p.word));
          await _tap(tester, find.text(p.meaning));
        }
        await _settle(tester);
      } else if (_has('Type the word')) {
        final p = shown((p) => p.meaning);
        await tester.enterText(find.byType(TextField), p.word);
        await _settle(tester);
        await _tap(tester, find.text('CHECK'));
      } else if (_has('Say this word')) {
        await _tap(tester, find.text("Can't speak now"));
      } else if (_has('Tap what you hear')) {
        final p = shown(
          (p) => 'No voice on this phone. The word is: ${p.word}',
        );
        await _tap(tester, find.text(p.word).last);
      } else if (_has('What does this mean?')) {
        await _tap(tester, find.text(shown((p) => p.word).meaning));
      } else if (_has('Which word means this?')) {
        await _tap(tester, find.text(shown((p) => p.meaning).word).last);
      } else {
        fail('Unknown screen on turn $turn');
      }
    }
    expect(find.byType(LessonCelebration), findsOneWidget);
    // Phrases are not words: the learned-word count stays as it was.
    expect(ProfileStore.instance.learnedCount, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
