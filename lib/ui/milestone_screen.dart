import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Every tunable of the milestone celebration in one place.
///
/// Times are in seconds on the master timeline ([total]); distances are in
/// design pixels on a 390 x 844 screen and scale with the real one.
abstract final class MilestoneTheme {
  // ---------------------------------------------------------------- colours
  static const bgTop = Color(0xFF0E0C2B);
  static const bgMid = Color(0xFF1B1650);
  static const bgBottom = Color(0xFF2E2390);
  static const gold = Color(0xFFE8C27A);
  static const goldDark = Color(0xFF8A6A2A);
  static const goldInner = Color(0xFF7C6A3E);
  static const purple = Color(0xFF6C47F5);
  static const ghostTop = Color(0xFFFFFFFF);
  static const ghostBottom = Color(0xFFD9D0F7);
  static const ghostFace = Color(0xFF2A2160);
  static const lavender = Color(0xFFB9A8FF);
  static const hairline = Color(0xFFE8E3FA);
  static const ink = Color(0xFF1A1640);
  static const inkMuted = Color(0xFF6B6584);

  // ------------------------------------------------------------- reference
  static const designWidth = 390.0;
  static const designHeight = 844.0;

  // ------------------------------------------------------------- timeline
  static const total = 3.6;
  static const glow = (0.0, 1.1);
  static const speedLines = (0.0, 1.1);
  static const flight = (0.3, 1.8);
  static const impact = 1.45;
  static const shake = (1.45, 1.95);
  static const impactRing = (1.45, 2.0);
  static const faceSwap = (1.45, 1.60);
  static const aura = (1.2, 2.0);
  static const ringDraw = (1.4, 2.9);
  static const innerRing = (1.6, 2.4);
  static const laurelStart = 1.7;
  static const laurelStagger = 0.1;
  static const laurelGrow = 0.35;
  static const dustIn = (1.6, 1.9);
  static const landed = (1.8, 2.2);
  static const sheet = (2.5, 3.3);
  static const sheetItemsStart = 2.8;
  static const sheetItemStagger = 0.12;
  static const sheetItemDuration = 0.36;

  // ----------------------------------------------------------- loops (ms)
  static const floatMs = 4500;
  static const dustMs = 4000;

  // ------------------------------------------------------------ distances
  static const ghostRestX = 0.5; // fraction of width
  static const ghostRestY = 0.33; // fraction of height
  static const ghostWidth = 112.0;
  static const ghostHeight = 128.0;
  static const launchFrom = 680.0; // below the rest spot
  static const overshoot = 46.0; // above the rest spot
  static const dip = 10.0;
  static const floatBy = 6.0;
  static const ringRadius = 104.0;
  static const innerRingRadius = 94.0;
  static const laurelRadius = 118.0;
  static const leafSize = Size(8, 20);
  static const dustRise = 130.0;
  static const trailLength = 380.0;
  static const shakeKeys = [6.0, -5.0, 3.0, -2.0];
}

/// Shown over the feed each time enough answers are right: 5, then 10, then
/// 20, then every 30.
class MilestoneScreen extends StatefulWidget {
  const MilestoneScreen({
    super.key,
    required this.correctCount,
    required this.xpEarned,
    required this.streakDays,
    required this.onContinue,
    this.goal = 5,
    this.nextGoal,
    this.onShare,
  });

  /// Right answers this milestone counted, normally [goal].
  final int correctCount;

  /// Right answers the milestone asked for, and the one after it.
  final int goal;
  final int? nextGoal;
  final int xpEarned;
  final int streakDays;

  /// Continue and close both end here.
  final VoidCallback onContinue;
  final VoidCallback? onShare;

  /// Fades the celebration in over whatever is showing.
  static Route<void> route({
    required int correctCount,
    required int xpEarned,
    required int streakDays,
    required VoidCallback onContinue,
    int goal = 5,
    int? nextGoal,
    VoidCallback? onShare,
  }) => PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 260),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) => MilestoneScreen(
      correctCount: correctCount,
      goal: goal,
      nextGoal: nextGoal,
      xpEarned: xpEarned,
      streakDays: streakDays,
      onContinue: onContinue,
      onShare: onShare,
    ),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );

  @override
  State<MilestoneScreen> createState() => _MilestoneScreenState();
}

