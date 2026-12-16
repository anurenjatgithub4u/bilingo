import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'mascot.dart';

const _gold = Color(0xFFFFB627);
const _green = Color(0xFF58CC02);
const _sky = Color(0xFF3FB8F5);
const _flame = Color(0xFFFF9F1C);

/// What happens after a path lesson: the ghost flies up through the clouds,
/// then the results (XP, accuracy, time) with Claim XP, then, on the day's
/// first lesson, the streak growing by one. Pops when the learner is done.
class LessonCelebration extends StatefulWidget {
  const LessonCelebration({
    super.key,
    required this.title,
    required this.subtitle,
    required this.xp,
    required this.accuracy,
    required this.elapsed,
    required this.onClaim,
    this.onDoubleXp,
    this.streak = 0,
    this.streakGrew = false,
  });

  final String title;
  final String subtitle;
  final int xp;

  /// Whole percent, 0–100.
  final int accuracy;
  final Duration elapsed;

  /// Adds the XP (doubled after a rewarded ad); called once.
  final ValueChanged<int> onClaim;

  /// Shows a rewarded ad for double XP; true when it was watched. Without it,
  /// the "2x XP" button is hidden.
  final Future<bool> Function()? onDoubleXp;

  /// The streak after this lesson, and whether this lesson extended it today.
  final int streak;
  final bool streakGrew;

  @override
  State<LessonCelebration> createState() => _LessonCelebrationState();
}

enum _Phase { flight, results, streak }

class _LessonCelebrationState extends State<LessonCelebration>
    with TickerProviderStateMixin {
  var _phase = _Phase.flight;
  bool _claimed = false;

  late final _flight =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2300),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _go(_Phase.results);
      });
  late final _results = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final _streak = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _flight.forward();
  }

  @override
  void dispose() {
    _flight.dispose();
    _results.dispose();
    _streak.dispose();
    _bob.dispose();
    super.dispose();
  }

  void _go(_Phase next) {
    if (!mounted || _phase == next) return;
    setState(() => _phase = next);
    if (next == _Phase.results) {
      HapticFeedback.lightImpact();
      _results.forward(from: 0);
    } else if (next == _Phase.streak) {
      HapticFeedback.heavyImpact();
      _streak.forward(from: 0);
    }
  }

  void _claim({bool doubled = false}) {
    if (!_claimed) {
      _claimed = true;
      widget.onClaim(doubled ? widget.xp * 2 : widget.xp);
      HapticFeedback.mediumImpact();
    }
    if (widget.streakGrew && widget.streak > 0) {
      _go(_Phase.streak);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.flight,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: switch (_phase) {
          _Phase.flight => _FlightView(
            key: const ValueKey('flight'),
            t: _flight,
            onSkip: () => _go(_Phase.results),
          ),
          _Phase.results => _ResultsView(
            key: const ValueKey('results'),
            t: _results,
            bob: _bob,
            widget: widget,
            onClaim: _claim,
            onDouble: widget.onDoubleXp == null
                ? null
                : () async {
                    final earned = await widget.onDoubleXp!();
                    if (!mounted) return;
                    _claim(doubled: earned);
                  },
          ),
          _Phase.streak => _StreakView(
            key: const ValueKey('streak'),
            t: _streak,
            bob: _bob,
            streak: widget.streak,
            onDone: () => Navigator.of(context).pop(),
          ),
        },
      ),
    );
  }
}

// ── 1. The flight ─────────────────────────────────────────────────────────

class _FlightView extends StatelessWidget {
  const _FlightView({super.key, required this.t, required this.onSkip});

