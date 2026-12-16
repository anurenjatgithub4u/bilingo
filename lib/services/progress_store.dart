import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_service.dart' show AdRewards;

/// XP for answering a reel, right or wrong.
const kXpCorrect = 10;
const kXpTried = 3;

/// Reels a learner can see in a day, across every subject. Content is
/// planned for this pace (100 days of new reels at 30 a day).
const kDailyReelCap = 30;

/// Correct answers needed for each milestone celebration in turn: 5, then
/// 10, then 20, then 30 every time after.
const kMilestoneGoals = [5, 10, 20, 30];

/// What content difficulty 1, 2 and 3 are called on reels and in the picker.
const kDifficultyNames = {1: 'Easy', 2: 'Medium', 3: 'Hard'};

/// Harder content earns more, so picking Easy is never the quick way to XP.
double xpMultiplier(int difficulty) => switch (difficulty) {
  3 => 2.0,
  2 => 1.5,
  _ => 1.0,
};

/// XP for one answer to content of [difficulty] (1–3), bonus included.
int xpFor({required bool correct, int bonus = 0, int difficulty = 1}) =>
    (((correct ? kXpCorrect : kXpTried) + bonus) * xpMultiplier(difficulty))
        .round();

/// XP needed to go from level [level] to the next. Grows, then stops growing,
/// so a regular learner keeps levelling up every few days at any level.
int xpForLevel(int level) => math.min(100 + 15 * (level - 1), 600);

/// The name for a level. Levels themselves never end.
String rankName(int level) => switch (level) {
  < 10 => 'Beginner',
  < 25 => 'Explorer',
  < 50 => 'Achiever',
  < 100 => 'Expert',
  < 200 => 'Master',
  _ => 'Legend',
};

/// What one answer earned.
class Reward {
  const Reward({
    required this.subject,
    required this.xp,
    required this.level,
    required this.leveledUp,
  });

  final String subject;
  final int xp;

  /// The level after this answer.
  final int level;
  final bool leveledUp;
}

/// One subject's level as the screens show it.
class SubjectLevel {
  const SubjectLevel(this.level, this.xpIntoLevel, this.xpNeeded, this.tier);

  final int level;
  final int xpIntoLevel;
  final int xpNeeded;

  /// Content difficulty: 1 beginner, 2 intermediate, 3 advanced.
  final int tier;

  String get rank => rankName(level);
  double get fraction => xpIntoLevel / xpNeeded;
}

class _Subject {
  _Subject({required this.stage});

  int xp = 0;
  int stage;
  int answered = 0;

  /// The difficulty the learner picked (1–3), or null for Auto.
  int? choice;

  /// For accuracy: answers counted, and how many of them were right.
  int judged = 0;
  int correct = 0;
  final recent = <bool>[];

  /// Days in a row with a finished revision or lesson in this subject.
  int streak = 0;

  /// The last day (days since 1970) that counted for [streak].
  int streakDay = -10;

  /// The day the learner switched away from this subject while its streak
  /// was alive; -1 while it is selected. A paused streak waits, unbroken.
  int pausedAt = -1;

  /// A streak of at least [ProgressStore.repairMin] days that broke on
  /// [lostDay] with no freeze to cover it; it can be repaired for a day.
  int lostStreak = 0;
  int lostDay = -10;

  Map<String, Object> toJson() => {
    'streak': streak,
    'lostStreak': lostStreak,
    'lostDay': lostDay,
    'streakDay': streakDay,
    'pausedAt': pausedAt,
    'xp': xp,
    'stage': stage,
    'answered': answered,
    'judged': judged,
    'correct': correct,
    'recent': recent,
    'choice': ?choice,
  };

