import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Questions the learner got wrong, brought back on a widening schedule
/// (spaced repetition) until they get them right. Keyed by content key
/// (see `contentKey` in reels.dart). Kept on the phone.
class MissedQuestions {
  MissedQuestions._();

  static final MissedQuestions instance = MissedQuestions._();

  static const _key = 'missed_questions';

  /// Oldest entries are dropped beyond this.
  static const _limit = 600;

  /// Wait before a miss comes back: after the first miss, the second, and
  /// any later one.
  static const gaps = [
    Duration(minutes: 10),
    Duration(hours: 6),
    Duration(days: 2),
  ];

  SharedPreferences? _prefs;
  bool _loaded = false;

  /// Content key → (last missed, ms since epoch; times missed).
  final Map<String, (int, int)> _missed = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _missed.clear();
    try {
      final raw = _prefs!.getString(_key);
      if (raw != null) {
        for (final e in (jsonDecode(raw) as Map).entries) {
          final v = (e.value as List).cast<num>();
          _missed[e.key as String] = (v[0].toInt(), v[1].toInt());
        }
      }
    } catch (_) {
      // Unreadable: start afresh.
    }
    _loaded = true;
  }

  Future<void> ensureLoaded() async {
    if (!_loaded) await load();
  }

  bool has(String key) => _missed.containsKey(key);

  /// A wrong answer schedules [key] again; a right one clears it.
  void record(String key, {required bool correct}) {
    if (correct) {
      if (_missed.remove(key) == null) return;
    } else {
      final times = (_missed.remove(key)?.$2 ?? 0) + 1;
      _missed[key] = (DateTime.now().millisecondsSinceEpoch, times);
      while (_missed.length > _limit) {
        _missed.remove(_missed.keys.first);
      }
    }
    _save();
  }

  /// Whether [key] is waiting to come back now.
  bool isDue(String key, {DateTime? now}) {
    final entry = _missed[key];
    if (entry == null) return false;
    final (at, times) = entry;
    final gap = gaps[(times - 1).clamp(0, gaps.length - 1)];
    final t = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return t - at >= gap.inMilliseconds;
  }

  /// Due items among [items], longest-waiting first.
  List<T> dueAmong<T>(List<T> items, String Function(T) keyOf) {
    final due = [
      for (final i in items)
        if (isDue(keyOf(i))) i,
    ]..sort((a, b) => _missed[keyOf(a)]!.$1.compareTo(_missed[keyOf(b)]!.$1));
    return due;
  }

  /// How many mistakes are waiting, due or not.
  int get count => _missed.length;

  /// Every missed item among [items], due or not, longest-waiting first:
  /// what the mistakes review practises.
  List<T> missedAmong<T>(List<T> items, String Function(T) keyOf) {
    final out = [
      for (final i in items)
        if (_missed.containsKey(keyOf(i))) i,
    ]..sort((a, b) => _missed[keyOf(a)]!.$1.compareTo(_missed[keyOf(b)]!.$1));
    return out;
  }

  /// Test hook: forget everything.
  void reset() {
    _missed.clear();
    _save();
  }

  void _save() {
    _prefs?.setString(
      _key,
      jsonEncode({
        for (final e in _missed.entries) e.key: [e.value.$1, e.value.$2],
      }),
    );
  }
}
