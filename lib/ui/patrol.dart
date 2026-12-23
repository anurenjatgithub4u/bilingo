import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_block_store.dart';
import '../services/arrest_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/usage_summary.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'arrest_screen.dart';
import 'bold_style.dart';
import 'mascot.dart';

export 'arrest_screen.dart' show ArrestScreen;

const _siren = Color(0xFFFF3B5C);
const _paper = Color(0xFFF4E4C1);
const _ink = Color(0xFF4A2F17);

/// The kind of block a guilty verdict sets, so a release can lift it.
const kArrestBlock = 'arrest';

/// Unblocks what a guilty verdict locked; other blocks stay.
Future<void> liftArrestLocks() async {
  final store = AppBlockStore.instance;
  for (final b in [...store.blockedApps]) {
    if (b.blockType == kArrestBlock) await store.unblockApp(b.packageName);
  }
}

/// Asks the home shell to show a tab (0 is the feed).
final shellTabRequest = ValueNotifier<int?>(null);

/// Runs Scroll Patrol: collects arrests from the background tracker, shows
/// the arrest screen for a fresh one, and puts up the evening Wanted poster.
class Patrol {
  Patrol._();

  static final Patrol instance = Patrol._();

  final _service = const WordService();
  bool _busy = false;

  /// Brings in arrests made in the background.
  Future<void> collect() async {
    final store = ArrestStore.instance;
    await store.ensureLoaded();
    try {
      for (final (at, app, minutes, package) in await _service.takeArrests()) {
        store.book(
          offence: Offence.scrolling,
          at: at,
          app: app,
          package: package,
          minutes: minutes,
        );
      }
      final (warnings, heeded) = await _service.patrolCounts();
      store.setWarnings(warnings, heeded);
    } catch (_) {
      // No native side (tests).
    }
  }

  /// On opening the app or coming back to it. [fromNotification] is a tap
  /// on the arrest notification, which always shows the screen.
  Future<void> check(
    NavigatorState navigator, {
    bool fromNotification = false,
  }) async {
    if (_busy) return;
    _busy = true;
    try {
      await collect();
      final store = ArrestStore.instance;
      final arrest = fromNotification ? store.current : store.fresh;
      if (arrest != null && navigator.mounted) {
        store.markSeen(arrest);
        await navigator.push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => ArrestScreen(arrest: arrest),
          ),
        );
        return;
      }
    } finally {
      _busy = false;
    }
  }
}

/// A jail cell: the learner, in prison stripes, behind bars that drop in
/// as [bars] goes to 1 and lift as it goes back.
class PrisonerCell extends StatelessWidget {
  const PrisonerCell({
    super.key,
    required this.bars,
    required this.name,
    this.scale = 1,
  });

  final double scale;

  final Animation<double> bars;
  final String name;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Semantics(
      label: 'You, behind bars',
      excludeSemantics: true,
      child: SizedBox(
        width: 160 * scale,
        height: 200 * scale,
        child: FittedBox(
          // A picture, so its letters keep to their size.
          child: MediaQuery.withNoTextScaling(child: _cell(initial)),
        ),
      ),
    );
  }

  Widget _cell(String initial) => Container(
    width: 160,
    height: 200,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: const Color(0xFF1B2233),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF3A4458), width: 3),
    ),
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        // Bricks on the back wall.
        const Positioned.fill(child: CustomPaint(painter: _BrickPainter())),
        // The prisoner: a striped shirt and a worried face.
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 74,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFFFFD3B6),
                shape: BoxShape.circle,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    initial,
                    style: const TextStyle(
                      color: Color(0xFF5A3A28),
                      fontWeight: FontWeight.w900,
                      fontSize: 26,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '•  •',
                    style: TextStyle(
                      color: Color(0xFF2A1A12),
                      fontSize: 14,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const SizedBox(
              width: 110,
              height: 62,
              child: CustomPaint(painter: _StripesPainter()),
            ),
          ],
        ),
        // The bars, dropping from the top.
        Positioned.fill(
          child: AnimatedBuilder(
            animation: bars,
            builder: (context, _) => CustomPaint(
              painter: _BarsPainter(
                Curves.bounceOut.transform(bars.value.clamp(0.0, 1.0)),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _BrickPainter extends CustomPainter {
  const _BrickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.5;
    const h = 18.0;
    const w = 36.0;
    for (var row = 0; row * h < size.height; row++) {
      final y = row * h;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
      final shift = row.isEven ? 0.0 : w / 2;
      for (var x = shift; x < size.width; x += w) {
        canvas.drawLine(Offset(x, y), Offset(x, y + h), line);
      }
    }
  }

  @override
  bool shouldRepaint(_BrickPainter old) => false;
}

/// Black and white prison stripes on a rounded shirt.
class _StripesPainter extends CustomPainter {
  const _StripesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shirt = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(40),
      topRight: const Radius.circular(40),
    );
    canvas.save();
    canvas.clipRRect(shirt);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final black = Paint()..color = const Color(0xFF15161B);
    for (var y = 6.0; y < size.height; y += 16) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 8), black);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripesPainter old) => false;
}

