import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dmonly/services/app_block_store.dart';
import 'package:dmonly/services/arrest_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/reels.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/arrest_screen.dart';
import 'package:dmonly/ui/profile_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');
const _insta = 'com.instagram.android';
final _boundary = GlobalKey();
final _calls = <MethodCall>[];

Future<void> _settle(WidgetTester tester, [int steps = 10]) async {
  for (var i = 0; i < steps; i++) {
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

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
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
        home: child,
      ),
    ),
  );
  await _settle(tester);
}

Arrest _arrest({int minutes = 78}) => ArrestStore.instance.book(
  offence: Offence.scrolling,
  app: 'Instagram',
  package: _insta,
  minutes: minutes,
);

MathReel _q(String prompt) => MathReel(
  kind: 'Quick maths',
  prompt: prompt,
  options: const ['right', 'wrong', 'no', 'never'],
  answer: 0,
  explanation: '',
  level: 1,
);

Widget _screen(Arrest a) => ArrestScreen(
  arrest: a,
  questions: () async => [_q('One?'), _q('Two?'), _q('Three?')],
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump();
  await tester.tap(find.text(text));
  await _settle(tester);
}

Future<void> _answer(WidgetTester tester, String text) async {
  await _tap(tester, text);
  await _settle(tester, 12);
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
    SharedPreferences.setMockInitialValues({'name': 'Anu'});
    _calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          _calls.add(call);
          return switch (call.method) {
            'checkOverlayPermission' => true,
            _ => null,
          };
        });
    ArrestStore.instance.resetForTest();
    await ArrestStore.instance.load();
    await ProfileStore.instance.load();
    await ProgressStore.instance.load();
  });

  tearDown(() async {
    for (final b in [...AppBlockStore.instance.blockedApps]) {
      await AppBlockStore.instance.unblockApp(b.packageName);
    }
  });

  test('the charge grows with the minutes', () {
    String at(int m) => chargeTitle(_arrest(minutes: m));
    expect(at(9), 'Loitering on Instagram');
    expect(at(17), 'Reckless scrolling');
    expect(at(40), 'Aggravated scrolling');
    expect(at(78), 'Grand theft of 1h 18m');
    expect(chargeCaption(_arrest(minutes: 9)), 'Loitering on Instagram');
    expect(
      chargeCaption(_arrest(minutes: 40)),
      'Aggravated scrolling on Instagram',
    );
    final goal = ArrestStore.instance.book(offence: Offence.goal);
    expect(chargeTitle(goal), 'Skipping study');
    expect(arrestNumber(goal), 7);
  });

  test('a trial always has three different questions', () async {
    for (var seed = 0; seed < 5; seed++) {
      final qs = await trialQuestions(random: math.Random(seed));
      expect(qs.length, 3);
      expect({for (final q in qs) q.prompt}.length, 3);
      for (final q in qs) {
        expect(q.answer, inInclusiveRange(0, q.options.length - 1));
      }
    }
  });

  testWidgets('two right answers walk free, with the XP', (tester) async {
    final a = _arrest();
    await _pump(tester, _screen(a));
    expect(find.text('BUSTED'), findsOneWidget);
    await _shot(tester, 'arrest_1');
    await _tap(tester, 'Hands up');
    expect(find.text('Grand theft of 1h 18m'), findsOneWidget);
    expect(find.text('No. 1'), findsOneWidget);
    await _shot(tester, 'arrest_2');
    await _tap(tester, 'Stand trial');
    expect(find.text('One?'), findsOneWidget);
    await _shot(tester, 'arrest_3');
    await _answer(tester, 'right');
    expect(find.text('Two?'), findsOneWidget);
    await _answer(tester, 'wrong');
    expect(find.text('Three?'), findsOneWidget);
    expect(ArrestStore.instance.serving, isTrue);
    final before = ProgressStore.instance.levelOf(currentSubject());
    await _answer(tester, 'right');
    expect(find.text('FREE'), findsOneWidget);
    expect(ArrestStore.instance.serving, isFalse);
    final after = ProgressStore.instance.levelOf(currentSubject());
    expect(after.xpIntoLevel - before.xpIntoLevel, ArrestStore.bailXp);
    expect(AppBlockStore.instance.isBlocked(_insta), isFalse);
    await _shot(tester, 'arrest_4');
    await _tap(tester, 'Get my mugshot');
    expect(find.text('Anu, arrest no. 1'), findsOneWidget);
    await _shot(tester, 'arrest_6');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('guilty locks the app; winning the appeal unlocks it', (
    tester,
  ) async {
    await _pump(tester, _screen(_arrest()));
    await _tap(tester, 'Hands up');
    await _tap(tester, 'Stand trial');
    await _answer(tester, 'wrong');
    await _answer(tester, 'wrong');
    expect(find.text('GUILTY'), findsOneWidget);
    expect(find.text('Instagram is locked'), findsOneWidget);
    final held = AppBlockStore.instance.getBlock(_insta)!;
    expect(held.endTime - held.startTime, ArrestScreen.lock.inMilliseconds);
    expect(ArrestStore.instance.serving, isTrue);
    await _shot(tester, 'arrest_5');
    await _tap(tester, 'Appeal: 3 new questions');
    await _answer(tester, 'right');
    await _answer(tester, 'right');
    expect(find.text('FREE'), findsOneWidget);
    expect(AppBlockStore.instance.isBlocked(_insta), isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a longer block of their own is never shortened or lifted', (
    tester,
  ) async {
    await AppBlockStore.instance.blockApps(
      apps: [(_insta, 'Instagram')],
      duration: const Duration(hours: 5),
    );
    final end = AppBlockStore.instance.getBlock(_insta)!.endTime;
    await _pump(tester, _screen(_arrest()));
    await _tap(tester, 'Hands up');
    await _tap(tester, 'Plead guilty');
    expect(find.text('GUILTY'), findsOneWidget);
    await _tap(tester, 'Appeal: 3 new questions');
    await _answer(tester, 'right');
    await _answer(tester, 'right');
    expect(AppBlockStore.instance.getBlock(_insta)!.endTime, end);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it can be closed at any step', (tester) async {
    final a = _arrest();
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => _screen(a)),
          ),
          child: const Text('open'),
        ),
      ),
    );
    for (final steps in [
      <String>[],
      ['Hands up'],
      ['Hands up', 'Stand trial'],
      ['Hands up', 'Plead guilty'],
    ]) {
      await _tap(tester, 'open');
      for (final s in steps) {
        await _tap(tester, s);
      }
      await tester.tap(find.byTooltip('Close'));
      await _settle(tester);
      expect(find.text('open'), findsOneWidget, reason: '$steps');
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sharing sends the picture and the charge', (tester) async {
    await _pump(
      tester,
      MugshotPage(arrest: _arrest(), onDone: () {}),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Share'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await _settle(tester);
    final call = _calls.singleWhere((c) => c.method == 'shareImage');
    final args = call.arguments as Map;
    expect((args['png'] as Uint8List).length, greaterThan(1000));
    expect(args['text'], contains('Grand theft of 1h 18m on Instagram'));
    await tester.tap(find.text('Add your selfie'));
    await _settle(tester);
    expect(_calls.map((c) => c.method), contains('pickPhoto'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every step fits a small phone with large text', (tester) async {
    await _pump(
      tester,
      _screen(_arrest()),
      size: const Size(320, 568),
      textScale: 1.6,
    );
    for (final t in ['Hands up', 'Plead guilty', 'Get my mugshot']) {
      await _tap(tester, t);
      expect(tester.takeException(), isNull, reason: t);
    }
    await tester.pumpWidget(const SizedBox());
  });

  group('Profile', () {
    Widget profile({VoidCallback? onBack}) =>
        Scaffold(body: ProfileTab(onBack: onBack));

    for (final b in Brightness.values) {
      testWidgets('clean, then in jail, ${b.name}', (tester) async {
        var paying = false;
        await _pump(
          tester,
          profile(onBack: () => paying = true),
          brightness: b,
          size: const Size(390, 1640),
        );
        expect(find.text('Anu'), findsOneWidget);
        expect(find.text('Level 1 Beginner'), findsOneWidget);
        expect(find.text('100 XP to level 2'), findsOneWidget);
        expect(find.text('–'), findsOneWidget);
        expect(find.text('Clean record'), findsOneWidget);
        for (final row in [
          'Saved words',
          'Known and hidden words',
          'Word notifications',
          'Tracked apps',
          'Word on unlock',
          'Dark theme',
          'Sign in',
          'About BiLingo',
        ]) {
          expect(find.text(row), findsOneWidget);
        }
        await _shot(tester, 'profile_${b.name}');
        _arrest();
        await _settle(tester);
        expect(find.text('You’re in jail'), findsOneWidget);
        await _shot(tester, 'profile_jail_${b.name}');
        await tester.tap(find.text('Pay bail: 3 reels left'));
        expect(paying, isTrue);
        await _tap(tester, 'Stand trial');
        expect(find.text('BUSTED'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('editing the name, saved or cancelled', (tester) async {
      await _pump(tester, profile());
      for (final (typed, button, shown) in [
        ('Maya', 'Save', 'Maya'),
        ('Nope', 'Cancel', 'Maya'),
        ('   ', 'Save', 'Maya'),
      ]) {
        await _tap(tester, 'Edit');
        await tester.enterText(find.byType(TextField), typed);
        await tester.tap(find.text(button));
        // Frame by frame, so the closing dialog is built too.
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
        expect(find.byType(TextField), findsNothing);
        expect(find.text(shown), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('fits a small phone with large text', (tester) async {
      _arrest();
      await _pump(
        tester,
        profile(),
        size: const Size(320, 568),
        textScale: 1.6,
      );
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
