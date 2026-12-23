import 'dart:io';
import 'dart:ui' as ui;

import 'package:dmonly/services/app_block_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/usage_history.dart';
import 'package:dmonly/services/usage_summary.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/insights_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _min = 60000;
const _insta = 'com.instagram.android';

/// Wednesday afternoon.
final _now = DateTime(2026, 11, 25, 15);

/// Daily minutes ending today, with a two-hour limit.
UsageHistory _history(List<int?> minutes, {int limit = 120}) {
  final today = dayNumber(_now);
  return UsageHistory(
    days: {
      for (final (i, m) in minutes.indexed)
        if (m != null)
          today - (minutes.length - 1 - i): DayUse(
            totalMs: m * _min,
            limitMs: limit * _min,
            apps: {_insta: m * _min * 9 ~/ 20, 'b': m * _min * 11 ~/ 20 ~/ 2},
          ),
    },
    labels: {_insta: 'Instagram', 'b': 'YouTube'},
  );
}

UsageBaseline _usual(int minutes, {int daysAgo = 30}) => UsageBaseline(
  day: dayNumber(_now) - daysAgo,
  curve: List.filled(24, minutes * _min),
);

InsightsData _data(
  UsageHistory h, {
  InsightsView view = InsightsView.week,
  UsageBaseline? baseline,
}) => InsightsData(
  history: h,
  view: view,
  now: _now,
  todayLimitMs: 120 * _min,
  baseline: baseline,
);

const _bad = [224, 281, 110, 240, 217, 206, 140];
const _good = [128, 95, 118, 100, 104, 86, 40];

UsageSummary _summary(List<int> minutes, {List<bool>? hasData}) => UsageSummary(
  granted: true,
  hourly: [
    for (final m in minutes)
      for (var h = 0; h < 24; h++) h == 11 ? m * _min : 0,
  ],
  hasData: hasData ?? List.filled(minutes.length, true),
  appDays: [
    AppDays(
      package: _insta,
      label: 'Instagram',
      dayMs: [for (final m in minutes) m * _min],
    ),
  ],
);

final _boundary = GlobalKey();