/// Steel bars and a crossbar, [drop] of the way down (0..1).
class _BarsPainter extends CustomPainter {
  _BarsPainter(this.drop);

  final double drop;

  @override
  void paint(Canvas canvas, Size size) {
    if (drop <= 0) return;
    final offset = -size.height * (1 - drop);
    const count = 5;
    final gap = size.width / (count + 1);
    final bar = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF8D96A8), Color(0xFFE9EDF4), Color(0xFF8D96A8)],
      ).createShader(Rect.fromLTWH(0, 0, 10, 1));
    for (var i = 1; i <= count; i++) {
      final x = gap * i;
      canvas.save();
      canvas.translate(x - 5, offset);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, 10, size.height),
          const Radius.circular(5),
        ),
        bar,
      );
      canvas.restore();
    }
    final cross = Paint()..color = const Color(0xFFB9C1CF);
    for (final y in [size.height * 0.22, size.height * 0.62]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, y + offset, size.width, 9),
          const Radius.circular(4),
        ),
        cross,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.drop != drop;
}

/// The evening poster for a missed daily goal: turn yourself in for XP.
class WantedPoster extends StatelessWidget {
  const WantedPoster({super.key, required this.answered, required this.goal});

  final int answered;
  final int goal;

  void _turnIn(BuildContext context) {
    final left = (goal - answered).clamp(1, ArrestStore.maxWantedBail);
    ArrestStore.instance.book(offence: Offence.goal, bail: left);
    Navigator.of(context).pop();
    // Boo's questions pay the bail.
    shellTabRequest.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final name = ProfileStore.instance.name.trim();
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
        decoration: BoxDecoration(
          color: _paper,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _ink.withValues(alpha: 0.6), width: 3),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'WANTED',
              style: TextStyle(
                color: _ink,
                fontSize: 44,
                fontWeight: FontWeight.w900,
                letterSpacing: 6,
              ),
            ),
            Container(height: 2, color: _ink.withValues(alpha: 0.5)),
            const SizedBox(height: 10),
            const Mascot(
              size: 120,
              mood: GhostMood.wink,
              style: MascotStyle.police,
            ),
            Text(
              name.isEmpty ? 'YOU' : name.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'For skipping study: $answered of $goal questions today',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ink.withValues(alpha: 0.85),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'REWARD: +${ArrestStore.wantedXp} XP FOR TURNING YOURSELF IN',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _paper,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _ink,
                foregroundColor: _paper,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => _turnIn(context),
              child: const Text(
                'Turn myself in',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: _ink),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Not today'),
            ),
          ],
        ),
      ),
    );
  }
}

