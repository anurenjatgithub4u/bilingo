import 'package:dmonly/services/word_interactions.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/word_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');

const _arbeit = ShownWord(
  word: 'Arbeit',
  meaning: 'Work; job.',
  lang: 'de',
  level: 1,
);

Map<String, Object?> _state() => {
  'enabled': true,
  'onScreenOn': true,
  'onUnlock': true,
  'languages': ['de'],
  'notificationsGranted': true,
  'batteryUnrestricted': true,
  'wordCount': 149,
  'shownToday': 4,
  'totalShown': 30,
  'streak': 3,
  'learned': {'de': 12},
  'available': {'de': 149},
};

/// Records native calls; [voice] says whether the phone has a voice.
List<MethodCall> _mock({bool voice = true}) {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'getState' => _state(),
          'speak' => voice,
          'showWordNow' => {
            'word': 'Haus',
            'meaning': 'House.',
            'lang': 'de',
            'level': 1,
          },
          _ => null,
        };
      });
  return calls;
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const WordDetailScreen(word: _arbeit),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await WordInteractions.instance.load();
  });

  testWidgets('shows the word, its gender, plural, meaning and progress', (
    tester,
  ) async {
    _mock();
    await _open(tester);
    expect(find.text('German'), findsOneWidget);
    expect(find.text('Beginner'), findsOneWidget);
    expect(find.text('die · feminine'), findsOneWidget);
    expect(find.textContaining('Arbeit', findRichText: true), findsWidgets);
    expect(find.text('Work; job.'), findsOneWidget);
    expect(find.text('Listen'), findsOneWidget);
    expect(find.text('Slowly'), findsOneWidget);
    expect(find.text('12 / 149 seen'), findsOneWidget);
    expect(find.text('Known'), findsOneWidget);
    expect(find.text('Hide word'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Listen says the word with its article; Slowly slows it', (
    tester,
  ) async {
    final calls = _mock();
    await _open(tester);
    await tester.tap(find.text('Listen'));
    await tester.pump();
    final say = calls.lastWhere((c) => c.method == 'speak');
    expect(say.arguments, {'text': 'die Arbeit', 'lang': 'de', 'slow': false});
    await tester.tap(find.text('Slowly'));
    await tester.pump();
    expect(
      calls.lastWhere((c) => c.method == 'speak').arguments['slow'],
      isTrue,
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('no installed voice explains how to add one', (tester) async {
    _mock(voice: false);
    await _open(tester);
    await tester.tap(find.text('Listen'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No German voice'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Known retires the word and moves on; Save toggles', (
    tester,
  ) async {
    final calls = _mock();
    await _open(tester);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Saved'), findsOneWidget);
    expect(WordInteractions.instance.isSaved('de|Arbeit'), isTrue);
    await tester.tap(find.text('Known'));
    await tester.pump();
    await tester.pump();
    final status = calls.firstWhere((c) => c.method == 'setWordStatus');
    expect(status.arguments['word'], 'Arbeit');
    expect(calls.any((c) => c.method == 'showWordNow'), isTrue);
    expect(find.text('House.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('fits a small phone with large text', (tester) async {
    _mock();
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2.25;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: const WordDetailScreen(word: _arbeit),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
