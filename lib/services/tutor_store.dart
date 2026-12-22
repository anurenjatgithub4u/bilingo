import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One message in a Premium tutor chat.
class TutorMessage {
  const TutorMessage({
    required this.mine,
    required this.text,
    this.wrong,
    this.right,
    this.word,
    this.wordMeaning,
    this.bold = '',
    this.after = '',
    this.tag,
    this.good = false,
    this.score,
  });

  final bool mine;
  final String text;

  /// A Free round's question: [text], then [bold] highlighted, then [after].
  final String bold;
  final String after;

  /// "Richtig! +10 XP" or "Not quite", over the reply to an answer; [good]
  /// for a right one.
  final String? tag;
  final bool good;

  /// [right, out of, xp] at the end of a Free round.
  final List<int>? score;

  /// The whole line as one text.
  String get fullText => '$text$bold$after';

  /// The learner's sentence and its fix, when the tutor corrected it.
  final String? wrong;
  final String? right;

  /// A new word the tutor used, which the learner can save.
  final String? word;
  final String? wordMeaning;

  bool get hasFix => (wrong ?? '').isNotEmpty && (right ?? '').isNotEmpty;
  bool get hasWord => (word ?? '').isNotEmpty;

  Map<String, Object?> toJson() => {
    'm': mine,
    't': text,
    'w': ?wrong,
    'r': ?right,
    'k': ?word,
    'km': ?wordMeaning,
    if (bold.isNotEmpty) 'b': bold,
    if (after.isNotEmpty) 'a': after,
    'g': ?tag,
    if (good) 'ok': true,
    's': ?score,
  };

  factory TutorMessage.fromJson(Map<String, Object?> j) => TutorMessage(
    mine: j['m'] == true,
    text: j['t'] as String? ?? '',
    wrong: j['w'] as String?,
    right: j['r'] as String?,
    word: j['k'] as String?,
    wordMeaning: j['km'] as String?,
    bold: j['b'] as String? ?? '',
    after: j['a'] as String? ?? '',
    tag: j['g'] as String?,
    good: j['ok'] == true,
    score: (j['s'] as List<Object?>?)
        ?.whereType<num>()
        .map((n) => n.toInt())
        .toList(),
  );
}

/// A saved chat, listed in the chats menu: a Premium conversation or a Free
/// round.
class TutorChat {
  TutorChat({
    required this.id,
    required this.lang,
    required this.title,
    this.scenario,
    this.free = false,
    List<TutorMessage>? messages,
    DateTime? updated,
  }) : messages = messages ?? [],
       updated = updated ?? DateTime.now();

  final String id;
  final String lang;
  String title;

  /// The roleplay being played, if any.
  final String? scenario;

  /// A Free round (questions and taps), not a conversation.
  final bool free;
  final List<TutorMessage> messages;
  DateTime updated;

  Map<String, Object?> toJson() => {
    'id': id,
    'lang': lang,
    'title': title,
    'scenario': ?scenario,
    if (free) 'free': true,
    'updated': updated.millisecondsSinceEpoch,
    'messages': [for (final m in messages) m.toJson()],
  };

  factory TutorChat.fromJson(Map<String, Object?> j) => TutorChat(
    id: j['id'] as String,
    lang: j['lang'] as String? ?? 'en',
    title: j['title'] as String? ?? 'Chat',
    scenario: j['scenario'] as String?,
    free: j['free'] == true,
    updated: DateTime.fromMillisecondsSinceEpoch(
      (j['updated'] as num?)?.toInt() ?? 0,
    ),
    messages: [
      for (final m in (j['messages'] as List<Object?>? ?? const []))
        TutorMessage.fromJson((m as Map).cast<String, Object?>()),
    ],
  );
}

/// The tutor chat's saved state on this phone: free rounds played today
/// and the Premium chats.
class TutorStore extends ChangeNotifier {
  TutorStore._();

  static final TutorStore instance = TutorStore._();

  static const _roundsKey = 'tutor_rounds_today';
  static const _chatsKey = 'tutor_chats';

  /// Free rounds a day before each extra round needs a short ad.
  static const freeRoundsPerDay = 3;

  /// Chats kept in the menu, newest first.
  static const maxChats = 30;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  SharedPreferences? _prefs;
  String _roundsDay = '';
  int _rounds = 0;
  List<TutorChat> _chats = [];

  Future<void> load() async {
    final p = _prefs = await SharedPreferences.getInstance();
    final rounds = p.getStringList(_roundsKey);
    if (rounds != null && rounds.length == 2) {
      _roundsDay = rounds[0];
      _rounds = int.tryParse(rounds[1]) ?? 0;
    }
    try {
      final raw = p.getString(_chatsKey);
      _chats = raw == null
          ? []
          : [
              for (final c in jsonDecode(raw) as List<Object?>)
                TutorChat.fromJson((c as Map).cast<String, Object?>()),
            ];
    } catch (_) {
      _chats = [];
    }
    notifyListeners();
  }

