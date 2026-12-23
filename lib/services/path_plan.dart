import 'package:flutter/foundation.dart';

import 'profile_store.dart';
import 'progress_store.dart';
import 'word_service.dart';

/// The learning path's plan, shared by the Revise tab, which draws it, and
/// Boo, who teaches its next lesson: lessons of about five words, two to a
/// day, a reward chest closing each day and a level test ending each level.

/// Target words per lesson; a level's words are split evenly around this.
const kPathLessonSize = 5;

/// Lessons in one path day; with five words each, a day matches the default
/// daily goal of ten words.
const kPathLessonsPerDay = 2;

enum PathStatus { done, current, open, locked }

/// Bumped to ask Boo's chat to start the path's next lesson or test, e.g.
/// from the Revise tab.
final booTeachRequest = ValueNotifier<int>(0);

class PathStop {
  PathStop.lesson(this.level, this.day, this.words, this.number)
    : checkpoint = false,
      chest = false;
  PathStop.checkpoint(this.level, this.day, this.words)
    : checkpoint = true,
      chest = false,
      number = 0;
  PathStop.chest(this.level, this.day)
    : checkpoint = false,
      chest = true,
      words = const [],
      number = 0;

  final int level;

  /// The path day (1-based, counting on across levels) this stop belongs to.
  final int day;
  final List<ShownWord> words;

  /// Lesson number within its day (1-based); 0 for a test or chest.
  final int number;

  /// The level test at the end of each level; it covers the whole level.
  final bool checkpoint;

  /// The reward chest that closes each day.
  final bool chest;

  bool get lesson => !checkpoint && !chest;
}

/// The path's stops for a language's [words] (in path order).
List<PathStop> buildPathStops(List<ShownWord> words) {
  final stops = <PathStop>[];
  var day = 0;
  for (final level in const [1, 2, 3]) {
    final inLevel = [
      for (final w in words)
        if ((w.level == 0 ? 2 : w.level) == level) w,
    ];
    if (inLevel.isEmpty) continue;
    // Spread words evenly: 16 words become 4 lessons of 4 rather than 5+5+5+1.
    final count = (inLevel.length / kPathLessonSize).ceil();
    var start = 0;
    for (var i = 0; i < count; i++) {
      if (i % kPathLessonsPerDay == 0) day++;
      final size = ((inLevel.length - start) / (count - i)).ceil();
      stops.add(
        PathStop.lesson(
          level,
          day,
          inLevel.sublist(start, start + size),
          i % kPathLessonsPerDay + 1,
        ),
      );
      start += size;
      // Each day ends with its chest.
      if (i % kPathLessonsPerDay == kPathLessonsPerDay - 1 || i == count - 1) {
        stops.add(PathStop.chest(level, day));
      }
    }
    stops.add(PathStop.checkpoint(level, day, inLevel));
  }
  return stops;
}

/// Learned in a lesson (with Boo or on the path), or already known.
bool isWordLearned(ShownWord w) =>
    ProfileStore.instance.isLearned(w.key) ||
    ProgressStore.instance.isKnown(w.key);

bool isStopDone(PathStop stop, String lang) {
  final store = ProfileStore.instance;
  return stop.checkpoint
      ? store.checkpointPassed(lang, stop.level)
      : stop.chest
      ? store.chestClaimed(lang, stop.day)
      : stop.words.every(isWordLearned);
}

/// Each stop's status: stops below the chosen level stay open; from there on
/// the path unlocks in order.
List<PathStatus> pathStatuses(List<PathStop> stops, String lang) {
  var start = stops.indexWhere(
    (n) => n.level >= ProfileStore.instance.levelFor(lang),
  );
  if (start < 0) start = 0;
  var current = -1;
  for (var i = start; i < stops.length; i++) {
    if (!isStopDone(stops[i], lang)) {
      current = i;
      break;
    }
  }
  return [
    for (var i = 0; i < stops.length; i++)
      if (isStopDone(stops[i], lang))
        PathStatus.done
      else if (i == current)
        PathStatus.current
      else if (i < start)
        PathStatus.open
      else
        PathStatus.locked,
  ];
}

/// The stop to learn next, or null when the path is finished.
int? currentStop(List<PathStop> stops, String lang) {
  final i = pathStatuses(stops, lang).indexOf(PathStatus.current);
  return i < 0 ? null : i;
}
