import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'usage_summary.dart';

/// An app with a launcher icon, for the "which apps eat your time" picker.
class InstalledApp {
  const InstalledApp({
    required this.package,
    required this.label,
    required this.icon,
  });

  final String package;
  final String label;

  /// PNG bytes.
  final Uint8List icon;

  factory InstalledApp.fromMap(Map<Object?, Object?> map) => InstalledApp(
    package: map['package'] as String,
    label: map['label'] as String,
    icon: map['icon'] as Uint8List,
  );
}

/// A word shown (or about to be shown) in a notification.
class ShownWord {
  const ShownWord({
    required this.word,
    required this.meaning,
    required this.lang,
    this.level = 0,
  });

  final String word;
  final String meaning;
  final String lang;

  /// 1 beginner, 2 intermediate, 3 advanced; 0 when the native side did not say.
  final int level;

  /// Stable id for progress tracking.
  String get key => '$lang|$word';

  factory ShownWord.fromMap(Map<Object?, Object?> map) => ShownWord(
    word: map['word'] as String,
    meaning: map['meaning'] as String,
    lang: map['lang'] as String,
    level: (map['level'] as int?) ?? 0,
  );
}

/// One revision question, with wrong answers for both directions.
class RevisionItem {
  const RevisionItem({
    required this.id,
    required this.lang,
    required this.word,
    required this.meaning,
    this.wrongMeanings = const [],
    this.wrongWords = const [],
    this.exam = false,
    this.explanation = '',
  });

  final int id;
  final String lang;

  /// As a learner should see it, e.g. "der Apfel".
  final String word;
  final String meaning;
  final List<String> wrongMeanings;
  final List<String> wrongWords;

  /// An exam question seen on unlock: [word] is the question, [meaning] the
  /// answer and [lang] the exam ('upsc'). Always asked question to answer.
  final bool exam;
  final String explanation;

  factory RevisionItem.fromMap(Map<Object?, Object?> map) => RevisionItem(
    id: (map['id'] as num).toInt(),
    lang: map['lang'] as String,
    word: map['word'] as String,
    meaning: map['meaning'] as String,
    wrongMeanings: ((map['wrongMeanings'] as List<Object?>?) ?? const [])
        .cast<String>(),
    wrongWords: ((map['wrongWords'] as List<Object?>?) ?? const [])
        .cast<String>(),
    exam: map['exam'] == true,
    explanation: (map['explanation'] as String?) ?? '',
  );
}

/// What the user decided about a word. Known and hidden words are never shown
/// again until restored. Values match WordDatabase.STATUS_* on the native side.
enum WordStatus { active, known, hidden }

/// Current settings and device state, as reported by the native side.
class WordState {
  const WordState({
    required this.enabled,
    required this.onScreenOn,
    required this.onUnlock,
    required this.languages,
    required this.notificationsGranted,
    required this.batteryUnrestricted,
    required this.usageAccessGranted,
    required this.trackedApps,
    required this.limitMinutes,
    required this.wordCount,
    required this.shownToday,
    required this.totalShown,
    required this.streak,
    required this.learned,
    required this.available,
    this.quietHours = false,
    this.eveningSummary = true,
    this.malayalam = false,
    this.remembered = const {},
    this.unlockEvery = 2,
    this.dailyWordCap = 30,
    this.revisionPending = 0,
    this.todayWordCount = 0,
  });

  final bool enabled;
  final bool onScreenOn;
  final bool onUnlock;
  final Set<String> languages;
  final bool notificationsGranted;

  /// True when the app is exempt from battery optimisation, so the system will not kill the listener.
  final bool batteryUnrestricted;

  /// True when the user has given usage access, so time in scrolling apps can be measured.
  final bool usageAccessGranted;

  /// Packages whose use is timed, and the minutes in a row before the nudge.
  final Set<String> trackedApps;
  final int limitMinutes;
  final int wordCount;
  final int shownToday;
  final int totalShown;

  /// Consecutive days with at least one word shown.
  final int streak;

  /// Distinct words shown at least once, and words in the database, by language code.
  final Map<String, int> learned;
  final Map<String, int> available;

  /// No usage nudges from 10 pm to 7 am.
  final bool quietHours;

  /// One short screen-time recap each evening.
  final bool eveningSummary;

  /// English words also show their Malayalam meaning.
  final bool malayalam;

  /// Words answered right in a revision (and not missed since), by language.
  final Map<String, int> remembered;

  /// A word on every 1st, 2nd or 3rd unlock.
  final int unlockEvery;

  /// New words a day from unlocks; 0 means no limit.
  final int dailyWordCap;

  /// Words in today's revision waiting to be done; 0 when none is waiting.
  final int revisionPending;

