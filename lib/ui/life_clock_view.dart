import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/life_clock.dart';
import '../services/profile_store.dart';
import '../services/usage_summary.dart';
import 'app_theme.dart';
import 'bold_style.dart';

/// Life Clock's colours, following the app theme: a pale sky gradient with
/// blue in the light theme, wine with coral in the dark theme.
abstract final class LifeColors {
  static bool get _light => themeModeNotifier.value != ThemeMode.dark;

  static Color get top =>
      _light ? const Color(0xFFC9E0FF) : const Color(0xFF650D28);
  static Color get bottom =>
      _light ? const Color(0xFFF8FBFF) : const Color(0xFF3D091B);

  /// The phone's share: the big number, its sand and the main button.
  static Color get coral => _light ? kBrandBlue : kCoral;

  /// Labels, links and the hourglass caps.
  static Color get pink =>
      _light ? const Color(0xFF1F6FEA) : const Color(0xFFFFB0BD);
  static Color get ink =>
      _light ? const Color(0xFF16131F) : const Color(0xFFFFF8F5);
  static Color get muted =>
      _light ? const Color(0xFF5B6478) : const Color(0xFFD9AAB6);

  /// Life outside the phone: the top chamber's sand.
  static Color get sand => _light ? Colors.white : const Color(0xFFFFF1EC);
  static Color get card =>
      _light ? const Color(0xD9FFFFFF) : const Color(0x0FFFF8F5);

  /// The two chambers' sand, lit at the surface and deeper below: life
  /// outside the phone on top, the phone's years on the floor.
  static List<Color> get topSand => _light
      ? const [Color(0xFF8EC0FF), Color(0xFF3F8CFF)]
      : const [Color(0xFFFFF8F5), Color(0xFFF2D2D8)];
  static List<Color> get floorSand => _light
      ? const [Color(0xFF2F80FF), Color(0xFF1F6FEA)]
      : const [Color(0xFFFF7A8E), Color(0xFFE23A5C)];

  /// The empty glass.
  static Color get glass =>
      _light ? const Color(0x142F80FF) : const Color(0x12FFF8F5);

  /// Text on [coral].
  static Color get onAccent => _light ? Colors.white : const Color(0xFF3D091B);
}

/// Life Clock: the years left, the share the phone could take, where it goes
/// and what less use would win back. [header] is the Today / Life switch.
class LifeClockView extends StatefulWidget {
  const LifeClockView({
    super.key,
    required this.header,
    required this.day,
    required this.todayMs,
    required this.icons,
    required this.onWinBack,
    required this.onWeek,
    this.yesterdayMs,
  });

  final Widget header;
  final LifeDay day;
  final int todayMs;
  final int? yesterdayMs;
  final Map<String, Uint8List> icons;

  /// Sets a daily limit of this many minutes.
  final Future<void> Function(int minutes) onWinBack;
  final VoidCallback onWeek;

  @override
  State<LifeClockView> createState() => _LifeClockViewState();
}

