import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'usage_summary.dart';

/// The local date of a [dayNumber]. UTC, so adding days never skips one.
DateTime dateOfDay(int day) => DateTime.utc(1970).add(Duration(days: day));

/// One day's counted screen time, with the limit that applied that day.
class DayUse {
  const DayUse({
    required this.totalMs,
    required this.limitMs,
    this.apps = const {},
  });

  final int totalMs;
  final int limitMs;

  /// Package → milliseconds, leaving out anything under a minute.
  final Map<String, int> apps;

  bool get over => totalMs > limitMs;

  Map<String, Object> toJson() => {'t': totalMs, 'l': limitMs, 'a': apps};

  factory DayUse.fromJson(Map<String, dynamic> j) => DayUse(
    totalMs: (j['t'] as num).toInt(),
    limitMs: (j['l'] as num).toInt(),
    apps: {
      for (final e in ((j['a'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    },
  );
}

/// Screen time by day, kept on the phone because Android itself only keeps
/// about a week. Days nothing was measured are simply missing, never guessed.
class UsageHistory {
  UsageHistory({Map<int, DayUse>? days, Map<String, String>? labels})
    : days = days ?? {},
      labels = labels ?? {};

  static const _key = 'usage_history';

  /// A year and a bit, so Year always has its twelve months.
  static const _keepDays = 400;

  final Map<int, DayUse> days;

  /// Package → app name, kept so a removed app still has one.
  final Map<String, String> labels;

  static Future<UsageHistory> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return UsageHistory();
      final j = (jsonDecode(raw) as Map).cast<String, dynamic>();
      return UsageHistory(
        days: {
          for (final e in (j['days'] as Map).entries)
            int.parse(e.key as String): DayUse.fromJson(
              (e.value as Map).cast<String, dynamic>(),
            ),
        },
        labels: {
          for (final e in (j['labels'] as Map).entries)
            e.key as String: e.value as String,
        },
      );
    } catch (_) {
      // Unreadable: start afresh rather than block the screen.
      return UsageHistory();
    }
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'days': {for (final e in days.entries) '${e.key}': e.value.toJson()},
        'labels': labels,
      }),
    );
  }

  /// Adds what the phone measured. Today is replaced each time. A finished day
  /// keeps its limit and its largest reading, since Android drops old events.
  void record(
    UsageSummary s,
    DateTime now,
    int Function(DateTime day) limitMinutes,
  ) {
    if (!s.granted) return;
    final today = dayNumber(now);
    final count = s.hasData.length;
    for (final a in s.appDays) {
      labels[a.package] = a.label;
    }
    for (var i = 0; i < count; i++) {
      if (!s.hasData[i]) continue;
      final day = today - (count - 1 - i);
      final total = s.dayTotal(i);
      final old = days[day];
      final isToday = day == today;
      if (!isToday && old != null && old.totalMs >= total) continue;
      final date = dateOfDay(day);
      days[day] = DayUse(
        totalMs: total,
        limitMs: !isToday && old != null
            ? old.limitMs
            : limitMinutes(
                    isToday ? now : DateTime(date.year, date.month, date.day),
                  ) *
                  60000,
        apps: {
          for (final a in s.appDays)
            if (i < a.dayMs.length && a.dayMs[i] >= 60000)
              a.package: a.dayMs[i],
        },
      );
    }
    days.removeWhere((day, _) => day <= today - _keepDays);
    final used = {for (final d in days.values) ...d.apps.keys};
    labels.removeWhere((package, _) => !used.contains(package));
  }
}

enum InsightsView { week, month, year }

/// How a stretch of days went, which sets the screen's colour and words.
enum InsightsMood { regret, proud, calm }

/// One bar or calendar day. [valueMs] is null when nothing was measured.
class InsightsMark {
  const InsightsMark({required this.date, this.valueMs, this.limitMs = 0});

  final DateTime date;
  final int? valueMs;
  final int limitMs;

  bool get over => (valueMs ?? 0) > limitMs;
}