  factory _Subject.fromJson(Map<String, dynamic> j) =>
      _Subject(stage: (j['stage'] as num?)?.toInt() ?? 1)
        ..xp = (j['xp'] as num?)?.toInt() ?? 0
        ..answered = (j['answered'] as num?)?.toInt() ?? 0
        ..judged = (j['judged'] as num?)?.toInt() ?? 0
        ..correct = (j['correct'] as num?)?.toInt() ?? 0
        ..streak = (j['streak'] as num?)?.toInt() ?? 0
        ..streakDay = (j['streakDay'] as num?)?.toInt() ?? -10
        ..pausedAt = (j['pausedAt'] as num?)?.toInt() ?? -1
        ..lostStreak = (j['lostStreak'] as num?)?.toInt() ?? 0
        ..lostDay = (j['lostDay'] as num?)?.toInt() ?? -10
        ..recent.addAll(((j['recent'] as List?) ?? const []).cast<bool>())
        ..choice = switch ((j['choice'] as num?)?.toInt()) {
          final int c when c >= 1 && c <= 3 => c,
          _ => null,
        };
}

/// Levels and word mastery, kept on the phone and copied to Firestore by
/// CloudSync.
///
/// Two separate numbers per subject: the **level** comes from XP, never goes
/// down and never ends. The hidden **stage** (1–30, ten per tier) picks how
/// hard the content is and follows recent results up and down.
class ProgressStore extends ChangeNotifier {
  ProgressStore._();

  static final ProgressStore instance = ProgressStore._();

  static const _subjectsKey = 'reel_progress';
  static const _masteryKey = 'word_mastery';
  static const _streakKey = 'practice_streak';
  static const _learningKey = 'learning_time';
  static const _learningLogKey = 'learning_log';
  static const _learningSinceKey = 'learning_log_since';
  static const _answeredKey = 'answered_today';
  static const _hardKey = 'hard_today';
  static const _seenTodayKey = 'reels_seen_today';
  static const _milestoneKey = 'milestone';

  /// Credit per step, so a reel left open doesn't count as study.
  static const _maxStepMs = 60000;

  /// A longer gap than this means they stopped; the time isn't counted at all.
  static const _idleMs = 180000;

  /// Days until a word is due again, by mastery box.
  static const _intervals = [1, 3, 7, 30, 90];

  /// Box at which a word counts as known or mastered.
  static const _knownBox = 2;
  static const _masteredBox = 4;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  SharedPreferences? _prefs;
  bool _loaded = false;
  final _subjects = <String, _Subject>{};
  int _practiceStreak = 0;

  /// Today's real learning time, and which day it belongs to.
  int _learningMs = 0;
  int _learningDay = -1;
  DateTime? _lastActive;

  /// Earlier days: day → (learning milliseconds, reels answered), and the
  /// first day that was kept this way.
  final _learningLog = <int, (int, int)>{};
  int _learningSince = 0;
  int _lastPracticeDay = -10;

  /// Reels answered today, any subject, and which day that count is for.
  int _answeredToday = 0;
  int _answeredDay = -1;

  /// Reels shown today, any subject, for the daily cap.
  int _seenToday = 0;
  int _seenDay = -1;

  /// Milestone progress: which goal is next (index into [kMilestoneGoals]),
  /// correct answers and XP since the last celebration.
  int _milestoneStep = 0;
  int _milestoneCorrect = 0;
  int _milestoneXp = 0;

  /// Reels answered today while playing at a picked Hard difficulty.
  int _hardToday = 0;
  int _hardDay = -1;

  /// Word id → (box, day it is next due).
  final _mastery = <String, (int, int)>{};

  /// Tier a subject starts on the first time it is opened.
  int startTier = 1;

