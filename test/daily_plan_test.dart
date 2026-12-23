import 'dart:convert';
import 'dart:io';

import 'package:dmonly/services/content_packs.dart';
import 'package:dmonly/services/progress_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ProgressStore.instance.load();
  });

  test('milestones ask for 5, then 10, then 20, then 30 right answers', () {
    final p = ProgressStore.instance;
    final seen = <int>[];
    for (var step = 0; step < 6; step++) {
      final goal = p.milestoneGoal;
      seen.add(goal);
      for (var i = 0; i < goal - 1; i++) {
        p.record('python', correct: true);
      }
      p.record('python', correct: false);
      expect(p.milestoneReady, isFalse, reason: 'wrong answers do not count');
      p.record('python', correct: true);
      expect(p.milestoneReady, isTrue);
      expect(p.milestoneXp, greaterThan(0));
      p.completeMilestone();
      expect(p.milestoneCorrect, 0);
    }
    expect(seen, [5, 10, 20, 30, 30, 30]);
  });

  test('a day allows $kDailyReelCap reels', () {
    final p = ProgressStore.instance;
    for (var i = 0; i < kDailyReelCap - 1; i++) {
      p.markReelSeen();
    }
    expect(p.dailyCapReached, isFalse);
    p.markReelSeen();
    expect(p.dailyCapReached, isTrue);
    expect(p.reelsSeenToday, kDailyReelCap);
  });

  test('generated banks parse and cover at least 80 days each', () {
    final perSubject = <String, int>{};
    for (final name in ContentPacks.generatedBanks) {
      final raw = jsonDecode(File('assets/generated/$name.json').readAsStringSync()) as List;
      final items = [
        for (final j in raw) ?ContentItem.tryParse((j as Map).cast<String, dynamic>()),
      ];
      expect(items.length, raw.length, reason: '$name: every item parses');
      for (final i in items) {
        expect(i.options.toSet().length, i.options.length, reason: '$name: ${i.prompt}');
        perSubject[i.subject] = (perSubject[i.subject] ?? 0) + 1;
      }
    }
    // With the hand-made banks, words and readings each subject passes 80 days.
    expect(perSubject['python']! + perSubject['javascript']!, greaterThanOrEqualTo(2800));
    expect(perSubject['jee']!, greaterThanOrEqualTo(2400));
    expect(perSubject['en']!, greaterThanOrEqualTo(2400));
    expect(perSubject['de']!, greaterThanOrEqualTo(2400));
    expect(perSubject['neet']!, greaterThanOrEqualTo(1900));
  });
}
