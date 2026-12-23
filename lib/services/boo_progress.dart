import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How a learner is doing with Boo: lessons Boo taught, level tests, and how
/// well each word is known, which decides when Boo brings it back for
/// revision. A right answer moves a word up a box and a wrong one sends it
/// back to the first, so missed words return the next day and known ones
/// ever later.
class BooProgress extends ChangeNotifier {
  BooProgress._();
  static final instance = BooProgress._();

  static DateTime Function() clock = DateTime.now;

  /// Days until a word in each box is due again.
  static const intervals = [1, 2, 4, 8, 16, 32];

  static const _key = 'boo_progress';

  SharedPreferences? _prefs;
  final Map<String, _WordStat> _words = {};
  final Map<String, _LangStat> _langs = {};

  int get _today => clock().difference(DateTime(1970)).inDays;

  Future<void> load() async {
    if (_prefs != null) return;
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    if (raw == null) return;
    try {
      final data = (jsonDecode(raw) as Map).cast<String, dynamic>();
      (data['words'] as Map?)?.forEach((k, v) {
        if (v case [
          final num box,
          final num right,
          final num wrong,
          final num day,
        ]) {
          _words['$k'] = _WordStat(
            box.toInt().clamp(0, intervals.length - 1),
            right.toInt(),
            wrong.toInt(),
            day.toInt(),
          );
        }
      });
      (data['langs'] as Map?)?.forEach((k, v) {
        if (v is Map) _langs['$k'] = _LangStat.fromJson(v);
      });
    } catch (_) {
      // A damaged save starts afresh.
    }
  }

  void _save() {
    _prefs?.setString(
      _key,
      jsonEncode({
        'words': {
          for (final e in _words.entries)
            e.key: [e.value.box, e.value.right, e.value.wrong, e.value.day],
        },
        'langs': {for (final e in _langs.entries) e.key: e.value.toJson()},
      }),
    );
    notifyListeners();
  }

  _LangStat _lang(String lang) => _langs.putIfAbsent(lang, _LangStat.new);

  static String _langOf(String wordKey) => wordKey.split('|').first;

  /// An answer about [wordKey] ("lang|word") in a lesson, test or revision.
  void recordAnswer(String? wordKey, {required bool correct}) {
    if (wordKey == null) return;
    final old = _words[wordKey];
    final box = old == null
        ? (correct ? 1 : 0)
        : correct
        ? (old.box + 1).clamp(0, intervals.length - 1)
        : 0;
    _words[wordKey] = _WordStat(
      box,
      (old?.right ?? 0) + (correct ? 1 : 0),
      (old?.wrong ?? 0) + (correct ? 0 : 1),
      _today,
    );
    final lang = _lang(_langOf(wordKey));
    lang.answers++;
    if (correct) lang.right++;
    _save();
  }

  /// Boo taught a lesson of [words] new words.
  void lessonTaught(String lang, int words) {
    final s = _lang(lang);
    s.lessons++;
    s.taught += words;
    s.lastDay = _today;
    _save();
  }

  /// A level test with Boo: [right] of [total].
  void testTaken(String lang, {required int right, required int total}) {
    final s = _lang(lang);
    s.tests++;
    if (right * 4 >= total * 3) s.testsPassed++;
    if (total > 0)
      s.bestTest = (right * 100 / total).round().clamp(s.bestTest, 100);
    s.lastDay = _today;
    _save();
  }

  /// A revision round finished.
  void revisionDone(String lang) {
    final s = _lang(lang);
    s.revisions++;
    s.lastDay = _today;
    _save();
  }

  /// Words of [lang] due for revision, weakest and most overdue first.
  List<String> dueWords(String lang) {
    final today = _today;
    final due = [
      for (final e in _words.entries)
        if (_langOf(e.key) == lang &&
            today - e.value.day >= intervals[e.value.box])
          e,
    ];
    due.sort((a, b) {
      final box = a.value.box.compareTo(b.value.box);
      if (box != 0) return box;
      return a.value.day.compareTo(b.value.day);
    });
    return [for (final e in due) e.key];
  }

  /// Words of [lang] most often missed, worst first.
  List<String> weakWords(String lang, {int limit = 5}) {
    final weak = [
      for (final e in _words.entries)
        if (_langOf(e.key) == lang && e.value.wrong > 0 && e.value.box < 3) e,
    ];
    weak.sort((a, b) {
      final rate = (b.value.wrong / (b.value.right + b.value.wrong)).compareTo(
        a.value.wrong / (a.value.right + a.value.wrong),
      );
      return rate != 0 ? rate : b.value.wrong.compareTo(a.value.wrong);
    });
    return [for (final e in weak.take(limit)) e.key];
  }

