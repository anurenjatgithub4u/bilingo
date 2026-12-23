import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_block_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/usage_history.dart';
import '../services/usage_summary.dart';
import 'mascot.dart';
import 'patrol.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Sheet, text and chart colours for each theme. The two chart colours were
/// checked for contrast and colour blindness on both sheets.
class _Palette {
  const _Palette({
    required this.sheet,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.track,
    required this.over,
    required this.within,
    required this.onFill,
    required this.learn,
  });

  static const light = _Palette(
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF16131F),
    ink2: Color(0xFF4C4758),
    muted: Color(0xFF676273),
    track: Color(0xFFEEECF3),
    over: Color(0xFFD8344A),
    within: Color(0xFF2F80FF),
    onFill: Color(0xFFFFFFFF),
    learn: Color(0xFF1F6FEA),
  );

  static const dark = _Palette(
    sheet: Color(0xFF2A0A14),
    ink: Color(0xFFFFF8F5),
    ink2: Color(0xFFF0D3DA),
    muted: Color(0xFFD9AAB6),
    track: Color(0xFF4A1424),
    over: Color(0xFFFF526D),
    within: Color(0xFFFFB0BD),
    onFill: Color(0xFF2A0A14),
    learn: Color(0xFFFF7A8E),
  );

  static _Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color sheet, ink, ink2, muted, track, over, within, onFill, learn;
}

/// The coloured top of the screen: crimson when over, else the brand top
/// (sky blue in light, wine in dark).
class _HeroLook {
  const _HeroLook(this.hero, this.tint, this.cta, this.ctaInk, this.face);

  final Color hero, tint, cta, ctaInk;
  final GhostMood face;

  static _HeroLook of(InsightsMood mood, {required bool dark}) {
    if (mood == InsightsMood.regret) {
      return const _HeroLook(
        Color(0xFF8E1230),
        Color(0xFFFFC9CF),
        Color(0xFFE8505B),
        Color(0xFF22040A),
        GhostMood.shocked,
      );
    }
    final face = mood == InsightsMood.proud ? GhostMood.happy : GhostMood.calm;
    return dark
        ? _HeroLook(
            const Color(0xFF650D28),
            const Color(0xFFFFB0BD),
            const Color(0xFFFF526D),
            const Color(0xFF3D091B),
            face,
          )
        : _HeroLook(
            const Color(0xFF2F80FF),
            const Color(0xFFE3EEFF),
            const Color(0xFFFFFFFF),
            const Color(0xFF1F5FCC),
            face,
          );
  }
}

TextStyle _type(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w800,
  double? height,
  double? spacing,
}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
  letterSpacing: spacing,
);

/// Minutes under 25 hours, whole hours above, so it always fits on one line.
String _short(int ms) =>
    ms < 25 * 3600000 ? formatDuration(ms) : '${groupDigits(ms ~/ 3600000)}h';

