import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_block_store.dart';
import '../services/life_clock.dart';
import '../services/premium_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/screen_time_store.dart';
import '../services/usage_history.dart';
import '../services/usage_summary.dart';
import '../services/word_service.dart';
import 'app_control_screen.dart';
import '../services/ad_service.dart';
import 'ad_widgets.dart';
import 'app_theme.dart';
import 'bold_style.dart';
import 'insights_screen.dart';
import 'life_clock_view.dart';
import 'mascot.dart';
import 'screen_time_settings_sheet.dart';

/// Whether Your Time is showing the Life Clock, so the nav bar can match it.
final lifeClockShowing = ValueNotifier<bool>(false);

/// The center tab: how much of today's limit is left, which apps are blocked
/// and where today's time went. The colour and the mascot's face follow the
/// day, from calm through happy and worried to shocked.
class TimeTab extends StatefulWidget {
  const TimeTab({super.key, this.service = const WordService(), this.now});

  final WordService service;

  /// Overrides the clock (tests).
  final DateTime? now;

  @override
  State<TimeTab> createState() => _TimeTabState();
}

class _TimeTabState extends State<TimeTab>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// The ring and bars grow from zero when the screen opens.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  UsageSummary? _summary;
  UsageBaseline? _baseline;
  UsageHistory _history = UsageHistory();

  /// Whether the block screen can appear over other apps (see
  /// [AppBlockStore.canShowBlockScreen]); null until checked.
  bool? _canBlock;

  /// App icons by package, for blocked apps that weren't used today.
  Map<String, Uint8List> _icons = const {};

  /// Sent to Settings and waiting; the toggle may be blocked on sideloads.
  bool _asked = false;
  bool _maybeBlocked = false;

  /// Life Clock instead of today: Life the first time, then whichever the
  /// learner picked last, also after leaving the tab or the app.
  late bool _life = ProfileStore.instance.lifeView;

  int? get _estimate => ProfileStore.instance.scrollHoursEstimate;
  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ScreenTimeStore.instance.addListener(_onStoreChanged);
    AppBlockStore.instance.addListener(_onStoreChanged);
    ProfileStore.instance.addListener(_onStoreChanged);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ScreenTimeStore.instance.removeListener(_onStoreChanged);
    AppBlockStore.instance.removeListener(_onStoreChanged);
    ProfileStore.instance.removeListener(_onStoreChanged);
    _intro.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    UsageSummary summary;
    try {
      summary = await widget.service.usageSummary();
    } catch (_) {
      summary = const UsageSummary(granted: false);
    }
    await ProgressStore.instance.ensureLoaded();
    await ScreenTimeStore.instance.ensureLoaded();
    await AppBlockStore.instance.ensureLoaded();
    // The fixed "before" is taken once, as soon as there are enough real days.
    var baseline = await UsageBaseline.load();
    if (baseline == null && summary.granted) {
      baseline = summary.measureBaseline(_now);
      if (baseline != null && baseline.totalMs > 0) {
        await baseline.save();
      } else {
        baseline = null;
      }
    }
    // Android forgets after about a week, so each day is kept here.
    final history = await UsageHistory.load();
    if (summary.granted) {
      history.record(
        summary,
        _now,
        ScreenTimeStore.instance.effectiveLimitMinutes,
      );
      await history.save();
    }
    if (!mounted) return;
    final first = _summary == null || _summary!.granted != summary.granted;
    setState(() {
      _maybeBlocked = _asked && !summary.granted;
      _asked = false;
      _summary = summary;
      _baseline = baseline;
      _history = history;
    });
    if (first) _intro.forward(from: 0);
    if (_icons.isEmpty) _loadIcons();
    final canBlock = await AppBlockStore.instance.canShowBlockScreen();
    if (mounted) setState(() => _canBlock = canBlock);
  }

  Future<void> _loadIcons() async {
    try {
      final apps = await widget.service.installedApps();
      if (!mounted) return;
      setState(() => _icons = {for (final a in apps) a.package: a.icon});
    } catch (_) {
      // No native side (tests): letters stand in for icons.
    }
  }

  /// Steps the limit by 15 minutes. Today's own limit or the weekly plan
  /// would win over the default, so those are changed for today instead.
  Future<void> _stepLimit(int delta) async {
    HapticFeedback.selectionClick();
    final store = ScreenTimeStore.instance;
    final current = store.effectiveLimitMinutes(_now);
    final next = (current + delta).clamp(15, 720);
    // Going past an hour: say what it costs, once, before raising it.
    if (current <= kLimitWarnMinutes && next > kLimitWarnMinutes) {
      HapticFeedback.mediumImpact();
      final raise = await _RaiseLimitSheet.show(context, next);
      if (raise != true || !mounted) return;
    }
    if (store.todayCustomLimitMinutes != null || store.weeklyScheduleEnabled) {
      await store.setTodayCustomLimit(next, _now);
    } else {
      await store.setDefaultDailyLimit(next);
    }
  }

  void _openAppControl() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const AppControlScreen()),
  );

  Future<void> _allow() async {
    _asked = true;
    await widget.service.openUsageAccessSettings();
  }

  /// A usual day: measured first, then a recent average, then their guess.
  int? _usualMs(UsageSummary s) {
    final estimate = _estimate;
    return _baseline?.totalMs ??
        s.averageMs ??
        (estimate == null ? null : estimate * 3600000);
  }

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    final summary = _summary;
    final limitMs =
        ScreenTimeStore.instance.effectiveLimitMinutes(_now) * 60000;
    final granted = summary != null && summary.granted;
    final mood = granted ? DayMood.of(summary.todayMs, limitMs) : DayMood.fresh;
    final life = _life && granted;
    if (lifeClockShowing.value != life) {
      // Tells the nav bar to take the Life Clock colours, after this frame.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => lifeClockShowing.value = life,
      );
    }
    final look = _lookOf(mood, context);
    final view = View.of(context);
    final top = view.padding.top / view.devicePixelRatio;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The light Life Clock is pale, so its status bar icons go dark.
      value: life && !_darkTheme
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The hero colour runs on behind the status bar.
          Positioned(
            top: -top,
            left: 0,
            right: 0,
            bottom: -view.padding.bottom / view.devicePixelRatio,
            child: ColoredBox(color: life ? LifeColors.top : look.hero),
          ),
          if (granted)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: -view.padding.bottom / view.devicePixelRatio,
              child: ColoredBox(color: life ? LifeColors.bottom : c.sheet),
            ),
          Positioned.fill(
            child: summary == null
                ? ColoredBox(
                    color: look.hero,
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  )
                : ListView(
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 130),
                    children: life
                        ? [_lifeView(summary)]
                        : granted
                        ? _content(summary, limitMs, mood, look)
                        : _needsAccess(),
                  ),
          ),
        ],
      ),
    );
  }

  bool get _darkTheme => Theme.of(context).brightness == Brightness.dark;

  void _show(bool life) {
    if (life == _life) return;
    HapticFeedback.selectionClick();
    setState(() => _life = life);
    ProfileStore.instance.setLifeView(life);
  }

  /// Today / Life, at the top of both views.
  /// [pale] is for the light Life Clock: blue on a pale ground instead of
  /// white on a coloured hero.
  Widget _switch(Color selectedInk, {bool pale = false}) => Semantics(
    container: true,
    label: 'Show',
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pale
            ? kBrandBlue.withValues(alpha: 0.12)
            : Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (life, label) in const [(false, 'Today'), (true, 'Life')])
            Semantics(
              button: true,
              selected: life == _life,
              child: InkWell(
                onTap: () => _show(life),
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(
                    minHeight: 40,
                    minWidth: 72,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: life == _life
                        ? (pale ? kBrandBlue : Colors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      label,
                      style: boldType(
                        15,
                        life == _life
                            ? (pale ? Colors.white : selectedInk)
                            : (pale ? const Color(0xFF1F6FEA) : Colors.white),
                        weight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Map<String, Uint8List> _iconsFor(UsageSummary s) => {
    ..._icons,
    for (final a in s.apps)
      if (a.icon != null) a.package: a.icon!,
  };

  Widget _lifeView(UsageSummary s) {
    final today = dayNumber(_now);
    return LifeClockView(
      header: SizedBox(
        height: 64,
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _switch(LifeColors.top, pale: !_darkTheme),
                ),
              ),
            ),
            const SizedBox(width: 8),
            BoldPill(
              label: 'Insights',
              background: _darkTheme
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white,
              foreground: _darkTheme ? Colors.white : kBrandBlue,
              onTap: _openInsights,
            ),
          ],
        ),
      ),
      day: LifeDay.from(
        history: _history,
        summary: s,
        now: _now,
        baseline: _baseline,
      ),
      todayMs: s.todayMs,
      yesterdayMs: _history.days[today - 1]?.totalMs,
      icons: _iconsFor(s),
      onWeek: _openInsights,
      onWinBack: (minutes) async {
        final store = ScreenTimeStore.instance;
        await store.setDefaultDailyLimit(minutes);
        if (store.todayCustomLimitMinutes != null) {
          await store.setTodayCustomLimit(null, _now);
        }
        if (!mounted) return;
        _show(false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Daily limit set to ${formatDuration(minutes * 60000)}.',
            ),
          ),
        );
      },
    );
  }

  /// "Life Clock: 8.4 years to your phone", for Today.
  String? _lifeLine(UsageSummary s) {
    final age = ProfileStore.instance.age;
    if (age == null) return 'See your Life Clock';
    final day = LifeDay.from(
      history: _history,
      summary: s,
      now: _now,
      baseline: _baseline,
    );
    final clock = LifeClock(
      age: age,
      lifeExpectancy: ProfileStore.instance.lifeExpectancy,
      dailyMs: day.dailyMs,
    );
    return 'Life Clock: ${years1(clock.phoneYears)} years to your phone';
  }

  void _openInsights() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => InsightsScreen(
        history: _history,
        now: _now,
        limitMs: ScreenTimeStore.instance.effectiveLimitMinutes(_now) * 60000,
        baseline: _baseline,
      ),
    ),
  );

  String _sub(UsageSummary s, DayMood mood) {
    if (mood.isOver) {
      final days = (s.todayMs * 365 / (24 * 3600000)).round();
      return days < 1
          ? 'Time for a break.'
          : 'At this pace, $days ${days == 1 ? 'day' : 'days'} a year.';
    }
    if (mood == DayMood.near) return 'Save it for something good.';
    final usual = _usualMs(s);
    final byNow =
        _baseline?.at(_now) ??
        (usual == null ? 0 : (usual * UsageSummary.dayFraction(_now)).round());
    final diff = byNow - s.todayMs;
    if (mood == DayMood.fresh) {
      return byNow < 60000
          ? 'A fresh start.'
          : 'You usually use ${formatDuration(byNow)} by now.';
    }
    if (byNow < 60000 || diff.abs() < 60000) return 'Nice and steady.';
    return '${formatDuration(diff.abs())} ${diff > 0 ? 'less' : 'more'} '
        'than usual by now.';
  }

  /// Asks how long, then blocks [package]; or manages the block it has.
  Future<void> _manageBlock(String package, String label) async {
    final store = AppBlockStore.instance;
    HapticFeedback.selectionClick();
    final held = store.getBlock(package);
    if (held != null) {
      final add = await _ChoiceSheet.show(
        context,
        '$label, ${_leftText(held)} left',
        const [('Add 30 min', true), ('Unblock', false)],
      );
      if (add == null) return;
      add
          ? await store.extendBlock(package, const Duration(minutes: 30))
          : await store.unblockApp(package);
      return;
    }
    // Free: up to kFreeTrackedApps, plus any slot a rewarded ad added today.
    if (!PremiumStore.instance.isPremium &&
        store.blockedApps.length >=
            kFreeTrackedApps + AdRewards.instance.extraApps) {
      final earned = await offerRewardedAd(
        context,
        title: 'Block one more app today',
        reward: '1 extra app for today',
        icon: Icons.add_moderator_rounded,
        premiumReason: 'Free blocks up to $kFreeTrackedApps apps at a time.',
      );
      if (!earned || !mounted) return;
      await AdRewards.instance.addApp();
      if (!mounted) return;
    }
    final now = DateTime.now();
    final length = await _ChoiceSheet.show(
      context,
      'Block $label for how long?',
      [
        ('30 min', const Duration(minutes: 30)),
        ('1 hour', const Duration(hours: 1)),
        ('2 hours', const Duration(hours: 2)),
        (
          'Until midnight',
          DateTime(now.year, now.month, now.day + 1).difference(now),
        ),
      ],
    );
    if (length == null) return;
    await store.blockApps(apps: [(package, label)], duration: length);
    final canBlock = await store.canShowBlockScreen();
    if (mounted) setState(() => _canBlock = canBlock);
  }

  List<Widget> _needsAccess() {
    final look = HeroLook.brand(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your Time',
              style: boldType(
                20,
                Colors.white,
                weight: FontWeight.w900,
                spacing: -0.3,
              ),
            ),
            const SizedBox(height: 36),
            const Center(child: Mascot(size: 230, mood: GhostMood.thinking)),
            const SizedBox(height: 20),
            Text(
              'Where does your day go?',
              textAlign: TextAlign.center,
              style: boldType(
                34,
                Colors.white,
                weight: FontWeight.w900,
                height: 1.08,
                spacing: -1,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'I only see how long apps are open, never what you do in them. '
              'BiLingo never uploads it.',
              textAlign: TextAlign.center,
              style: boldType(
                17,
                look.tint,
                weight: FontWeight.w700,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            BoldPill(
              label: 'Allow usage access',
              background: Colors.white,
              foreground: look.hero,
              onTap: _allow,
            ),
            if (_maybeBlocked) ...[
              const SizedBox(height: 22),
              Text(
                'Is the switch greyed out? Open App info for BiLingo, tap the '
                '⋮ menu at the top, choose “Allow restricted settings”, then '
                'try again.',
                textAlign: TextAlign.center,
                style: boldType(
                  15,
                  Colors.white,
                  weight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              BoldPill(
                label: 'Open App info',
                background: look.pill,
                foreground: Colors.white,
                onTap: () {
                  _asked = true;
                  widget.service.openAppSettings();
                },
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _content(
    UsageSummary s,
    int limitMs,
    DayMood mood,
    HeroLook look,
  ) {
    final c = BoldPalette.of(context);
    final apps = [
      for (final a in s.apps)
        if (a.todayMs >= 60000) a,
    ];
    final store = AppBlockStore.instance;
    final blocked = [...store.blockedApps]
      ..sort((a, b) => a.endTime.compareTo(b.endTime));
    final icons = _iconsFor(s);
    const side = EdgeInsets.symmetric(horizontal: 24);
    Widget title(String text) => Padding(
      padding: side,
      child: Text(text, style: boldType(18, c.ink, weight: FontWeight.w900)),
    );

    return [
      _Hero(
        look: look,
        mood: mood,
        intro: _intro,
        usedMs: s.todayMs,
        limitMs: limitMs,
        sub: _sub(s, mood),
        onInsights: _openInsights,
        switcher: _switch(look.hero),
        lifeLine: _lifeLine(s),
        onLife: () => _show(true),
      ),
      ColoredBox(
        color: look.hero,
        child: Container(
          padding: const EdgeInsets.only(top: 18),
          decoration: BoxDecoration(
            color: c.sheet,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          // Ink ripples need a Material above the sheet's colour.
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: side,
                  child: _LimitRow(
                    limitMs: limitMs,
                    onStep: _stepLimit,
                    onEdit: () => ScreenTimeSettingsSheet.show(context),
                  ),
                ),
                if (limitMs > kLimitWarnMinutes * 60000)
                  Container(
                    margin: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: c.warnBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.hourglass_bottom_rounded,
                          size: 18,
                          color: c.warnInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            limitWarning(limitMs ~/ 60000),
                            style: boldType(14, c.warnInk, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                title(
                  blocked.isEmpty
                      ? 'Nothing blocked'
                      : '${blocked.length} '
                            '${blocked.length == 1 ? 'app' : 'apps'} blocked',
                ),
                const SizedBox(height: 10),
                _BlockedRow(
                  blocked: blocked,
                  icons: icons,
                  onOpen: (b) => _manageBlock(
                    b.packageName,
                    b.label.isEmpty ? b.packageName : b.label,
                  ),
                  onAdd: _openAppControl,
                ),
                // Blocking can't stop an app without this; say so here.
                if (blocked.isNotEmpty && _canBlock == false)
                  Container(
                    margin: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    decoration: BoxDecoration(
                      color: c.warnBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Blocking needs “Display over other apps”.',
                            style: boldType(15, c.warnInk, height: 1.3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        BoldPill(
                          label: 'Allow',
                          background: Colors.transparent,
                          foreground: c.warnInk,
                          onTap: store.requestBlockScreenPermission,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 22),
                title(
                  apps.isEmpty
                      ? 'No scrolling yet'
                      : '${formatDuration(s.todayMs)} used today',
                ),
                const SizedBox(height: 4),
                if (apps.isEmpty)
                  Padding(
                    padding: side,
                    child: Text(
                      'Your apps will show up here.',
                      style: boldType(
                        16,
                        c.muted,
                        weight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                  ),
                for (final (i, a) in apps.indexed)
                  Padding(
                    padding: side,
                    child: _AppRow(
                      app: a,
                      icon: icons[a.package],
                      fraction: a.todayMs / apps.first.todayMs,
                      over: mood.isOver,
                      blocked: store.isBlocked(a.package),
                      urge:
                          i == 0 && mood.isOver && !store.isBlocked(a.package),
                      onTap: () => _manageBlock(a.package, a.label),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ];
  }
}

/// How today stands against the limit. Sets the colour and the mascot's face.
enum DayMood {
  /// Nothing used yet.
  fresh(GhostMood.calm),

  /// Well inside the limit.
  great(GhostMood.happy),

  /// Past the halfway point.
  steady(GhostMood.thinking),

  /// Almost out of time.
  near(GhostMood.concerned),

  /// Just over, then half as much again, then double.
  over(GhostMood.shocked),
  wayOver(GhostMood.sad),
  farOver(GhostMood.worried);

  const DayMood(this.face);

  final GhostMood face;

  bool get isOver => index >= over.index;

  static DayMood of(int usedMs, int limitMs) {
    if (usedMs < 60000) return fresh;
    final share = usedMs / math.max(1, limitMs);
    if (share > 2) return farOver;
    if (share > 1.5) return wayOver;
    if (share > 1) return over;
    if (share >= 0.8) return near;
    return share >= 0.5 ? steady : great;
  }
}

/// The hero colours for a day: the brand top while inside the limit, amber
/// when nearly out of time, crimson once over it.
HeroLook _lookOf(DayMood mood, BuildContext context) => switch (mood) {
  DayMood.fresh || DayMood.great || DayMood.steady => HeroLook.brand(context),
  DayMood.near => const HeroLook(
    Color(0xFF8A4300),
    Color(0xFFFFE0B8),
    Color(0xFFFFB648),
    Color(0xFFA0612A),
  ),
  _ => HeroLook.crimson,
};

/// The mascot in a ring that fills as the limit is used, and what's left.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.look,
    required this.mood,
    required this.intro,
    required this.usedMs,
    required this.limitMs,
    required this.sub,
    required this.onInsights,
    required this.switcher,
    required this.onLife,
    this.lifeLine,
  });

  final Widget switcher;
  final String? lifeLine;
  final VoidCallback onLife;
  final HeroLook look;
  final DayMood mood;
  final Animation<double> intro;
  final int usedMs;
  final int limitMs;
  final String sub;
  final VoidCallback onInsights;

  @override
  Widget build(BuildContext context) {
    final line = mood.isOver
        ? 'over your limit'
        : mood == DayMood.fresh
        ? 'all yours today'
        : 'left today';
    final fraction = (usedMs / math.max(1, limitMs)).clamp(0.0, 1.0);
    return Container(
      color: look.hero,
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(fit: BoxFit.scaleDown, child: switcher),
                  ),
                ),
                const SizedBox(width: 8),
                BoldPill(
                  label: 'Insights',
                  background: look.pill,
                  foreground: Colors.white,
                  onTap: onInsights,
                ),
              ],
            ),
          ),
          Semantics(
            label:
                '${formatDuration(usedMs)} used of ${formatDuration(limitMs)}',
            image: true,
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: intro,
                      builder: (context, _) => CustomPaint(
                        painter: RingPainter(
                          fraction:
                              fraction *
                              Curves.easeOutCubic.transform(intro.value),
                          color: look.ring,
                          track: look.pill,
                          width: 16,
                        ),
                      ),
                    ),
                  ),
                  // The face follows the day, blinking from one to the next.
                  Mascot(size: 150, mood: mood.face),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatDuration((limitMs - usedMs).abs()),
                maxLines: 1,
                style: boldType(
                  54,
                  Colors.white,
                  weight: FontWeight.w900,
                  height: 1.05,
                  spacing: -2,
                ),
              ),
            ),
          ),
          Text(
            line,
            textAlign: TextAlign.center,
            style: boldType(
              21,
              Colors.white,
              weight: FontWeight.w900,
              spacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              sub,
              textAlign: TextAlign.center,
              style: boldType(
                16,
                look.tint,
                weight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          if (lifeLine case final text?) ...[
            const SizedBox(height: 10),
            BoldPill(
              label: text,
              background: look.pill,
              foreground: Colors.white,
              onTap: onLife,
            ),
          ],
        ],
      ),
    );
  }
}

/// The limit with its two buttons; the figure opens the weekly plan.
class _LimitRow extends StatelessWidget {
  const _LimitRow({
    required this.limitMs,
    required this.onStep,
    required this.onEdit,
  });

  final int limitMs;
  final void Function(int minutes) onStep;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    Widget step(IconData icon, String tip, int minutes) => IconButton(
      tooltip: tip,
      onPressed: () => onStep(minutes),
      icon: Icon(icon, size: 24),
      style: IconButton.styleFrom(
        backgroundColor: c.soft,
        foregroundColor: c.accent,
        fixedSize: const Size.square(46),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            'Daily limit',
            style: boldType(18, c.ink, weight: FontWeight.w900),
          ),
        ),
        step(Icons.remove_rounded, '15 minutes less', -15),
        Tooltip(
          message: 'Edit limit',
          child: InkWell(
            onTap: onEdit,
            borderRadius: BorderRadius.circular(14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 88, minHeight: 46),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  formatDuration(limitMs),
                  style: boldType(
                    20,
                    c.ink,
                    weight: FontWeight.w900,
                    spacing: -0.3,
                  ),
                ),
              ),
            ),
          ),
        ),
        step(Icons.add_rounded, '15 minutes more', 15),
      ],
    );
  }
}

/// An app's icon, or its first letter.
class _AppIcon extends StatelessWidget {
  const _AppIcon({
    required this.icon,
    required this.label,
    required this.size,
    required this.radius,
  });

  final Uint8List? icon;
  final String label;
  final double size, radius;

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox.square(
        dimension: size,
        child: icon != null
            ? Image.memory(icon!, fit: BoxFit.cover, gaplessPlayback: true)
            : ColoredBox(
                color: c.soft,
                child: Center(
                  child: Text(
                    label.isEmpty ? '?' : label[0].toUpperCase(),
                    style: boldType(19, c.accent, weight: FontWeight.w900),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Blocked apps in a row, each in a ring that shrinks to the end of its block.
class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.blocked,
    required this.icons,
    required this.onOpen,
    required this.onAdd,
  });

  final List<BlockedApp> blocked;
  final Map<String, Uint8List> icons;
  final void Function(BlockedApp app) onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    Widget item({
      required String semantics,
      required VoidCallback onTap,
      required Widget circle,
      required String label,
      required Color color,
    }) => Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Column(
            children: [
              SizedBox.square(dimension: 68, child: circle),
              const SizedBox(height: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 72),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: boldType(14, color),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    String name(BlockedApp b) => b.label.isEmpty ? b.packageName : b.label;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 19),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final b in blocked)
            item(
              semantics:
                  '${name(b)}, blocked, ${_leftText(b)} left. '
                  'Add time or unblock',
              onTap: () => onOpen(b),
              label: _leftText(b),
              color: c.ink,
              circle: CustomPaint(
                painter: RingPainter(
                  fraction:
                      b.remainingDuration.inMilliseconds /
                      math.max(1, b.endTime - b.startTime),
                  color: c.accent,
                  track: c.soft,
                  width: 5,
                ),
                child: Center(
                  child: _AppIcon(
                    icon: icons[b.packageName],
                    label: name(b),
                    size: 52,
                    radius: 26,
                  ),
                ),
              ),
            ),
          item(
            semantics: 'Block an app',
            onTap: onAdd,
            label: 'Add app',
            color: c.accent,
            circle: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.soft),
              child: Icon(Icons.add_rounded, size: 30, color: c.accent),
            ),
          ),
        ],
      ),
    );
  }
}

