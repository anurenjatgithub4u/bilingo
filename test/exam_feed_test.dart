import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dmonly/services/content_packs.dart';
import 'package:dmonly/services/missed_questions.dart';
import 'package:dmonly/services/reels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final exam in kExamNames.keys) {
    test('$exam bank: at least 500 valid questions in known sections', () {
      // JEE, NEET and UPSC have a hand-written bank; SSC and Kerala PSC are
      // generated (tool/gen/gen_ssc.py, gen_psc.py).
      final file = File('assets/exams/$exam.json').existsSync()
          ? File('assets/exams/$exam.json')
          : File('assets/generated/$exam.json');
      final raw = jsonDecode(file.readAsStringSync()) as List;
      final items = [
        for (final j in raw)
          ?ContentItem.tryParse((j as Map).cast<String, dynamic>()),
      ];
      expect(items.length, raw.length, reason: 'every item parses');
      expect(items.length, greaterThanOrEqualTo(500));
      final sections = {for (final (code, _) in kExamSections[exam]!) code};
      for (final i in items) {
        expect(i.subject, exam);
        expect(sections, contains(examSection(i.topic!)));
        expect(i.options.length, 4);
      }
      // Every section's filter chip has questions behind it.
      for (final s in sections) {
        expect(items.where((i) => examSection(i.topic!) == s), isNotEmpty);
      }
    });
  }

  test('Kerala PSC questions all have Malayalam, in the same order', () {
    final raw =
        jsonDecode(File('assets/generated/psc.json').readAsStringSync())
            as List;
    for (final j in raw) {
      final i = ContentItem.tryParse((j as Map).cast<String, dynamic>())!;
      expect(i.hasMalayalam, isTrue, reason: i.prompt);
      expect(i.optionsMl.toSet(), hasLength(i.optionsMl.length));
    }
  });

  test('a Malayalam PSC reel keeps the English id and the right answer', () {
    const item = ContentItem(
      subject: 'psc',
      difficulty: 1,
      kind: 'Kerala',
      kindMl: 'കേരളം',
      prompt: 'Which is the longest river in Kerala?',
      promptMl: 'കേരളത്തിലെ ഏറ്റവും നീളം കൂടിയ നദി ഏത്?',
      options: ['Periyar', 'Bharathapuzha', 'Pamba', 'Chaliyar'],
      optionsMl: ['പെരിയാർ', 'ഭാരതപ്പുഴ', 'പമ്പ', 'ചാലിയാർ'],
      topic: 'kerala:facts',
    );
    final en = reelFromItem(item, math.Random(1)) as QuizReel;
    for (var seed = 0; seed < 5; seed++) {
      final ml =
          reelFromItem(item, math.Random(seed), malayalam: true) as QuizReel;
      expect(ml.prompt, item.promptMl);
      expect(ml.options[ml.answer], 'പെരിയാർ');
      expect(ml.id, en.id);
      expect(matchesFilter(ml, 'kerala'), isTrue);
    }
  });

  test('exam reels match their section filter', () {
    final reel = reelFromItem(
      const ContentItem(
        subject: 'jee',
        difficulty: 2,
        kind: 'Physics',
        prompt: 'Unit of force?',
        options: ['Newton', 'Joule', 'Watt', 'Pascal'],
        topic: 'physics:units',
      ),
      math.Random(1),
    );
    expect(matchesFilter(reel, 'physics'), isTrue);
    expect(matchesFilter(reel, 'chemistry'), isFalse);
    expect(matchesFilter(reel, kFilterAll), isTrue);
    expect(filtersFor('jee').map((f) => f.$1), contains('maths'));
  });

  test('spreadTopics avoids the same topic twice in a row', () {
    final out = spreadTopics(['a1', 'a2', 'a3', 'b1', 'b2', 'c1'], (s) => s[0]);
    for (var i = 1; i < out.length; i++) {
      expect(out[i][0], isNot(out[i - 1][0]), reason: out.join(','));
    }
    expect(out.toSet(), {'a1', 'a2', 'a3', 'b1', 'b2', 'c1'});
  });

  test('missed questions come back after their wait, and clear when right',
      () async {
    SharedPreferences.setMockInitialValues({});
    final missed = MissedQuestions.instance;
    await missed.load();
    missed.record('q1', correct: false);
    expect(missed.isDue('q1'), isFalse, reason: 'not straight away');
    expect(
      missed.isDue('q1', now: DateTime.now().add(const Duration(minutes: 11))),
      isTrue,
    );
    missed.record('q1', correct: true);
    expect(missed.has('q1'), isFalse);
  });
}
