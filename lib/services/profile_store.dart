import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/topics.dart';

/// Skill levels a learner can pick; words in words.json carry the same numbers.
const kLevelNames = {1: 'Beginner', 2: 'Intermediate', 3: 'Advanced'};

/// The app's character: the Scroll Patrol officer or the original ghost.
enum MascotStyle { police, ghost }

/// Life Clock's starting lifespan: about the average in India, where most
/// learners are. Learners can change it in Profile.
const kDefaultLifeExpectancy = 72;
const kMinLifeExpectancy = 40;
const kMaxLifeExpectancy = 110;
const kMinAge = 8;
const kMaxAge = 100;

/// Daily word goals offered in onboarding and Profile.
const kDailyGoals = [10, 20, 50];

/// Locally stored learner profile, filled in during onboarding.
class ProfileStore extends ChangeNotifier {
  ProfileStore._();

  static final ProfileStore instance = ProfileStore._();

  late SharedPreferences _prefs;
  bool _pscMalayalam = true;

  String _name = '';
  Set<String> _topics = {};
  bool _onboarded = false;
  bool _darkTheme = false;
  bool _soundEffects = true;
  MascotStyle _mascot = MascotStyle.police;
  bool _flowMaths = false;
  String? _flowCode;
  int? _scrollHours;
  int? _age;
  int _lifeExpectancy = kDefaultLifeExpectancy;
  bool _lifeSeen = false;
  bool _lifeView = true;
  Map<String, Object?> _setup = const {};
  int _answered = 0;
  int _correct = 0;

  String _language = 'en';
  int _level = 1;

  /// Placement test results by language: the level to start at, or 0 when
  /// the learner chose to start from the beginning.
  Map<String, int> _placement = {};
  int _dailyGoal = 10;
  Set<String> _learned = {};
  Set<String> _checkpoints = {};

  /// Units whose phrase lesson is done, as "lang:unit".
  Set<String> _phrasesDone = {};
  int _learnedToday = 0;
  int _todayKey = 0;
  int _streak = 0;
  int _lastLearnDay = 0;

  String get name => _name;
  Set<String> get topics => _topics;
  bool get onboarded => _onboarded;

  /// Light is the default; the user's explicit choice is remembered.
  bool get darkTheme => _darkTheme;

  /// Sounds for right and wrong answers in lessons.
  bool get soundEffects => _soundEffects;

  /// Which character shows across the app.
  MascotStyle get mascot => _mascot;

  String get firstName => _name.trim().split(' ').first;

  /// The one language the learning path follows.
  String get language => _language;

  /// The learner's own guess at daily scrolling, 1–8 hours, from onboarding.
  /// Not measured usage.
  int? get scrollHoursEstimate => _scrollHours;

  /// For Life Clock; null until asked. Kept on the phone only.
  int? get age => _age;

  /// The lifespan Life Clock counts to; the learner can change it.
  int get lifeExpectancy => _lifeExpectancy;

  /// Whether Life Clock has been shown once (it opens first, the first time).
  bool get lifeSeen => _lifeSeen;

  /// Whether Your Time shows Life rather than Today: Life the first time,
  /// then whichever the learner picked last.
  bool get lifeView => _lifeView;

  /// What was switched on in onboarding's setup step (see [saveSetup]).
  Map<String, Object?> get onboardingSetup => _setup;

  /// WordFlow shows maths questions instead of [language] words.
  bool get flowMaths => _flowMaths;

  /// WordFlow and the path show this exam ('psc', 'ssc', ...) instead of
  /// [language] words.
  String? get flowCode => _flowCode;

  /// Exams the learner picked, in [kExams] order.
  List<String> get exams => [
    for (final e in kExams)
      if (_topics.contains(e.code)) e.code,
  ];

  /// Whether the learner is in language mode. A learner learns languages or
  /// exams, never both: picking one clears the other.
  bool get learnsLanguage => _topics.any(kWordLanguageCodes.contains);

  /// Kerala PSC questions in Malayalam (true) or English.
  bool get pscMalayalam => _pscMalayalam;

  Future<void> setPscMalayalam(bool value) async {
    _pscMalayalam = value;
    await _prefs.setBool('psc_malayalam', value);
    notifyListeners();
  }

  /// Starting skill level, 1–3 (see [kLevelNames]).
  int get level => _level;

  /// The level [lang]'s path starts at: a placement result, else [level].
  int levelFor(String lang) {
    final placed = _placement[lang] ?? 0;
    return placed > 0 ? placed : _level;
  }

