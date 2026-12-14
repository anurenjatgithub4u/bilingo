import 'dart:math' as math;

import 'word_service.dart';

/// A short "already know some?" test that finds where a learner should start.
///
/// Four questions per level, easiest level first. Three of four right moves
/// on to the next level; fewer ends the test. The learner starts at the
/// level after the last one passed (Advanced at most).
class PlacementTest {
  PlacementTest(List<ShownWord> words, {math.Random? random})
    : _random = random ?? math.Random() {
    for (final w in words) {
      if (w.level >= 1 && w.level <= maxLevel) {
        (_byLevel[w.level] ??= []).add(w);
      }
    }
    for (final list in _byLevel.values) {
      list.shuffle(_random);
    }
    _level = _firstLevel();
    _next();
  }

  static const maxLevel = 3;
  static const perLevel = 4;
  static const passMark = 3;

  final math.Random _random;
  final Map<int, List<ShownWord>> _byLevel = {};

  int _level = 1;
  int _asked = 0;
  int _right = 0;
  int _passed = 0;
  bool _done = false;

  ShownWord? _question;
  List<ShownWord> _options = const [];

  /// Levels with enough words to ask about.
  bool get available => _byLevel.values.any((l) => l.length >= perLevel);

  int _firstLevel() {
    for (var l = 1; l <= maxLevel; l++) {
      if ((_byLevel[l]?.length ?? 0) >= perLevel) return l;
    }
    return 1;
  }

  bool get done => _done;

  /// The level being tested now.
  int get level => _level;

  /// Questions asked so far, of at most [perLevel] × [maxLevel].
  int get asked => (_level - _firstLevel()) * perLevel + _asked;

  int get total => maxLevel * perLevel;

  ShownWord get question => _question!;

  /// Four meanings to choose from, the right one among them.
  List<ShownWord> get options => _options;

  /// Where the learner should start: 1 beginner to [maxLevel].
  int get startLevel => math.min(maxLevel, _passed + 1);

  void answer(ShownWord picked) {
    if (_done) return;
    if (picked.key == _question!.key) _right++;
    _asked++;
    if (_asked >= perLevel) {
      if (_right < passMark) {
        _done = true;
        return;
      }
      _passed = _level;
      // The next level with words to ask, if any.
      var next = _level + 1;
      while (next <= maxLevel && (_byLevel[next]?.length ?? 0) < perLevel) {
        next++;
      }
      if (next > maxLevel) {
        _done = true;
        return;
      }
      _level = next;
      _asked = 0;
      _right = 0;
    }
    _next();
  }

  void _next() {
    final pool = _byLevel[_level] ?? const <ShownWord>[];
    if (pool.length < perLevel) {
      _done = true;
      return;
    }
    final word = pool[_asked];
    final others = [
      for (final w in pool)
        if (w.key != word.key && w.meaning != word.meaning) w,
    ]..shuffle(_random);
    _question = word;
    _options = [word, ...others.take(3)]..shuffle(_random);
  }
}
