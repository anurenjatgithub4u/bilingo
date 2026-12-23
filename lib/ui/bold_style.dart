import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The coloured top of a screen.
class HeroLook {
  const HeroLook(this.hero, this.tint, this.ring, this.pill);

  final Color hero, tint, ring, pill;

  /// The light theme's top: brand sky blue.
  static const sky = HeroLook(
    Color(0xFF2F80FF),
    Color(0xFFE3EEFF),
    Color(0xFFFFFFFF),
    Color(0xFF5A9BFF),
  );

  /// The dark theme's top: wine with coral, as on the app icon.
  static const wine = HeroLook(
    Color(0xFF650D28),
    Color(0xFFFFB0BD),
    Color(0xFFFF526D),
    Color(0xFF7E1D3A),
  );

  /// The brand top for the current theme.
  static HeroLook brand(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? wine : sky;

  static const crimson = HeroLook(
    Color(0xFF8E1230),
    Color(0xFFFFC9CF),
    Color(0xFFFF6B76),
    Color(0xFFA63A53),
  );
}

/// Sheet, text and bar colours for each theme.
class BoldPalette {
  const BoldPalette({
    required this.sheet,
    required this.ink,
    required this.muted,
    required this.soft,
    required this.accent,
    required this.urge,
    required this.urgeInk,
    required this.over,
    required this.within,
    required this.warnBg,
    required this.warnInk,
  });

  static const light = BoldPalette(
    sheet: Color(0xFFFFFFFF),
    ink: Color(0xFF16131F),
    muted: Color(0xFF676273),
    soft: Color(0xFFE3EEFF),
    accent: Color(0xFF1F6FEA),
    urge: Color(0xFFC92A41),
    urgeInk: Color(0xFFFFFFFF),
    over: Color(0xFFD8344A),
    within: Color(0xFF2F80FF),
    warnBg: Color(0xFFFFF3DC),
    warnInk: Color(0xFF6B3A00),
  );

  static const dark = BoldPalette(
    sheet: Color(0xFF2A0A14),
    ink: Color(0xFFFFF8F5),
    muted: Color(0xFFD9AAB6),
    soft: Color(0xFF4A1424),
    accent: Color(0xFFFF7A8E),
    urge: Color(0xFFFF526D),
    urgeInk: Color(0xFF3D091B),
    over: Color(0xFFFF526D),
    within: Color(0xFFFFB0BD),
    warnBg: Color(0xFF3A2A12),
    warnInk: Color(0xFFFFE0B8),
  );

  static BoldPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color sheet, ink, muted, soft, accent, urge, urgeInk, over, within;
  final Color warnBg, warnInk;
}

/// Nunito, the bold screens' typeface.
TextStyle boldType(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w800,
  double height = 1.2,
  double? spacing,
}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
  letterSpacing: spacing,
);

/// A ring filled clockwise from the top.
class RingPainter extends CustomPainter {
  const RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
    required this.width,
  });

  final double fraction;
  final Color color, track;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawOval(rect, paint);
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * math.min(1, fraction),
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// A rounded text button.
class BoldPill extends StatelessWidget {
  const BoldPill({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.semantics,
  });

  final String label;
  final Color background, foreground;
  final VoidCallback onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semantics ?? label,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: background,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 88),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(label, style: boldType(15, foreground)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The main button of a screen.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final Color background, foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      minimumSize: const Size.fromHeight(60),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      shape: const StadiumBorder(),
      textStyle: boldType(19, foreground, weight: FontWeight.w900),
    ),
    onPressed: onTap,
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// The quieter choice under a [BigButton].
class PlainButton extends StatelessWidget {
  const PlainButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: color,
      minimumSize: const Size.fromHeight(48),
      textStyle: boldType(16, color),
    ),
    onPressed: onTap,
    child: Text(label, textAlign: TextAlign.center),
  );
}
