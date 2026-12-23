import 'package:dmonly/services/content_packs.dart';
import 'package:dmonly/services/missed_questions.dart';
import 'package:dmonly/services/premium_gates.dart';
import 'package:dmonly/services/premium_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/exam_path.dart';
import 'package:dmonly/ui/mistakes_review.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lets real loading (asset reads) finish and frames run, without waiting
/// for endless animations to stop.
Future<void> settle(WidgetTester tester, [Finder? until]) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
    if (until != null && until.evaluate().isNotEmpty) break;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PremiumStore.instance.resetForTest();
    await ProgressStore.instance.load();
    ProgressStore.instance.startTier = 1;
    await MissedQuestions.instance.load();
    await ProfileStore.instance.load();
  });

  group('Hard is Premium', () {
    test('a free learner tops out at Medium, with no Hard stretch', () async {
      final p = ProgressStore.instance;
      expect(feedDifficulty('jee', premium: false), (1, true));
      await p.setDifficulty('jee', 2);
      expect(feedDifficulty('jee', premium: false), (2, false));
      // An old Hard pick falls back to Auto for a free learner.
      await p.setDifficulty('jee', 3);
      expect(activeChoice('jee', premium: false), isNull);
      expect(feedDifficulty('jee', premium: false), (1, true));
      // Premium keeps it.
      expect(activeChoice('jee', premium: true), 3);
      expect(feedDifficulty('jee', premium: true), (3, false));
    });

    test('Auto never reaches Hard for free learners', () async {
      final p = ProgressStore.instance..startTier = 3;
      expect(p.tierOf('upsc'), 3);
      // Medium, and no stretch beyond it.
      expect(feedDifficulty('upsc', premium: false), (2, false));
      expect(feedDifficulty('upsc', premium: true), (3, true));
      p.startTier = 2;
      expect(feedDifficulty('neet', premium: false), (2, false));
      expect(feedDifficulty('neet', premium: true), (2, true));
    });

    test('follows the Premium store by default', () async {
      await ProgressStore.instance.setDifficulty('ssc', 3);
      expect(activeChoice('ssc'), isNull);
      PremiumStore.instance.resetForTest(premium: true);
      expect(activeChoice('ssc'), 3);
    });
  });

  group('mistakes list', () {
    test('all misses, due or not, longest-waiting first', () async {
      final m = MissedQuestions.instance;
      m.record('a', correct: false);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      m.record('b', correct: false);
      expect(m.count, 2);
      expect(m.missedAmong(['b', 'x', 'a'], (k) => k), ['a', 'b']);
      // Not due yet (10 minutes), but still on the review list.
      expect(m.dueAmong(['a', 'b'], (k) => k), isEmpty);
      m.record('a', correct: true);
      expect(m.missedAmong(['a', 'b'], (k) => k), ['b']);
    });

    test('a lesson miss uses the same key as the feed reel', () async {
      await ContentPacks.instance.ensureLoaded('jee');
      final items = ContentPacks.instance.itemsFor('jee');
      final item = items.firstWhere((i) => !i.isOrder && i.code == null);
      MissedQuestions.instance.record(missKey(item), correct: false);
      final found = await mistakesFor('jee');
      expect(found, hasLength(1));
      expect(found.single.prompt, item.prompt);
      expect(mistakeKey(found.single), missKey(item));
    });
  });

  Widget app(Widget child) => MaterialApp(theme: buildTheme(Brightness.light), home: child);

  group('mistakes review screen', () {
    Future<ContentItem> missOne() async {
      await ContentPacks.instance.ensureLoaded('neet');
      final item = ContentPacks.instance
          .itemsFor('neet')
          .firstWhere((i) => !i.isOrder && i.code == null);
      MissedQuestions.instance.record(missKey(item), correct: false);
      return item;
    }

    testWidgets('free learners see it locked; Premium sees the count', (
      tester,
    ) async {
      await tester.runAsync(missOne);
      await tester.pumpWidget(
        app(const Scaffold(body: MistakesButton(subject: 'neet'))),
      );
      await settle(tester, find.text('Review mistakes (1)'));
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text('Review mistakes (1)'), findsOneWidget);
      PremiumStore.instance.resetForTest(premium: true);
      PremiumStore.instance.notifyListeners();
      await tester.pump();
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      expect(find.byIcon(Icons.replay_rounded), findsOneWidget);
    });

    testWidgets('a wrong answer comes back; a right one clears it', (
      tester,
    ) async {
      PremiumStore.instance.resetForTest(premium: true);
      final item = (await tester.runAsync(missOne))!;
      await tester.pumpWidget(
        app(const MistakesReviewScreen(subject: 'neet')),
      );
      await settle(tester);
      expect(find.text(item.prompt), findsOneWidget);

      final right = item.options[item.answer];
      final wrong = item.options.firstWhere((o) => o != right);
      await tester.tap(find.text(wrong));
      await settle(tester);
      expect(find.textContaining('comes back at the end'), findsOneWidget);
      expect(MissedQuestions.instance.has(missKey(item)), isTrue);
      await tester.tap(find.text('Next'));
      await settle(tester);

      // The same question again, marked as a retry.
      expect(find.textContaining('TRY AGAIN'), findsOneWidget);
      await tester.tap(find.text(right));
      await settle(tester);
      expect(MissedQuestions.instance.has(missKey(item)), isFalse);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(find.text('Round done!'), findsOneWidget);
      expect(find.text('1 mistake fixed'), findsOneWidget);
    });

    testWidgets('nothing missed shows the empty state', (tester) async {
      PremiumStore.instance.resetForTest(premium: true);
      await tester.pumpWidget(
        app(const MistakesReviewScreen(subject: 'neet')),
      );
      await settle(tester);
      expect(find.text('No mistakes to practise'), findsOneWidget);
    });
  });

  group('exam path', () {
    testWidgets('Level 3 lessons are locked for free learners', (
      tester,
    ) async {
      await tester.runAsync(() => ContentPacks.instance.ensureLoaded('upsc'));
      final lessons = examLessons(
        'upsc',
        ContentPacks.instance.itemsFor('upsc'),
      );
      expect(lessons.where((l) => l.level == 3), isNotEmpty);
      await tester.pumpWidget(app(const Scaffold(body: ExamPath(exam: 'upsc'))));
      await settle(tester);
      // Scroll to the Level 3 heading.
      await tester.scrollUntilVisible(
        find.text('Level 3 · Toughest questions'),
        600,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Premium'), findsOneWidget);
    });
  });
}
