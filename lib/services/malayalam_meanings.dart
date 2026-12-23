import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'word_service.dart';

/// Malayalam meanings of the English unlock words (assets/meanings_ml.json),
/// shown next to the English meaning when the learner turns them on. The
/// switch itself lives in the native prefs, so notifications follow it too.
class MalayalamMeanings {
  MalayalamMeanings._();

  static final instance = MalayalamMeanings._();

  static const asset = 'assets/meanings_ml.json';

  /// Whether Malayalam meanings are shown.
  final enabled = ValueNotifier<bool>(false);

  Map<String, String> _meanings = const {};
  Future<void>? _reading;

  /// Set once the learner flips the switch, so a slower [load] does not undo it.
  bool _switched = false;

  /// Reads the saved switch, and the meanings when it is on. Never throws:
  /// without them the app simply shows English meanings.
  Future<void> load({WordService service = const WordService()}) async {
    var on = false;
    try {
      on = (await service.getState()).malayalam;
    } catch (_) {
      // No native side (tests).
    }
    if (!on || _switched) return;
    await _readMeanings();
    if (!_switched) enabled.value = true;
  }

  /// The meanings file, read once and only for learners who want it.
  Future<void> _readMeanings() => _reading ??= () async {
    try {
      final raw = await rootBundle.loadString(asset);
      _meanings = (jsonDecode(raw) as Map<String, dynamic>)
          .cast<String, String>();
    } catch (_) {
      _meanings = const {};
    }
    _read.value = true;
  }();

  /// For tests: meanings without the asset bundle.
  @visibleForTesting
  void debugSet(Map<String, String> meanings, {bool on = true}) {
    _meanings = meanings;
    _reading = Future.value();
    _read.value = true;
    enabled.value = on;
  }

  /// Turns Malayalam meanings on or off, for cards and notifications.
  Future<void> setEnabled(
    bool value, {
    WordService service = const WordService(),
  }) async {
    _switched = true;
    enabled.value = value;
    final saving = () async {
      try {
        await service.update(malayalam: value);
      } catch (_) {
        // Kept in memory for this session at least.
      }
    }();
    if (value) await _readMeanings();
    await saving;
  }

  /// Fires when meanings are switched on or off, or finish reading.
  late final Listenable changes = Listenable.merge([enabled, _read]);
  final _read = ValueNotifier<bool>(false);

  /// The Malayalam meaning of an English [word], whether or not it is shown.
  String? meaningOf(String lang, String word) =>
      lang == 'en' ? _meanings[word] : null;

  /// The Malayalam meaning to show for [word], or null when it is off or
  /// the word has none.
  String? shownFor(String lang, String word) =>
      enabled.value ? meaningOf(lang, word) : null;
}