/// A slice of the master timeline, in seconds, as a curved 0–1 animation.
Animation<double> _span(
  Animation<double> parent,
  (double, double) at, [
  Curve curve = Curves.linear,
]) => CurvedAnimation(
  parent: parent,
  curve: Interval(
    (at.$1 / MilestoneTheme.total).clamp(0.0, 1.0),
    (at.$2 / MilestoneTheme.total).clamp(0.0, 1.0),
    curve: curve,
  ),
);

class _MilestoneScreenState extends State<MilestoneScreen>
    with TickerProviderStateMixin {
  late final _master = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: MilestoneTheme.floatMs ~/ 2),
  );
  late final _dust = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: MilestoneTheme.dustMs),
  );

  late final _motion = _GhostMotion(_master);
  bool _started = false;
  bool _impacted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      // Straight to the end: no flight, no loops.
      _master.value = 1;
      _impacted = true;
      return;
    }
    _master.addListener(_onTick);
    _master.forward();
    _dust.repeat();
    _float.repeat(reverse: true);
  }

  void _onTick() {
    if (!_impacted &&
        _master.value >= MilestoneTheme.impact / MilestoneTheme.total) {
      _impacted = true;
      HapticFeedback.mediumImpact();
    }
  }

  @override
  void dispose() {
    _master.dispose();
    _float.dispose();
    _dust.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: MilestoneTheme.bgTop,
        child: LayoutBuilder(
          builder: (context, box) {
            final size = Size(box.maxWidth, box.maxHeight);
            final s = math.min(
              size.width / MilestoneTheme.designWidth,
              size.height / MilestoneTheme.designHeight,
            );
            final rest = Offset(
              size.width * MilestoneTheme.ghostRestX,
              size.height * MilestoneTheme.ghostRestY,
            );
            final safeTop = MediaQuery.of(context).padding.top;
            return Stack(
              children: [
                // The scene: background, effects, ring and ghost. It shakes
                // as one on impact.
                Positioned.fill(
                  child: Semantics(
                    label: 'Milestone reached, ${widget.goal} correct answers',
                    liveRegion: true,
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _motion.shake,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(0, _motion.shake.value * s),
                          child: child,
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _BackdropPainter(
                                  master: _master,
                                  dust: _dust,
                                  scale: s,
                                  rest: rest,
                                  still: still,
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: _SpeedLines(master: _master, scale: s),
                            ),
                            Positioned.fill(
                              child: _LaurelRing(
                                master: _master,
                                center: rest,
                                scale: s,
                              ),
                            ),
                            Positioned.fill(
                              child: _GoldDust(
                                master: _master,
                                loop: _dust,
                                center: rest,
                                scale: s,
                                still: still,
                              ),
                            ),
                            _Ghost(
                              motion: _motion,
                              float: _float,
                              rest: rest,
                              scale: s,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: safeTop + 8,
                  right: 12,
                  child: FadeTransition(
                    opacity: _span(_master, MilestoneTheme.sheet),
                    child: Semantics(
                      button: true,
                      label: 'Close',
                      excludeSemantics: true,
                      child: SizedBox.square(
                        dimension: 44,
                        child: IconButton(
                          onPressed: widget.onContinue,
                          icon: const Icon(Icons.close_rounded),
                          color: Colors.white70,
                          tooltip: 'Close',
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _ResultSheet(
                    master: _master,
                    scale: s,
                    correctCount: widget.correctCount.clamp(0, widget.goal),
                    goal: widget.goal,
                    nextGoal: widget.nextGoal,
                    xpEarned: widget.xpEarned,
                    streakDays: widget.streakDays,
                    onContinue: widget.onContinue,
                    onShare: widget.onShare,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The ghost's flight, squash, tilt and the scene shake, all on the master.
class _GhostMotion {
  _GhostMotion(Animation<double> master)
    : flight = _span(master, MilestoneTheme.flight),
      shake = TweenSequence<double>([
        for (final (i, to) in [...MilestoneTheme.shakeKeys, 0.0].indexed)
          TweenSequenceItem(
            tween: Tween(
              begin: i == 0 ? 0.0 : MilestoneTheme.shakeKeys[i - 1],
              end: to,
            ).chain(CurveTween(curve: Curves.easeInOut)),
            weight: 1,
          ),
      ]).animate(_span(master, MilestoneTheme.shake)),
      face = _span(master, MilestoneTheme.faceSwap, Curves.easeInOut),
      aura = TweenSequence<double>([
        TweenSequenceItem(
          tween: Tween(
            begin: 1.0,
            end: 1.25,
          ).chain(CurveTween(curve: Curves.easeOut)),
          weight: 1,
        ),
        TweenSequenceItem(
          tween: Tween(
            begin: 1.25,
            end: 1.0,
          ).chain(CurveTween(curve: Curves.easeInOut)),
          weight: 1,
        ),
      ]).animate(_span(master, MilestoneTheme.aura)),
      impactRing = _span(master, MilestoneTheme.impactRing, Curves.easeOut),
      landed = _span(master, MilestoneTheme.landed, Curves.easeInOut) {
    dy = _dySequence.animate(flight);
    scaleY = _scaleSequence.animate(flight);
    tilt = _tiltSequence.animate(flight);
  }

  final Animation<double> flight;
  final Animation<double> shake;
  final Animation<double> face;
  final Animation<double> aura;
  final Animation<double> impactRing;
  final Animation<double> landed;

  /// Design pixels below the rest spot (negative is above).
  late final Animation<double> dy;
  late final Animation<double> scaleY;

  /// Radians.
  late final Animation<double> tilt;

  static TweenSequenceItem<double> _leg(
    double a,
    double b,
    double weight, [
    Curve curve = Curves.easeInOut,
  ]) => TweenSequenceItem(
    tween: Tween(begin: a, end: b).chain(CurveTween(curve: curve)),
    weight: weight,
  );

  static final _dySequence = TweenSequence<double>([
    _leg(MilestoneTheme.launchFrom, 40, 42, Curves.easeOutCubic),
    _leg(40, -MilestoneTheme.overshoot, 24),
    _leg(-MilestoneTheme.overshoot, MilestoneTheme.dip, 14),
    _leg(MilestoneTheme.dip, 0, 20, Curves.easeOut),
  ]);

  // Stretched on the way up, squashed at 76 % (the impact), then even.
  static final _scaleSequence = TweenSequence<double>([
    _leg(1.0, 1.12, 10, Curves.easeOut),
    _leg(1.12, 1.12, 32),
    _leg(1.12, 1.0, 24),
    _leg(1.0, 0.93, 10, Curves.easeOut),
    _leg(0.93, 1.0, 24, Curves.easeOut),
  ]);

  static const _deg = math.pi / 180;
  static final _tiltSequence = TweenSequence<double>([
    _leg(-5 * _deg, 2 * _deg, 42, Curves.easeOutCubic),
    _leg(2 * _deg, 0, 30),
    _leg(0, 0, 28),
  ]);
}

/// The ghost with its aura, trail and impact ring.
class _Ghost extends StatelessWidget {
  const _Ghost({
    required this.motion,
    required this.float,
    required this.rest,
    required this.scale,
  });

  final _GhostMotion motion;
  final Animation<double> float;
  final Offset rest;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final w = MilestoneTheme.ghostWidth * scale;
    final h = MilestoneTheme.ghostHeight * scale;
    final bob = CurvedAnimation(parent: float, curve: Curves.easeInOut);
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: Listenable.merge([motion.flight, float]),
        builder: (context, _) {
          final lift = (bob.value - 0.5) * MilestoneTheme.floatBy;
          final dy = (motion.dy.value + lift * motion.landed.value) * scale;
          final center = rest.translate(0, dy);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TrailPainter(
                    ghost: center,
                    ghostSize: Size(w, h),
                    flight: motion.flight.value,
                    scale: scale,
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _AuraPainter(
                    center: center,
                    radius: 92 * scale * motion.aura.value,
                    ring: motion.impactRing.value,
                    ringCenter: rest,
                    scale: scale,
                  ),
                ),
              ),
              Positioned(
                left: center.dx - w / 2,
                top: center.dy - h / 2,
                width: w,
                height: h,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..rotateZ(motion.tilt.value)
                    ..scaleByDouble(
                      1 / math.sqrt(motion.scaleY.value),
                      motion.scaleY.value,
                      1,
                      1,
                    ),
                  child: CustomPaint(
                    painter: _GhostPainter(happy: motion.face.value),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A white-to-lavender ghost with a wavy hem. [happy] crossfades the face
/// from flying (0) to landed (1).
class _GhostPainter extends CustomPainter {
  _GhostPainter({required this.happy});

  final double happy;

  static Path body(Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2;
    final hem = h * 0.86;
    final path = Path()
      ..moveTo(0, r)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, hem);
    // Three soft scallops along the bottom.
    const waves = 3;
    final step = w / waves;
    for (var i = 0; i < waves; i++) {
      final x0 = w - i * step;
      path.quadraticBezierTo(x0 - step * 0.25, h, x0 - step * 0.5, hem + 2);
      path.quadraticBezierTo(x0 - step * 0.75, hem - h * 0.08, x0 - step, hem);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = body(size);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [MilestoneTheme.ghostTop, MilestoneTheme.ghostBottom],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = MilestoneTheme.gold,
    );

    final eyeY = h * 0.40;
    final eyeDx = w * 0.17;
    final cx = w / 2;
    final ink = Paint()
      ..color = MilestoneTheme.ghostFace.withValues(alpha: 1 - happy);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, w * 0.03)
      ..color = MilestoneTheme.ghostFace.withValues(alpha: 1 - happy);

    if (happy < 1) {
      // Flying: open oval eyes, set brows, a small "o".
      for (final side in [-1, 1]) {
        final eye = Offset(cx + side * eyeDx, eyeY);
        canvas.drawOval(
          Rect.fromCenter(center: eye, width: w * 0.10, height: w * 0.14),
          ink,
        );
        canvas.drawLine(
          eye.translate(-side * w * 0.07, -w * 0.15),
          eye.translate(side * w * 0.05, -w * 0.11),
          stroke,
        );
      }
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, h * 0.58),
          width: w * 0.08,
          height: w * 0.10,
        ),
        stroke,
      );
    }
    if (happy > 0) {
      final calm = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(2, w * 0.03)
        ..color = MilestoneTheme.ghostFace.withValues(alpha: happy);
      // Landed: closed happy arcs and a gentle smile.
      for (final side in [-1, 1]) {
        final eye = Offset(cx + side * eyeDx, eyeY + w * 0.02);
        canvas.drawArc(
          Rect.fromCenter(center: eye, width: w * 0.13, height: w * 0.11),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          calm,
        );
      }
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, h * 0.54),
          width: w * 0.20,
          height: w * 0.12,
        ),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        calm,
      );
    }
  }

  @override
  bool shouldRepaint(_GhostPainter old) => old.happy != happy;
}

/// A tapered lavender streak under the ghost that shrinks as it lands.
class _TrailPainter extends CustomPainter {
  _TrailPainter({
    required this.ghost,
    required this.ghostSize,
    required this.flight,
    required this.scale,
  });

  final Offset ghost;
  final Size ghostSize;
  final double flight;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (flight <= 0 || flight >= 0.77) return;
    // Long and bright on the way up; gone by the impact.
    final left = 1 - Curves.easeIn.transform(flight / 0.77);
    final length = MilestoneTheme.trailLength * scale * left;
    if (length < 1) return;
    final top = ghost.dy + ghostSize.height * 0.30;
    final half = ghostSize.width * 0.38;
    final path = Path()
      ..moveTo(ghost.dx - half, top)
      ..lineTo(ghost.dx + half, top)
      ..lineTo(ghost.dx + 2 * scale, top + length)
      ..lineTo(ghost.dx - 2 * scale, top + length)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(ghost.dx, top),
          Offset(ghost.dx, top + length),
          [
            MilestoneTheme.lavender.withValues(alpha: 0.55 * left + 0.1),
            MilestoneTheme.lavender.withValues(alpha: 0),
          ],
        ),
    );
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.ghost != ghost || old.flight != flight;
}

/// The soft glow behind the ghost and the gold ring of the impact.
class _AuraPainter extends CustomPainter {
  _AuraPainter({
    required this.center,
    required this.radius,
    required this.ring,
    required this.ringCenter,
    required this.scale,
  });

  final Offset center;
  final double radius;

  /// 0 to 1 through the impact ring's life.
  final double ring;
  final Offset ringCenter;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(center, radius, [
          MilestoneTheme.lavender.withValues(alpha: 0.38),
          MilestoneTheme.lavender.withValues(alpha: 0),
        ]),
    );
    if (ring > 0 && ring < 1) {
      final r = 60 * scale * ui.lerpDouble(0.5, 2.1, ring)!;
      canvas.drawCircle(
        ringCenter,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = MilestoneTheme.gold.withValues(alpha: 1 - ring),
      );
    }
  }

  @override
  bool shouldRepaint(_AuraPainter old) =>
      old.center != center || old.radius != radius || old.ring != ring;
}

/// The gradient, the launch glow and the twinkling stars.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.master,
    required this.dust,
    required this.scale,
    required this.rest,
    required this.still,
  }) : glow = _span(master, MilestoneTheme.glow, Curves.easeOut),
       super(repaint: Listenable.merge([master, dust]));

  final Animation<double> master;
  final Animation<double> dust;
  final Animation<double> glow;
  final double scale;
  final Offset rest;
  final bool still;

  static const _stars = [
    Offset(0.12, 0.10),
    Offset(0.84, 0.14),
    Offset(0.22, 0.47),
    Offset(0.91, 0.40),
    Offset(0.06, 0.30),
    Offset(0.70, 0.06),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            MilestoneTheme.bgTop,
            MilestoneTheme.bgMid,
            MilestoneTheme.bgBottom,
          ],
        ).createShader(rect),
    );

    final g = glow.value;
    if (g > 0 && g < 1) {
      final c = Offset(size.width / 2, size.height);
      final r = size.height * (0.25 + 0.7 * g);
      final a = math.sin(math.pi * g);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            c,
            r,
            [
              MilestoneTheme.gold.withValues(alpha: 0.55 * a),
              MilestoneTheme.purple.withValues(alpha: 0.35 * a),
              MilestoneTheme.purple.withValues(alpha: 0),
            ],
            const [0, 0.45, 1],
          ),
      );
    }

    final starPaint = Paint()..color = Colors.white;
    for (final (i, p) in _stars.indexed) {
      final t = still ? 0.5 : (dust.value + i / _stars.length) % 1;
      final a = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 2 * math.pi));
      canvas.drawCircle(
        Offset(p.dx * size.width, p.dy * size.height),
        1.2 * scale + 0.4,
        starPaint..color = Colors.white.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => false;
}