/// A slim reminder over the feed while bail is being served.
class BailBanner extends StatelessWidget {
  const BailBanner({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: ArrestStore.instance,
    builder: (context, _) {
      final store = ArrestStore.instance;
      if (!store.serving) return const SizedBox.shrink();
      final total = math.max(store.bailTotal, 1);
      final paid = total - store.bailLeft;
      return Semantics(
        label:
            'Bail: ${store.bailLeft} more questions to answer, '
            '${store.bailReward} XP when free',
        excludeSemantics: true,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _siren.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _siren.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              const Text('🚨', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bail: answer ${store.bailLeft} more '
                  '${store.bailLeft == 1 ? 'question' : 'questions'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              for (var i = 0; i < total; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    i < paid ? Icons.lock_open_rounded : Icons.lock_rounded,
                    size: 16,
                    color: i < paid ? const Color(0xFF2F80FF) : _siren,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// One question answered with Boo or in a lesson, towards any bail; the
/// last one frees the learner, with their XP.
Future<void> payBailWithAnswer(BuildContext context, String lang) async {
  final xp = ArrestStore.instance.bailReward;
  if (!ArrestStore.instance.onAnswered()) return;
  ProgressStore.instance.addXp(lang, xp);
  if (context.mounted) await showReleased(context, xp);
}

/// Bail paid: the officer lets the learner go, with their XP.
Future<void> showReleased(BuildContext context, int xp) {
  HapticFeedback.mediumImpact();
  liftArrestLocks();
  return showDialog<void>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Mascot(
                size: 130,
                mood: GhostMood.happy,
                style: MascotStyle.police,
              ),
              Text(
                'Released!',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF2F80FF),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Bail paid. +$xp XP. Stay on patrol!',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Keep going'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// This week's arrests, for Your Time.
class CaseFileCard extends StatelessWidget {
  const CaseFileCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ArrestStore.instance, ProfileStore.instance]),
    builder: (context, _) {
      final store = ArrestStore.instance;
      final file = store.caseFile();
      final police = ProfileStore.instance.mascot == MascotStyle.police;
      if (!police && file.arrests == 0) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final muted = theme.colorScheme.onSurfaceVariant;
      final recent = store.arrests.reversed.take(3).toList();
      Widget stat(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      );
      return GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_police_rounded, color: _siren),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Case file',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text('7 days', style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 14),
            if (file.arrests == 0)
              Text(
                'No arrests this week. The patrol is proud of you!',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              )
            else ...[
              Row(
                children: [
                  stat('${file.arrests}', 'Arrests'),
                  stat('${file.bailPaid}', 'Bail paid'),
                  stat('${file.longestMinutes}m', 'Longest scroll'),
                ],
              ),
              if (file.topApp != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Caught most on ${file.topApp}',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ],
              const SizedBox(height: 12),
              for (final a in recent)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Icon(
                        a.offence == Offence.goal
                            ? Icons.assignment_late_rounded
                            : Icons.phone_android_rounded,
                        size: 18,
                        color: muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a.offence == Offence.goal
                              ? 'Daily goal missed'
                              : '${a.minutes}m on ${a.app}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        a.bailPaid ? 'Bail paid' : 'Pending',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: a.bailPaid ? const Color(0xFF2F80FF) : _siren,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

const kShortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "9 Nov, 7:30 pm".
String _when(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${kShortMonths[d.month - 1]}, $h:$m ${d.hour < 12 ? 'am' : 'pm'}';
}

/// The learner's record on Profile: one line when clean, the last charge while
/// serving. Tapping it lists every arrest.
class RapSheetCard extends StatelessWidget {
  const RapSheetCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ArrestStore.instance, ProfileStore.instance]),
    builder: (context, _) {
      final store = ArrestStore.instance;
      final police = ProfileStore.instance.mascot == MascotStyle.police;
      if (!police && store.totalArrests == 0) return const SizedBox.shrink();
      final dark = Theme.of(context).brightness == Brightness.dark;
      final clean = store.daysClean;
      final last = store.current;
      final (bg, fg, disc) = store.serving
          ? (dark
                ? (
                    const Color(0xFF3A1420),
                    const Color(0xFFFFC9CF),
                    const Color(0xFFFF8A94),
                  )
                : (
                    const Color(0xFFFFE3E6),
                    const Color(0xFF7A0F28),
                    const Color(0xFFB01B38),
                  ))
          : (dark
                ? (
                    const Color(0xFF4A1424),
                    const Color(0xFFFFF8F5),
                    const Color(0xFFFF526D),
                  )
                : (
                    const Color(0xFFE3EEFF),
                    const Color(0xFF1F5FCC),
                    const Color(0xFF2F80FF),
                  ));
      String n(int count, String one, String many) =>
          '$count ${count == 1 ? one : many}';
      final title = store.serving
          ? 'Serving time'
          : store.totalArrests == 0
          ? 'Clean record'
          : clean == null
          ? 'Free'
          : clean == 0
          ? 'Arrested today'
          : '${n(clean, 'day', 'days')} clean';
      final sub = store.serving
          ? last == null
                ? 'Bail is still open'
                : last.offence == Offence.goal
                ? 'Last arrest: daily goal missed'
                : 'Last arrest: ${formatDuration(last.minutes * 60000)} on '
                      '${last.app}'
          : store.totalArrests == 0
          ? 'Keep it that way.'
          : '${n(store.totalPaid, 'bail', 'bails')} paid, '
                '${n(store.heeded, 'stop', 'stops')} in time';
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showArrestHistory(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: disc,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${store.totalArrests}',
                        semanticsLabel: n(
                          store.totalArrests,
                          'arrest',
                          'arrests',
                        ),
                        style: boldType(28, bg, weight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: boldType(20, fg, weight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub,
                          style: boldType(
                            15,
                            fg,
                            weight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: fg, size: 28),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Every arrest on record, newest first.
Future<void> showArrestHistory(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) {
          final theme = Theme.of(context);
          final store = ArrestStore.instance;
          final list = store.arrests.reversed.toList();
          final muted = theme.colorScheme.onSurfaceVariant;
          const free = Color(0xFF2F80FF);
          final times = store.totalArrests == 1 ? 'time' : 'times';
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Arrest history',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${store.totalArrests} $times in jail · '
                '${store.heeded} of ${store.warnings} warnings heeded',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No arrests yet. Keep it that way!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(color: muted),
                  ),
                ),
              for (final a in list)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: (a.bailPaid ? free : _siren).withValues(
                      alpha: 0.15,
                    ),
                    child: Icon(
                      a.offence == Offence.goal
                          ? Icons.assignment_late_rounded
                          : Icons.phone_android_rounded,
                      color: a.bailPaid ? free : _siren,
                    ),
                  ),
                  title: Text(
                    a.offence == Offence.goal
                        ? 'Daily goal missed'
                        : '${a.minutes} min on ${a.app}',
                  ),
                  subtitle: Text(_when(a.at)),
                  trailing: Text(
                    a.bailPaid ? 'Released' : 'In jail',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: a.bailPaid ? free : _siren,
                    ),
                  ),
                ),
              if (store.totalArrests > list.length)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Showing the latest ${list.length}.',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
            ],
          );
        },
      ),
    );
