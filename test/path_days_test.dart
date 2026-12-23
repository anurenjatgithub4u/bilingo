import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/lesson_celebration.dart';
import 'package:dmonly/ui/path_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'fr', 'level': 1});
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
    // Twenty beginner French words: four lessons, so two days.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      switch (call.method) {
        case 'pathWords':
          return [
            for (var i = 0; i < 20; i++)
              {'word': 'mot$i', 'meaning': 'Meaning $i.', 'lang': 'fr', 'level': 1},
          ];
        case 'getState':
          throw PlatformException(code: 'none');
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  testWidgets('the path is split into days, each closed by a chest', (
    tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const Scaffold(body: PathTab()),
      ),
    );
    await _settle(tester);

    expect(find.text('DAY 1 · LEVEL 1 · BEGINNER'), findsOneWidget);
    expect(find.text('DAY 2'), findsOneWidget);
    // Lesson, lesson, chest; lesson, lesson, chest; then the level test.
    expect(find.byKey(const ValueKey('node6')), findsOneWidget);
    expect(find.byKey(const ValueKey('node7')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('node0')));
    await _settle(tester);
    expect(find.text('Day 1 · Lesson 1'), findsOneWidget);
    // The next lesson is taught by Boo in the chat.
    expect(find.text('LEARN WITH BOO +65 XP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a claimed chest stays claimed and pays XP into the level', () async {
    final store = ProfileStore.instance;
    expect(store.chestClaimed('fr', 1), isFalse);
    await store.claimChest('fr', 1);
    await store.load();
    expect(store.chestClaimed('fr', 1), isTrue);
    expect(store.chestClaimed('fr', 2), isFalse);

    final before = ProgressStore.instance.levelOf('fr').xpIntoLevel;
    ProgressStore.instance.addBonusXp('fr', 20);
    expect(ProgressStore.instance.levelOf('fr').xpIntoLevel, before + 20);
  });

  testWidgets('celebration: flight, results with Claim XP, then the streak', (
    tester,
  ) async {
    _phone(tester);
    var claimed = 0;
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LessonCelebration(
                        title: 'Day 1 lesson done!',
                        subtitle: 'You learned 5 new words.',
                        xp: 40,
                        accuracy: 80,
                        elapsed: const Duration(minutes: 3, seconds: 7),
                        streak: 3,
                        streakGrew: true,
                        onClaim: (_) => claimed++,
                      ),
                    ),
                  );
                  closed = true;
                },
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // The ghost's flight plays first, then the results arrive on their own.
    expect(find.text('TOTAL XP'), findsNothing);
    // The sky fills the screen from the first frame (it once shrank to
    // nothing until every coin was out).
    final clouds = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_CloudPainter',
    );
    expect(tester.getSize(clouds).height, greaterThan(500));
    await _settle(tester, 45);
    expect(find.text('Day 1 lesson done!'), findsOneWidget);
    expect(find.text('TOTAL XP'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('3:07'), findsOneWidget);

    await tester.tap(find.text('CLAIM XP'));
    await _settle(tester, 20);
    expect(claimed, 1);
    expect(find.text('day streak!'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('CONTINUE'));
    await _settle(tester, 6);
    expect(closed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no streak screen when the streak already grew today', (
    tester,
  ) async {
    _phone(tester);
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LessonCelebration(
                      title: 'Lesson complete!',
                      subtitle: '',
                      xp: 20,
                      accuracy: 100,
                      elapsed: const Duration(seconds: 45),
                      streak: 3,
                      onClaim: (_) {},
                    ),
                  ),
                );
                closed = true;
              },
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await _settle(tester, 4);
    // A tap skips the flight.
    expect(find.text('TOTAL XP'), findsNothing);
    await tester.tapAt(const Offset(200, 300));
    await _settle(tester, 20);
    expect(find.text('TOTAL XP'), findsOneWidget);
    await tester.tap(find.text('CLAIM XP'));
    await _settle(tester, 6);
    expect(find.text('day streak!'), findsNothing);
    expect(closed, isTrue);
  });
}