  final Animation<double> t;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSkip,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B5FD9), Color(0xFF4FA8F0), Color(0xFF9EDCFF)],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: t,
            builder: (context, _) {
              final v = t.value;
              final size = Size(box.maxWidth, box.maxHeight);
              // The ghost swoops up from the bottom left and settles high.
              final rise = Curves.easeOutCubic.transform(v);
              final gx = size.width * (0.08 + 0.42 * rise) - 110;
              final gy = size.height * (1.05 - 0.62 * rise) - 110;
              // Expand: a coin not yet out is an empty box, which would
              // otherwise shrink the whole scene to nothing.
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _CloudPainter(v)),
                  ),
                  // Coins trail behind the ghost.
                  for (var i = 0; i < 5; i++)
                    _coin(size, v - 0.07 * (i + 1), i),
                  Positioned(
                    left: gx,
                    top: gy,
                    child: Transform.rotate(
                      angle: -0.25 + 0.25 * rise + math.sin(v * 9) * 0.05,
                      child: const Mascot(size: 220, mood: GhostMood.happy),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _coin(Size size, double v, int i) {
    if (v <= 0) return const SizedBox.shrink();
    final rise = Curves.easeOutCubic.transform(v.clamp(0.0, 1.0));
    final x = size.width * (0.02 + 0.42 * rise) - 10.0 * i;
    final y = size.height * (1.12 - 0.62 * rise) + 34.0 * i;
    final d = 64.0 - i * 7;
    return Positioned(
      left: x,
      top: y,
      child: Opacity(
        opacity: (1 - i * 0.15).clamp(0.2, 1.0),
        child: Transform.rotate(
          angle: v * 6 + i,
          child: Container(
            width: d,
            height: d * 0.78,
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.all(Radius.elliptical(d, d * 0.78)),
              boxShadow: const [
                BoxShadow(color: Color(0xFFD9901A), offset: Offset(0, 5)),
              ],
            ),
            child: Icon(Icons.star_rounded, color: Colors.white, size: d * 0.5),
          ),
        ),
      ),
    );
  }
}

/// Puffy clouds sliding down past the camera as the ghost climbs.
class _CloudPainter extends CustomPainter {
  _CloudPainter(this.t);

  final double t;

  static const _clouds = [
    // x (fraction), start y (fraction), scale, speed
    (0.15, 0.10, 1.25, 1.0),
    (0.80, -0.20, 1.05, 1.3),
    (0.05, -0.65, 0.9, 1.15),
    (0.70, -0.95, 1.2, 1.4),
    (0.40, 0.55, 0.75, 0.8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()..color = Colors.white;
    final shade = Paint()..color = const Color(0xFFB4DFF4);
    for (final (x, y, s, speed) in _clouds) {
      final cy = size.height * (y + t * speed * 1.1);
      final cx = size.width * x;
      final r = size.width * 0.22 * s;
      void blob(Paint p, double dy) {
        canvas
          ..drawCircle(Offset(cx, cy + dy), r, p)
          ..drawCircle(Offset(cx + r * 0.95, cy + r * 0.25 + dy), r * 0.8, p)
          ..drawCircle(Offset(cx - r * 0.9, cy + r * 0.3 + dy), r * 0.7, p)
          ..drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                cx - r * 1.5,
                cy + r * 0.2 + dy,
                cx + r * 1.7,
                cy + r * 1.0 + dy,
              ),
              Radius.circular(r * 0.4),
            ),
            p,
          );
      }

      blob(shade, r * 0.18);
      blob(white, 0);
    }
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.t != t;
}

// ── 2. The results ────────────────────────────────────────────────────────

class _ResultsView extends StatelessWidget {
  const _ResultsView({
    super.key,
    required this.t,
    required this.bob,
    required this.widget,
    required this.onClaim,
    this.onDouble,
  });

  final Animation<double> t;
  final Animation<double> bob;
  final LessonCelebration widget;
  final VoidCallback onClaim;

  /// Watch a rewarded ad for double XP; null hides the button.
  final VoidCallback? onDouble;