class _LifeClockViewState extends State<LifeClockView>
    with SingleTickerProviderStateMixin {
  late final _sand = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// How much less a day WIN BACK YOUR TIME proposes.
  static const _cut = 60;
  bool _allApps = false;

  @override
  void initState() {
    super.initState();
    ProfileStore.instance.markLifeSeen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sand.stop();
    } else if (!_sand.isAnimating) {
      _sand.repeat();
    }
  }

  @override
  void dispose() {
    _sand.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ProfileStore.instance;
    final age = profile.age;
    // LifeColors follows the theme; depend on it so a switch repaints.
    Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [LifeColors.top, LifeColors.bottom],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            widget.header,
            if (age == null)
              _AgeSetup(
                onDone: (a, life) async {
                  await profile.setLifeExpectancy(life);
                  await profile.setAge(a);
                  if (mounted) setState(() {});
                },
              )
            else
              ..._dashboard(
                LifeClock(
                  age: age,
                  lifeExpectancy: profile.lifeExpectancy,
                  dailyMs: widget.day.dailyMs,
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _dashboard(LifeClock clock) {
    final day = widget.day;
    final phone = clock.phoneYears;
    final oneIn = clock.oneIn;
    final apps = day.apps.take(_allApps ? 20 : 4).toList();
    final topApp = day.apps.firstOrNull;
    final cut = math.min(_cut, day.dailyMs ~/ 60000);
    final goal = math.max(15, ((day.dailyMs ~/ 60000 - cut) / 15).round() * 15);
    return [
      const SizedBox(height: 16),
      Text(
        day.firstDay
            ? 'If every day is like today, of the ${clock.yearsLeft} years '
                  'you have left'
            : 'Of the ${clock.yearsLeft} years you have left',
        textAlign: TextAlign.center,
        style: boldType(17, LifeColors.muted, height: 1.3),
      ),
      const SizedBox(height: 4),
      Semantics(
        label: '${years1(phone)} years could go to your phone',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: years1(phone),
                  style: boldType(
                    92,
                    LifeColors.coral,
                    weight: FontWeight.w900,
                    height: 1,
                    spacing: -4,
                  ),
                ),
                TextSpan(
                  text: ' YEARS',
                  style: boldType(30, LifeColors.ink, weight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'could go to your phone.',
        textAlign: TextAlign.center,
        style: boldType(23, LifeColors.ink, weight: FontWeight.w900),
      ),
      if (oneIn != null) ...[
        const SizedBox(height: 6),
        Text(
          'That’s about 1 year in every ${oneIn.toStringAsFixed(1)}.',
          textAlign: TextAlign.center,
          style: boldType(15, LifeColors.muted, weight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 16),
      _Hourglass(clock: clock, sand: _sand),
      const SizedBox(height: 4),
      Text(
        'Your digital time is adding up.',
        textAlign: TextAlign.center,
        style: boldType(13, LifeColors.muted),
      ),
      // Where the time goes sits where the three stat cards were.
      const SizedBox(height: 32),
      Row(
        children: [
          Expanded(
            child: Text(
              'Where is your life going?',
              style: boldType(21, LifeColors.ink, weight: FontWeight.w900),
            ),
          ),
          if (day.apps.length > 4)
            TextButton(
              onPressed: () => setState(() => _allApps = !_allApps),
              style: TextButton.styleFrom(foregroundColor: LifeColors.pink),
              child: Text(
                _allApps ? 'Show less' : 'View all',
                style: boldType(14, LifeColors.pink),
              ),
            ),
        ],
      ),
      if (topApp != null && clock.yearsFor(topApp.dailyMs) >= 0.1) ...[
        const SizedBox(height: 2),
        Text(
          '${topApp.label} alone could take '
          '${years1(clock.yearsFor(topApp.dailyMs))} years of your '
          'remaining life.',
          style: boldType(14, LifeColors.muted, weight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 12),
      _Card(
        child: apps.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Your apps will show up here once you use them.',
                  style: boldType(15, LifeColors.muted),
                ),
              )
            : Column(
                children: [
                  for (final (i, a) in apps.indexed)
                    _AppLine(
                      app: a,
                      icon: widget.icons[a.package],
                      years: clock.yearsFor(a.dailyMs),
                      fraction: a.dailyMs / apps.first.dailyMs,
                      last: i == apps.length - 1,
                    ),
                ],
              ),
      ),
      const SizedBox(height: 32),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: LifeColors.coral,
          foregroundColor: LifeColors.onAccent,
          minimumSize: const Size.fromHeight(60),
          shape: const StadiumBorder(),
          textStyle: boldType(18, LifeColors.onAccent, weight: FontWeight.w900),
        ),
        onPressed: () => widget.onWinBack(goal),
        child: const Text('WIN BACK YOUR TIME'),
      ),
      const SizedBox(height: 8),
      Text(
        'Sets a daily limit of ${formatDuration(goal * 60000)}.',
        textAlign: TextAlign.center,
        style: boldType(14, LifeColors.muted),
      ),
      const SizedBox(height: 24),
      Text(
        'Estimates, not predictions. Counted to age ${clock.lifeExpectancy}, '
        'which you can change in Profile, from '
        '${day.firstDay ? 'today so far' : 'your last ${day.days} ${day.days == 1 ? 'day' : 'days'}'}: '
        'years left × daily hours ÷ 24. It stays on your phone.',
        style: boldType(
          12,
          LifeColors.muted,
          weight: FontWeight.w700,
          height: 1.5,
        ),
      ),
    ];
  }
}

/// The first visit: age and lifespan, both kept on the phone.
class _AgeSetup extends StatefulWidget {
  const _AgeSetup({required this.onDone});

  final Future<void> Function(int age, int life) onDone;

  @override
  State<_AgeSetup> createState() => _AgeSetupState();
}

class _AgeSetupState extends State<_AgeSetup> {
  int _age = 24;
  int _life = ProfileStore.instance.lifeExpectancy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 24),
      Text(
        'How much of your life is your phone taking?',
        style: boldType(
          32,
          LifeColors.ink,
          weight: FontWeight.w900,
          height: 1.05,
          spacing: -1,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Two numbers and we’ll show you, year by year.',
        style: boldType(16, LifeColors.muted, weight: FontWeight.w700),
      ),
      const SizedBox(height: 28),
      _Stepper(
        label: 'Your age',
        value: _age,
        onChanged: (v) => setState(() => _age = v.clamp(kMinAge, kMaxAge)),
      ),
      const SizedBox(height: 16),
      _Stepper(
        label: 'Life expectancy',
        value: _life,
        onChanged: (v) => setState(
          () => _life = v.clamp(kMinLifeExpectancy, kMaxLifeExpectancy),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'About $kDefaultLifeExpectancy is the average in India. Change it to '
        'yours.',
        style: boldType(14, LifeColors.muted, weight: FontWeight.w700),
      ),
      const SizedBox(height: 28),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: LifeColors.coral,
          foregroundColor: LifeColors.onAccent,
          minimumSize: const Size.fromHeight(60),
          shape: const StadiumBorder(),
          textStyle: boldType(18, LifeColors.onAccent, weight: FontWeight.w900),
        ),
        onPressed: _life > _age ? () => widget.onDone(_age, _life) : null,
        child: const Text('Show my Life Clock'),
      ),
      const SizedBox(height: 12),
      Text(
        'Your age never leaves your phone.',
        textAlign: TextAlign.center,
        style: boldType(13, LifeColors.muted),
      ),
    ],
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String tip, int by) => IconButton(
      tooltip: tip,
      onPressed: () => onChanged(value + by),
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: LifeColors.ink.withValues(alpha: 0.12),
        foregroundColor: LifeColors.ink,
        fixedSize: const Size.square(52),
      ),
    );
    return Semantics(
      label: '$label: $value',
      child: Row(
        children: [
          Expanded(child: Text(label, style: boldType(17, LifeColors.ink))),
          step(Icons.remove_rounded, '$label: one less', -1),
          SizedBox(
            width: 64,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: boldType(26, LifeColors.ink, weight: FontWeight.w900),
            ),
          ),
          step(Icons.add_rounded, '$label: one more', 1),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    decoration: BoxDecoration(
      color: LifeColors.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: child,
  );
}

class _AppLine extends StatelessWidget {
  const _AppLine({
    required this.app,
    required this.icon,
    required this.years,
    required this.fraction,
    required this.last,
  });

  final AppDaily app;
  final Uint8List? icon;
  final double years;
  final double fraction;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: last
          ? null
          : Border(
              bottom: BorderSide(color: LifeColors.ink.withValues(alpha: 0.08)),
            ),
    ),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox.square(
            dimension: 40,
            child: icon != null
                ? Image.memory(icon!, fit: BoxFit.cover, gaplessPlayback: true)
                : ColoredBox(
                    color: LifeColors.ink.withValues(alpha: 0.12),
                    child: Center(
                      child: Text(
                        app.label.isEmpty ? '?' : app.label[0].toUpperCase(),
                        style: boldType(
                          18,
                          LifeColors.ink,
                          weight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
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
                      style: boldType(
                        16,
                        LifeColors.ink,
                        weight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${years1(years)} yrs',
                    style: boldType(
                      15,
                      LifeColors.coral,
                      weight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: Container(
                  height: 6,
                  color: LifeColors.ink.withValues(alpha: 0.1),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraction.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: ColoredBox(color: LifeColors.coral),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${formatDuration(app.dailyMs)} a day',
                style: boldType(12.5, LifeColors.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The hourglass: life outside the phone in the upper chamber, the phone's
/// years in the lower, sand pouring between. Each chamber's sand is its true
/// share of the years left, measured by area.
class _Hourglass extends StatelessWidget {
  const _Hourglass({required this.clock, required this.sand});

  final LifeClock clock;
  final Animation<double> sand;

  @override
  Widget build(BuildContext context) {
    final phone = clock.phoneYears;
    return Semantics(
      image: true,
      label:
          'Hourglass: ${years1(clock.freeYears)} years outside the phone, '
          '${years1(phone)} years to the phone',
      excludeSemantics: true,
      child: SizedBox(
        height: 288,
        child: Stack(
          children: [
            // A little left of centre, leaving room for the labels.
            Align(
              alignment: const Alignment(-0.6, 0),
              child: SizedBox(
                width: 200,
                height: 288,
                child: AnimatedBuilder(
                  animation: sand,
                  builder: (context, _) => CustomPaint(
                    painter: _GlassPainter(
                      share: clock.yearsLeft == 0 ? 0 : phone / clock.yearsLeft,
                      t: sand.value,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 36,
              child: _Label(years1(clock.freeYears), 'life outside the phone'),
            ),
            Positioned(
              right: 0,
              bottom: 36,
              child: _Label(years1(phone), 'to your phone', coral: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.value, this.label, {this.coral = false});

  final String value;
  final String label;
  final bool coral;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(
        '$value yrs',
        style: boldType(
          19,
          coral ? LifeColors.coral : LifeColors.ink,
          weight: FontWeight.w900,
        ),
      ),
      Text(label, style: boldType(12, LifeColors.muted)),
    ],
  );
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({required this.share, required this.t});

  /// The phone's share of the years left, 0 to 1.
  final double share;

  /// Where the falling sand is, 0 to 1, repeating.
  final double t;

  // The glass is drawn in a 200 by 286 box and scaled to fit.
  static const _neck = 143.0;

  static Offset _curve(double t) {
    final u = 1 - t;
    double c(double a, double b, double c, double d) =>
        u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d;
    return Offset(c(34, 34, 94, 98), c(16, 82, 122, 141));
  }

  static final List<Offset> _top = [
    for (var i = 0; i <= 120; i++) _curve(i / 120),
  ];

  /// Area of the upper chamber from its top down to [y].
  static double _areaDown(double y) {
    var a = 0.0;
    for (var i = 1; i < _top.length; i++) {
      final p0 = _top[i - 1], p1 = _top[i];
      if (p0.dy >= y) break;
      final y1 = math.min(p1.dy, y);
      final w0 = 100 - p0.dx;
      final w1 = w0 + ((100 - p1.dx) - w0) * ((y1 - p0.dy) / (p1.dy - p0.dy));
      a += (w0 + w1) * (y1 - p0.dy);
    }
    return a;
  }

  static final double _full = _areaDown(141);

  /// The depth from the top at which [area] of the chamber lies above.
  static double _levelFor(double area) {
    var lo = 16.0, hi = 141.0;
    for (var k = 0; k < 30; k++) {
      final m = (lo + hi) / 2;
      _areaDown(m) < area ? lo = m : hi = m;
    }
    return (lo + hi) / 2;
  }

  Path get _glass => Path()
    ..moveTo(34, 16)
    ..cubicTo(34, 82, 94, 122, 98, _neck)
    ..cubicTo(94, 164, 34, 204, 34, 270)
    ..lineTo(166, 270)
    ..cubicTo(166, 204, 106, 164, 102, _neck)
    ..cubicTo(106, 122, 166, 82, 166, 16)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 200, size.height / 286);
    canvas.save();
    canvas.translate((size.width - 200 * scale) / 2, 0);
    canvas.scale(scale);
    final glass = _glass;
    canvas.drawShadow(
      glass,
      LifeColors.coral.withValues(alpha: 0.6),
      12,
      false,
    );
    canvas.drawPath(glass, Paint()..color = LifeColors.glass);

    final usable = _full * 0.94;
    // Upper chamber: life outside the phone, resting on the neck.
    final upY = _levelFor(_full - usable * (1 - share));
    // Lower chamber mirrors the upper: the phone's years on the floor.
    final downY = 286 - _levelFor(usable * share);

    // The top sand sinks into a funnel over the neck as it runs out.
    final dip = math.min(10.0, (_neck - upY) * 0.5);
    final upper = Path()
      ..moveTo(0, upY)
      ..lineTo(58, upY)
      ..quadraticBezierTo(100, upY + dip * 2, 142, upY)
      ..lineTo(200, upY)
      ..lineTo(200, _neck + 2)
      ..lineTo(0, _neck + 2)
      ..close();
    // What has fallen piles into a heap under the stream.
    const heap = 10.0;
    final lower = Path()
      ..moveTo(0, 272)
      ..lineTo(0, downY)
      ..lineTo(52, downY)
      ..quadraticBezierTo(100, downY - heap * 2, 148, downY)
      ..lineTo(200, downY)
      ..lineTo(200, 272)
      ..close();

    Paint shade(List<Color> colors, double from, double to) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(Rect.fromLTRB(0, from, 200, math.max(to, from + 1)));

    canvas.save();
    canvas.clipPath(glass);
    canvas.drawPath(upper, shade(LifeColors.topSand, upY, _neck));
    canvas.drawPath(lower, shade(LifeColors.floorSand, downY - heap, 270));
    canvas.restore();

    // The falling stream, its grains moving down onto the heap's peak.
    final peak = downY - heap;
    final stream = Paint()
      ..color = LifeColors.floorSand.first
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (var y = _neck - 2 + t * 10; y < peak - 2; y += 10) {
      canvas.drawLine(
        Offset(100, y),
        Offset(100, math.min(y + 4, peak - 2)),
        stream,
      );
    }

    canvas.drawPath(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round
        ..color = LifeColors.ink.withValues(alpha: 0.85),
    );
    final cap = Paint()..color = LifeColors.pink;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 2, 172, 14),
        const Radius.circular(7),
      ),
      cap,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 270, 172, 14),
        const Radius.circular(7),
      ),
      cap,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.share != share || old.t != t;
}