  /// Words shown in notifications today that a revision can use.
  final int todayWordCount;

  factory WordState.fromMap(Map<Object?, Object?> map) => WordState(
    enabled: map['enabled'] as bool,
    onScreenOn: map['onScreenOn'] as bool,
    onUnlock: map['onUnlock'] as bool,
    languages: (map['languages'] as List<Object?>).cast<String>().toSet(),
    notificationsGranted: map['notificationsGranted'] as bool,
    batteryUnrestricted: map['batteryUnrestricted'] as bool,
    usageAccessGranted: (map['usageAccessGranted'] as bool?) ?? false,
    trackedApps: ((map['trackedApps'] as List<Object?>?) ?? const [])
        .cast<String>()
        .toSet(),
    limitMinutes: (map['limitMinutes'] as int?) ?? 5,
    wordCount: map['wordCount'] as int,
    shownToday: map['shownToday'] as int,
    totalShown: map['totalShown'] as int,
    streak: (map['streak'] as int?) ?? 0,
    learned: (map['learned'] as Map<Object?, Object?>).cast<String, int>(),
    available: (map['available'] as Map<Object?, Object?>).cast<String, int>(),
    quietHours: (map['quietHours'] as bool?) ?? false,
    eveningSummary: (map['eveningSummary'] as bool?) ?? true,
    malayalam: (map['malayalam'] as bool?) ?? false,
    remembered:
        (map['remembered'] as Map<Object?, Object?>?)?.cast<String, int>() ??
        const {},
    unlockEvery: (map['unlockEvery'] as int?) ?? 2,
    dailyWordCap: (map['dailyWordCap'] as int?) ?? 30,
    revisionPending: (map['revisionPending'] as int?) ?? 0,
    todayWordCount: (map['todayWordCount'] as int?) ?? 0,
  );
}

/// Dart face of the native word service (see MainActivity.kt).
class WordService {
  const WordService();

  static const MethodChannel _channel = MethodChannel('com.dmonly.app/words');

  Future<WordState> getState() async => WordState.fromMap(
    await _channel.invokeMethod<Map<Object?, Object?>>('getState') ?? {},
  );

