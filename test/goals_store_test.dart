import 'package:dmonly/services/goals_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 12, 1, 9);
  final g = GoalsStore.instance;
  var bonus = 0;

  setUp(() async {
    now = DateTime(2026, 12, 1, 9);
    GoalsStore.clock = () => now;
    bonus = 0;
    GoalsStore.onBonusXp = (xp) => bonus += xp;
    SharedPreferences.setMockInitialValues({});
    await g.load();
  });

  /// Completes every quest of today with one big day of learning.
  void doEverything() {
    for (var i = 0; i < 3; i++) {
      g.lessonDone(xp: 40, words: 5, perfect: true, bestRun: 12);
    }
    g.revisionDone(xp: 10);
    for (var i = 0; i < 3; i++) {
      g.spoke();
    }
  }

  test('three quests of different kinds, the same all day', () {
    final q = g.quests;
    expect(q, hasLength(3));
    expect(q.map((x) => x.kind).toSet(), hasLength(3));
    now = now.add(const Duration(hours: 10));
    expect(g.quests.map((x) => x.title), q.map((x) => x.title));
  });

  test('a new day brings new quests and fresh progress', () {
    doEverything();
    expect(g.questsDone, 3);
    // Some later day draws a different set.
    final first = g.quests.map((q) => q.title).toList();
    var differs = false;
    for (var d = 1; d <= 5 && !differs; d++) {
      now = DateTime(2026, 12, 1 + d, 9);
      differs = g.quests.map((q) => q.title).join() != first.join();
      expect(g.questsDone, 0);
    }
    expect(differs, isTrue);
  });

  test('finishing all quests pays each once, plus the day bonus', () {
    doEverything();
    expect(bonus, 3 * GoalsStore.questXp + GoalsStore.allQuestsXp);
    final notices = g.takeNotices().map((n) => n.title).toList();
    expect(notices.where((t) => t == 'Quest complete'), hasLength(3));
    expect(notices, contains('All quests done!'));
    // Doing more the same day pays nothing more.
    doEverything();
    expect(bonus, 3 * GoalsStore.questXp + GoalsStore.allQuestsXp);
  });

  test('badges unlock tier by tier, and are announced once', () {
    final lessons = GoalsStore.achievements.firstWhere(
      (a) => a.id == 'lessons',
    );
    expect(g.levelOf(lessons), 0);
    g.lessonDone(xp: 10, words: 5, perfect: false, bestRun: 2);
    expect(g.levelOf(lessons), 1);
    expect(
      g.takeNotices().map((n) => n.title),
      contains('Badge unlocked: Scholar'),
    );
    for (var i = 0; i < 8; i++) {
      g.lessonDone(xp: 10, words: 5, perfect: false, bestRun: 2);
    }
    expect(g.levelOf(lessons), 1);
    expect(
      g.takeNotices().map((n) => n.title),
      isNot(contains('Badge unlocked: Scholar')),
    );
    g.lessonDone(xp: 10, words: 5, perfect: false, bestRun: 2);
    expect(g.levelOf(lessons), 2);
  });

  test(
    'the streak badge follows the best streak, and it all persists',
    () async {
      final streak = GoalsStore.achievements.firstWhere(
        (a) => a.id == 'streak',
      );
      g.streakIs(7);
      expect(g.levelOf(streak), 2);
      g.streakIs(1); // a new, shorter streak never lowers it
      expect(g.levelOf(streak), 2);
      g.lessonDone(xp: 10, words: 5, perfect: true, bestRun: 5);
      await g.load();
      expect(g.levelOf(streak), 2);
      expect(
        g.totalOf(GoalsStore.achievements.firstWhere((a) => a.id == 'perfect')),
        1,
      );
    },
  );

  test('earlier progress is counted quietly, and never lowered', () {
    final words = GoalsStore.achievements.firstWhere((a) => a.id == 'words');
    g.seed(words: 60, xp: 1200, streak: 8);
    expect(g.levelOf(words), 2);
    expect(g.takeNotices(), isEmpty);
    g.seed(words: 5);
    expect(g.totalOf(words), 60);
    expect(words.count(1), '1 word learned');
    expect(words.count(60), '60 words learned');
  });
}
