import 'package:flutter/material.dart';

/// App-wide theme mode, toggled from the Profile screen.
final ValueNotifier<ThemeMode> themeModeNotifier = ValueNotifier(
  ThemeMode.light,
);

/// The light theme's accent: sky blue on a pale sky gradient.
const Color kBrandBlue = Color(0xFF2F80FF);

/// The dark theme's accent: coral on wine, as on the app icon.
const Color kCoral = Color(0xFFFF526D);

/// Wine, the dark theme's ground, from top to bottom.
const Color kWineTop = Color(0xFF650D28);
const Color kWineBottom = Color(0xFF3D091B);

/// The accent for the current theme: blue in light, coral in dark.
Color brandAccent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? kCoral : kBrandBlue;

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? ColorScheme.fromSeed(
          seedColor: kCoral,
          brightness: brightness,
        ).copyWith(
          primary: kCoral,
          onPrimary: kWineBottom,
          surface: const Color(0xFF2A0A14),
          onSurface: const Color(0xFFFFF8F5),
          onSurfaceVariant: const Color(0xFFD9AAB6),
          surfaceContainerHigh: const Color(0xFF4A1424),
        )
      : ColorScheme.fromSeed(
          seedColor: kBrandBlue,
          brightness: brightness,
        ).copyWith(primary: kBrandBlue);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark
          ? const Color(0x33FFFFFF)
          : Colors.white.withValues(alpha: 0.85),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// Soft sky-blue gradient (light) / wine gradient (dark) behind every screen.
class GradientBackground extends StatelessWidget {
  const GradientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [kWineTop, kWineBottom, kWineBottom]
              : const [Color(0xFFC9E0FF), Color(0xFFE8F1FF), Color(0xFFF8FBFF)],
        ),
      ),
      child: child,
    );
  }
}

/// Translucent rounded card used for topics, stats and settings groups.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark
          ? const Color(0x22FFFFFF)
          : Colors.white.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
