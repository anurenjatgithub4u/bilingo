import 'usage_history.dart';
import 'usage_summary.dart';

const _dayMs = 24 * 3600000;

/// Waking hours in a day, for "of your waking day".
const kWakingMs = 16 * 3600000;

/// Life Clock's sums. Every figure comes from one rule: the years left times
/// the share of each 24-hour day spent on the phone. Estimates, not
/// predictions.
class LifeClock {
  const LifeClock({
    required this.age,
    required this.lifeExpectancy,
    required this.dailyMs,
  });

  final int age;
  final int lifeExpectancy;

  /// The average day the projection assumes.
  final int dailyMs;

  /// Years from now to the life expectancy; never below zero.
  int get yearsLeft => lifeExpectancy > age ? lifeExpectancy - age : 0;

  /// Years of [ms] a day over the years left.
  double yearsFor(int ms) => yearsLeft * ms / _dayMs;

  double get phoneYears => yearsFor(dailyMs);
  double get freeYears => yearsLeft - phoneYears;

  /// "1 year in every N": the years left per phone year.
  double? get oneIn => phoneYears <= 0 ? null : yearsLeft / phoneYears;
}

/// "8.4"; one decimal, as every Life Clock figure is shown.
String years1(double years) => ((years * 10).round() / 10).toStringAsFixed(1);

/// One app's average day, for "Where is your life going?".
class AppDaily {
  const AppDaily(this.package, this.label, this.dailyMs);

  final String package;
  final String label;
  final int dailyMs;
}

/// The day Life Clock projects from, and where it came from.
class LifeDay {
  const LifeDay({
    required this.dailyMs,
    required this.days,
    required this.apps,
  });

  /// The average counted day.
  final int dailyMs;

  /// Finished days averaged; 0 means today alone ("if every day is like
  /// today").
  final int days;

  /// Apps by average daily time, longest first.
  final List<AppDaily> apps;

  bool get firstDay => days == 0;

  /// The last seven finished days the phone measured; with none yet, today,
  /// projected to the day's end from the usual pace.
  static LifeDay from({
    required UsageHistory history,
    required UsageSummary summary,
    required DateTime now,
    UsageBaseline? baseline,
  }) {
    final today = dayNumber(now);
    final days = [for (var d = today - 7; d < today; d++) ?history.days[d]];
    if (days.isNotEmpty) {
      final perApp = <String, int>{};
      for (final day in days) {
        day.apps.forEach((p, ms) => perApp[p] = (perApp[p] ?? 0) + ms);
      }
      final apps = [
        for (final e in perApp.entries)
          AppDaily(
            e.key,
            history.labels[e.key] ?? e.key,
            e.value ~/ days.length,
          ),
      ]..sort((a, b) => b.dailyMs.compareTo(a.dailyMs));
      return LifeDay(
        dailyMs: days.fold(0, (t, d) => t + d.totalMs) ~/ days.length,
        days: days.length,
        apps: apps,
      );
    }
    final soFar = summary.todayMs;
    final projected = summary.projectedTodayMs(baseline, now, soFar);
    final scale = soFar <= 0 ? 1.0 : projected / soFar;
    return LifeDay(
      dailyMs: projected,
      days: 0,
      apps: [
        for (final a in summary.apps)
          if (a.todayMs >= 60000)
            AppDaily(a.package, a.label, (a.todayMs * scale).round()),
      ],
    );
  }
}