/// Six thin streaks racing down while the ghost launches.
class _SpeedLines extends StatelessWidget {
  const _SpeedLines({required this.master, required this.scale});

  final Animation<double> master;
  final double scale;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _SpeedLinesPainter(master, scale)),
  );
}

class _SpeedLinesPainter extends CustomPainter {
  _SpeedLinesPainter(this.master, this.scale)
    : t = _span(master, MilestoneTheme.speedLines),
      super(repaint: master);

  final Animation<double> master;
  final Animation<double> t;
  final double scale;

  // x as a fraction of width, length in design px, width, start delay.
  static const _lines = [
    (0.14, 210.0, 2.0, 0.00),
    (0.31, 160.0, 3.0, 0.18),
    (0.46, 240.0, 2.0, 0.08),
    (0.62, 180.0, 2.5, 0.26),
    (0.78, 230.0, 2.0, 0.12),
    (0.90, 150.0, 3.0, 0.32),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= 0 || v >= 1) return;
    for (final (x, len, width, delay) in _lines) {
      final local = ((v - delay) / (1 - delay - 0.05)).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final l = len * scale;
      final y = -l + (size.height + l) * Curves.easeIn.transform(local);
      final a = Offset(x * size.width, y);
      final b = a.translate(0, l);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(a, b, [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.7),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(_SpeedLinesPainter old) => false;
}

/// The gold ring that draws itself around the ghost, with laurel leaves.
class _LaurelRing extends StatelessWidget {
  const _LaurelRing({
    required this.master,
    required this.center,
    required this.scale,
  });

  final Animation<double> master;
  final Offset center;
  final double scale;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _LaurelPainter(master, center, scale)),
  );
}

