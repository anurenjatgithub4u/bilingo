import 'package:dmonly/services/ad_service.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:dmonly/ui/lesson_celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AdRewards.instance.load();
    await ProgressStore.instance.load();
  });

  test('three free hints a day, then each ad adds three', () async {
    final r = AdRewards.instance;
    expect(r.hintsLeft, AdRewards.freeHintsPerDay);
    for (var i = 0; i < AdRewards.freeHintsPerDay; i++) {
      await r.useHint();
    }
    expect(r.hintsLeft, 0);
    await r.addHints();
    expect(r.hintsLeft, AdRewards.hintsPerAd);
  });

  test('an ad for reels lifts today\'s cap by ten', () async {
    final p = ProgressStore.instance;
    for (var i = 0; i < kDailyReelCap; i++) {
      p.markReelSeen();
    }
    expect(p.dailyCapReached, isTrue);
    await AdRewards.instance.addReels();
    expect(p.dailyCapReached, isFalse);
    for (var i = 0; i < AdRewards.reelsPerAd; i++) {
      p.markReelSeen();
    }
    expect(p.dailyCapReached, isTrue);
  });

  test('extra blocked-app slots count only for today', () async {
    final r = AdRewards.instance;
    await r.addApp();
    expect(r.extraApps, 1);
    // Yesterday's rewards are gone.
    SharedPreferences.setMockInitialValues({
      'reward_day': '2000-01-01',
      'reward_apps': 4,
      'reward_reels': 20,
    });
    await r.load();
    expect(r.extraApps, 0);
    expect(r.extraReels, 0);
  });

  test('retries back off from 30 seconds to eight minutes', () {
    expect([
      for (var fails = 1; fails <= 7; fails++) AdService.retryDelay(fails),
    ], [30, 60, 120, 240, 480, 480, 480].map((s) => Duration(seconds: s)));
  });

  test('a loaded ad is replaced before its hour is up', () {
    final now = DateTime(2026, 12, 16, 12);
    expect(AdService.expired(null, now), isFalse);
    expect(
      AdService.expired(now.subtract(const Duration(minutes: 54)), now),
      isFalse,
    );
    expect(
      AdService.expired(now.subtract(const Duration(minutes: 55)), now),
      isTrue,
    );
  });

  test('without the ad SDK, no rewarded ad and no feed cards', () async {
    expect(await AdService.instance.showRewarded(), isFalse);
    expect(AdService.instance.cardsEnabled, isFalse);
  });

  testWidgets('2x XP pays double when the ad was watched', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    int? paid;
    await tester.pumpWidget(
      MaterialApp(
        home: LessonCelebration(
          title: 'Lesson complete!',
          subtitle: '',
          xp: 40,
          accuracy: 90,
          elapsed: const Duration(minutes: 1),
          onClaim: (xp) => paid = xp,
          onDoubleXp: () async => true,
        ),
      ),
    );
    await tester.pump();
    await tester.tapAt(const Offset(200, 300)); // skip the flight
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.textContaining('2× XP'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(paid, 80);
  });
}
