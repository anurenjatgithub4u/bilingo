import 'dart:io';
import 'dart:ui' as ui;

import 'package:dmonly/services/app_block_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/screen_time_store.dart';
import 'package:dmonly/services/usage_history.dart';
import 'package:dmonly/services/usage_summary.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/mascot.dart';
import 'package:dmonly/ui/time_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');
const _hour = 3600000;
const _min = 60000;

final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Eight days of hourly data, each day's time falling in the hour before noon.
List<int> _hourly(List<int> days) => [
  for (final d in days)
    for (var h = 0; h < 24; h++) h == 11 ? d : 0,
];

Map<String, Object> _data({int today = 2 * _hour}) => {
  'granted': true,
  'apps': [
    {
      'package': 'com.instagram.android',
      'label': 'Instagram',
      'category': 'social',
      'todayMs': today,
      'icon': _png,
    },
  ],
  'categories': {'social': today},
  'hourly': _hourly([
    3 * _hour,
    3 * _hour,
    3 * _hour,
    3 * _hour,
    3 * _hour,
    3 * _hour,
    3 * _hour,
    today,
  ]),
  'hasData': [true, true, true, true, true, true, true, true],
};

List<MethodCall> _mock(Object? result) {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return call.method == 'usageSummary' ? result : null;
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );
  return calls;
}

final _boundary = GlobalKey();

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