  /// Whether the placement test was taken or turned down for [lang].
  bool placementDecided(String lang) => _placement.containsKey(lang);

  /// [level] from the placement test, or 0 for "start from the beginning".
  Future<void> setPlacement(String lang, int level) async {
    _placement = {..._placement, lang: level.clamp(0, 3)};
    await _prefs.setString('placement', jsonEncode(_placement));
    notifyListeners();
  }

  String get levelName => kLevelNames[_level]!;

  /// Words to learn per day.
  int get dailyGoal => _dailyGoal;

  /// Words finished in a lesson today (resets at midnight).
  int get learnedToday =>
      _todayKey == _dayKey(DateTime.now()) ? _learnedToday : 0;

  /// Consecutive days with at least one word learned, counting today or yesterday.
  int get streak {
    final today = _dayKey(DateTime.now());
    final yesterday = _dayKey(DateTime.now().subtract(const Duration(days: 1)));
    return _lastLearnDay == today || _lastLearnDay == yesterday ? _streak : 0;
  }

  /// Whether a lesson today counted for the old lesson streak.
  bool get learnedTodayForStreak => _lastLearnDay == _dayKey(DateTime.now());

  bool isLearned(String wordKey) => _learned.contains(wordKey);

  /// Words learned through the path, every language.
  int get learnedCount => _learned.length;

  /// Words learned in [lang] through the path.
  int learnedIn(String lang) =>
      _learned.where((k) => k.startsWith('$lang|')).length;

  bool checkpointPassed(String lang, int level) =>
      _checkpoints.contains('$lang:$level');

  /// Quiz accuracy as a whole percent, or null until a question has been answered.
  int? get accuracy =>
      _answered == 0 ? null : (_correct * 100 / _answered).round();

  static int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _name = _prefs.getString('name') ?? '';
    // Languages and exams; retired maths and coding picks are dropped.
    _topics = (_prefs.getStringList('topics') ?? const [])
        .where((t) => kWordLanguageCodes.contains(t) || kExamCodes.contains(t))
        .toSet();
    _onboarded = _prefs.getBool('onboarded') ?? false;
    _darkTheme = _prefs.getBool('dark_theme') ?? false;
    _soundEffects = _prefs.getBool('sound_effects') ?? true;
    _mascot =
        MascotStyle.values.asNameMap()[_prefs.getString('mascot')] ??
        MascotStyle.police;
    // A feed left on retired maths or coding goes back to the language;
    // exams stay.
    _flowMaths = false;
    _flowCode = _prefs.getString('flow_code');
    if (_prefs.getBool('flow_maths') ?? false) {
      await _prefs.setBool('flow_maths', false);
    }
    if (_flowCode != null && !kExamCodes.contains(_flowCode)) {
      _flowCode = null;
      await _prefs.remove('flow_code');
    }
    _pscMalayalam = _prefs.getBool('psc_malayalam') ?? true;
    _scrollHours = _prefs.getInt('scroll_hours_estimate');
    _age = _prefs.getInt('life_age');
    _lifeExpectancy =
        _prefs.getInt('life_expectancy') ?? kDefaultLifeExpectancy;
    _lifeSeen = _prefs.getBool('life_seen') ?? false;
    _lifeView = _prefs.getBool('life_view') ?? true;
    try {
      final raw = _prefs.getString('onboarding_setup');
      _setup = raw == null
          ? const {}
          : (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      _setup = const {};
    }
    _answered = _prefs.getInt('answered') ?? 0;
    _correct = _prefs.getInt('correct') ?? 0;
    // Profiles from before single-language onboarding fall back to their first topic.
    _language =
        _prefs.getString('language') ??
        (_topics.isEmpty || _topics.contains('en') ? 'en' : _topics.first);
    // Hindi was removed; its learners move to English.
    if (!kWordLanguageCodes.contains(_language)) {
      _language = 'en';
      _topics = {
        ..._topics.where(kExamCodes.contains),
        if (_topics.any(kWordLanguageCodes.contains) || _topics.isEmpty) 'en',
      };
    }
    // Learners now pick languages or exams, not both. Older profiles with
    // both keep their language (what unlock already shows) and drop exams.
    if (_topics.any(kWordLanguageCodes.contains) &&
        _topics.any(kExamCodes.contains)) {
      _topics = _topics.where(kWordLanguageCodes.contains).toSet();
      await _prefs.setStringList('topics', _topics.toList());
      if (_flowCode != null) {
        _flowCode = null;
        await _prefs.remove('flow_code');
      }
    }
    _level = _prefs.getInt('level') ?? 1;
    try {
      _placement = (jsonDecode(_prefs.getString('placement') ?? '{}') as Map)
          .map((k, v) => MapEntry('$k', (v as num).toInt()));
    } catch (_) {
      _placement = {};
    }
    _dailyGoal = _prefs.getInt('daily_goal') ?? 10;
    _learned = (_prefs.getStringList('learned_words') ?? const []).toSet();
    _checkpoints = (_prefs.getStringList('checkpoints') ?? const []).toSet();
    _phrasesDone = (_prefs.getStringList('phrases_done') ?? const []).toSet();
    _learnedToday = _prefs.getInt('learned_today') ?? 0;
    _todayKey = _prefs.getInt('learned_today_key') ?? 0;
    _streak = _prefs.getInt('learn_streak') ?? 0;
    _lastLearnDay = _prefs.getInt('last_learn_day') ?? 0;
  }