Future<void> _open(
  WidgetTester tester,
  UsageHistory history, {
  Brightness brightness = Brightness.dark,
  UsageBaseline? baseline,
  Size size = const Size(390, 880),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: InsightsScreen(
          history: history,
          now: _now,
          limitMs: 120 * _min,
          baseline: baseline,
        ),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Saves the screen when INSIGHTS_SHOTS names a folder (design checks).
Future<void> _shot(WidgetTester tester, String name) async {
  final dir = Platform.environment['INSIGHTS_SHOTS'];
  if (dir == null) return;
  await tester.runAsync(() async {
    final box =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await box.toImage(pixelRatio: 1);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$dir/$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    AppBlockStore.instance;
    final loader = FontLoader('Nunito');
    for (final name in ['Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Nunito-$name.ttf').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.dmonly.app/words'),
          (call) async => call.method == 'checkOverlayPermission' ? true : null,
        );
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
  });

  group('history', () {
    test('keeps each day, its limit and its apps', () async {
      final h = UsageHistory()
        ..record(_summary([60, 90, 30]), _now, (_) => 120);
      await h.save();
      final loaded = await UsageHistory.load();
      final today = dayNumber(_now);
      expect(loaded.days.keys, [today - 2, today - 1, today]);
      expect(loaded.days[today - 1]!.totalMs, 90 * _min);
      expect(loaded.days[today - 1]!.apps, {_insta: 90 * _min});
      expect(loaded.labels[_insta], 'Instagram');
    });

    test('a finished day keeps its limit and its largest reading', () {
      final today = dayNumber(_now);
      final h = UsageHistory()
        ..record(_summary([60, 90, 30]), _now, (_) => 120)
        ..record(_summary([0, 100, 20]), _now, (_) => 45);
      expect(h.days[today - 2]!.totalMs, 60 * _min);
      expect(h.days[today - 1]!.totalMs, 100 * _min);
      expect(h.days[today - 1]!.limitMs, 120 * _min);
      // Today is always the latest reading and limit.
      expect(h.days[today]!.totalMs, 20 * _min);
      expect(h.days[today]!.limitMs, 45 * _min);
    });

    test('days without data stay missing, and old ones go', () {
      final today = dayNumber(_now);
      final h = UsageHistory(
        days: {today - 500: const DayUse(totalMs: 1, limitMs: 1)},
      )..record(
          _summary([0, 5], hasData: [false, true]),
          _now,
          (_) => 120,
        );
      expect(h.days.keys, [today]);
    });

    test('learning is kept when the day changes', () async {
      var clock = DateTime(2026, 11, 24, 10);
      ProgressStore.clock = () => clock;
      addTearDown(() => ProgressStore.clock = DateTime.now);
      SharedPreferences.setMockInitialValues({});
      final p = ProgressStore.instance;
      await p.load();
      p.addLearning(5 * _min);
      p.record('en', correct: true);
      p.record('en', correct: true);
      clock = DateTime(2026, 11, 25, 9);
      p.record('en', correct: false);
      p.addLearning(2 * _min);
      final yesterday = dayNumber(DateTime(2026, 11, 24));
      final expected = {
        yesterday: (5 * _min, 2),
        yesterday + 1: (2 * _min, 1),
      };
      expect(p.learningByDay, expected);
      await p.load();
      expect(p.learningByDay, expected);
      expect(p.learningSince, yesterday);
    });
  });

  group('verdict', () {
    test('over the limit on average is regret, inside it is proud', () {
      expect(_data(_history(_bad)).mood, InsightsMood.regret);
      expect(_data(_history(_good)).mood, InsightsMood.proud);
    });

    test('well below the usual day is proud even over the limit', () {
      final h = _history([150, 150, 150, 150, 150, 150, 20]);
      expect(_data(h).mood, InsightsMood.regret);
      final d = _data(h, baseline: _usual(200));
      expect(d.mood, InsightsMood.proud);
      expect(d.savedMs, 6 * 50 * _min);
      expect(
        _data(h, baseline: _usual(160)).mood,
        InsightsMood.regret,
        reason: 'only 6% below',
      );
    });

    test('a quiet morning does not count until it is over', () {
      final d = _data(_history([200, 200, 200, 10]));
      expect(d.counted.length, 3);
      expect(d.averageMs, 200 * _min);
      expect(_data(_history([200, 200, 200, 130])).counted.length, 4);
    });

    test('waits for three days', () {
      expect(_data(_history([200, 200, 10])).mood, InsightsMood.calm);
    });

    test('nothing before the usual day was measured counts as saved', () {
      final d = _data(_history(_good), baseline: _usual(300, daysAgo: 0));
      expect(d.savedMs, 0);
    });

    test('each view starts where it should', () {
      final h = _history(List.filled(60, 100));
      expect(_data(h).marks.length, 7);
      final month = _data(h, view: InsightsView.month);
      expect(month.marks.length, 30);
      expect(month.all.length, 25);
      final year = _data(h, view: InsightsView.year);
      expect(year.marks.length, 12);
      expect(year.units.map((m) => m.date.month), [9, 10, 11]);
    });
  });

  for (final b in Brightness.values) {
    testWidgets('regret, ${b.name}', (tester) async {
      await _open(tester, _history(_bad), brightness: b);
      expect(find.text('23h 38m'), findsOneWidget);
      expect(find.text('lost to scrolling'), findsOneWidget);
      expect(find.text('6 of 7 days over your limit'), findsOneWidget);
      expect(find.text('Block Instagram for 24h'), findsOneWidget);
      await _shot(tester, 'regret_week_${b.name}');
      await tester.tap(find.text('Month'));
      await _settle(tester);
      expect(find.text('November so far'), findsOneWidget);
      await _shot(tester, 'regret_month_${b.name}');
      final sheet = b == Brightness.dark
          ? const Color(0xFF2A0A14)
          : Colors.white;
      expect(
        tester.widgetList<Container>(find.byType(Container)).any(
          (c) =>
              c.decoration is BoxDecoration &&
              (c.decoration! as BoxDecoration).color == sheet,
        ),
        isTrue,
      );
      await tester.tap(find.text('See apps and learning'));
      await _settle(tester);
      expect(find.text('Instagram took almost half of it'), findsOneWidget);
      expect(find.text('0 of 1 day'), findsOneWidget);
      await _shot(tester, 'details_${b.name}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('proud, ${b.name}', (tester) async {
      await _open(
        tester,
        _history([
          for (var i = 0; i < 150; i++) 190 - i * 2 ~/ 3 - i % 5,
        ]),
        brightness: b,
        baseline: _usual(180, daysAgo: 140),
      );
      expect(find.text('won back'), findsOneWidget);
      await _shot(tester, 'proud_week_${b.name}');
      await tester.tap(find.text('Month'));
      await _settle(tester);
      await _shot(tester, 'proud_month_${b.name}');
      await tester.tap(find.text('Year'));
      await _settle(tester);
      expect(find.textContaining('Down every month since'), findsOneWidget);
      await _shot(tester, 'proud_year_${b.name}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('first day, ${b.name}', (tester) async {
      await _open(tester, _history([64]), brightness: b);
      expect(find.text('used today'), findsOneWidget);
      expect(find.text('Start learning'), findsOneWidget);
      expect(find.text('56m left of 2h'), findsOneWidget);
      await _shot(tester, 'calm_${b.name}');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('tapping a day shows it, tapping again goes back', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, _history(_bad));
    final day = find.bySemanticsLabel(
      'Fri 20 November: 4h 41m, over the limit',
    );
    await tester.tap(day);
    await _settle(tester);
    expect(find.text('4h 41m'), findsOneWidget);
    expect(find.text('2h 41m over 2h'), findsOneWidget);
    await tester.tap(day);
    await _settle(tester);
    expect(find.text('6 of 7 days over your limit'), findsOneWidget);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the button blocks the top app for a day', (tester) async {
    await _open(tester, _history(_bad));
    await tester.tap(find.text('Block Instagram for 24h'));
    await _settle(tester);
    expect(AppBlockStore.instance.isBlocked(_insta), isTrue);
    expect(find.text('Block YouTube for 24h'), findsOneWidget);
    await AppBlockStore.instance.unblockApp(_insta);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no data, a small phone and large text all lay out', (
    tester,
  ) async {
    for (final h in [_history([]), _history(_bad), _history(_good)]) {
      await _open(tester, h, size: const Size(320, 568), textScale: 1.6);
      for (final v in ['Month', 'Year', 'Week']) {
        await tester.tap(find.text(v));
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: v);
      }
      await _shot(tester, 'small_${h.days.length}');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
