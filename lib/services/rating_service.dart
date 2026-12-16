import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Asks for a store rating with the store's own in-app dialog, right after
/// something went well (a perfect lesson, a streak, a level up).
///
/// The dialog is shown as it is, with no question of ours before it and no
/// mention of stars: the stores' review rules ask for that. The store decides
/// whether the dialog really appears and never says if a rating was left, so
/// nothing here claims to know. A button must not call [ask]; it opens the
/// store page instead.
class RatingService {
  RatingService._();

  static final RatingService instance = RatingService._();

  /// Set by "Don't ask again" in earlier versions; still respected.
  static const _dontAskKey = 'rating_dont_ask';
  static const _lastPromptKey = 'rating_last_prompt_epoch';
  static const _totalReelsKey = 'rating_total_reels';
  static const _lessonsKey = 'rating_lessons';

  /// Use before the first ask: this many reels, or this many lessons.
  static const minReels = 10;
  static const minLessons = 3;

  /// Least time between asks.
  static const askGap = Duration(days: 30);

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Shows the store's dialog; false when it isn't available.
  @visibleForTesting
  static Future<bool> Function() requestReview = _requestReview;

  static Future<bool> _requestReview() async {
    final review = InAppReview.instance;
    if (!await review.isAvailable()) return false;
    await review.requestReview();
    return true;
  }

  SharedPreferences? _prefs;
  bool _dontAskAgain = false;
  int _lastPromptEpoch = 0;
  int _reels = 0;
  int _lessons = 0;
  bool _askedThisSession = false;

  int get totalReelsAnswered => _reels;

  /// The store was asked to show its dialog since the app opened.
  bool get askedThisSession => _askedThisSession;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _dontAskAgain = _prefs!.getBool(_dontAskKey) ?? false;
    _lastPromptEpoch = _prefs!.getInt(_lastPromptKey) ?? 0;
    _reels = _prefs!.getInt(_totalReelsKey) ?? 0;
    _lessons = _prefs!.getInt(_lessonsKey) ?? 0;
    _askedThisSession = false;
  }

  void recordReelAnswered() {
    _reels++;
    _prefs?.setInt(_totalReelsKey, _reels);
  }

  /// A path or exam lesson finished.
  void recordLesson() {
    _lessons++;
    _prefs?.setInt(_lessonsKey, _lessons);
  }

  /// Whether asking now is fair: enough use, and not asked lately.
  bool get mayAsk {
    if (_dontAskAgain || _askedThisSession) return false;
    if (_reels < minReels && _lessons < minLessons) return false;
    final last = DateTime.fromMillisecondsSinceEpoch(_lastPromptEpoch);
    return clock().difference(last) >= askGap;
  }

  /// Asks for a rating if [mayAsk]. Completes when the dialog is done with;
  /// true when the store was asked, so no ad should follow straight away.
  Future<bool> ask() async {
    if (!mayAsk) return false;
    _askedThisSession = true;
    try {
      if (!await requestReview()) return false;
    } catch (_) {
      // No store on this phone, or no native side (tests).
      return false;
    }
    await _noteAsked();
    return true;
  }

  /// The learner opened the store page themselves: don't ask again soon.
  Future<void> storeOpened() => _noteAsked();

  Future<void> _noteAsked() async {
    _lastPromptEpoch = clock().millisecondsSinceEpoch;
    await _prefs?.setInt(_lastPromptKey, _lastPromptEpoch);
  }
}