  Future<void> setName(String value) async {
    _name = value.trim();
    await _prefs.setString('name', _name);
    notifyListeners();
  }

  Future<void> setTopics(Set<String> value) async {
    _topics = Set.of(value);
    await _prefs.setStringList('topics', _topics.toList());
    notifyListeners();
  }

  /// Picks the path language and switches to language mode: any exams are
  /// dropped, since a learner follows languages or exams, not both.
  Future<void> setLanguage(String code) async {
    _language = code;
    await _prefs.setString('language', code);
    await setTopics({code});
  }

  Future<void> setScrollHoursEstimate(int hours) async {
    _scrollHours = hours.clamp(1, 8);
    await _prefs.setInt('scroll_hours_estimate', _scrollHours!);
    notifyListeners();
  }

  Future<void> setAge(int value) async {
    _age = value.clamp(kMinAge, kMaxAge);
    await _prefs.setInt('life_age', _age!);
    notifyListeners();
  }

  Future<void> setLifeExpectancy(int value) async {
    _lifeExpectancy = value.clamp(kMinLifeExpectancy, kMaxLifeExpectancy);
    await _prefs.setInt('life_expectancy', _lifeExpectancy);
    notifyListeners();
  }

  Future<void> setLifeView(bool value) async {
    _lifeView = value;
    await _prefs.setBool('life_view', value);
  }

  Future<void> markLifeSeen() async {
    if (_lifeSeen) return;
    _lifeSeen = true;
    await _prefs.setBool('life_seen', true);
  }

  /// Records onboarding's setup choices and the permission states at the end.
  Future<void> saveSetup(Map<String, Object?> setup) async {
    _setup = Map.unmodifiable(setup);
    await _prefs.setString('onboarding_setup', jsonEncode(setup));
    notifyListeners();
  }

  Future<void> setFlowMaths(bool value) async {
    _flowMaths = value;
    _flowCode = null;
    await _prefs.setBool('flow_maths', value);
    await _prefs.remove('flow_code');
    notifyListeners();
  }

  /// The WordFlow filter chip chosen for [feed], remembered per subject.
  String flowFilter(String feed) =>
      _prefs.getString('flow_filter_$feed') ?? 'all';

  Future<void> setFlowFilter(String feed, String filter) async {
    await _prefs.setString('flow_filter_$feed', filter);
    notifyListeners();
  }

  Future<void> setFlowCode(String code) async {
    _flowMaths = false;
    _flowCode = code;
    await _prefs.setBool('flow_maths', false);
    await _prefs.setString('flow_code', code);
    // An exam switches to exam mode: languages are dropped from the topics
    // ([language] stays as the fallback for word screens).
    if (kExamCodes.contains(code) &&
        (!_topics.contains(code) || learnsLanguage)) {
      await setTopics({..._topics.where(kExamCodes.contains), code});
      return;
    }
    notifyListeners();
  }

  Future<void> setLevel(int value) async {
    _level = value.clamp(1, 3);
    await _prefs.setInt('level', _level);
    notifyListeners();
  }

  Future<void> setDailyGoal(int value) async {
    _dailyGoal = value;
    await _prefs.setInt('daily_goal', value);
    notifyListeners();
  }

  Future<void> setSoundEffects(bool value) async {
    _soundEffects = value;
    await _prefs.setBool('sound_effects', value);
    notifyListeners();
  }

