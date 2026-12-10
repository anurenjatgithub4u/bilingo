import 'package:dmonly/services/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var now = DateTime(2026, 12, 1, 10);
  late ProgressStore p;

  setUp(() async {
    now = DateTime(2026, 12, 1, 10);
    ProgressStore.clock = () => now;
    SharedPreferences.setMockInitialValues({});
    p = ProgressStore.instance;
    await p.load();
  });

  tearDown(() => ProgressStore.clock = DateTime.now);

  void nextDay([int days = 1]) => now = now.add(Duration(days: days));

  test('a finished revision or lesson counts once a day', () {
    p.selectStreak('en');
    expect(p.streakOf('en'), 0);
    expect(p.countStreakDay('en'), isTrue);
    expect(p.countStreakDay('en'), isFalse);
    expect(p.streakOf('en'), 1);
    expect(p.streakDoneToday('en'), isTrue);
    nextDay();
    expect(p.streakOf('en'), 1, reason: 'still alive until tonight');
    expect(p.streakDoneToday('en'), isFalse);
    p.countStreakDay('en');
    expect(p.streakOf('en'), 2);
    // A missed day ends it.
    nextDay(2);
    expect(p.streakOf('en'), 0);
    p.countStreakDay('en');
    expect(p.streakOf('en'), 1);
  });

  test('reels answers no longer grow the streak', () {
    p.selectStreak('en');
    p.record('en', correct: true);
    expect(p.streakOf('en'), 0);
  });

  test('switching pauses a live streak; switching back carries it on', () {
    p.selectStreak('en');
    for (var i = 0; i < 3; i++) {
      p.countStreakDay('en');
      nextDay();
    }
    expect(p.streakOf('en'), 3);
    // Day 4: switches to German without learning English today.
    p.selectStreak('de');
    p.countStreakDay('de');
    expect(p.streakOf('de'), 1);
    for (var i = 0; i < 4; i++) {
      nextDay();
      p.countStreakDay('de');
    }
    expect(p.streakOf('de'), 5);
    expect(p.streakOf('en'), 3, reason: 'paused, not broken');
    // Back to English: German pauses, English carries on.
    nextDay();
    p.selectStreak('en');
    expect(p.streakOf('en'), 3);
    expect(p.countStreakDay('en'), isTrue);
    expect(p.streakOf('en'), 4);
    expect(p.streakOf('de'), 5);
  });

  test('a streak already broken stays broken after a switch', () {
    p.selectStreak('en');
    p.countStreakDay('en');
    nextDay(3);
    p.selectStreak('upsc');
    nextDay();
    p.selectStreak('en');
    expect(p.streakOf('en'), 0);
  });

  test('switching back the same day keeps today counted', () {
    p.selectStreak('en');
    p.countStreakDay('en');
    p.selectStreak('neet');
    p.selectStreak('en');
    expect(p.streakOf('en'), 1);
    expect(p.countStreakDay('en'), isFalse);
  });

  test('the old lesson streak carries over on the first run', () {
    final today = now.difference(DateTime(1970)).inDays;
    p.selectStreak('en', legacy: (12, today - 1));
    expect(p.streakOf('en'), 12);
    p.countStreakDay('en');
    expect(p.streakOf('en'), 13);
  });

  test('the streak survives a restart', () async {
    p.selectStreak('jee');
    p.countStreakDay('jee');
    await Future<void>.delayed(Duration.zero);
    await p.load();
    expect(p.streakOf('jee'), 1);
    expect(p.streakDate('jee'), DateTime(2026, 12, 1));
  });
}
