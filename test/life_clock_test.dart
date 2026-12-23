import 'dart:io';
import 'dart:ui' as ui;

import 'package:dmonly/services/app_block_store.dart';
import 'package:dmonly/services/life_clock.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/screen_time_store.dart';
import 'package:dmonly/services/usage_history.dart';
import 'package:dmonly/services/usage_summary.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/time_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');
const _hour = 3600000;
const _min = 60000;
final _boundary = GlobalKey();
final _now = DateTime(2026, 11, 29, 15);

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

/// Hours used today, all in the hour before noon.
Map<String, Object> _usage(int todayMs) => {
  'granted': true,
  'apps': [
    {
      'package': 'com.instagram.android',
      'label': 'Instagram',
      'category': 'social',
      'todayMs': todayMs,
    },
  ],
  'categories': {'social': todayMs},
  'hourly': [for (var h = 0; h < 24; h++) h == 11 ? todayMs : 0],
  'hasData': [true],
  'appDays': [
    {
      'package': 'com.instagram.android',
      'label': 'Instagram',
      'dayMs': [todayMs],
    },
  ],
};

Future<void> _open(
  WidgetTester tester,
  Object usage, {
  double height = 2000,
}) async {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        _channel,
        (call) async => call.method == 'usageSummary' ? usage : null,
      );
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );
  tester.view.physicalSize = Size(390, height) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.dark),
        home: Scaffold(body: TimeTab(now: _now)),
      ),
    ),
  );
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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

  group('the sums', () {
    test('48 years left at 4.2 hours a day is 8.4 years', () {
      const clock = LifeClock(age: 24, lifeExpectancy: 72, dailyMs: 252 * _min);
      expect(clock.yearsLeft, 48);
      expect(years1(clock.phoneYears), '8.4');
      expect(years1(clock.freeYears), '39.6');
      expect(clock.oneIn!.toStringAsFixed(1), '5.7');
      expect(years1(clock.yearsFor(_hour)), '2.0');
    });

    test('nothing left and nothing used give zeros, not errors', () {
      const old = LifeClock(age: 80, lifeExpectancy: 72, dailyMs: _hour);
      expect(old.yearsLeft, 0);
      expect(old.phoneYears, 0);
      const none = LifeClock(age: 24, lifeExpectancy: 72, dailyMs: 0);
      expect(none.oneIn, isNull);
    });

    test('the day comes from the last seven finished days', () {
      final today = dayNumber(_now);
      final history = UsageHistory(
        days: {
          for (var d = 1; d <= 9; d++)
            today - d: DayUse(
              totalMs: d <= 7 ? 4 * _hour : 10 * _hour,
              limitMs: 2 * _hour,
              apps: {'a': d <= 7 ? 3 * _hour : 0, 'b': _hour},
            ),
          today: const DayUse(totalMs: 9 * _hour, limitMs: 2 * _hour),
        },
        labels: {'a': 'App A', 'b': 'App B'},
      );
      final day = LifeDay.from(
        history: history,
        summary: const UsageSummary(granted: true),
        now: _now,
      );
      expect(day.days, 7);
      expect(day.dailyMs, 4 * _hour);
      expect(day.apps.first.label, 'App A');
      expect(day.apps.first.dailyMs, 3 * _hour);
    });

    test('on the first day, today alone, projected to its end', () {
      final summary = UsageSummary.fromMap(_usage(2 * _hour));
      final day = LifeDay.from(
        history: UsageHistory(),
        summary: summary,
        now: _now,
      );
      expect(day.firstDay, isTrue);
      // 15:00 is halfway through a waking day.
      expect(day.dailyMs, 4 * _hour);
      expect(day.apps.single.dailyMs, 4 * _hour);
    });
  });

  group('the tab', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await ProfileStore.instance.load();
      await ProgressStore.instance.load();
      await ScreenTimeStore.instance.ensureLoaded();
      await ScreenTimeStore.instance.setDefaultDailyLimit(120);
    });

    testWidgets('opens on Life first, asks the age, then shows the years', (
      tester,
    ) async {
      await _open(tester, _usage(2 * _hour), height: 900);
      expect(
        find.text('How much of your life is your phone taking?'),
        findsOneWidget,
      );
      await _shot(tester, 'life_setup');
      await tester.tap(find.byTooltip('Your age: one less'));
      await tester.pump();
      expect(find.text('23'), findsOneWidget);
      await tester.tap(find.text('Show my Life Clock'));
      await _settle(tester);
      expect(ProfileStore.instance.age, 23);
      // 49 years left at a projected 4h a day.
      expect(find.text('could go to your phone.'), findsOneWidget);
      expect(
        find.text('If every day is like today, of the 49 years you have left'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the dashboard and winning time back', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'life_age': 24});
      await ProfileStore.instance.load();
      final today = dayNumber(_now);
      final history = UsageHistory(
        days: {
          for (var d = 1; d <= 7; d++)
            today - d: DayUse(
              totalMs: 252 * _min,
              limitMs: 2 * _hour,
              apps: {
                'com.instagram.android': 95 * _min,
                'com.google.android.youtube': 70 * _min,
                'games': 42 * _min,
                'other': 45 * _min,
              },
            ),
        },
        labels: {
          'com.instagram.android': 'Instagram',
          'com.google.android.youtube': 'YouTube',
          'games': 'Mobile games',
          'other': 'Other apps',
        },
      );
      await history.save();
      await _open(tester, _usage(151 * _min));
      expect(find.text('Of the 48 years you have left'), findsOneWidget);
      expect(find.text('That’s about 1 year in every 5.7.'), findsOneWidget);
      expect(find.text('Where is your life going?'), findsOneWidget);
      expect(find.text('Remaining lifetime'), findsNothing);
      expect(find.text('Instagram'), findsOneWidget);
      expect(
        find.text(
          'Instagram alone could take 3.2 years of your remaining life.',
        ),
        findsOneWidget,
      );
      expect(find.text('Today’s digital footprint'), findsNothing);
      await _shot(tester, 'life_dashboard');
      // The "use your phone less" calculator is gone.
      expect(find.text('What if you used your phone less?'), findsNothing);
      expect(find.text('Potentially reclaim'), findsNothing);
      await tester.ensureVisible(find.text('WIN BACK YOUR TIME'));
      await tester.pump();
      await tester.tap(find.text('WIN BACK YOUR TIME'));
      await _settle(tester);
      // 4h 12m less an hour, to the nearest quarter hour.
      expect(ScreenTimeStore.instance.effectiveLimitMinutes(_now), 195);
      expect(find.text('Daily limit'), findsOneWidget);
      expect(find.text('Life Clock: 8.4 years to your phone'), findsOneWidget);
      await tester.tap(find.text('Life Clock: 8.4 years to your phone'));
      await _settle(tester);
      expect(find.text('Where is your life going?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('leaving and coming back keeps the view picked last', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'life_age': 24});
      await ProfileStore.instance.load();
      await _open(tester, _usage(_hour), height: 900);
      expect(find.text('could go to your phone.'), findsOneWidget);
      await tester.tap(find.text('Today'));
      await _settle(tester);
      expect(find.text('Daily limit'), findsOneWidget);
      // Away to another tab and back: the tab is built afresh.
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _usage(_hour), height: 900);
      expect(find.text('Daily limit'), findsOneWidget);
      // And after the app restarts.
      await ProfileStore.instance.load();
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _usage(_hour), height: 900);
      expect(find.text('Daily limit'), findsOneWidget);
      await tester.tap(find.text('Life'));
      await _settle(tester);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _usage(_hour), height: 900);
      expect(find.text('could go to your phone.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
