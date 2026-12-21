import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a daily quest counts.
enum QuestKind { xp, lessons, combo, perfect, revision, words, speak, chat }

/// One daily quest: [kind] reaching [target] today.
class Quest {
  const Quest(this.kind, this.target);

  final QuestKind kind;
  final int target;

  String get title => switch (kind) {
    QuestKind.xp => 'Earn $target XP',
    QuestKind.lessons =>
      target == 1 ? 'Finish a lesson' : 'Finish $target lessons',
    QuestKind.combo => 'Get $target right in a row',
    QuestKind.perfect => 'Finish a lesson with no mistakes',
    QuestKind.revision => 'Finish a revision',
    QuestKind.words => 'Learn $target new words',
    QuestKind.speak => 'Say $target words aloud',
    QuestKind.chat =>
      target == 1 ? 'Play a Word Boo round' : 'Play $target Word Boo rounds',
  };
}

/// A badge with tiers, such as "Wildfire": a 3, 7, 30 and 100 day streak.
class Achievement {
  const Achievement({
    required this.id,
    required this.name,
    required this.what,
    required this.one,
    required this.tiers,
  });

  final String id;
  final String name;

  /// "day streak", "words learned": shown after the number; [one] after 1.
  final String what;
  final String one;

  /// "3 words learned", "1 perfect lesson".
  String count(int n) => '$n ${n == 1 ? one : what}';
  final List<int> tiers;
}

/// Something earned, to tell the learner once.
class GoalNotice {
  const GoalNotice(this.title, this.detail);
  final String title;
  final String detail;
}

/// Daily quests and lifetime achievements. Lessons, revisions and speaking
/// report what happened; the store keeps count and says what was earned.
class GoalsStore extends ChangeNotifier {
  GoalsStore._();

  static final GoalsStore instance = GoalsStore._();

  /// XP for each finished quest, and extra for all three.
  static const questXp = 10;
  static const allQuestsXp = 20;

  static const _key = 'goals';

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Every quest a day can draw. A day takes three of different kinds.
  static const pool = [
    Quest(QuestKind.xp, 30),
    Quest(QuestKind.xp, 50),
    Quest(QuestKind.lessons, 1),
    Quest(QuestKind.lessons, 2),
    Quest(QuestKind.combo, 5),
    Quest(QuestKind.combo, 10),
    Quest(QuestKind.perfect, 1),
    Quest(QuestKind.revision, 1),
    Quest(QuestKind.words, 10),
    Quest(QuestKind.speak, 3),
    Quest(QuestKind.chat, 1),
    Quest(QuestKind.chat, 2),
  ];

  static const achievements = [
    Achievement(
      id: 'streak',
      name: 'Wildfire',
      what: 'day streak',
      one: 'day streak',
      tiers: [3, 7, 30, 100, 365],
    ),
    Achievement(
      id: 'words',
      name: 'Word collector',
      what: 'words learned',
      one: 'word learned',
      tiers: [10, 50, 200, 1000],
    ),
    Achievement(
      id: 'lessons',
      name: 'Scholar',
      what: 'lessons finished',
      one: 'lesson finished',
      tiers: [1, 10, 50, 200],
    ),
    Achievement(
      id: 'perfect',
      name: 'Sharpshooter',
      what: 'perfect lessons',
      one: 'perfect lesson',
      tiers: [1, 10, 50],
    ),
    Achievement(
      id: 'xp',
      name: 'Sage',
      what: 'XP earned',
      one: 'XP earned',
      tiers: [100, 1000, 5000, 20000],
    ),
    Achievement(
      id: 'speak',
      name: 'Speaker',
      what: 'words said aloud',
      one: 'word said aloud',
      tiers: [10, 100, 500],
    ),
    Achievement(
      id: 'chat',
      name: 'Chatterbox',
      what: 'Word Boo rounds played',
      one: 'Word Boo round played',
      tiers: [1, 10, 50, 200],
    ),
    Achievement(
      id: 'quests',
      name: 'Quest hero',
      what: 'days with every quest done',
      one: 'day with every quest done',
      tiers: [1, 7, 30],
    ),
  ];