  static String _day(DateTime t) => t.toIso8601String().substring(0, 10);

  int get roundsToday => _roundsDay == _day(clock()) ? _rounds : 0;

  /// Whether the next free round needs an ad first.
  bool get needsAdForRound => roundsToday >= freeRoundsPerDay;

  void roundPlayed() {
    _rounds = roundsToday + 1;
    _roundsDay = _day(clock());
    _prefs?.setStringList(_roundsKey, [_roundsDay, '$_rounds']);
    notifyListeners();
  }

  /// Saved chats in [lang], newest first.
  List<TutorChat> chats(String lang) =>
      _chats.where((c) => c.lang == lang).toList()
        ..sort((a, b) => b.updated.compareTo(a.updated));

  void saveChat(TutorChat chat) {
    if (chat.messages.isEmpty) return;
    chat.updated = clock();
    _chats
      ..removeWhere((c) => c.id == chat.id)
      ..insert(0, chat);
    _chats.sort((a, b) => b.updated.compareTo(a.updated));
    if (_chats.length > maxChats) _chats = _chats.take(maxChats).toList();
    _save();
  }

  void deleteChat(String id) {
    _chats.removeWhere((c) => c.id == id);
    _save();
  }

  void _save() {
    _prefs?.setString(
      _chatsKey,
      jsonEncode([for (final c in _chats) c.toJson()]),
    );
    notifyListeners();
  }

  @visibleForTesting
  void resetForTest() {
    _prefs = null;
    _roundsDay = '';
    _rounds = 0;
    _chats = [];
  }
}

/// Why the Premium tutor could not answer.
enum TutorError { offline, notPremium, dailyLimit, failed }

/// The Premium tutor, which answers on the server so no AI key is in the app.
class TutorAi {
  const TutorAi();

  /// The tutor's reply to [chat]'s messages, or throws a [TutorError].
  Future<TutorMessage> reply(TutorChat chat, {required int level}) async {
    final recent = chat.messages.length > 16
        ? chat.messages.sublist(chat.messages.length - 16)
        : chat.messages;
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable(
            'tutorChat',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 40)),
          )
          .call<Map<String, dynamic>>({
            'lang': chat.lang,
            'level': level,
            'scenario': chat.scenario,
            'messages': [
              for (final m in recent)
                {'role': m.mine ? 'user' : 'tutor', 'text': m.fullText},
            ],
          });
      final d = result.data;
      String? s(String k) {
        final v = d[k];
        return v is String && v.trim().isNotEmpty ? v.trim() : null;
      }

      final text = s('reply');
      if (text == null) throw TutorError.failed;
      return TutorMessage(
        mine: false,
        text: text,
        wrong: s('wrong'),
        right: s('right'),
        word: s('word'),
        wordMeaning: s('wordMeaning'),
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('tutorChat failed: ${e.code} ${e.message} ${e.details}');
      throw switch (e.code) {
        'permission-denied' => TutorError.notPremium,
        'resource-exhausted' => TutorError.dailyLimit,
        'unavailable' || 'deadline-exceeded' => TutorError.offline,
        _ => TutorError.failed,
      };
    } on TutorError {
      rethrow;
    } catch (e) {
      debugPrint('tutorChat failed: $e');
      throw TutorError.failed;
    }
  }
}

/// Why a learner reported one of the tutor's AI replies.
enum TutorReportReason {
  harmful('Offensive or harmful'),
  inappropriate('Sexual or not suitable'),
  wrong('Wrong or misleading'),
  other('Something else');

  const TutorReportReason(this.label);

  final String label;
}

/// Sends a learner's report of an AI reply, for review in the Firebase
/// console (Firestore, tutorReports). Google Play asks apps with AI chat to
/// let people flag what the AI says.
class TutorReports {
  const TutorReports();

  static String _cut(String s, int max) =>
      s.length > max ? s.substring(0, max) : s;

  /// Files the report; throws a [TutorError] when it can't be sent. Offline,
  /// Firestore keeps it and sends it later, so a slow answer counts as sent.
  Future<void> send({
    required TutorMessage reply,
    required String asked,
    required String lang,
    required TutorReportReason reason,
    String? scenario,
    String note = '',
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw TutorError.failed;
    try {
      await FirebaseFirestore.instance
          .collection('tutorReports')
          .add({
            'uid': uid,
            'lang': _cut(lang, 10),
            'scenario': scenario == null ? null : _cut(scenario, 40),
            'reason': reason.name,
            'note': _cut(note.trim(), 500),
            'reply': _cut(reply.fullText, 4000),
            'asked': _cut(asked, 1000),
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      return;
    } catch (_) {
      throw TutorError.failed;
    }
  }
}