  Future<WordState> update({
    bool? enabled,
    bool? onScreenOn,
    bool? onUnlock,
    Set<String>? languages,
    Set<String>? trackedApps,
    int? limitMinutes,
    String? mascot,
    bool? quietHours,
    bool? eveningSummary,
    bool? malayalam,
    int? unlockEvery,
    int? dailyWordCap,
    List<String>? unlockExams,
    bool? pscMalayalam,
  }) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'setSettings',
      {
        'enabled': ?enabled,
        'onScreenOn': ?onScreenOn,
        'onUnlock': ?onUnlock,
        'languages': ?languages?.toList(),
        'trackedApps': ?trackedApps?.toList(),
        'limitMinutes': ?limitMinutes,
        'mascot': ?mascot,
        'quietHours': ?quietHours,
        'eveningSummary': ?eveningSummary,
        'malayalam': ?malayalam,
        'unlockEvery': ?unlockEvery,
        'dailyWordCap': ?dailyWordCap,
        'unlockExams': ?unlockExams,
        'pscMalayalam': ?pscMalayalam,
      },
    );
    return WordState.fromMap(result ?? {});
  }

  Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotificationPermission') ??
      false;

  Future<ShownWord?> showWordNow() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'showWordNow',
    );
    return result == null ? null : ShownWord.fromMap(result);
  }

  /// Marks [word] known, hidden, or back to active.
  Future<void> setWordStatus(ShownWord word, WordStatus status) =>
      _channel.invokeMethod<Object?>('setWordStatus', {
        'lang': word.lang,
        'word': word.word,
        'status': status.index,
      });

  /// Every word the user has marked with [status].
  Future<List<ShownWord>> wordsWithStatus(WordStatus status) async {
    final result = await _channel.invokeMethod<List<Object?>>(
      'wordsWithStatus',
      {'status': status.index},
    );
    return [
      for (final m in result ?? const [])
        ShownWord.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Words in the user's languages matching [query], best match first.
  Future<List<ShownWord>> lookup(String query) async {
    final result = await _channel.invokeMethod<List<Object?>>('lookup', {
      'query': query,
    });
    return [
      for (final m in result ?? const [])
        ShownWord.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Words the phone showed today (on unlock or from a notification), newest first.
  Future<List<ShownWord>> todayWords() async {
    final result = await _channel.invokeMethod<List<Object?>>('todayWords');
    return [
      for (final m in result ?? const [])
        ShownWord.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Every word in [lang] for the learning path, easiest level first; only
  /// the first [limit] when given.
  Future<List<ShownWord>> pathWords(String lang, {int? limit}) async {
    final result = await _channel.invokeMethod<Object?>('pathWords', {
      'lang': lang,
      'limit': ?limit,
    });
    return wordsFromChannel(result);
  }

  /// The words for [keys] ("lang|word"), whatever their status, without
  /// loading whole languages. Keys that match no word are left out.
  Future<List<ShownWord>> wordsByKeys(List<String> keys) async {
    if (keys.isEmpty) return const [];
    final result = await _channel.invokeMethod<Object?>('wordsByKeys', {
      'keys': keys,
    });
    return wordsFromChannel(result);
  }

  /// Words sent by the native side: one language with flat lists of texts
  /// (word, meaning, word, meaning…) and levels, which is far quicker to
  /// pass across than a map per word; or a list of maps.
  @visibleForTesting
  static List<ShownWord> wordsFromChannel(Object? result) {
    if (result is Map) {
      final lang = result['lang'] as String;
      final texts = result['words'] as List<Object?>;
      final levels = result['levels'] as List<Object?>;
      return [
        for (var i = 0; i < levels.length; i++)
          ShownWord(
            word: texts[2 * i] as String,
            meaning: texts[2 * i + 1] as String,
            lang: lang,
            level: levels[i] as int,
          ),
      ];
    }
    return [
      for (final m in (result as List<Object?>?) ?? const [])
        ShownWord.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Whether this phone has little memory (3 GB or less, or Android's
  /// low-RAM flag), so heavy extras like ads load only when needed.
  Future<bool> isLowMemoryDevice() async {
    try {
      final info = await _channel.invokeMethod<Map<Object?, Object?>>(
        'deviceMemory',
      );
      if (info == null) return false;
      return info['lowRam'] == true ||
          ((info['totalMb'] as int?) ?? 1 << 20) < 3500;
    } catch (_) {
      return false;
    }
  }

  /// A word to explore in the app; does not post a notification or count as shown.
  Future<ShownWord?> randomWord() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'randomWord',
    );
    return result == null ? null : ShownWord.fromMap(result);
  }

  /// Says [text] aloud in [lang]; false when the phone has no voice for it.
  Future<bool> speak(String text, String lang, {bool slow = false}) async {
    try {
      return await _channel.invokeMethod<bool>('speak', {
            'text': text,
            'lang': lang,
            'slow': slow,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() =>
      _channel.invokeMethod<void>('requestIgnoreBatteryOptimizations');

  /// The word from the notification that launched the app, if any (cleared once read).
  Future<ShownWord?> takeLaunchWord() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'takeLaunchWord',
    );
    return result == null ? null : ShownWord.fromMap(result);
  }

  /// The Scroll Patrol arrest whose notification opened the app, if any:
  /// (app name, minutes).
  Future<(String, int)?> takeLaunchArrest() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'takeLaunchArrest',
    );
    return result == null ? null : _arrestOf(result);
  }

  /// Arrests made in the background since the last call, oldest first, as
  /// (when, app name, minutes, package).
  Future<List<(DateTime, String, int, String)>> takeArrests() async {
    final raw = await _channel.invokeMethod<String>('takeArrests');
    final list = raw == null ? const [] : jsonDecode(raw) as List;
    return [
      for (final a in list.cast<Map<String, dynamic>>())
        (
          DateTime.fromMillisecondsSinceEpoch((a['at'] as num).toInt()),
          a['app'] as String? ?? 'an app',
          (a['minutes'] as num?)?.toInt() ?? 0,
          a['package'] as String? ?? '',
        ),
    ];
  }

  /// Scroll Patrol warnings given so far, and how many were heeded.
  Future<(int, int)> patrolCounts() async {
    final m = await _channel.invokeMethod<Map<Object?, Object?>>(
      'patrolCounts',
    );
    return ((m?['warnings'] as int?) ?? 0, (m?['heeded'] as int?) ?? 0);
  }

  /// Today's revision: earlier mistakes and today's words, in random order.
  Future<List<RevisionItem>> revisionWords() async {
    final result = await _channel.invokeMethod<List<Object?>>('revisionWords');
    return [
      for (final m in result ?? const [])
        RevisionItem.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Records the first answer to a revision question.
  Future<void> revisionAnswer(int id, {required bool correct}) => _channel
      .invokeMethod<void>('revisionAnswer', {'id': id, 'correct': correct});

  /// The selected subject's streak, for the streak reminders: [lastDay] is
  /// the last day that counted (yyyy-MM-dd), empty for none.
  Future<void> setStreak({
    required int days,
    required String subject,
    required bool exam,
    required String lastDay,
    int habitHour = -1,
  }) => _channel.invokeMethod<void>('setStreak', {
    'days': days,
    'subject': subject,
    'exam': exam,
    'lastDay': lastDay,
    'habitHour': habitHour,
  });

  /// Forgets the learner on this phone: which words were shown, known or
  /// missed, today's revision and the streak. Phone settings stay.
  Future<void> resetLearner() => _channel.invokeMethod<void>('resetLearner');

  /// The revision is finished: stops its reminders and quizzes.
  Future<void> revisionDone() => _channel.invokeMethod<void>('revisionDone');

  /// The exam question whose Details launched the app, if any (cleared once
  /// read): exam, prompt, answer, explanation and kind.
  Future<Map<String, String>?> takeLaunchExam() async {
    final m = await _channel.invokeMethod<Map<Object?, Object?>>(
      'takeLaunchExam',
    );
    return m?.map((k, v) => MapEntry('$k', '${v ?? ''}'));
  }

  /// Called when an exam question's Details is tapped while the app runs.
  void onOpenExamQuestion(void Function(Map<String, String> q) handler) {
    _onExam = handler;
    _listen();
  }

  /// Whether a revision notification launched the app (cleared once read).
  Future<bool> takeLaunchRevision() async =>
      await _channel.invokeMethod<bool>('takeLaunchRevision') ?? false;

  static (String, int) _arrestOf(Map<Object?, Object?> m) =>
      (m['app'] as String? ?? 'an app', (m['minutes'] as int?) ?? 0);

  static void Function(ShownWord word)? _onWord;
  static void Function(String app, int minutes)? _onArrest;
  static void Function()? _onRevision;
  static void Function(Map<String, String> q)? _onExam;

  void _listen() => _channel.setMethodCallHandler((call) async {
    final args = call.arguments as Map<Object?, Object?>?;
    if (args == null) return;
    if (call.method == 'openWord') _onWord?.call(ShownWord.fromMap(args));
    if (call.method == 'openArrest') {
      final (app, minutes) = _arrestOf(args);
      _onArrest?.call(app, minutes);
    }
    if (call.method == 'openRevision') _onRevision?.call();
    if (call.method == 'openExamQuestion') {
      _onExam?.call(args.map((k, v) => MapEntry('$k', '${v ?? ''}')));
    }
  });

  /// Called when a revision notification is tapped while the app runs.
  void onOpenRevision(void Function() handler) {
    _onRevision = handler;
    _listen();
  }

  /// Called when a notification is tapped while the app is already running.
  void onOpenWord(void Function(ShownWord word) handler) {
    _onWord = handler;
    _listen();
  }

  /// Called when a Scroll Patrol notification is tapped while the app runs.
  void onOpenArrest(void Function(String app, int minutes) handler) {
    _onArrest = handler;
    _listen();
  }

  /// The installed version, e.g. ("1.4.0", 6).
  Future<(String, int)> appVersion() async {
    final m = await _channel.invokeMethod<Map<Object?, Object?>>('appVersion');
    return ((m?['name'] as String?) ?? '', (m?['code'] as int?) ?? 0);
  }

  /// Opens [url] in the right app, or [fallback] if nothing can open it.
  /// Returns whether either opened.
  Future<bool> openUrl(String url, {String? fallback}) async =>
      await _channel.invokeMethod<bool>('openUrl', {
        'url': url,
        'fallback': ?fallback,
      }) ??
      false;

  Future<void> openAppSettings() =>
      _channel.invokeMethod<void>('openAppSettings');

  /// Opens the system share sheet with plain [text].
  Future<void> shareText(String text) =>
      _channel.invokeMethod<void>('shareText', {'text': text});

  /// Lets the learner pick one photo; null when they don't. Only that photo
  /// is read, and it isn't kept.
  Future<Uint8List?> pickPhoto() =>
      _channel.invokeMethod<Uint8List>('pickPhoto');

  /// Opens the system share sheet with a PNG picture and a caption.
  Future<void> shareImage(Uint8List png, String text) =>
      _channel.invokeMethod<void>('shareImage', {'png': png, 'text': text});

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod<void>('openNotificationSettings');

  /// Every app with a launcher icon, A to Z.
  Future<List<InstalledApp>> installedApps() async {
    final result = await _channel.invokeMethod<List<Object?>>('installedApps');
    return [
      for (final m in result ?? const [])
        InstalledApp.fromMap(m as Map<Object?, Object?>),
    ];
  }

  /// Time on social, video and game apps today and on recent days.
  Future<UsageSummary> usageSummary() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'usageSummary',
    );
    return UsageSummary.fromMap(result ?? const {'granted': false});
  }

  /// Opens the system "Usage access" page; there is no in-app prompt for it.
  Future<void> openUsageAccessSettings() =>
      _channel.invokeMethod<void>('openUsageAccessSettings');
}
