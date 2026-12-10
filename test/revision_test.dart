import 'dart:math';

import 'package:dmonly/services/premium_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/revision_screen.dart';
import 'package:dmonly/ui/word_reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Map<String, Object> _state({
  int unlockEvery = 2,
  int cap = 30,
  int pending = 0,
  int today = 0,
}) => {
  'enabled': true,
  'onScreenOn': false,
  'onUnlock': true,
  'languages': ['en'],
  'notificationsGranted': true,
  'batteryUnrestricted': true,
  'usageAccessGranted': true,
  'trackedApps': <String>[],
  'limitMinutes': 5,
  'wordCount': 10,
  'shownToday': today,
  'totalShown': today,
  'streak': 0,
  'learned': <String, int>{},
  'available': <String, int>{},
  'unlockEvery': unlockEvery,
  'dailyWordCap': cap,
  'revisionPending': pending,
  'todayWordCount': today,
};

const _words = {
  'apple': 'a red fruit',
  'chair': 'a seat',
  'river': 'flowing water',
};

List<Map<String, Object>> _items() => [
  for (final (i, e) in _words.entries.indexed)
    {
      'id': i + 1,
      'lang': 'en',
      'word': e.key,
      'meaning': e.value,
      'wrongMeanings': [
        for (final o in _words.values)
          if (o != e.value) o,
      ],
      'wrongWords': [
        for (final o in _words.keys)
          if (o != e.key) o,
      ],
    },
];

void main() {
  late List<MethodCall> calls;
  late Map<String, Object> state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en', 'level': 1});
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
  });

  void mock({List<Map<String, Object>>? items}) {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'getState':
              return state;
            case 'setSettings':
              final args = call.arguments as Map;
              state = _state(
                unlockEvery:
                    (args['unlockEvery'] as int?) ??
                    state['unlockEvery']! as int,
                cap:
                    (args['dailyWordCap'] as int?) ??
                    state['dailyWordCap']! as int,
              );
              return state;
            case 'revisionWords':
              return items ?? _items();
            case 'revisionDone':
              return state;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_channel, null),
    );
  }

  Widget app(Widget home) =>
      MaterialApp(theme: buildTheme(Brightness.light), home: home);

  /// The answer to whatever question is on screen.
  String answerOnScreen(WidgetTester tester) {
    final prompt = tester
        .widgetList<Text>(
          find.byWidgetPredicate((w) => w is Text && _isPrompt(w)),
        )
        .first
        .data!;
    if (_words.containsKey(prompt)) return _words[prompt]!;
    return _words.entries.firstWhere((e) => e.value == prompt).key;
  }

  testWidgets('a revision asks every word, repeats misses, and counts only '
      'the first answer', (tester) async {
    _phone(tester);
    state = _state(pending: 3);
    mock();
    await tester.pumpWidget(app(RevisionScreen(random: Random(1))));
    await _settle(tester);
    // The intro says what is coming.
    expect(find.text('Today’s revision'), findsOneWidget);
    expect(find.text('3 words'), findsOneWidget);
    await tester.tap(find.text('Start revision'));
    await _settle(tester, 4);
    expect(find.text('1 of 3'), findsOneWidget);

    // First word: wrong on purpose.
    final answer = answerOnScreen(tester);
    final wrong = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.style?.fontWeight == FontWeight.w700 &&
          w.data != answer &&
          (_words.containsKey(w.data) || _words.containsValue(w.data)),
    );
    await tester.tap(wrong.first);
    await _settle(tester, 3);
    expect(find.text('It comes back at the end.'), findsOneWidget);
    expect(find.text('Not quite'), findsOneWidget);
    expect(find.text('1 of 4'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await _settle(tester, 3);

    // The rest right, including the repeat.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(answerOnScreen(tester)).last);
      await _settle(tester, 12);
    }
    expect(find.text('2/3 remembered'), findsOneWidget);
    expect(find.text('Words to work on'), findsOneWidget);
    expect(find.text('+4 XP'), findsOneWidget);
    expect(find.text('Watch an ad · Double my XP'), findsOneWidget);

    final answers = calls.where((c) => c.method == 'revisionAnswer').toList();
    expect(answers, hasLength(3));
    expect(
      answers.where((c) => (c.arguments as Map)['correct'] == false),
      hasLength(1),
    );
    expect(calls.where((c) => c.method == 'revisionDone'), hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Premium learner doubles the XP without an ad', (tester) async {
    _phone(tester);
    await PremiumStore.instance.load();
    PremiumStore.instance.resetForTest(premium: true);
    addTearDown(PremiumStore.instance.resetForTest);
    state = _state(pending: 3);
    mock();
    await tester.pumpWidget(app(RevisionScreen(random: Random(2))));
    await _settle(tester);
    await tester.tap(find.text('Start revision'));
    await _settle(tester, 4);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(answerOnScreen(tester)).last);
      await _settle(tester, 12);
    }
    expect(find.text('+6 XP'), findsOneWidget);
    await tester.ensureVisible(find.text('Double my XP'));
    await tester.tap(find.text('Double my XP'));
    await _settle(tester, 3);
    expect(find.text('+12 XP · doubled'), findsOneWidget);
    expect(find.text('Double my XP'), findsNothing);
  });

  testWidgets('with nothing shown yet the revision says so', (tester) async {
    _phone(tester);
    state = _state();
    mock(items: const []);
    await tester.pumpWidget(app(const RevisionScreen()));
    await _settle(tester);
    expect(find.text('Nothing to revise yet'), findsOneWidget);
  });

  testWidgets('the settings sheet saves how often words appear', (
    tester,
  ) async {
    _phone(tester);
    state = _state();
    mock();
    await tester.pumpWidget(
      app(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWordFrequencySheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    await tester.tap(find.text('Every 3rd unlock'));
    await _settle(tester, 3);
    await tester.tap(find.text('No limit'));
    await _settle(tester, 3);
    final saves = calls.where((c) => c.method == 'setSettings').toList();
    expect((saves.first.arguments as Map)['unlockEvery'], 3);
    expect((saves.last.arguments as Map)['dailyWordCap'], 0);
    expect(state['unlockEvery'], 3);
  });

  testWidgets('the Levels card shows only while a revision is ready', (
    tester,
  ) async {
    _phone(tester);
    state = _state(pending: 10, today: 10);
    mock();
    await tester.pumpWidget(
      app(const Scaffold(body: Column(children: [WordReminderCard()]))),
    );
    await _settle(tester);
    expect(find.text('Revision ready'), findsOneWidget);
    expect(find.text('10 words · about 1 min'), findsOneWidget);

    state = _state(today: 10);
    wordRemindersChanged.value++;
    await _settle(tester, 5);
    expect(find.text('Revision ready'), findsNothing);
  });
}

/// The prompt is the big headline text in the question card.
bool _isPrompt(Text w) =>
    w.style?.fontWeight == FontWeight.w900 && w.textAlign == TextAlign.center;