class _LaurelPainter extends CustomPainter {
  _LaurelPainter(this.master, this.center, this.scale)
    : draw = _span(master, MilestoneTheme.ringDraw, Curves.easeInOut),
      inner = _span(master, MilestoneTheme.innerRing, Curves.easeOut),
      leaves = [
        for (var i = 0; i < 6; i++)
          _span(master, (
            MilestoneTheme.laurelStart + i * MilestoneTheme.laurelStagger,
            MilestoneTheme.laurelStart +
                i * MilestoneTheme.laurelStagger +
                MilestoneTheme.laurelGrow,
          ), Curves.easeOutBack),
      ],
      super(repaint: master);

  final Animation<double> master;
  final Animation<double> draw;
  final Animation<double> inner;
  final List<Animation<double>> leaves;
  final Offset center;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final r = MilestoneTheme.ringRadius * scale;
    final d = draw.value;
    if (d > 0) {
      // Clockwise from the top.
      final circle = Path()
        ..addArc(
          Rect.fromCircle(center: center, radius: r),
          -math.pi / 2,
          2 * math.pi - 0.0001,
        );
      final metric = circle.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * d),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = MilestoneTheme.gold,
      );
    }
    if (inner.value > 0) {
      canvas.drawCircle(
        center,
        MilestoneTheme.innerRingRadius * scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = MilestoneTheme.goldInner.withValues(alpha: inner.value),
      );
    }

    // Six pairs, bottom to top; the top of the ring stays open.
    final leaf = Paint()..color = MilestoneTheme.gold;
    final lr = MilestoneTheme.laurelRadius * scale;
    final lw = MilestoneTheme.leafSize.width * scale;
    final lh = MilestoneTheme.leafSize.height * scale;
    for (var i = 0; i < 6; i++) {
      final g = leaves[i].value;
      if (g <= 0) continue;
      final grow = ui.lerpDouble(0.2, 1, g)!;
      // Angle from straight down, sweeping up each side.
      final from = (28 + i * 24) * math.pi / 180;
      for (final side in [-1.0, 1.0]) {
        final angle = math.pi / 2 + side * from;
        final p = center + Offset(math.cos(angle), math.sin(angle)) * lr;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        // Along the ring, leaning outward a little.
        canvas.rotate(angle + math.pi / 2 + side * 0.45);
        canvas.scale(grow);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: lw, height: lh),
          leaf..color = MilestoneTheme.gold.withValues(alpha: g.clamp(0, 1)),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_LaurelPainter old) => false;
}