  Future<void> setDarkTheme(bool value) async {
    _darkTheme = value;
    await _prefs.setBool('dark_theme', value);
    notifyListeners();
  }

  Future<void> setMascot(MascotStyle value) async {
    _mascot = value;
    await _prefs.setString('mascot', value.name);
    notifyListeners();
  }

  /// For the quiz feature: records one answered question.
  Future<void> recordAnswer({required bool correct}) async {
    _answered++;
    if (correct) _correct++;
    await _prefs.setInt('answered', _answered);
    await _prefs.setInt('correct', _correct);
    notifyListeners();
  }

  /// Marks the words of a finished lesson learned and moves today's count and the streak.
  Future<void> markLearned(Iterable<String> wordKeys) async {
    final fresh = wordKeys.where((k) => !_learned.contains(k)).toList();
    if (fresh.isEmpty) return;
    _learned.addAll(fresh);

    final now = DateTime.now();
    final today = _dayKey(now);
    _learnedToday = learnedToday + fresh.length;
    _todayKey = today;
    if (_lastLearnDay != today) {
      final yesterday = _dayKey(now.subtract(const Duration(days: 1)));
      _streak = _lastLearnDay == yesterday ? _streak + 1 : 1;
      _lastLearnDay = today;
    }

    await _prefs.setStringList('learned_words', _learned.toList());
    await _prefs.setInt('learned_today', _learnedToday);
    await _prefs.setInt('learned_today_key', _todayKey);
    await _prefs.setInt('learn_streak', _streak);
    await _prefs.setInt('last_learn_day', _lastLearnDay);
    notifyListeners();
  }

  /// Whether the reward chest at the end of path day [day] in [lang] was opened.
  /// Stored with the checkpoints, so it syncs the same way.
  bool chestClaimed(String lang, int day) =>
      _checkpoints.contains('$lang:chest$day');

  Future<void> claimChest(String lang, int day) async {
    _checkpoints.add('$lang:chest$day');
    await _prefs.setStringList('checkpoints', _checkpoints.toList());
    notifyListeners();
  }

  /// Whether unit [unit] of [lang] has had its phrases practised.
  bool phrasesDone(String lang, int unit) =>
      _phrasesDone.contains('$lang:$unit');

  Future<void> markPhrasesDone(String lang, int unit) async {
    _phrasesDone.add('$lang:$unit');
    await _prefs.setStringList('phrases_done', _phrasesDone.toList());
    notifyListeners();
  }

  Future<void> passCheckpoint(String lang, int level) async {
    _checkpoints.add('$lang:$level');
    await _prefs.setStringList('checkpoints', _checkpoints.toList());
    notifyListeners();
  }

  /// Tells the screens everything may have changed (after signing out).
  void refresh() => notifyListeners();