  /// Words of [lang] answered right in several revisions (box 3 and up).
  int strongWords(String lang) => _words.entries
      .where((e) => _langOf(e.key) == lang && e.value.box >= 3)
      .length;

  BooStats statsOf(String lang) {
    final s = _langs[lang] ?? _LangStat();
    return BooStats(
      lessons: s.lessons,
      wordsTaught: s.taught,
      tests: s.tests,
      testsPassed: s.testsPassed,
      bestTest: s.bestTest,
      revisions: s.revisions,
      answers: s.answers,
      right: s.right,
      due: dueWords(lang).length,
      strong: strongWords(lang),
    );
  }

  /// Kept with the learner's profile, so progress survives a new phone.
  Map<String, Object?> toCloud() => {
    'words': {
      for (final e in _words.entries)
        e.key: [e.value.box, e.value.right, e.value.wrong, e.value.day],
    },
    'langs': {for (final e in _langs.entries) e.key: e.value.toJson()},
  };

  /// Takes the cloud copy where it has seen more: per word the later
  /// answer, per language the larger counts.
  void mergeCloud(Map<String, dynamic>? data) {
    if (data == null) return;
    var changed = false;
    (data['words'] as Map?)?.forEach((k, v) {
      if (v case [
        final num box,
        final num right,
        final num wrong,
        final num day,
      ]) {
        final mine = _words['$k'];
        if (mine == null || day.toInt() > mine.day) {
          _words['$k'] = _WordStat(
            box.toInt().clamp(0, intervals.length - 1),
            right.toInt(),
            wrong.toInt(),
            day.toInt(),
          );
          changed = true;
        }
      }
    });
    (data['langs'] as Map?)?.forEach((k, v) {
      if (v is! Map) return;
      final theirs = _LangStat.fromJson(v);
      final mine = _langs['$k'];
      if (mine == null || theirs.answers > mine.answers) {
        _langs['$k'] = theirs;
        changed = true;
      }
    });
    if (changed) _save();
  }

  @visibleForTesting
  void resetForTest() {
    _prefs = null;
    _words.clear();
    _langs.clear();
  }
}

class BooStats {
  const BooStats({
    required this.lessons,
    required this.wordsTaught,
    required this.tests,
    required this.testsPassed,
    required this.bestTest,
    required this.revisions,
    required this.answers,
    required this.right,
    required this.due,
    required this.strong,
  });

  final int lessons;
  final int wordsTaught;
  final int tests;
  final int testsPassed;

  /// Best level test score, in percent.
  final int bestTest;
  final int revisions;
  final int answers;
  final int right;

  /// Words due for revision now.
  final int due;

  /// Words answered right over several revisions.
  final int strong;

  /// Right answers in percent, or null before any.
  int? get accuracy => answers == 0 ? null : (right * 100 / answers).round();
}

class _WordStat {
  const _WordStat(this.box, this.right, this.wrong, this.day);

  final int box;
  final int right;
  final int wrong;

  /// The day (since 1970) it was last answered.
  final int day;
}

class _LangStat {
  _LangStat();

  factory _LangStat.fromJson(Map<dynamic, dynamic> j) {
    int n(String k) => (j[k] as num?)?.toInt() ?? 0;
    return _LangStat()
      ..lessons = n('lessons')
      ..taught = n('taught')
      ..tests = n('tests')
      ..testsPassed = n('testsPassed')
      ..bestTest = n('bestTest')
      ..revisions = n('revisions')
      ..answers = n('answers')
      ..right = n('right')
      ..lastDay = n('lastDay');
  }

  int lessons = 0;
  int taught = 0;
  int tests = 0;
  int testsPassed = 0;
  int bestTest = 0;
  int revisions = 0;
  int answers = 0;
  int right = 0;
  int lastDay = 0;

  Map<String, int> toJson() => {
    'lessons': lessons,
    'taught': taught,
    'tests': tests,
    'testsPassed': testsPassed,
    'bestTest': bestTest,
    'revisions': revisions,
    'answers': answers,
    'right': right,
    'lastDay': lastDay,
  };
}