/// Gold motes that drift up around the ghost once it has landed.
class _GoldDust extends StatelessWidget {
  const _GoldDust({
    required this.master,
    required this.loop,
    required this.center,
    required this.scale,
    required this.still,
  });

  final Animation<double> master;
  final Animation<double> loop;
  final Offset center;
  final double scale;
  final bool still;

  @override
  Widget build(BuildContext context) {
    if (still) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _GoldDustPainter(
          show: _span(master, MilestoneTheme.dustIn),
          loop: loop,
          center: center,
          scale: scale,
        ),
      ),
    );
  }
}

class _GoldDustPainter extends CustomPainter {
  _GoldDustPainter({
    required this.show,
    required this.loop,
    required this.center,
    required this.scale,
  }) : super(repaint: Listenable.merge([show, loop]));

  final Animation<double> show;
  final Animation<double> loop;
  final Offset center;
  final double scale;

  // x offset in design px, size, phase.
  static const _motes = [
    (-118.0, 4.0, 0.00),
    (-74.0, 3.0, 0.42),
    (-40.0, 5.0, 0.18),
    (-8.0, 3.5, 0.66),
    (30.0, 4.0, 0.30),
    (64.0, 3.0, 0.82),
    (96.0, 5.0, 0.54),
    (124.0, 3.5, 0.10),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final on = show.value;
    if (on <= 0) return;
    final p = Paint();
    for (final (x, r, phase) in _motes) {
      final t = (loop.value + phase) % 1;
      final a = math.sin(math.pi * t) * on;
      final pos = center.translate(
        x * scale,
        (90 - MilestoneTheme.dustRise * t) * scale,
      );
      canvas.drawCircle(
        pos,
        r * scale / 2 + 0.5,
        p..color = MilestoneTheme.gold.withValues(alpha: a * 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_GoldDustPainter old) => false;
}

/// The white sheet with the result, stats and buttons.
class _ResultSheet extends StatelessWidget {
  const _ResultSheet({
    required this.master,
    required this.scale,
    required this.correctCount,
    required this.xpEarned,
    required this.streakDays,
    required this.onContinue,
    required this.goal,
    this.nextGoal,
    this.onShare,
  });

  final Animation<double> master;
  final double scale;
  final int correctCount;
  final int goal;
  final int? nextGoal;
  final int xpEarned;
  final int streakDays;
  final VoidCallback onContinue;
  final VoidCallback? onShare;

  TextStyle _sans(double size, {FontWeight? weight, Color? color}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: color ?? MilestoneTheme.ink,
      );

  TextStyle _serif(double size) => GoogleFonts.playfairDisplay(
    fontSize: size,
    fontWeight: FontWeight.w600,
    color: MilestoneTheme.ink,
    height: 1.1,
  );

  @override
  Widget build(BuildContext context) {
    final slide = _span(master, MilestoneTheme.sheet, Curves.easeOutQuart);
    final bottom = MediaQuery.of(context).padding.bottom;
    var item = 0;

    // Each line fades in and lifts 8 px, a beat after the one before.
    Widget stagger(Widget child) {
      final start =
          MilestoneTheme.sheetItemsStart +
          item++ * MilestoneTheme.sheetItemStagger;
      final t = _span(master, (
        start,
        math.min(
          MilestoneTheme.total,
          start + MilestoneTheme.sheetItemDuration,
        ),
      ), Curves.easeOut);
      return FadeTransition(
        opacity: t,
        child: AnimatedBuilder(
          animation: t,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, 8 * (1 - t.value)),
            child: child,
          ),
          child: child,
        ),
      );
    }

    Widget stat(String value, String label) => Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(
          children: [
            Text(value, style: _serif(28 * scale.clamp(0.85, 1.1))),
            const SizedBox(height: 4),
            Text(
              label.toUpperCase(),
              style: _sans(
                11,
                weight: FontWeight.w600,
                color: MilestoneTheme.inkMuted,
              ).copyWith(letterSpacing: 1.1),
            ),
          ],
        ),
      ),
    );