String _plural(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';

/// Everything the screen says, worked out from the figures.
class _Copy {
  const _Copy(this.big, this.line, this.sub, this.title);

  final String big, line, sub, title;

  static _Copy of(InsightsData d) {
    switch (d.mood) {
      case InsightsMood.calm:
        final left = InsightsData.minDays - d.counted.length;
        final days = d.all.length;
        return _Copy(
          formatDuration(d.todayMs),
          'used today',
          'Your trend shows in ${_plural(left, 'day')}.',
          d.view == InsightsView.year
              ? 'Your monthly average will show here'
              : days == 0
              ? 'Your first day starts now'
              : '${_plural(days, 'day')} in so far',
        );
      case InsightsMood.regret:
        final days = (d.totalMs / (24 * 3600000) * 10).round() / 10;
        final text = days == days.roundToDouble()
            ? '${days.round()}'
            : days.toStringAsFixed(1);
        return _Copy(
          _short(d.totalMs),
          'lost to scrolling',
          days < 1
              ? 'Time you won’t get back.'
              : 'That’s $text ${days == 1 ? 'day' : 'days'} of your life.',
          _title(d),
        );
      case InsightsMood.proud:
        // Before there are days to compare with the usual one, the limit
        // itself is the measure.
        final saved = d.savedMs;
        final ms = saved >= 60000 ? saved : d.underLimitMs;
        final books = ms ~/ (TimeCost.hoursPerBook * 3600000);
        return _Copy(
          _short(ms),
          saved >= 60000 ? 'won back' : 'under your limit',
          books == 0
              ? 'Time you kept for yourself.'
              : 'Enough to read ${_plural(books, 'whole book')}.',
          _title(d),
        );
    }
  }

  static String _title(InsightsData d) {
    final units = d.units;
    final n = units.length;
    final unit = d.view == InsightsView.year ? 'month' : 'day';
    final over = units.where((u) => u.over).length;
    if (d.mood == InsightsMood.regret) {
      return '$over of ${_plural(n, unit)} over your limit';
    }
    if (d.view == InsightsView.year && n >= 3) {
      var falling = true;
      for (var i = 1; i < n; i++) {
        if (units[i].valueMs! >= units[i - 1].valueMs!) falling = false;
      }
      if (falling) {
        return 'Down every month since '
            '${_monthNames[units.first.date.month - 1]}';
      }
    }
    return '${n - over} of ${_plural(n, unit)} within your limit';
  }
}

/// How the last week, this month or this year went: one message, one bar
/// against the limit, one chart and one thing to do about it.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    required this.history,
    required this.now,
    required this.limitMs,
    this.baseline,
  });

  final UsageHistory history;
  final DateTime now;

  /// Today's limit.
  final int limitMs;
  final UsageBaseline? baseline;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  InsightsView _view = InsightsView.week;

  /// The tapped bar or day.
  int? _picked;

  late InsightsData _data = _read();

  InsightsData _read() => InsightsData(
    history: widget.history,
    view: _view,
    now: widget.now,
    todayLimitMs: widget.limitMs,
    baseline: widget.baseline,
  );

  void _show(InsightsView view) {
    HapticFeedback.selectionClick();
    setState(() {
      _view = view;
      _picked = null;
      _data = _read();
    });
  }

  void _pick(int i) {
    if (_data.marks[i].valueMs == null) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = _picked == i ? null : i);
  }

  String get _range => switch (_view) {
    InsightsView.week => 'Last 7 days',
    InsightsView.month => '${_monthNames[widget.now.month - 1]} so far',
    InsightsView.year => '${widget.now.year} so far',
  };

  bool _isToday(DateTime d) =>
      d.year == widget.now.year &&
      d.month == widget.now.month &&
      d.day == widget.now.day;

  /// "Mon 16 November", or "October" in the year view.
  String _name(DateTime d) {
    final month = _monthNames[d.month - 1];
    if (_view == InsightsView.year) return month;
    if (_isToday(d)) return 'Today';
    return '${_dayNames[d.weekday - 1]} ${d.day} $month';
  }

  /// The most-used app not blocked already, for the button.
  (String, String)? get _topApp {
    for (final e in _data.apps) {
      if (!AppBlockStore.instance.isBlocked(e.key)) {
        return (e.key, widget.history.labels[e.key] ?? e.key);
      }
    }
    return null;
  }

  void _learn() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    shellTabRequest.value = 1;
  }

  Future<void> _block(String package, String label) async {
    HapticFeedback.mediumImpact();
    final store = AppBlockStore.instance;
    final messenger = ScaffoldMessenger.of(context);
    await store.blockApps(
      apps: [(package, label)],
      duration: const Duration(hours: 24),
      blockType: 'limit_exceeded',
    );
    final works = await store.canShowBlockScreen();
    if (!mounted) return;
    setState(() {});
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          persist: false,
          content: Text(
            works
                ? '$label is blocked for 24 hours.'
                : 'Allow “Display over other apps” so BiLingo can block '
                      '$label.',
          ),
          action: SnackBarAction(
            label: works ? 'Undo' : 'Allow',
            onPressed: () async {
              if (works) {
                await store.unblockApp(package);
                if (mounted) setState(() {});
              } else {
                await store.requestBlockScreenPermission();
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = _Palette.of(context);
    final look = _HeroLook.of(
      _data.mood,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        systemNavigationBarColor: c.sheet,
        systemNavigationBarIconBrightness: c.sheet.computeLuminance() > 0.5
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: look.hero,
        body: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            // Fills the phone, and scrolls when text is large or it is small.
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(look),
                  Expanded(child: _sheet(c, look)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(_HeroLook look) {
    final copy = _Copy.of(_data);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          right: 2,
          bottom: -32,
          child: ExcludeSemantics(
            child: Mascot(key: ValueKey(look.face), size: 168, mood: look.face),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 12, 0),
                child: Row(
                  children: [
                    const BackButton(color: Colors.white),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              for (final v in InsightsView.values)
                                _tab(v, look),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_range, style: _type(15, look.tint)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        copy.big,
                        maxLines: 1,
                        style: _type(
                          68,
                          Colors.white,
                          weight: FontWeight.w900,
                          height: 1.1,
                          spacing: -3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FractionallySizedBox(
                      widthFactor: 0.56,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            copy.line,
                            style: _type(
                              25,
                              Colors.white,
                              weight: FontWeight.w900,
                              height: 1.12,
                              spacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Room for two lines, so tabs don't move the sheet.
                          Stack(
                            children: [
                              ExcludeSemantics(
                                child: Text('\n', style: _subStyle(look)),
                              ),
                              Text(copy.sub, style: _subStyle(look)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TextStyle _subStyle(_HeroLook look) =>
      _type(16, look.tint, weight: FontWeight.w700, height: 1.25);

  Widget _tab(InsightsView v, _HeroLook look) {
    final on = v == _view;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: () => _show(v),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: on ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                '${v.name[0].toUpperCase()}${v.name.substring(1)}',
                style: _type(15, on ? look.hero : Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheet(_Palette c, _HeroLook look) {
    final copy = _Copy.of(_data);
    final mood = _data.mood;
    final app = mood == InsightsMood.regret ? _topApp : null;
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        26,
        24,
        10 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: c.sheet,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _limit(c),
          const SizedBox(height: 26),
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: _picked != null
                      ? (_data.marks[_picked!].over ? c.over : c.within)
                      : mood == InsightsMood.regret
                      ? c.over
                      : c.within,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _picked == null
                      ? copy.title
                      : _name(_data.marks[_picked!].date),
                  style: _type(17, c.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Spacer(),
          if (_view == InsightsView.month) _calendar(c) else _bars(c),
          const SizedBox(height: 20),
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: look.cta,
              foregroundColor: look.ctaInk,
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
              textStyle: _type(18, look.ctaInk, weight: FontWeight.w900),
            ),
            onPressed: app == null ? _learn : () => _block(app.$1, app.$2),
            child: Text(
              app == null ? 'Start learning' : 'Block ${app.$2} for 24h',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: c.ink2,
              minimumSize: const Size.fromHeight(48),
              textStyle: _type(15, c.ink2),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => InsightsDetails(
                  data: _data,
                  range: _range,
                  labels: widget.history.labels,
                ),
              ),
            ),
            child: const Text('See apps and learning'),
          ),
        ],
      ),
    );
  }

  /// The average, or the tapped day, against the limit.
  Widget _limit(_Palette c) {
    final int value, limit;
    final String suffix;
    if (_picked != null) {
      final m = _data.marks[_picked!];
      value = m.valueMs!;
      limit = m.limitMs;
      suffix = _view == InsightsView.year ? ' a day' : '';
    } else if (_data.counted.isEmpty ||
        (_data.mood == InsightsMood.calm && _view != InsightsView.year)) {
      value = _data.todayMs;
      limit = widget.limitMs;
      suffix = ' today';
    } else if (_view == InsightsView.year) {
      // Where the habit is now; the year so far is in the bars.
      final m = _data.units.last;
      value = m.valueMs!;
      limit = m.limitMs;
      suffix = m.date.month == widget.now.month ? ' a day now' : ' a day';
    } else {
      value = _data.averageMs;
      limit = _data.averageLimitMs;
      suffix = ' a day';
    }
    final over = value > limit;
    final running =
        suffix == ' today' ||
        (_picked != null &&
            _view != InsightsView.year &&
            _isToday(_data.marks[_picked!].date));
    final gap = formatDuration((value - limit).abs());
    final cap = formatDuration(limit);
    final rest = over
        ? '$gap over $cap'
        : running
        ? '$gap left of $cap'
        : '$gap under $cap';
    final fraction = limit <= 0
        ? (value > 0 ? 1.0 : 0.0)
        : math.min(1.0, value / limit);
    return Semantics(
      container: true,
      label: '${formatDuration(value)}$suffix, $rest',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            children: [
              Text(
                '${formatDuration(value)}$suffix',
                style: _type(
                  22,
                  c.ink,
                  weight: FontWeight.w900,
                  height: 1.2,
                  spacing: -0.4,
                ),
              ),
              Text(rest, style: _type(16, c.ink2, height: 1.5)),
            ],
          ),
          const SizedBox(height: 10),
          _Bar(
            fraction: fraction,
            color: over ? c.over : c.within,
            track: c.track,
            height: 18,
          ),
        ],
      ),
    );
  }

  Widget _tappable(int i, Widget child) {
    final m = _data.marks[i];
    final value = m.valueMs;
    return Semantics(
      button: value != null,
      selected: _picked == i,
      label:
          '${_name(m.date)}: '
          '${value == null ? 'no data' : formatDuration(value)}'
          '${value == null
              ? ''
              : m.over
              ? ', over the limit'
              : ', within the limit'}',
      excludeSemantics: true,
      onTap: value == null ? null : () => _pick(i),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pick(i),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: _picked == null || _picked == i ? 1 : 0.35,
          child: child,
        ),
      ),
    );
  }

  Widget _bars(_Palette c) {
    const height = 196.0;
    final marks = _data.marks;
    // Scaled to the limit at least, so a light week looks light.
    final top = marks.fold(
      math.max(widget.limitMs, 1),
      (t, m) => math.max(t, m.valueMs ?? 0),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (i, m) in marks.indexed)
          Expanded(
            child: _tappable(
              i,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: height,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        margin: EdgeInsets.symmetric(
                          horizontal: _view == InsightsView.week ? 5 : 2.5,
                        ),
                        constraints: const BoxConstraints(maxWidth: 30),
                        width: double.infinity,
                        height: m.valueMs == null
                            ? 8
                            : math.max(8, height * m.valueMs! / top),
                        decoration: BoxDecoration(
                          color: m.valueMs == null
                              ? c.track
                              : m.over
                              ? c.over
                              : c.within,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _view == InsightsView.week
                        ? _dayNames[m.date.weekday - 1][0]
                        : _monthNames[m.date.month - 1][0],
                    style: _type(
                      14,
                      _view == InsightsView.week && _isToday(m.date)
                          ? c.ink
                          : c.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// The month from Monday: red over the limit, blue within it.
  Widget _calendar(_Palette c) {
    final marks = _data.marks;
    final blanks = marks.first.date.weekday - 1;
    final rows = ((blanks + marks.length) / 7).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final d in _dayNames)
                Expanded(
                  child: Text(
                    d[0],
                    textAlign: TextAlign.center,
                    style: _type(13, c.muted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var i = r * 7 - blanks; i < (r + 1) * 7 - blanks; i++)
                Expanded(
                  child: i < 0 || i >= marks.length
                      ? const SizedBox(height: 38)
                      : _tappable(i, _dayDisc(marks[i], c)),
                ),
            ],
          ),
      ],
    );
  }

  Widget _dayDisc(InsightsMark m, _Palette c) => SizedBox(
    height: 38,
    child: Center(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: m.valueMs == null
              ? Colors.transparent
              : m.over
              ? c.over
              : c.within,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${m.date.day}',
            style: _type(14, m.valueMs == null ? c.muted : c.onFill),
          ),
        ),
      ),
    ),
  );
}

/// A plain rounded progress bar.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.color,
    required this.track,
    required this.height,
  });

  final double fraction;
  final Color color, track;
  final double height;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 450),
    curve: Curves.easeOutCubic,
    builder: (context, t, _) => ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        color: track,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: t,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Which apps took the time, how the learning goal went, and the patrol file.
class InsightsDetails extends StatelessWidget {
  const InsightsDetails({
    super.key,
    required this.data,
    required this.range,
    required this.labels,
  });

  final InsightsData data;
  final String range;
  final Map<String, String> labels;

  static String _headline(String app, double share) => switch (share) {
    > 0.97 => '$app took nearly all of it',
    > 0.53 => '$app took most of it',
    >= 0.48 => '$app took half of it',
    >= 0.42 => '$app took almost half of it',
    _ => '$app took the most time',
  };

  @override
  Widget build(BuildContext context) {
    final c = _Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = data.totalMs;
    final apps = data.apps;
    final rows = [
      for (final e in apps.take(3)) (labels[e.key] ?? e.key, e.value),
    ];
    final others = total - rows.fold<int>(0, (t, r) => t + r.$2);
    final progress = ProgressStore.instance;
    final today = dayNumber(data.now);
    final from = math.max(data.firstDay, progress.learningSince);
    final days = math.max(1, today - from + 1);
    final goal = ProfileStore.instance.dailyGoal;
    var met = 0, learnedMs = 0;
    progress.learningByDay.forEach((day, v) {
      if (day < from || day > today) return;
      learnedMs += v.$1;
      if (v.$2 >= goal) met++;
    });
    final averageMs = data.averageMs;
    final fill = data.mood == InsightsMood.regret ? c.over : c.within;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: c.sheet,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Transform.translate(
                  offset: const Offset(-14, 0),
                  child: BackButton(color: c.ink),
                ),
              ),
              const SizedBox(height: 8),
              Text(range, style: _type(15, c.muted)),
              const SizedBox(height: 6),
              Text(
                rows.isEmpty
                    ? 'No app time yet'
                    : _headline(rows.first.$1, rows.first.$2 / total),
                style: _type(
                  32,
                  c.ink,
                  weight: FontWeight.w900,
                  height: 1.1,
                  spacing: -0.8,
                ),
              ),
              for (final (name, ms) in [
                ...rows,
                if (others >= 60000) ('Others', others),
              ]) ...[
                const SizedBox(height: 22),
                MergeSemantics(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _type(18, c.ink),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatDuration(ms),
                        style: _type(18, c.ink, weight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                _Bar(
                  fraction: ms / math.max(1, total),
                  color: fill,
                  track: c.track,
                  height: 14,
                ),
              ],
              const SizedBox(height: 44),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Learning goal',
                      style: _type(
                        22,
                        c.ink,
                        weight: FontWeight.w900,
                        spacing: -0.4,
                      ),
                    ),
                  ),
                  Text(
                    '$met of ${_plural(days, 'day')}',
                    style: _type(16, c.ink2),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _Bar(
                fraction: met / days,
                color: c.learn,
                track: c.track,
                height: 18,
              ),
              const SizedBox(height: 10),
              Text(
                learnedMs < 60000
                    ? 'No learning time yet.'
                    : 'You learned for ${formatDuration(learnedMs)}.',
                style: _type(16, c.ink2, weight: FontWeight.w700),
              ),
              if (averageMs >= 3600000) ...[
                const SizedBox(height: 40),
                Text(
                  'One hour less a day gives you 15 full days back every year.',
                  style: _type(22, c.ink, height: 1.25, spacing: -0.2),
                ),
              ],
              const SizedBox(height: 28),
              const CaseFileCard(),
              const SizedBox(height: 20),
              Text(
                'Counts social, video and game apps, plus any you picked. '
                'BiLingo never uploads this history.',
                style: _type(14, c.muted, weight: FontWeight.w700, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