  Animation<double> _at(
    double from,
    double to, [
    Curve curve = Curves.easeOutBack,
  ]) => CurvedAnimation(
    parent: t,
    curve: Interval(from, to, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = widget.elapsed.inMinutes;
    final s = widget.elapsed.inSeconds % 60;
    final ghost = _at(0.0, 0.45, Curves.elasticOut);
    final title = _at(0.15, 0.45);
    final count = _at(0.45, 1.0, Curves.easeOutCubic);
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: _content(context, theme, m, s, ghost, title, count),
            ),
            // A burst of confetti over everything while the results arrive.
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: t,
                  builder: (context, _) =>
                      CustomPaint(painter: _ConfettiPainter(t.value)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    ThemeData theme,
    int m,
    int s,
    Animation<double> ghost,
    Animation<double> title,
    Animation<double> count,
  ) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          children: [
            const Spacer(),
            AnimatedBuilder(
              animation: Listenable.merge([ghost, bob]),
              builder: (context, child) => Transform.translate(
                offset: Offset(0, -10 * Curves.easeInOut.transform(bob.value)),
                child: Transform.scale(
                  scale: ghost.value.clamp(0.0, 1.2),
                  child: child,
                ),
              ),
              child: const Mascot(
                size: 210,
                talking: true,
                mood: GhostMood.love,
              ),
            ),
            const SizedBox(height: 18),
            FadeTransition(
              opacity: title,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(title),
                child: Column(
                  children: [
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: _gold,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.subtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            AnimatedBuilder(
              animation: count,
              builder: (context, _) => Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      pop: _at(0.35, 0.6),
                      label: 'TOTAL XP',
                      color: _gold,
                      icon: Icons.bolt_rounded,
                      value: '${(widget.xp * count.value).round()}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      pop: _at(0.45, 0.7),
                      label: 'ACCURACY',
                      color: _green,
                      icon: Icons.track_changes_rounded,
                      value: '${(widget.accuracy * count.value).round()}%',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      pop: _at(0.55, 0.8),
                      label: 'TIME',
                      color: _sky,
                      icon: Icons.timer_rounded,
                      value: '$m:${s.toString().padLeft(2, '0')}',
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            FadeTransition(
              opacity: _at(0.7, 1.0, Curves.easeOut),
              child: Column(
                children: [
                  if (onDouble != null) ...[
                    _ChunkyButton(
                      label: '▶  2× XP  (+${widget.xp * 2})',
                      color: _gold,
                      onPressed: onDouble!,
                    ),
                    const SizedBox(height: 10),
                  ],
                  _ChunkyButton(
                    label: 'CLAIM XP',
                    color: _sky,
                    onPressed: onClaim,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confetti thrown up from the bottom corners, tumbling down and fading.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static const _colors = [
    _gold,
    _green,
    _sky,
    Color(0xFFFF5C8A),
    Color(0xFF8B5CF6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 46; i++) {
      final left = i.isEven;
      // Launched from a bottom corner towards the middle, then gravity.
      final vx =
          (left ? 1 : -1) * (0.25 + random.nextDouble() * 0.55) * size.width;
      final vy = -(0.9 + random.nextDouble() * 0.6) * size.height;
      final g = 1.9 * size.height;
      final x0 = left ? -10.0 : size.width + 10;
      final x = x0 + vx * t;
      final y = size.height + vy * t + g * t * t / 2;
      final spin = random.nextDouble() * 10;
      paint.color = _colors[i % _colors.length].withValues(
        alpha: (1 - t) * 0.95,
      );
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(spin + t * 12 * (left ? 1 : -1));
      final w = 7 + random.nextDouble() * 6;
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: w * 0.55),
            const Radius.circular(2),
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.pop,
    required this.label,
    required this.color,
    required this.icon,
    required this.value,
  });

  final Animation<double> pop;
  final String label;
  final Color color;
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ScaleTransition(
      scale: pop,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.fromLTRB(3, 0, 3, 3),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: FittedBox(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            Container(
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: dark ? const Color(0xFF131F24) : Colors.white,
                borderRadius: BorderRadius.circular(15),
              ),
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      Icon(icon, color: color, size: 24),
                      const SizedBox(width: 4),
                      Text(
                        value,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── 3. The streak ─────────────────────────────────────────────────────────

class _StreakView extends StatelessWidget {
  const _StreakView({
    super.key,
    required this.t,
    required this.bob,
    required this.streak,
    required this.onDone,
  });

  final Animation<double> t;
  final Animation<double> bob;
  final int streak;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flame = CurvedAnimation(
      parent: t,
      curve: const Interval(0, 0.5, curve: Curves.elasticOut),
    );
    final bump = CurvedAnimation(
      parent: t,
      curve: const Interval(0.35, 0.6, curve: Curves.easeOut),
    );
    final week = CurvedAnimation(
      parent: t,
      curve: const Interval(0.55, 1, curve: Curves.easeOutBack),
    );
    final today = DateTime.now();
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              children: [
                const Spacer(),
                SizedBox(
                  height: 250,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([t, bob]),
                    builder: (context, _) {
                      final shown = bump.value < 0.5
                          ? math.max(0, streak - 1)
                          : streak;
                      final pulse = 1 + 0.18 * math.sin(bump.value * math.pi);
                      return Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          Transform.scale(
                            scale: flame.value.clamp(0.0, 1.3),
                            child: ShaderMask(
                              shaderCallback: (r) => const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFFFD43B),
                                  _flame,
                                  Color(0xFFFF5A1F),
                                ],
                              ).createShader(r),
                              child: const Icon(
                                Icons.local_fire_department_rounded,
                                size: 230,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 34,
                            child: Transform.scale(
                              scale: pulse,
                              child: Text(
                                '$shown',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 64,
                                  fontWeight: FontWeight.w900,
                                  shadows: [
                                    Shadow(
                                      color: Color(0x66000000),
                                      offset: Offset(0, 3),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // The ghost peeks round the flame, cheering.
                          Positioned(
                            right: -6,
                            top: 10 - 8 * Curves.easeInOut.transform(bob.value),
                            child: Opacity(
                              opacity: flame.value.clamp(0.0, 1.0),
                              child: const Mascot(
                                size: 110,
                                mood: GhostMood.love,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'day streak!',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: _flame,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  streak == 1
                      ? 'You started a streak. Come back tomorrow to grow it!'
                      : 'You’re on fire. Learn tomorrow to keep it going!',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedBuilder(
                  animation: week,
                  builder: (context, _) => GlassCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < 7; i++)
                          _dayDot(
                            letters[i],
                            // Days of this week covered by the streak, up to today.
                            lit:
                                i <= today.weekday - 1 &&
                                i > today.weekday - 1 - streak,
                            isToday: i == today.weekday - 1,
                            grow: week.value,
                          ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                _ChunkyButton(
                  label: 'CONTINUE',
                  color: _flame,
                  onPressed: onDone,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dayDot(
    String letter, {
    required bool lit,
    required bool isToday,
    required double grow,
  }) {
    final on = lit && (!isToday || grow > 0.6);
    return Column(
      children: [
        Text(
          letter,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isToday ? _flame : null,
          ),
        ),
        const SizedBox(height: 6),
        Transform.scale(
          scale: isToday ? 0.6 + 0.4 * grow.clamp(0.0, 1.2) : 1,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? _flame : _flame.withValues(alpha: 0.15),
            ),
            child: on
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                : null,
          ),
        ),
      ],
    );
  }
}

/// A big 3D button: a darker base shows under the face.
class _ChunkyButton extends StatefulWidget {
  const _ChunkyButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  State<_ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<_ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(widget.color);
    final base = hsl
        .withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0))
        .toColor();
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) {
          setState(() => _down = false);
          widget.onPressed();
        },
        child: SizedBox(
          height: 62,
          child: Stack(
            children: [
              Positioned.fill(
                top: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: base,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                left: 0,
                right: 0,
                top: _down ? 6 : 0,
                height: 56,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Text(
                      widget.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
