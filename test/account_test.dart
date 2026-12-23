import 'package:dmonly/services/account.dart';
import 'package:dmonly/services/auth_service.dart';
import 'package:dmonly/services/goals_store.dart';
import 'package:dmonly/services/hearts_store.dart';
import 'package:dmonly/services/premium_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/services/rating_service.dart';
import 'package:dmonly/services/social_store.dart';
import 'package:dmonly/services/word_interactions.dart';
import 'package:dmonly/ui/account_ui.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/auth_screens.dart';
import 'package:dmonly/ui/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.dmonly.app/words');

Future<void> _load([Map<String, Object> saved = const {}]) async {
  SharedPreferences.setMockInitialValues(saved);
  await ProfileStore.instance.load();
  await WordInteractions.instance.load();
  await ProgressStore.instance.load();
  await PremiumStore.instance.load();
  await HeartsStore.instance.load();
  await GoalsStore.instance.load();
  await SocialStore.instance.load();
  await RatingService.instance.load();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final calls = <String>[];

  setUp(() async {
    calls.clear();
    HeartsStore.premium = () => false;
    learnerIsGuest = () => true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.method);
          return null;
        });
    await _load();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test(
    'signing out clears the learner and keeps the phone\'s settings',
    () async {
      await _load({
        'name': 'Anu',
        'onboarded': true,
        'language': 'de',
        'learned_words': ['de|Haus', 'de|Baum'],
        'saved_words': ['de|Haus'],
        'hearts_count': 1,
        'streak_freezes': 2,
        'league_opt_in': true,
        'invite_code': 'ABC234',
        'some_new_kind_of_progress': 5,
        // The phone's own.
        'dark_theme': true,
        'premium_active': true,
        'screen_time_default_limit_minutes': 90,
        'bilingo_blocked_apps': '[]',
        'ads_day': '2026-12-16',
      });
      expect(ProfileStore.instance.learnedCount, 2);

      await Account.clearLearner();

      expect(ProfileStore.instance.name, isEmpty);
      expect(ProfileStore.instance.onboarded, isFalse);
      expect(ProfileStore.instance.learnedCount, 0);
      expect(WordInteractions.instance.savedIds, isEmpty);
      expect(HeartsStore.instance.hearts, HeartsStore.max);
      expect(ProgressStore.instance.freezes, 0);
      expect(SocialStore.instance.optIn, isFalse);
      expect(calls, contains('resetLearner'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('invite_code'), isNull);
      expect(prefs.getInt('some_new_kind_of_progress'), isNull);
      expect(prefs.getBool('dark_theme'), isTrue);
      expect(prefs.getBool('premium_active'), isTrue);
      expect(prefs.getInt('screen_time_default_limit_minutes'), 90);
      expect(prefs.getString('bilingo_blocked_apps'), '[]');
      expect(prefs.getString('ads_day'), '2026-12-16');
    },
  );

  group('progress from the account', () {
    test('hearts and freezes: whichever changed last wins', () async {
      HeartsStore.instance.lose();
      HeartsStore.instance.lose();
      final fromOtherPhone = HeartsStore.instance.toCloud();
      await _load();
      expect(HeartsStore.instance.hearts, 5);
      HeartsStore.instance.mergeCloud(fromOtherPhone);
      expect(HeartsStore.instance.hearts, 3);
      // An older copy changes nothing.
      HeartsStore.instance.mergeCloud({'count': 5, 'since': 0, 'changed': 1});
      expect(HeartsStore.instance.hearts, 3);

      ProgressStore.instance.addFreeze();
      final progress = ProgressStore.instance.toCloud();
      await _load();
      await ProgressStore.instance.mergeCloud(progress);
      expect(ProgressStore.instance.freezes, 1);
    });

    test(
      'quests and badges come along, quietly and without paying twice',
      () async {
        final g = GoalsStore.instance;
        var bonus = 0;
        GoalsStore.onBonusXp = (xp) => bonus += xp;
        for (var i = 0; i < 3; i++) {
          g.lessonDone(xp: 40, words: 5, perfect: true, bestRun: 12);
          g.spoke();
          g.chatRoundDone(xp: 0, bestRun: 0);
        }
        g.revisionDone(xp: 10);
        final saved = g.toCloud();
        expect(g.questsDone, 3);
        await _load();
        bonus = 0;
        g.mergeCloud(saved);
        expect(g.questsDone, 3);
        expect(g.takeNotices(), isEmpty);
        g.spoke();
        expect(bonus, 0);
        GoalsStore.onBonusXp = null;
      },
    );

    test('a new phone gets the setup, placement and phrases back', () async {
      await _load({
        'onboarded': true,
        'name': 'Anu',
        'language': 'fr',
        'topics': ['fr'],
        'daily_goal': 20,
      });
      await ProfileStore.instance.setPlacement('fr', 2);
      await ProfileStore.instance.markPhrasesDone('fr', 0);
      final cloud = ProfileStore.instance.toCloud();
      await _load();
      await ProfileStore.instance.mergeCloud(cloud.cast<String, dynamic>());
      final p = ProfileStore.instance;
      expect(p.onboarded, isTrue);
      expect(p.language, 'fr');
      expect(p.dailyGoal, 20);
      expect(p.levelFor('fr'), 2);
      expect(p.phrasesDone('fr', 0), isTrue);
    });

    test('a phone already set up keeps its own settings', () async {
      await _load({
        'onboarded': true,
        'language': 'de',
        'topics': ['de'],
        'daily_goal': 10,
      });
      await ProfileStore.instance.mergeCloud({
        'settings': {
          'onboarded': true,
          'language': 'fr',
          'topics': ['fr'],
          'dailyGoal': 30,
        },
      });
      expect(ProfileStore.instance.language, 'de');
      expect(ProfileStore.instance.dailyGoal, 10);
    });

    test('this week\'s league XP is never lowered', () async {
      final s = SocialStore.instance;
      final week = leagueWeek(DateTime.now());
      s.mergeCloud({'week': week, 'xp': 120, 'optIn': true, 'name': 'Anu'});
      expect(s.weekXp, 120);
      expect(s.optIn, isTrue);
      s.mergeCloud({'week': week, 'xp': 40});
      expect(s.weekXp, 120);
      s.mergeCloud({'week': '2020-W01', 'xp': 900});
      expect(s.weekXp, 120);
    });
  });

  test('asks to save progress on day 1, then at 3 and 7 days only', () {
    expect(saveMilestoneDue(0, 0), isNull);
    expect(saveMilestoneDue(1, 0), 1);
    expect(saveMilestoneDue(1, 1), isNull);
    expect(saveMilestoneDue(2, 1), isNull);
    expect(saveMilestoneDue(3, 1), 3);
    expect(saveMilestoneDue(7, 3), 7);
    expect(saveMilestoneDue(50, 7), isNull);
    // Someone who was learning before this existed is asked once.
    expect(saveMilestoneDue(12, 0), 7);
  });

  Widget home(Future<void> Function(BuildContext) onTap) => MaterialApp(
    theme: buildTheme(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => onTap(context),
          child: const Text('Go'),
        ),
      ),
    ),
  );

  testWidgets('the day-1 prompt shows once and takes no for an answer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(960, 1704);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final code = ProfileStore.instance.language;
    ProgressStore.instance.countStreakDay(code);
    await tester.pumpWidget(home(askToSaveProgress));
    await tester.tap(find.text('Go'));
    await _settle(tester);
    expect(find.text('Day 1 done! Save your progress'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Not now'));
    await tester.tap(find.text('Not now'));
    await _settle(tester);
    await tester.tap(find.text('Go'));
    await _settle(tester);
    expect(find.text('Day 1 done! Save your progress'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('someone signed in is never asked', (tester) async {
    learnerIsGuest = () => false;
    bool? ok;
    await tester.pumpWidget(
      home((c) async => ok = await askToSignIn(c, SignInReason.leagues)),
    );
    await tester.tap(find.text('Go'));
    await _settle(tester);
    expect(ok, isTrue);
    expect(find.text('Sign in to join leagues'), findsNothing);
  });

  testWidgets('deleting needs the tick and the password, and shows failures', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    String? given;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: DeleteAccountScreen(
          email: 'learner@example.com',
          needsPassword: true,
          delete: ({password}) async {
            given = password;
            throw const AuthException('Incorrect email or password.');
          },
        ),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Delete my account');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(given, isNull);
    expect(find.text('Enter your password to confirm.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'example-password');
    await tester.tap(button);
    await _settle(tester);
    expect(given, 'example-password');
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(find.byType(DeleteAccountScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup offers sign-in to people who have an account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: const OnboardingScreen(),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('I already have an account'));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