/// The figures behind the Insights screen for one [view].
///
/// Averages and the verdict use finished days. Today joins them only once it
/// is past its limit, so a quiet morning can't pass for a good day.
class InsightsData {
  InsightsData({
    required this.history,
    required this.view,
    required this.now,
    required this.todayLimitMs,
    this.baseline,
  }) {
    final today = dayNumber(now);
    firstDay = switch (view) {
      InsightsView.week => today - 6,
      InsightsView.month => dayNumber(DateTime(now.year, now.month)),
      InsightsView.year => dayNumber(DateTime(now.year)),
    };
    for (var d = firstDay; d <= today; d++) {
      final use = history.days[d];
      if (use == null) continue;
      all[d] = use;
      if (d < today || use.over) counted[d] = use;
    }
    marks = switch (view) {
      InsightsView.week => _dayMarks(7),
      InsightsView.month => _dayMarks(
        DateTime.utc(now.year, now.month + 1, 0).day,
      ),
      InsightsView.year => [for (var m = 1; m <= 12; m++) _monthMark(m)],
    };
  }

  /// Counted days needed before there's a verdict.
  static const minDays = 3;

  final UsageHistory history;
  final InsightsView view;
  final DateTime now;
  final int todayLimitMs;
  final UsageBaseline? baseline;

  late final int firstDay;

  /// Every measured day of the stretch by day number, today included.
  final Map<int, DayUse> all = {};

  /// The days the average and the verdict use.
  final Map<int, DayUse> counted = {};

  late final List<InsightsMark> marks;

  List<InsightsMark> _dayMarks(int count) => [
    for (var d = firstDay; d < firstDay + count; d++)
      InsightsMark(
        date: dateOfDay(d),
        valueMs: all[d]?.totalMs,
        limitMs: all[d]?.limitMs ?? todayLimitMs,
      ),
  ];

  InsightsMark _monthMark(int month) {
    final days = [
      for (final e in counted.entries)
        if (dateOfDay(e.key).month == month) e.value,
    ];
    return InsightsMark(
      date: DateTime.utc(now.year, month),
      valueMs: days.isEmpty ? null : _average(days, (d) => d.totalMs),
      limitMs: days.isEmpty ? todayLimitMs : _average(days, (d) => d.limitMs),
    );
  }

  static int _average(Iterable<DayUse> days, int Function(DayUse) value) =>
      days.isEmpty ? 0 : days.fold(0, (t, d) => t + value(d)) ~/ days.length;

  int get totalMs => all.values.fold(0, (t, d) => t + d.totalMs);
  int get averageMs => _average(counted.values, (d) => d.totalMs);
  int get averageLimitMs => _average(counted.values, (d) => d.limitMs);
  int get todayMs => all[dayNumber(now)]?.totalMs ?? 0;

  /// Less than the usual day, on days since the usual day was measured.
  int get savedMs {
    final b = baseline;
    if (b == null) return 0;
    var total = 0;
    counted.forEach((day, use) {
      if (day >= b.day && use.totalMs < b.totalMs) {
        total += b.totalMs - use.totalMs;
      }
    });
    return total;
  }

  /// Less than the limit, on the days that stayed inside it.
  int get underLimitMs => counted.values.fold(
    0,
    (t, d) => t + (d.over ? 0 : d.limitMs - d.totalMs),
  );

  InsightsMood get mood {
    if (counted.length < minDays) return InsightsMood.calm;
    final b = baseline;
    final wellBelowUsual =
        b != null && savedMs > 0 && averageMs <= b.totalMs * 0.85;
    return averageMs <= averageLimitMs || wellBelowUsual
        ? InsightsMood.proud
        : InsightsMood.regret;
  }

  /// What the chart's line counts: days, or months in the year view.
  List<InsightsMark> get units => view == InsightsView.year
      ? [
          for (final m in marks)
            if (m.valueMs != null) m,
        ]
      : [
          for (final e in counted.entries)
            InsightsMark(
              date: dateOfDay(e.key),
              valueMs: e.value.totalMs,
              limitMs: e.value.limitMs,
            ),
        ];

  /// App → milliseconds over the stretch, longest first.
  List<MapEntry<String, int>> get apps {
    final totals = <String, int>{};
    for (final d in all.values) {
      d.apps.forEach((p, ms) => totals[p] = (totals[p] ?? 0) + ms);
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }
}
