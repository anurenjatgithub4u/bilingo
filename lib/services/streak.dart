import 'dart:async';

import 'package:flutter/widgets.dart';

import 'goals_store.dart';
import 'profile_store.dart';
import 'progress_store.dart';
import 'reels.dart' show kExamNames;
import 'vocab.dart' show kLanguageNames;
import 'word_service.dart';

AppLifecycleListener? _resume;

/// The language or exam being learned now.
String learningSubject() {
  final p = ProfileStore.instance;
  return p.flowCode ?? (p.flowMaths ? 'math' : p.language);
}

/// "English", "UPSC".
String learningName(String code) =>
    kLanguageNames[code] ?? kExamNames[code] ?? code.toUpperCase();

/// The streak every screen shows: the selected language's or exam's.
int currentStreak() => ProgressStore.instance.streakOf(learningSubject());

/// A finished revision, lesson or mistakes round: today counts for the
/// selected subject's streak. True when this grew it.
bool countLearningDay([String? code]) =>
    ProgressStore.instance.countStreakDay(code ?? learningSubject());

/// Wires the streak up at launch: the selected subject's streak runs (and
/// pauses when the learner switches), and the phone hears about every
/// change, for the streak reminders.
void startStreaks({WordService service = const WordService()}) {
  final progress = ProgressStore.instance;
  final profile = ProfileStore.instance;
  ProgressStore.onStreakChanged = (code) {
    unawaited(_tell(service, code));
    // The streak badge goes by the best streak reached.
    GoalsStore.instance.streakIs(progress.streakOf(code));
  };
  void select() {
    final code = learningSubject();
    // The lesson streak from before the update, as (days, last day).
    final days = profile.streak;
    final today = DateTime.now();
    final legacy = days == 0
        ? null
        : (
            days,
            DateTime(
                  today.year,
                  today.month,
                  today.day,
                ).difference(DateTime(1970)).inDays -
                (profile.learnedTodayForStreak ? 0 : 1),
          );
    progress.selectStreak(code, legacy: legacy);
  }

  select();
  profile.addListener(select);
  // Back after a day or more away: freezes cover the missed days.
  _resume ??= AppLifecycleListener(
    onResume: () => ProgressStore.instance.applyStreakFreezes(),
  );
  unawaited(_tell(service, learningSubject()));
}

Future<void> _tell(WordService service, String code) async {
  final progress = ProgressStore.instance;
  final date = progress.streakDate(code);
  try {
    await service.setStreak(
      days: progress.streakOf(code),
      subject: learningName(code),
      exam: kExamNames.containsKey(code),
      lastDay: date == null
          ? ''
          : '${date.year}-${_two(date.month)}-${_two(date.day)}',
      habitHour: progress.usualLearnHour ?? -1,
    );
  } catch (_) {
    // No native side (tests).
  }
}

String _two(int n) => n.toString().padLeft(2, '0');