    final sheet = Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(24, 26 * scale, 24, 12 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          stagger(
            Text(
              'MILESTONE',
              style: _sans(
                11,
                weight: FontWeight.w700,
                color: MilestoneTheme.goldDark,
              ).copyWith(letterSpacing: 11 * 0.16),
            ),
          ),
          SizedBox(height: 8 * scale),
          stagger(
            Text(
              '$goal correct answers',
              textAlign: TextAlign.center,
              style: _serif(32 * scale.clamp(0.85, 1.1)),
            ),
          ),
          SizedBox(height: 8 * scale),
          stagger(
            Text(
              nextGoal == null
                  ? 'You got $correctCount right. Keep going!'
                  : 'You got $correctCount right. Next milestone: $nextGoal more.',
              textAlign: TextAlign.center,
              style: _sans(15, color: MilestoneTheme.inkMuted),
            ),
          ),
          SizedBox(height: 20 * scale),
          stagger(
            Container(
              padding: EdgeInsets.symmetric(vertical: 14 * scale),
              decoration: const BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(color: MilestoneTheme.hairline),
                ),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    stat('+$xpEarned', 'XP earned'),
                    const VerticalDivider(
                      width: 1,
                      color: MilestoneTheme.hairline,
                    ),
                    stat('$correctCount', 'Correct'),
                    const VerticalDivider(
                      width: 1,
                      color: MilestoneTheme.hairline,
                    ),
                    stat('$streakDays', 'Day streak'),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: 22 * scale),
          stagger(
            Semantics(
              button: true,
              label: 'Continue',
              excludeSemantics: true,
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: onContinue,
                  style: FilledButton.styleFrom(
                    backgroundColor: MilestoneTheme.purple,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Continue',
                    style: _sans(
                      16,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 4 * scale),
          stagger(
            Semantics(
              button: true,
              label: 'Share',
              excludeSemantics: true,
              child: TextButton.icon(
                onPressed: onShare,
                style: TextButton.styleFrom(
                  foregroundColor: MilestoneTheme.inkMuted,
                ),
                icon: const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(
                  'Share',
                  style: _sans(
                    14,
                    weight: FontWeight.w600,
                    color: MilestoneTheme.inkMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedBuilder(
      animation: slide,
      builder: (context, child) => FractionalTranslation(
        translation: Offset(0, 1.1 * (1 - slide.value)),
        child: child,
      ),
      child: sheet,
    );
  }
}