  SharedPreferences? _prefs;

  /// Today's counts, by quest kind; reset each day.
  final Map<QuestKind, int> _today = {};
  int _day = -1;

  /// Today's quests already paid out.
  final Set<int> _paid = {};
  bool _allPaid = false;

  /// Lifetime totals, by achievement id.
  final Map<String, int> _totals = {};

  final List<GoalNotice> _notices = [];

  /// XP the store wants added to the learner's level: set by the app.
  static void Function(int xp)? onBonusXp;

  int get _todayNumber => clock().difference(DateTime(1970)).inDays;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _today.clear();
    _totals.clear();
    _notices.clear();
    _paid.clear();
    _allPaid = false;
    _day = -1;
    try {
      final raw = _prefs!.getString(_key);
      if (raw != null) {
        final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
        _day = (j['day'] as num?)?.toInt() ?? -1;
        (j['today'] as Map? ?? const {}).forEach((k, v) {
          final kind = QuestKind.values.asNameMap()[k];
          if (kind != null) _today[kind] = (v as num).toInt();
        });
        _paid.addAll(((j['paid'] as List?) ?? const []).cast<int>());
        _allPaid = j['allPaid'] == true;
        (j['totals'] as Map? ?? const {}).forEach((k, v) {
          _totals['$k'] = (v as num).toInt();
        });
      }
    } catch (_) {
      // Unreadable: start afresh.
    }
    _rollDay();
    notifyListeners();
  }

  void _rollDay() {
    final today = _todayNumber;
    if (_day == today) return;
    _day = today;
    _today.clear();
    _paid.clear();
    _allPaid = false;
  }

  /// Today's three quests: the same all day, different kinds, a new set
  /// each day.
  List<Quest> get quests {
    _rollDay();
    final random = math.Random(_day * 7919);
    final shuffled = List.of(pool)..shuffle(random);
    final picked = <Quest>[];
    for (final q in shuffled) {
      if (picked.any((p) => p.kind == q.kind)) continue;
      picked.add(q);
      if (picked.length == 3) break;
    }
    return picked;
  }

  int progressOf(Quest q) => math.min(q.target, _today[q.kind] ?? 0);

  bool done(Quest q) => progressOf(q) >= q.target;

  int get questsDone => quests.where(done).length;

  /// The lifetime count behind [a].
  int totalOf(Achievement a) => _totals[a.id] ?? 0;

  /// Tiers of [a] reached: 0 for none.
  int levelOf(Achievement a) => a.tiers.where((t) => totalOf(a) >= t).length;

  /// Notices waiting to be shown, oldest first; taking them clears them.
  List<GoalNotice> takeNotices() {
    final out = List.of(_notices);
    _notices.clear();
    return out;
  }

  // ── What happened ───────────────────────────────────────────────────────

  /// A finished lesson: [xp] earned, [words] new, [perfect] with no
  /// mistakes, [bestRun] the most right answers in a row.
  void lessonDone({
    required int xp,
    required int words,
    required bool perfect,
    required int bestRun,
  }) {
    _rollDay();
    final before = _levels();
    _add(QuestKind.lessons, 1, total: 'lessons');
    _add(QuestKind.xp, xp, total: 'xp');
    _add(QuestKind.words, words, total: 'words');
    if (perfect) _add(QuestKind.perfect, 1, total: 'perfect');
    _today[QuestKind.combo] = math.max(_today[QuestKind.combo] ?? 0, bestRun);
    _settle(before);
  }

  /// A finished revision earning [xp].
  void revisionDone({int xp = 0}) {
    _rollDay();
    final before = _levels();
    _add(QuestKind.revision, 1);
    _add(QuestKind.xp, xp, total: 'xp');
    _settle(before);
  }

  /// A finished Word Boo chat round earning [xp], with [bestRun] the most
  /// right answers in a row.
  void chatRoundDone({required int xp, required int bestRun}) {
    _rollDay();
    final before = _levels();
    _add(QuestKind.chat, 1, total: 'chat');
    _add(QuestKind.xp, xp, total: 'xp');
    _today[QuestKind.combo] = math.max(_today[QuestKind.combo] ?? 0, bestRun);
    _settle(before);
  }

  /// A word said aloud and recognised.
  void spoke() {
    _rollDay();
    final before = _levels();
    _add(QuestKind.speak, 1, total: 'speak');
    _settle(before);
  }

  /// Progress made before badges existed, counted in quietly once: no
  /// notices, and never lower than what is already counted.
  void seed({int words = 0, int xp = 0, int streak = 0}) {
    var changed = false;
    for (final (id, n) in [('words', words), ('xp', xp), ('streak', streak)]) {
      if (n > (_totals[id] ?? 0)) {
        _totals[id] = n;
        changed = true;
      }
    }
    if (changed) _save();
  }

  /// The streak now stands at [days]: the badge goes by the best ever.
  void streakIs(int days) {
    if (days <= (_totals['streak'] ?? 0)) return;
    final before = _levels();
    _totals['streak'] = days;
    _announce(before);
    _save();
  }

  void _add(QuestKind kind, int n, {String? total}) {
    if (n <= 0) return;
    _today[kind] = (_today[kind] ?? 0) + n;
    if (total != null) _totals[total] = (_totals[total] ?? 0) + n;
  }

  Map<String, int> _levels() => {
    for (final a in achievements) a.id: levelOf(a),
  };

  /// Pays finished quests, then announces badge tiers reached since
  /// [before].
  void _settle(Map<String, int> before) {
    final today = quests;
    var bonus = 0;
    for (var i = 0; i < today.length; i++) {
      if (done(today[i]) && _paid.add(i)) {
        bonus += questXp;
        _notices.add(GoalNotice('Quest complete', today[i].title));
      }
    }
    if (!_allPaid && today.every(done)) {
      _allPaid = true;
      bonus += allQuestsXp;
      _totals['quests'] = (_totals['quests'] ?? 0) + 1;
      _notices.add(
        const GoalNotice('All quests done!', 'Bonus XP for finishing the day'),
      );
    }
    if (bonus > 0) {
      _totals['xp'] = (_totals['xp'] ?? 0) + bonus;
      onBonusXp?.call(bonus);
    }
    _announce(before);
    _save();
  }

  void _announce(Map<String, int> before) {
    for (final a in achievements) {
      final now = levelOf(a);
      if (now > (before[a.id] ?? 0)) {
        _notices.add(
          GoalNotice('Badge unlocked: ${a.name}', a.count(a.tiers[now - 1])),
        );
      }
    }
  }

  void _save() {
    notifyListeners();
    _prefs?.setString(_key, toCloud());
  }

  /// Everything as one string: as a map, Firestore would mix yesterday's
  /// counts into today's when merging.
  String toCloud() => jsonEncode({
    'day': _day,
    'today': {for (final e in _today.entries) e.key.name: e.value},
    'paid': _paid.toList(),
    'allPaid': _allPaid,
    'totals': _totals,
  });

  /// Adds the account's progress from another phone: the higher count wins,
  /// and a quest paid on either phone stays paid. Quiet, with no notices.
  void mergeCloud(Object? data) {
    if (data is! String) return;
    try {
      _rollDay();
      final j = (jsonDecode(data) as Map).cast<String, dynamic>();
      (j['totals'] as Map? ?? const {}).forEach((k, v) {
        _totals['$k'] = math.max(_totals['$k'] ?? 0, (v as num).toInt());
      });
      if (j['day'] == _day) {
        (j['today'] as Map? ?? const {}).forEach((k, v) {
          final kind = QuestKind.values.asNameMap()[k];
          if (kind == null) return;
          _today[kind] = math.max(_today[kind] ?? 0, (v as num).toInt());
        });
        _paid.addAll(((j['paid'] as List?) ?? const []).cast<int>());
        _allPaid = _allPaid || j['allPaid'] == true;
      }
      _save();
    } catch (_) {
      // Unreadable: this phone's own progress stands.
    }
  }
}