  int get _today => clock().difference(DateTime(1970)).inDays;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _subjects.clear();
    _mastery.clear();
    final learning = _prefs!.getStringList(_learningKey);
    _learningDay = int.tryParse(learning?.first ?? '') ?? -1;
    _learningMs = int.tryParse(learning?.last ?? '') ?? 0;
    _lastActive = null;
    _learningLog.clear();
    _learningSince = _prefs!.getInt(_learningSinceKey) ?? -1;
    if (_learningSince < 0) {
      _learningSince = _today;
      await _prefs!.setInt(_learningSinceKey, _learningSince);
    }
    final hard = _prefs!.getStringList(_hardKey);
    _hardDay = int.tryParse(hard?.first ?? '') ?? -1;
    _hardToday = int.tryParse(hard?.last ?? '') ?? 0;
    final seen = _prefs!.getStringList(_seenTodayKey);
    _seenDay = int.tryParse(seen?.first ?? '') ?? -1;
    _seenToday = int.tryParse(seen?.last ?? '') ?? 0;
    final milestone = _prefs!.getStringList(_milestoneKey);
    _milestoneStep = int.tryParse(milestone?.elementAtOrNull(0) ?? '') ?? 0;
    _milestoneCorrect = int.tryParse(milestone?.elementAtOrNull(1) ?? '') ?? 0;
    _milestoneXp = int.tryParse(milestone?.elementAtOrNull(2) ?? '') ?? 0;
    final answered = _prefs!.getStringList(_answeredKey);
    _answeredDay = int.tryParse(answered?.first ?? '') ?? -1;
    _answeredToday = int.tryParse(answered?.last ?? '') ?? 0;
    _streakSubject = _prefs!.getString(_streakSubjectKey);
    _freezes = (_prefs!.getInt(_freezesKey) ?? 0).clamp(0, maxFreezes);
    _freezesAt = _prefs!.getInt(_freezesAtKey) ?? 0;
    _learnHours = [
      for (final h in _prefs!.getStringList(_learnHoursKey) ?? const <String>[])
        ?int.tryParse(h),
    ];
    final streak = _prefs!.getStringList(_streakKey);
    _practiceStreak = int.tryParse(streak?.first ?? '') ?? 0;
    _lastPracticeDay = int.tryParse(streak?.last ?? '') ?? -10;
    try {
      final raw = _prefs!.getString(_subjectsKey);
      if (raw != null) {
        (jsonDecode(raw) as Map).cast<String, dynamic>().forEach((k, v) {
          _subjects[k] = _Subject.fromJson((v as Map).cast<String, dynamic>());
        });
      }
      final log = _prefs!.getString(_learningLogKey);
      if (log != null) {
        (jsonDecode(log) as Map).cast<String, dynamic>().forEach((k, v) {
          final pair = (v as List).cast<num>();
          _learningLog[int.parse(k)] = (pair[0].toInt(), pair[1].toInt());
        });
      }
      final words = _prefs!.getString(_masteryKey);
      if (words != null) {
        (jsonDecode(words) as Map).cast<String, dynamic>().forEach((k, v) {
          final pair = (v as List).cast<num>();
          _mastery[k] = (pair[0].toInt(), pair[1].toInt());
        });
      }
    } catch (_) {
      // Unreadable: start afresh rather than block the app.
    }
    _loaded = true;
    applyStreakFreezes();
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (!_loaded) await load();
  }

  _Subject _subject(String code) => _subjects.putIfAbsent(
    code,
    () => _Subject(stage: (startTier - 1) * 10 + 1),
  );

  /// XP earned in every subject together.
  int get totalXp => _subjects.values.fold(0, (sum, s) => sum + s.xp);

  /// Subjects with at least one answer.
  List<String> get startedSubjects => [
    for (final e in _subjects.entries)
      if (e.value.answered > 0) e.key,
  ];

  SubjectLevel levelOf(String code) {
    final s = _subject(code);
    var level = 1;
    var left = s.xp;
    while (left >= xpForLevel(level)) {
      left -= xpForLevel(level);
      level++;
    }
    return SubjectLevel(level, left, xpForLevel(level), tierOf(code));
  }

  /// The difficulty Auto would pick for [code] from recent results.
  int tierOf(String code) => (_subject(code).stage - 1) ~/ 10 + 1;

  /// The difficulty the learner picked for [code], or null for Auto.
  int? chosenTier(String code) => _subjects[code]?.choice;

  /// The difficulty a feed for [code] is built at: the learner's pick, else
  /// Auto's.
  int feedTier(String code) => chosenTier(code) ?? tierOf(code);

  /// Picks the difficulty for [code]: 1–3, or null to follow results again.
  Future<void> setDifficulty(String code, int? tier) async {
    final s = _subject(code);
    final value = tier != null && tier >= 1 && tier <= 3 ? tier : null;
    if (s.choice == value) return;
    s.choice = value;
    // Answers given at a picked difficulty don't move Auto's stage.
    s.recent.clear();
    await _save();
  }

  /// Reels shown today in any subject, for [kDailyReelCap].
  int get reelsSeenToday => _seenDay == _today ? _seenToday : 0;

  /// Today's reels are used up; more come tomorrow.
  bool get dailyCapReached =>
      reelsSeenToday >= kDailyReelCap + AdRewards.instance.extraReels;

  /// Counts one reel shown (answered or skipped) towards today's cap.
  void markReelSeen() {
    _seenToday = reelsSeenToday + 1;
    _seenDay = _today;
    _prefs?.setStringList(_seenTodayKey, ['$_seenDay', '$_seenToday']);
    notifyListeners();
  }

  /// Correct answers the next milestone needs.
  int get milestoneGoal =>
      kMilestoneGoals[_milestoneStep.clamp(0, kMilestoneGoals.length - 1)];

  /// The goal after the next one.
  int get nextMilestoneGoal =>
      kMilestoneGoals[(_milestoneStep + 1).clamp(
        0,
        kMilestoneGoals.length - 1,
      )];

  /// Correct answers and XP since the last milestone.
  int get milestoneCorrect => _milestoneCorrect;
  int get milestoneXp => _milestoneXp;

  /// Enough correct answers for the milestone celebration.
  bool get milestoneReady => _milestoneCorrect >= milestoneGoal;

  /// The celebration was shown: on to the next, bigger goal.
  void completeMilestone() {
    if (_milestoneStep < kMilestoneGoals.length - 1) _milestoneStep++;
    _milestoneCorrect = 0;
    _milestoneXp = 0;
    _saveMilestone();
  }

  void _saveMilestone() => _prefs?.setStringList(_milestoneKey, [
    '$_milestoneStep',
    '$_milestoneCorrect',
    '$_milestoneXp',
  ]);

  /// Reels answered today in any subject, for the daily goal.
  int get answeredToday => _answeredDay == _today ? _answeredToday : 0;

  /// Reels answered today with Hard picked, any subject (free: a few a day).
  int get hardAnsweredToday => _hardDay == _today ? _hardToday : 0;

  /// Milliseconds of active learning today.
  int get learningTodayMs => _learningDay == _today ? _learningMs : 0;

  /// First day learning was kept by day.
  int get learningSince => _learningSince;

  /// Day → (learning milliseconds, reels answered), today included.
  Map<int, (int, int)> get learningByDay {
    final log = {..._learningLog};
    if (_learningMs > 0) {
      log[_learningDay] = (_learningMs, log[_learningDay]?.$2 ?? 0);
    }
    if (_answeredToday > 0) {
      log[_answeredDay] = (log[_answeredDay]?.$1 ?? 0, _answeredToday);
    }
    return log;
  }

  /// Keeps the day in hand before the first activity of a new one.
  void _keepPastLearning() {
    final today = _today;
    final stale =
        (_learningMs > 0 && _learningDay != today) ||
        (_answeredToday > 0 && _answeredDay != today);
    if (!stale) return;
    final log = learningByDay
      ..removeWhere((day, _) => day >= today || day <= today - 400);
    _learningLog
      ..clear()
      ..addAll(log);
    _prefs?.setString(
      _learningLogKey,
      jsonEncode({
        for (final e in log.entries) '${e.key}': [e.value.$1, e.value.$2],
      }),
    );
  }

  /// Marks a moment of real activity: a swipe, an answer. The time since the
  /// last one counts as learning, up to a limit.
  void touchLearning() {
    final now = clock();
    final last = _lastActive;
    _lastActive = now;
    if (last == null) return;
    final gap = now.difference(last).inMilliseconds;
    if (gap <= 0 || gap > _idleMs) return;
    addLearning(math.min(gap, _maxStepMs));
  }

  /// Adds measured learning, such as a timed lesson or reading.
  void addLearning(int ms) {
    _keepPastLearning();
    final today = _today;
    if (_learningDay != today) {
      _learningDay = today;
      _learningMs = 0;
    }
    _learningMs += ms;
    _prefs?.setStringList(_learningKey, ['$_learningDay', '$_learningMs']);
  }

  /// Questions answered correctly in this subject.
  int correctIn(String code) => _subject(code).correct;

  /// Whole percent right in this subject, or null before any answer.
  int? accuracyIn(String code) {
    final s = _subject(code);
    return s.judged == 0 ? null : (s.correct * 100 / s.judged).round();
  }

  // ── The streak ────────────────────────────────────────────────────────
  //
  // Each language or exam has its own streak, and only the selected one
  // runs. A day counts when the learner finishes a revision, a lesson or a
  // mistakes round in it: seeing words on unlock, or swiping reels, doesn't.
  // Switching away pauses a live streak; switching back carries it on.

  static const _streakSubjectKey = 'streak_subject';
  String? _streakSubject;

  /// Called after a streak changes, to tell the phone's reminders.
  static void Function(String code)? onStreakChanged;

  /// Called with every XP gain, for this week's league total.
  static void Function(int xp)? onXp;

  bool _alive(_Subject s, int day) => day - s.streakDay <= 1;

  /// Makes [code] the subject whose streak runs; the one before pauses.
  /// [legacy] is an older streak (days, last day) to carry over on the
  /// first run after the update, when it is longer than the reels one.
  void selectStreak(String code, {(int, int)? legacy}) {
    if (_streakSubject == code) return;
    final today = _today;
    final before = _streakSubject;
    if (before == null) {
      // First run after the update: the old any-subject streak carries over
      // to the selected subject, so nobody loses theirs.
      final s = _subject(code);
      var (days, day) = (practiceStreak, _lastPracticeDay);
      if (legacy != null && legacy.$1 > days && _today - legacy.$2 <= 1) {
        (days, day) = legacy;
      }
      if (s.streakDay < 0 && days > 0) {
        s
          ..streak = days
          ..streakDay = day;
      }
    } else {
      final old = _subject(before);
      if (old.pausedAt < 0 && _alive(old, today) && old.streak > 0) {
        old.pausedAt = today;
      }
    }
    final s = _subject(code);
    if (s.pausedAt >= 0) {
      // Alive when paused: it picks up as if no day was missed.
      if (s.pausedAt - s.streakDay <= 1) {
        s.streakDay = math.max(s.streakDay, today - 1);
      }
      s.pausedAt = -1;
    }
    _streakSubject = code;
    _prefs?.setString(_streakSubjectKey, code);
    _save();
    onStreakChanged?.call(code);
    applyStreakFreezes(code);
  }

  /// [code]'s streak: days in a row, counting today or yesterday. A paused
  /// streak shows what it was when paused.
  int streakOf(String code) {
    final s = _subjects[code];
    if (s == null) return 0;
    if (s.pausedAt >= 0) return s.pausedAt - s.streakDay <= 1 ? s.streak : 0;
    return _alive(s, _today) ? s.streak : 0;
  }

  /// Whether today already counts for [code]'s streak.
  bool streakDoneToday(String code) => _subjects[code]?.streakDay == _today;

  /// The last day that counted for [code], as a date.
  DateTime? streakDate(String code) {
    final day = _subjects[code]?.streakDay ?? -10;
    return day < 0 ? null : DateTime(1970, 1, 1 + day);
  }

  /// A finished revision, lesson or mistakes round in [code]: today counts.
  /// True when this grew the streak (the day's first).
  bool countStreakDay(String code) {
    selectStreak(code);
    final s = _subject(code);
    final today = _today;
    if (s.streakDay == today) return false;
    s.streak = today - s.streakDay == 1 ? s.streak + 1 : 1;
    s.streakDay = today;
    // The day's first learning: when reminders should come.
    _learnHours = [..._learnHours, clock().hour];
    if (_learnHours.length > 14) {
      _learnHours = _learnHours.sublist(_learnHours.length - 14);
    }
    _prefs?.setStringList(_learnHoursKey, [for (final h in _learnHours) '$h']);
    // Every week in a row earns a freeze, up to what can be held.
    if (s.streak % freezeEvery == 0 && _freezes < maxFreezes) {
      _freezes++;
      _saveFreezes();
      _notice =
          '${s.streak} days in a row! You earned a streak freeze: it covers '
          'a day you miss.';
    }
    _save();
    onStreakChanged?.call(code);
    return true;
  }

  // ── Streak freezes and repair ───────────────────────────────────────────

  static const _freezesKey = 'streak_freezes';
  static const _freezesAtKey = 'streak_freezes_at';

  /// When the number of freezes last changed, so the newest count wins
  /// between phones.
  int _freezesAt = 0;

  void _saveFreezes() {
    _freezesAt = clock().millisecondsSinceEpoch;
    _prefs?.setInt(_freezesKey, _freezes);
    _prefs?.setInt(_freezesAtKey, _freezesAt);
  }

  static const _learnHoursKey = 'learn_hours';

  /// The hour of each recent day's first lesson or revision, newest last.
  List<int> _learnHours = [];

  /// The hour this learner usually learns at (the median of the last two
  /// weeks of first lessons); null until there are three days to go by.
  int? get usualLearnHour {
    if (_learnHours.length < 3) return null;
    final sorted = List.of(_learnHours)..sort();
    return sorted[sorted.length ~/ 2];
  }

  /// Freezes a learner can hold at once.
  static const maxFreezes = 2;

  /// Every this many days in a row earns a freeze.
  static const freezeEvery = 7;

  /// A broken streak at least this long can be repaired the next day.
  static const repairMin = 3;

  int _freezes = 0;

  /// Streak freezes held: each covers one missed day, used automatically.
  int get freezes => _freezes;

  String? _notice;

  /// Something to tell the learner once, such as a freeze used or earned.
  String? takeStreakNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  /// One more freeze (a rewarded ad, a reward); false when already full.
  bool addFreeze() {
    if (_freezes >= maxFreezes) return false;
    _freezes++;
    _saveFreezes();
    notifyListeners();
    return true;
  }

  /// Covers the days the selected streak missed with freezes, one a day.
  /// Without enough, the streak breaks; a long one stays repairable.
  void applyStreakFreezes([String? code]) {
    final c = code ?? _streakSubject;
    if (c == null) return;
    final s = _subjects[c];
    if (s == null || s.pausedAt >= 0 || s.streak <= 0) return;
    final today = _today;
    final missed = today - s.streakDay - 1;
    if (missed <= 0) return;
    if (missed <= _freezes) {
      _freezes -= missed;
      _saveFreezes();
      s.streakDay = today - 1;
      _notice = missed == 1
          ? 'A streak freeze kept your ${s.streak}-day streak alive.'
          : '$missed streak freezes kept your ${s.streak}-day streak alive.';
    } else {
      if (s.streak >= repairMin) {
        s
          ..lostStreak = s.streak
          ..lostDay = today;
      }
      s.streak = 0;
    }
    _save();
    onStreakChanged?.call(c);
  }

  /// The streak that just broke, while it can still be repaired; 0 if none.
  int repairableStreak([String? code]) {
    final s = _subjects[code ?? _streakSubject ?? ''];
    if (s == null || s.lostStreak < repairMin) return 0;
    return _today - s.lostDay <= 1 ? s.lostStreak : 0;
  }

  /// Brings the broken streak back, as if no day had been missed.
  void repairStreak([String? code]) {
    final c = code ?? _streakSubject;
    if (c == null) return;
    final lost = repairableStreak(c);
    if (lost == 0) return;
    final s = _subject(c);
    final today = _today;
    if (s.streakDay == today) {
      // Already learned today since it broke: that day counts on top.
      s.streak = lost + 1;
    } else {
      s
        ..streak = lost
        ..streakDay = today - 1;
    }
    s.lostStreak = 0;
    _save();
    onStreakChanged?.call(c);
  }

  /// Days in a row with at least one reel answered, counting today or
  /// yesterday; any subject counts. Kept only to carry old streaks over.
  int get practiceStreak =>
      _today - _lastPracticeDay <= 1 ? _practiceStreak : 0;

  void _touchStreak() {
    final today = _today;
    if (_lastPracticeDay == today) return;
    _practiceStreak = today - _lastPracticeDay == 1 ? _practiceStreak + 1 : 1;
    _lastPracticeDay = today;
  }

  /// XP earned outside the reels (a finished path lesson, a day's chest),
  /// added to [code]'s level. Counts as practice for the streak.
  void addBonusXp(String code, int xp) {
    if (xp <= 0) return;
    _subject(code).xp += xp;
    onXp?.call(xp);
    _touchStreak();
    _save();
  }

  /// Records one answered reel of [difficulty] (1–3), which sets the XP.
  /// [wordId] also moves that word's mastery.
  Reward record(
    String code, {
    required bool correct,
    int bonus = 0,
    String? wordId,
    int difficulty = 1,
  }) {
    final s = _subject(code);
    final before = levelOf(code).level;
    final xp = xpFor(correct: correct, bonus: bonus, difficulty: difficulty);
    if (xp > 0) onXp?.call(xp);
    s
      ..xp += xp
      ..answered += 1
      ..judged += 1
      ..correct += correct ? 1 : 0;
    _touchStreak();
    // Towards the next milestone: right answers count, all answers add XP.
    if (correct) _milestoneCorrect++;
    _milestoneXp += xp;
    _saveMilestone();
    _keepPastLearning();
    _answeredToday = answeredToday + 1;
    _answeredDay = _today;
    if (s.choice == 3) {
      _hardToday = hardAnsweredToday + 1;
      _hardDay = _today;
    }
    // Auto follows results; a picked difficulty stays where it was put.
    if (s.choice == null) {
      s.recent.add(correct);
      _adapt(s);
    }
    if (wordId != null) _reviewWord(wordId, correct);
    final after = levelOf(code).level;
    _save();
    return Reward(
      subject: code,
      xp: xp,
      level: after,
      leveledUp: after > before,
    );
  }

  /// Early answers decide quickly, standing in for a placement test; after
  /// that each group of 20 can move the stage one step.
  void _adapt(_Subject s) {
    final early = s.answered <= 30;
    final window = early ? 10 : 20;
    if (s.recent.length < window) return;
    final rate = s.recent.where((r) => r).length / s.recent.length;
    final step = rate >= 0.85
        ? (early ? 5 : 1)
        : rate < 0.55
        ? -1
        : 0;
    s
      ..stage = (s.stage + step).clamp(1, 30)
      ..recent.clear();
  }

  void _reviewWord(String id, bool correct) {
    final today = _today;
    final (box, due) = _mastery[id] ?? (0, today);
    if (!correct) {
      // Falls back and returns tomorrow.
      _mastery[id] = (math.max(0, box - 2), today + 1);
    } else if (due <= today) {
      // Right answers only count when due, so repeats in a day don't farm it.
      final next = math.min(box + 1, _intervals.length);
      _mastery[id] = (next, today + _intervals[next - 1]);
    }
  }

  /// Word ids in [lang] that are due for review, most overdue first.
  List<String> dueWords(String lang) {
    final today = _today;
    final due = [
      for (final e in _mastery.entries)
        if (e.key.startsWith('$lang|') && e.value.$2 <= today) e,
    ]..sort((a, b) => a.value.$2.compareTo(b.value.$2));
    return [for (final e in due) e.key];
  }

  /// Whether the reels show the learner knows word [id] ("lang|word").
  bool isKnown(String id) => (_mastery[id]?.$1 ?? 0) >= _knownBox;

  int masteredCount(String lang) => _countAtLeast(lang, _masteredBox);
  int knownCount(String lang) => _countAtLeast(lang, _knownBox);

  int _countAtLeast(String lang, int box) => _mastery.entries
      .where((e) => e.key.startsWith('$lang|') && e.value.$1 >= box)
      .length;

  /// Bonus XP that no answer earned, such as for paying Scroll Patrol bail.
  Reward addXp(String code, int xp) {
    final s = _subject(code);
    final before = levelOf(code).level;
    s.xp += xp;
    if (xp > 0) onXp?.call(xp);
    final after = levelOf(code).level;
    _save();
    return Reward(
      subject: code,
      xp: xp,
      level: after,
      leveledUp: after > before,
    );
  }

  Future<void> _save() async {
    notifyListeners();
    await _prefs?.setStringList(_hardKey, ['$_hardDay', '$_hardToday']);
    await _prefs?.setStringList(_answeredKey, [
      '$_answeredDay',
      '$_answeredToday',
    ]);
    await _prefs?.setStringList(_streakKey, [
      '$_practiceStreak',
      '$_lastPracticeDay',
    ]);
    await _prefs?.setString(
      _subjectsKey,
      jsonEncode(_subjects.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await _prefs?.setString(
      _masteryKey,
      jsonEncode(_mastery.map((k, v) => MapEntry(k, [v.$1, v.$2]))),
    );
  }

  Map<String, Object?> toCloud() => {
    'subjects': _subjects.map((k, v) => MapEntry(k, v.toJson())),
    'freezes': _freezes,
    'freezesAt': _freezesAt,
    // Firestore keys can't contain every word safely, so a list of triples.
    'mastery': [
      for (final e in _mastery.entries)
        {'id': e.key, 'box': e.value.$1, 'due': e.value.$2},
    ],
  };

  /// Keeps the higher XP and mastery of the phone and the cloud.
  Future<void> mergeCloud(Map<String, dynamic>? data) async {
    if (data == null) return;
    final subjects = (data['subjects'] as Map?)?.cast<String, dynamic>();
    subjects?.forEach((k, v) {
      final cloud = _Subject.fromJson((v as Map).cast<String, dynamic>());
      final mine = _subjects[k];
      if (mine == null || cloud.xp > mine.xp) _subjects[k] = cloud;
    });
    for (final m in (data['mastery'] as List?) ?? const []) {
      final e = (m as Map).cast<String, dynamic>();
      final id = e['id'] as String;
      final box = (e['box'] as num).toInt();
      if ((_mastery[id]?.$1 ?? -1) < box) {
        _mastery[id] = (box, (e['due'] as num).toInt());
      }
    }
    final freezesAt = (data['freezesAt'] as num?)?.toInt() ?? 0;
    if (freezesAt > _freezesAt) {
      _freezes = ((data['freezes'] as num?)?.toInt() ?? 0).clamp(0, maxFreezes);
      _freezesAt = freezesAt;
      await _prefs?.setInt(_freezesKey, _freezes);
      await _prefs?.setInt(_freezesAtKey, _freezesAt);
    }
    await _save();
    // A streak from another phone may have missed days to cover.
    applyStreakFreezes();
  }
}
