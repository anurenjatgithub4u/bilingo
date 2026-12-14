import 'package:dmonly/services/hearts_store.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 12, 1, 9);

  setUp(() {
    now = DateTime(2026, 12, 1, 9);
    HeartsStore.clock = () => now;
    HeartsStore.premium = () => false;
    ProgressStore.clock = () => now;
  });

  group('hearts', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await HeartsStore.instance.load();
    });

    test('start full, a wrong answer costs one', () {
      final h = HeartsStore.instance;
      expect(h.hearts, HeartsStore.max);
      expect(h.nextIn, isNull);
      expect(h.lose(), isTrue);
      expect(h.hearts, HeartsStore.max - 1);
      expect(h.nextIn, HeartsStore.refill);
    });

    test('none left: losing fails, and they come back one per refill', () {
      final h = HeartsStore.instance;
      for (var i = 0; i < HeartsStore.max; i++) {
        h.lose();
      }
      expect(h.hearts, 0);
      expect(h.lose(), isFalse);
      now = now.add(HeartsStore.refill * 2 + const Duration(minutes: 5));
      expect(h.hearts, 2);
      expect(h.nextIn, HeartsStore.refill - const Duration(minutes: 5));
      now = now.add(const Duration(days: 1));
      expect(h.hearts, HeartsStore.max);
    });

    test('earned hearts top up but never past the limit', () {
      final h = HeartsStore.instance;
      h.lose();
      h.gain(3);
      expect(h.hearts, HeartsStore.max);
    });

    test('Premium never runs out', () {
      HeartsStore.premium = () => true;
      final h = HeartsStore.instance;
      for (var i = 0; i < 10; i++) {
        expect(h.lose(), isTrue);
      }
      expect(h.hearts, HeartsStore.max);
      expect(h.unlimited, isTrue);
    });
  });

  group('streak freezes', () {
    final p = ProgressStore.instance;

    Future<void> fresh() async {
      SharedPreferences.setMockInitialValues({});
      await p.load();
      p.selectStreak('en');
    }

    /// Learns on [days] days in a row, ending today.
    void streakOf(int days) {
      final end = now;
      for (var i = days - 1; i >= 0; i--) {
        now = end.subtract(Duration(days: i));
        p.countStreakDay('en');
      }
      now = end;
    }

    test('a week in a row earns a freeze, up to the limit', () async {
      await fresh();
      expect(p.freezes, 0);
      streakOf(7);
      expect(p.streakOf('en'), 7);
      expect(p.freezes, 1);
      expect(p.takeStreakNotice(), contains('streak freeze'));
      expect(p.takeStreakNotice(), isNull);
      expect(p.addFreeze(), isTrue);
      expect(p.addFreeze(), isFalse);
      expect(p.freezes, ProgressStore.maxFreezes);
    });

    test('a missed day uses a freeze and keeps the streak', () async {
      await fresh();
      streakOf(4);
      p.addFreeze();
      now = now.add(const Duration(days: 2)); // yesterday missed
      p.applyStreakFreezes();
      expect(p.freezes, 0);
      expect(p.streakOf('en'), 4);
      expect(p.takeStreakNotice(), contains('4-day streak'));
      p.countStreakDay('en');
      expect(p.streakOf('en'), 5);
    });

    test('too few freezes: the streak breaks and can be repaired', () async {
      await fresh();
      streakOf(5);
      now = now.add(const Duration(days: 3)); // two days missed, no freeze
      p.applyStreakFreezes();
      expect(p.streakOf('en'), 0);
      expect(p.repairableStreak(), 5);
      p.repairStreak();
      expect(p.streakOf('en'), 5);
      expect(p.repairableStreak(), 0);
      p.countStreakDay('en');
      expect(p.streakOf('en'), 6);
    });

    test('repair after learning today counts today on top', () async {
      await fresh();
      streakOf(3);
      now = now.add(const Duration(days: 2));
      p.applyStreakFreezes();
      p.countStreakDay('en');
      expect(p.streakOf('en'), 1);
      p.repairStreak();
      expect(p.streakOf('en'), 4);
    });

    test(
      'the chance to repair passes after a day, and short ones never get it',
      () async {
        await fresh();
        streakOf(5);
        now = now.add(const Duration(days: 2));
        p.applyStreakFreezes();
        now = now.add(const Duration(days: 2));
        expect(p.repairableStreak(), 0);

        await fresh();
        streakOf(2);
        now = now.add(const Duration(days: 2));
        p.applyStreakFreezes();
        expect(p.repairableStreak(), 0);
      },
    );
  });

  group('usual learning time', () {
    final p = ProgressStore.instance;

    test(
      'the median hour of the days\' first lessons, once there are three',
      () async {
        SharedPreferences.setMockInitialValues({});
        await p.load();
        p.selectStreak('en');
        for (final (day, hour) in [(1, 19), (2, 8), (3, 20)]) {
          now = DateTime(2026, 12, day, hour, 30);
          expect(p.usualLearnHour, isNull);
          p.countStreakDay('en');
          // A second lesson the same day does not count again.
          now = now.add(const Duration(hours: 2));
          p.countStreakDay('en');
        }
        expect(p.usualLearnHour, 19);
        await p.load();
        expect(p.usualLearnHour, 19);
      },
    );
  });
}