  Future<void> completeOnboarding() async {
    _onboarded = true;
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  /// What to learn and how much a day, from the account, so someone who
  /// signs in on a new phone doesn't set everything up again.
  Future<void> _restoreSettings(Map<String, dynamic> settings) async {
    final language = settings['language'];
    if (language is String && kWordLanguageCodes.contains(language)) {
      _language = language;
      await _prefs.setString('language', language);
    }
    final topics = {
      for (final t in (settings['topics'] as List?) ?? const [])
        if (kWordLanguageCodes.contains(t) || kExamCodes.contains(t)) '$t',
    };
    _topics = topics.isEmpty ? {_language} : topics;
    await _prefs.setStringList('topics', _topics.toList());
    final exams = _topics.where(kExamCodes.contains);
    if (exams.isNotEmpty && !_topics.any(kWordLanguageCodes.contains)) {
      _flowCode = exams.first;
      await _prefs.setString('flow_code', exams.first);
    }
    if (settings['dailyGoal'] case final num goal when goal > 0) {
      _dailyGoal = goal.toInt();
      await _prefs.setInt('daily_goal', _dailyGoal);
    }
    if (settings['level'] case final num level) {
      _level = level.toInt().clamp(1, 3);
      await _prefs.setInt('level', _level);
    }
    if (settings['scrollHoursEstimate'] case final num hours) {
      _scrollHours = hours.toInt().clamp(1, 8);
      await _prefs.setInt('scroll_hours_estimate', _scrollHours!);
    }
    _onboarded = true;
    await _prefs.setBool('onboarded', true);
  }

  /// The profile as stored in Firestore (see CloudSync).
  Map<String, Object?> toCloud() => {
    'name': _name,
    'settings': {
      'language': _language,
      'level': _level,
      'levelName': levelName,
      'dailyGoal': _dailyGoal,
      'topics': _topics.toList(),
      'darkTheme': _darkTheme,
      'mascot': _mascot.name,
      'flowMaths': _flowMaths,
      'scrollHoursEstimate': _scrollHours,
      // The setup without the picked app names, which stay on the phone.
      'onboarding': {
        for (final e in _setup.entries)
          if (e.key != 'trackedApps') e.key: e.value,
        if (_setup['trackedApps'] is List)
          'trackedAppCount': (_setup['trackedApps'] as List).length,
      },
      'onboarded': _onboarded,
    },
    'progress': {
      'learnedWords': _learned.toList(),
      'learnedCount': _learned.length,
      'checkpoints': _checkpoints.toList(),
      'phrasesDone': _phrasesDone.toList(),
      'placement': _placement,
      'learnedToday': learnedToday,
      'learnedTodayKey': _todayKey,
      'streak': streak,
      'streakCount': _streak,
      'lastLearnDay': _lastLearnDay,
      'quizAnswered': _answered,
      'quizCorrect': _correct,
      'quizAccuracy': accuracy,
    },
  };

  /// Folds progress saved in Firestore into this phone's, keeping the best of
  /// both: learned words and checkpoints are combined, counters keep the
  /// higher value. Settings chosen on this phone stay; only an empty name is
  /// filled in.
  Future<void> mergeCloud(Map<String, dynamic> data) async {
    final progress = (data['progress'] as Map?)?.cast<String, dynamic>();
    final cloudName = data['name'] as String?;
    var changed = false;

    // Signed in before setting up this phone: the account's own setup.
    final settings = (data['settings'] as Map?)?.cast<String, dynamic>();
    if (!_onboarded && settings?['onboarded'] == true) {
      await _restoreSettings(settings!);
      changed = true;
    }

    if (_name.isEmpty && cloudName != null && cloudName.isNotEmpty) {
      _name = cloudName;
      await _prefs.setString('name', _name);
      changed = true;
    }
    if (progress != null) {
      List<String> strings(Object? v) =>
          v is List ? v.whereType<String>().toList() : const [];
      int number(Object? v) => v is num ? v.toInt() : 0;

      final learned = strings(progress['learnedWords']);
      final checkpoints = strings(progress['checkpoints']);
      if (!_learned.containsAll(learned) ||
          !_checkpoints.containsAll(checkpoints)) {
        _learned.addAll(learned);
        _checkpoints.addAll(checkpoints);
        await _prefs.setStringList('learned_words', _learned.toList());
        await _prefs.setStringList('checkpoints', _checkpoints.toList());
        changed = true;
      }

      final phrases = strings(progress['phrasesDone']);
      if (!_phrasesDone.containsAll(phrases)) {
        _phrasesDone.addAll(phrases);
        await _prefs.setStringList('phrases_done', _phrasesDone.toList());
        changed = true;
      }
      // A test taken on this phone stands; others come from the account.
      final placed = {
        for (final e in ((progress['placement'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt().clamp(0, 3),
      };
      if (placed.keys.any((k) => !_placement.containsKey(k))) {
        _placement = {...placed, ..._placement};
        await _prefs.setString('placement', jsonEncode(_placement));
        changed = true;
      }

      final answered = number(progress['quizAnswered']);
      if (answered > _answered) {
        _answered = answered;
        _correct = number(progress['quizCorrect']);
        await _prefs.setInt('answered', _answered);
        await _prefs.setInt('correct', _correct);
        changed = true;
      }

      // The streak that was moved most recently wins; on the same day, the longer one.
      final lastDay = number(progress['lastLearnDay']);
      final cloudStreak = number(progress['streakCount']);
      if (lastDay > _lastLearnDay ||
          (lastDay == _lastLearnDay && cloudStreak > _streak)) {
        _lastLearnDay = lastDay;
        _streak = cloudStreak;
        await _prefs.setInt('learn_streak', _streak);
        await _prefs.setInt('last_learn_day', _lastLearnDay);
        changed = true;
      }

      final todayKey = number(progress['learnedTodayKey']);
      final today = number(progress['learnedToday']);
      if (todayKey > _todayKey ||
          (todayKey == _todayKey && today > _learnedToday)) {
        _todayKey = todayKey;
        _learnedToday = today;
        await _prefs.setInt('learned_today', _learnedToday);
        await _prefs.setInt('learned_today_key', _todayKey);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }
}