/// What's left of a block, never "0m" while it still holds.
String _leftText(BlockedApp b) =>
    formatDuration(math.max(60000, b.remainingDuration.inMilliseconds));

/// One app's time today, with a bar against the most-used app.
class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.app,
    required this.icon,
    required this.fraction,
    required this.over,
    required this.blocked,
    required this.urge,
    required this.onTap,
  });

  final AppUsage app;
  final Uint8List? icon;
  final double fraction;
  final bool over, blocked, urge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _AppIcon(icon: icon, label: app.label, size: 44, radius: 14),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        app.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: boldType(17, c.ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatDuration(app.todayMs),
                      style: boldType(16, c.ink, weight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    height: 8,
                    color: c.soft,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: fraction.clamp(0.0, 1.0),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: over ? c.over : c.within,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          BoldPill(
            label: blocked ? 'Blocked' : 'Block',
            semantics: blocked
                ? '${app.label} is blocked. Add time or unblock'
                : 'Block ${app.label}',
            background: urge
                ? c.urge
                : blocked
                ? Colors.transparent
                : c.soft,
            foreground: urge
                ? c.urgeInk
                : blocked
                ? c.muted
                : c.accent,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

/// A title and big choices; returns the one tapped.
class _ChoiceSheet<T> extends StatelessWidget {
  const _ChoiceSheet({required this.title, required this.choices});

  final String title;
  final List<(String, T)> choices;

  static Future<T?> show<T>(
    BuildContext context,
    String title,
    List<(String, T)> choices,
  ) => showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: BoldPalette.of(context).sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (_) => _ChoiceSheet<T>(title: title, choices: choices),
  );

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    Widget choice((String, T) item) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: c.soft,
            foregroundColor: c.ink,
            minimumSize: const Size.fromHeight(60),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            textStyle: boldType(17, c.ink),
          ),
          onPressed: () => Navigator.pop(context, item.$2),
          child: Text(item.$1, textAlign: TextAlign.center),
        ),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(19, 28, 19, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                title,
                style: boldType(
                  26,
                  c.ink,
                  weight: FontWeight.w900,
                  height: 1.15,
                  spacing: -0.5,
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < choices.length; i += 2)
              Row(
                children: [
                  choice(choices[i]),
                  if (i + 1 < choices.length) choice(choices[i + 1]),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Above this daily limit, BiLingo says what the limit costs.
const kLimitWarnMinutes = 60;

/// What a daily limit of [minutes] adds up to, in words that grow firmer
/// as the limit rises.
String limitWarning(int minutes) {
  final label = formatDuration(minutes * 60000);
  final days = (minutes * 365 / (24 * 60)).round();
  final base = '$label a day is $days days a year on your phone';
  if (minutes >= 180) {
    final share = (16 * 60 / minutes).round();
    return '$base. That’s about 1 in every $share of your waking hours.';
  }
  if (minutes >= 120) return '$base: over a month of your year.';
  return '$base.';
}

/// Asked once when the limit is raised past an hour; true raises it.
class _RaiseLimitSheet extends StatelessWidget {
  const _RaiseLimitSheet({required this.minutes});

  final int minutes;

  static Future<bool?> show(BuildContext context, int minutes) =>
      showModalBottomSheet<bool>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: BoldPalette.of(context).sheet,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        builder: (_) => _RaiseLimitSheet(minutes: minutes),
      );

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    final keep = formatDuration(kLimitWarnMinutes * 60000);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: Mascot(size: 110, mood: GhostMood.worried)),
            const SizedBox(height: 6),
            Text(
              'Raise your limit to ${formatDuration(minutes * 60000)}?',
              textAlign: TextAlign.center,
              style: boldType(24, c.ink, weight: FontWeight.w900, height: 1.15),
            ),
            const SizedBox(height: 8),
            Text(
              limitWarning(minutes),
              textAlign: TextAlign.center,
              style: boldType(
                16,
                c.muted,
                weight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'An hour or less keeps more of your day yours.',
              textAlign: TextAlign.center,
              style: boldType(15, c.muted, weight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            BigButton(
              label: 'Keep $keep',
              background: c.accent,
              foreground: c.sheet,
              onTap: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: c.muted),
              child: Text('Raise it', style: boldType(16, c.muted)),
            ),
          ],
        ),
      ),
    );
  }
}
