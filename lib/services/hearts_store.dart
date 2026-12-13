import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'premium_store.dart';

/// Hearts: a wrong answer in a lesson costs one. They come back over time,
/// one more can be earned by practising or with a short ad, and Premium has
/// no limit. They make a learner careful rather than click through.
class HeartsStore extends ChangeNotifier {
  HeartsStore._();

  static final HeartsStore instance = HeartsStore._();

  static const max = 5;

  /// How long one heart takes to come back.
  static const refill = Duration(hours: 4);

  static const _countKey = 'hearts_count';
  static const _sinceKey = 'hearts_refill_since';

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @visibleForTesting
  static bool Function() premium = () => PremiumStore.instance.isPremium;

  SharedPreferences? _prefs;
  int _count = max;

  /// When the heart now refilling started to; meaningless while full.
  DateTime _since = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _count = (_prefs!.getInt(_countKey) ?? max).clamp(0, max);
    _since = DateTime.fromMillisecondsSinceEpoch(
      _prefs!.getInt(_sinceKey) ?? clock().millisecondsSinceEpoch,
    );
    _catchUp();
  }

  /// Premium: hearts are never used up.
  bool get unlimited => premium();

  int get hearts {
    if (unlimited) return max;
    _catchUp();
    return _count;
  }

  bool get full => hearts >= max;

  /// Time until the next heart comes back; null when full.
  Duration? get nextIn {
    if (full) return null;
    final left = refill - clock().difference(_since);
    return left.isNegative ? Duration.zero : left;
  }

  /// Adds the hearts that came back while the app was closed.
  void _catchUp() {
    if (_count >= max) return;
    final now = clock();
    final back = now.difference(_since).inMilliseconds ~/ refill.inMilliseconds;
    if (back <= 0) return;
    _count = math.min(max, _count + back);
    _since = _count >= max ? now : _since.add(refill * back);
    _save();
  }

  /// A wrong answer. False when there was no heart to lose.
  bool lose() {
    if (unlimited) return true;
    _catchUp();
    if (_count <= 0) return false;
    // The clock for the next heart starts when the first one is lost.
    if (_count == max) _since = clock();
    _count--;
    _save();
    notifyListeners();
    return true;
  }

  /// One heart back: earned by practising, or from a rewarded ad.
  void gain([int n = 1]) {
    if (unlimited) return;
    _catchUp();
    _count = math.min(max, _count + n);
    if (_count >= max) _since = clock();
    _save();
    notifyListeners();
  }

  /// Tells listeners something outside changed hearts, such as Premium.
  void refresh() => notifyListeners();

  void _save() {
    _prefs?.setInt(_countKey, _count);
    _prefs?.setInt(_sinceKey, _since.millisecondsSinceEpoch);
  }
}