Future<void> _open(
  WidgetTester tester, {
  double height = 844,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = Size(1170, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(brightness),
        // 15:00: halfway through a waking day.
        home: Scaffold(body: TimeTab(now: DateTime(2026, 1, 1, 15))),
      ),
    ),
  );
  await tester.pump();
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  // Its expiry ticker runs for the life of the app; start it outside any
  // test so no single test owns a pending timer.
  setUpAll(() async {
    AppBlockStore.instance;
    final loader = FontLoader('Nunito');
    for (final name in ['Bold', 'ExtraBold', 'Black']) {
      final bytes = await File('assets/fonts/Nunito-$name.ttf').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  tearDown(() async {
    for (final b in [...AppBlockStore.instance.blockedApps]) {
      await AppBlockStore.instance.unblockApp(b.packageName);
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'life_view': false});
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
  });

  group('the numbers', () {
    test('2 hours a day adds up as promised', () {
      const c = TimeCost(2 * _hour);
      expect(c.hoursPerMonth, 60);
      expect(c.hoursPerYear, 730);
      expect(c.daysPerYear, closeTo(30.4, 0.1));
      expect(c.yearsOfLife, closeTo(4.2, 0.05));
      expect(c.oneWakingHourIn, 8);
      expect(c.booksPerYear, 91);
    });

    test('formats durations and big numbers', () {
      expect(formatDuration(0), '0m');
      expect(formatDuration(45 * _min), '45m');
      expect(formatDuration(2 * _hour), '2h');
      expect(formatDuration(134 * _min), '2h 14m');
      expect(groupDigits(1095.4), '1,095');
    });

    test('average skips days the phone has no data for', () {
      final s = UsageSummary(
        granted: true,
        hourly: _hourly([0, 0, _hour, 3 * _hour, 0]),
        hasData: const [false, false, true, true, true],
      );
      expect(s.averageMs, 2 * _hour);
      expect(s.finishedDaysWithData, 2);
    });

    test('needs three real days before it has a baseline', () {
      final few = UsageSummary(
        granted: true,
        hourly: _hourly([_hour, _hour, 0]),
        hasData: const [true, true, true],
      );
      expect(few.measureBaseline(DateTime(2026, 1, 8)), isNull);
    });

    test('saved compares with the typical amount by this hour', () {
      final now = DateTime(2026, 1, 8, 15);
      final today = UsageSummary(
        granted: true,
        hourly: _hourly([2 * _hour, 2 * _hour, 2 * _hour, 30 * _min]),
        hasData: const [true, true, true, true],
      );
      final baseline = today.measureBaseline(now)!;
      expect(baseline.totalMs, 2 * _hour);
      // The hour of use is before noon: none typical by 9:00, all by 15:00.
      expect(baseline.at(DateTime(2026, 1, 8, 9)), 0);
      expect(baseline.at(DateTime(2026, 1, 8, 11, 30)), _hour);
      expect(baseline.at(now), 2 * _hour);
      expect(today.savedTodayMs(baseline, DateTime(2026, 1, 8, 9)), 0);
      expect(today.savedTodayMs(baseline, now), 90 * _min);
    });

    test('only days since the baseline count as saved', () {
      final now = DateTime(2026, 1, 8, 23, 59);
      final s = UsageSummary(
        granted: true,
        hourly: _hourly([_hour, _hour, _hour, 2 * _hour]),
        hasData: const [true, true, true, true],
      );
      final curve = List<int>.generate(24, (h) => h < 11 ? 0 : 3 * _hour);
      final taken2DaysAgo = UsageBaseline(
        day: dayNumber(now) - 2,
        curve: curve,
      );
      // Today 1h, plus 2h from each of the two finished days since then.
      expect(s.savedWeekMs(taken2DaysAgo, now), 5 * _hour);
      final takenToday = UsageBaseline(day: dayNumber(now), curve: curve);
      expect(s.savedWeekMs(takenToday, now), _hour);
    });

    test('the baseline is kept once saved', () async {
      final b = UsageBaseline(
        day: 100,
        curve: List<int>.generate(24, (h) => h * 1000),
      );
      await b.save();
      final loaded = await UsageBaseline.load();
      expect(loaded?.day, 100);
      expect(loaded?.curve, b.curve);
    });

    test('projecting today uses the pace, and waits when it is early', () {
      final s = UsageSummary(
        granted: true,
        hourly: _hourly([_hour]),
        hasData: const [true],
      );
      // No baseline: 15:00 is halfway through a waking day.
      expect(s.projectedTodayMs(null, DateTime(2026, 1, 1, 15), 0), 2 * _hour);
      // Before 7:00 it trusts the recent daily figure.
      expect(
        s.projectedTodayMs(null, DateTime(2026, 1, 1, 6), 3 * _hour),
        3 * _hour,
      );
      // Never less than what's already been used.
      final curve = List<int>.filled(24, 2 * _hour);
      expect(
        s.projectedTodayMs(
          UsageBaseline(day: 0, curve: curve),
          DateTime(2026, 1, 1, 15),
          0,
        ),
        _hour,
      );
    });

    test('projection uses real data first, then today, then the estimate', () {
      final noPast = UsageSummary(
        granted: true,
        hourly: _hourly([_hour]),
        hasData: const [true],
      );
      expect(noPast.costDaily(3), (_hour, CostSource.today));
      final nothing = UsageSummary(
        granted: true,
        hourly: _hourly([0]),
        hasData: const [false],
      );
      expect(nothing.costDaily(3), (3 * _hour, CostSource.estimate));
      expect(nothing.costDaily(null), (0, CostSource.none));
      final past = UsageSummary(
        granted: true,
        hourly: _hourly([2 * _hour, _hour]),
        hasData: const [true, true],
      );
      expect(past.costDaily(3), (2 * _hour, CostSource.average));
    });
  });

  testWidgets('no usage access: explains and sends to Settings', (
    tester,
  ) async {
    final calls = _mock({'granted': false});
    await _open(tester);
    await tester.scrollUntilVisible(
      find.text('Allow usage access'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Where does your day go?'), findsOneWidget);
    await tester.tap(find.text('Allow usage access'));
    await tester.pump();
    expect(calls.map((c) => c.method), contains('openUsageAccessSettings'));

    // Back and still off: help for Android's restricted settings.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.scrollUntilVisible(
      find.text('Open App info'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Open App info'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  /// Scrolls the Your Time list until [text] is on screen.
  Future<void> scrollTo(WidgetTester tester, String text) =>
      tester.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find.byType(Scrollable).first,
      );

  testWidgets('shows what is left, the limit, blocks and apps', (tester) async {
    _mock(_data(today: 30 * _min));
    await ScreenTimeStore.instance.ensureLoaded();
    await ScreenTimeStore.instance.setDefaultDailyLimit(120);
    await _open(tester);
    expect(find.text('1h 30m'), findsOneWidget);
    expect(find.text('left today'), findsOneWidget);
    expect(find.text('2h 30m less than usual by now.'), findsOneWidget);
    expect(find.text('Daily limit'), findsOneWidget);
    expect(find.text('Nothing blocked'), findsOneWidget);
    expect(find.text('30m used today'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    expect(await UsageBaseline.load(), isNotNull);
    await _shot(tester, 'time_good');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('the face follows how much of the limit is used', () {
    DayMood at(int percent) => DayMood.of(percent * _min, 100 * _min);
    expect(at(0), DayMood.fresh);
    expect(at(30), DayMood.great);
    expect(at(60), DayMood.steady);
    expect(at(80), DayMood.near);
    expect(at(100), DayMood.near);
    expect(at(101), DayMood.over);
    expect(at(160), DayMood.wayOver);
    expect(at(250), DayMood.farOver);
    expect({for (final m in DayMood.values) m.face}.length, 7);
    expect(DayMood.of(5 * _min, 0), DayMood.farOver);
  });

  for (final (minutes, mood) in [
    (0, DayMood.fresh),
    (40, DayMood.great),
    (70, DayMood.steady),
    (110, DayMood.near),
    (162, DayMood.over),
    (200, DayMood.wayOver),
    (300, DayMood.farOver),
  ]) {
    testWidgets('${minutes}m of 2h shows the ${mood.face.name} face', (
      tester,
    ) async {
      _mock(_data(today: minutes * _min));
      await ScreenTimeStore.instance.ensureLoaded();
      await ScreenTimeStore.instance.setDefaultDailyLimit(120);
      await _open(tester);
      expect(tester.widget<Mascot>(find.byType(Mascot)).mood, mood.face);
      await _shot(tester, 'time_${mood.name}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final b in Brightness.values) {
    testWidgets('blocking, adding time and unblocking, ${b.name}', (
      tester,
    ) async {
      _mock(_data(today: 162 * _min));
      await ScreenTimeStore.instance.ensureLoaded();
      await ScreenTimeStore.instance.setDefaultDailyLimit(120);
      await _open(tester, brightness: b);
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final store = AppBlockStore.instance;
      const app = 'com.instagram.android';
      expect(find.text('42m'), findsOneWidget);
      expect(find.text('over your limit'), findsOneWidget);
      expect(find.text('At this pace, 41 days a year.'), findsOneWidget);
      await tester.tap(find.text('Block'));
      await settle();
      expect(find.text('Block Instagram for how long?'), findsOneWidget);
      await _shot(tester, 'time_sheet_${b.name}');
      await tester.tap(find.text('1 hour'));
      await settle();
      expect(store.isBlocked(app), isTrue);
      expect(find.text('1 app blocked'), findsOneWidget);
      expect(find.text('Blocked'), findsOneWidget);
      // No permission in the test: it says blocking needs one.
      expect(find.textContaining('Display over other apps'), findsOneWidget);
      await _shot(tester, 'time_blocked_${b.name}');
      final end = store.getBlock(app)!.endTime;
      await tester.ensureVisible(find.text('Blocked'));
      await tester.pump();
      await tester.tap(find.text('Blocked'));
      await settle();
      await tester.tap(find.text('Add 30 min'));
      await settle();
      expect(store.getBlock(app)!.endTime, end + 30 * _min);
      await tester.tap(find.text('Blocked'));
      await settle();
      await tester.tap(find.text('Unblock'));
      await settle();
      expect(store.isBlocked(app), isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the stepper moves the limit by 15 minutes', (tester) async {
    _mock(_data());
    await _open(tester);
    final store = ScreenTimeStore.instance;
    final before = store.effectiveLimitMinutes(DateTime.now());
    await scrollTo(tester, 'Daily limit');
    await tester.tap(find.byTooltip('15 minutes more'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(store.effectiveLimitMinutes(DateTime.now()), before + 15);
    await tester.tap(find.byTooltip('15 minutes less'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(store.effectiveLimitMinutes(DateTime.now()), before);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('raising the limit past an hour asks first and warns', (
    tester,
  ) async {
    _mock(_data());
    await _open(tester);
    final store = ScreenTimeStore.instance;
    await store.setDefaultDailyLimit(60);
    await tester.pump(const Duration(milliseconds: 200));
    await scrollTo(tester, 'Daily limit');
    expect(find.textContaining('days a year on your phone'), findsNothing);

    // Keep 1h: nothing changes.
    await tester.tap(find.byTooltip('15 minutes more'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Raise your limit to 1h 15m?'), findsOneWidget);
    expect(
      find.text('1h 15m a day is 19 days a year on your phone.'),
      findsWidgets,
    );
    await tester.tap(find.text('Keep 1h'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(store.effectiveLimitMinutes(DateTime.now()), 60);

    // Raise it: the limit moves and the note stays under it.
    await tester.tap(find.byTooltip('15 minutes more'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Raise it'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(store.effectiveLimitMinutes(DateTime.now()), 75);
    expect(
      find.text('1h 15m a day is 19 days a year on your phone.'),
      findsOneWidget,
    );

    // Above an hour already: no more asking, just a firmer note.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('15 minutes more'));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Raise your limit to 2h?'), findsNothing);
    expect(store.effectiveLimitMinutes(DateTime.now()), 120);
    expect(
      find.text(
        '2h a day is 30 days a year on your phone: over a month of '
        'your year.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('the warning grows firmer as the limit rises', () {
    expect(limitWarning(90), '1h 30m a day is 23 days a year on your phone.');
    expect(
      limitWarning(180),
      '3h a day is 46 days a year on your phone. That’s about 1 in every 5 '
      'of your waking hours.',
    );
  });

  testWidgets('Insights opens on the measured days', (tester) async {
    _mock(_data());
    await _open(tester);
    final history = await UsageHistory.load();
    expect(history.days.length, 8);
    await tester.tap(find.text('Insights'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('See apps and learning'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without enough days, Insights waits instead of guessing', (
    tester,
  ) async {
    _mock({
      'granted': true,
      'apps': <Object>[],
      'categories': <String, int>{},
      'hourly': _hourly([_hour, 20 * _min]),
      'hasData': [true, true],
    });
    await ProfileStore.instance.setScrollHoursEstimate(5);
    await _open(tester);
    expect(await UsageBaseline.load(), isNull);
    await tester.tap(find.text('Insights'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('used today'), findsOneWidget);
    expect(find.text('Your trend shows in 2 days.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('minutes under one are left out of the app list', (tester) async {
    _mock({
      ..._data(today: 20000),
      'categories': {'other': 20000},
    });
    await _open(tester);
    await scrollTo(tester, 'No scrolling yet');
    expect(find.text('Instagram'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    _mock(_data());
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!,
        ),
        home: Scaffold(body: TimeTab(now: DateTime(2026, 1, 1, 15))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.byType(ListView), const Offset(0, 800));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Mascot), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final brightness in Brightness.values) {
    testWidgets('follows the ${brightness.name} theme', (tester) async {
      _mock(_data());
      await _open(tester, height: 1400, brightness: brightness);
      final dark = brightness == Brightness.dark;

      Color inkOf(String text) =>
          tester.widget<Text>(find.text(text).first).style!.color!;
      for (final text in ['Daily limit', 'Nothing blocked', 'Instagram']) {
        final l = inkOf(text).computeLuminance();
        expect(l, dark ? greaterThan(0.5) : lessThan(0.1), reason: text);
      }
      final sheet = dark ? const Color(0xFF2A0A14) : Colors.white;
      expect(
        tester
            .widgetList<Container>(find.byType(Container))
            .any(
              (c) => switch (c.decoration) {
                BoxDecoration(:final color) => color == sheet,
                _ => false,
              },
            ),
        isTrue,
      );
      // The hero is always deep, so the status bar is always light.
      final style = tester
          .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .last
          .value;
      expect(style, SystemUiOverlayStyle.light);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a clean day and no history still lays out', (tester) async {
    _mock({
      'granted': true,
      'apps': <Object>[],
      'categories': <String, int>{},
      'hourly': _hourly([0, 0]),
      'hasData': [false, false],
    });
    await _open(tester, height: 640);
    expect(find.text('all yours today'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
