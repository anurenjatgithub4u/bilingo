import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/ad_service.dart';
import '../services/hearts_store.dart';
import '../services/progress_store.dart';
import '../services/streak.dart';
import '../services/word_service.dart';
import 'mascot.dart';
import 'premium_screen.dart';
import 'revision_screen.dart';
import 'progress_share.dart';

const kHeartRed = Color(0xFFFF4B5C);
const kFreezeBlue = Color(0xFF4FC3F7);
const _flame = Color(0xFFFF9F1C);

/// "2h 13m", "45m", "under a minute".
String _wait(Duration d) {
  if (d.inMinutes < 1) return 'under a minute';
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m}m' : '${m}m';
}

/// The heart count for a top bar; tapping it explains hearts.
class HeartsCounter extends StatelessWidget {
  const HeartsCounter({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: HeartsStore.instance,
    builder: (context, _) {
      final h = HeartsStore.instance;
      return Tooltip(
        message: 'Hearts',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => showHeartsSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite_rounded, color: kHeartRed, size: size),
                const SizedBox(width: 6),
                Text(
                  h.unlimited ? '∞' : '${h.hearts}',
                  style: TextStyle(
                    color: kHeartRed,
                    fontWeight: FontWeight.w800,
                    fontSize: size * 0.7,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Explains hearts and offers ways to get more. With [outOfHearts] it is
/// the stop a learner hits at zero. Returns whether there is a heart now.
Future<bool> showHeartsSheet(
  BuildContext context, {
  bool outOfHearts = false,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _HeartsSheet(outOfHearts: outOfHearts),
  );
  return HeartsStore.instance.hearts > 0;
}

class _HeartsSheet extends StatefulWidget {
  const _HeartsSheet({required this.outOfHearts});

  final bool outOfHearts;

  @override
  State<_HeartsSheet> createState() => _HeartsSheetState();
}

class _HeartsSheetState extends State<_HeartsSheet> {
  Timer? _tick;
  bool _adBusy = false;

  /// Revision words waiting; null while checking.
  int? _toRevise;

  @override
  void initState() {
    super.initState();
    // The countdown to the next heart.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    AdService.instance.preloadRewarded();
    const WordService()
        .getState()
        .then((s) => s.revisionPending, onError: (_) => 0)
        .then((n) {
          if (mounted) setState(() => _toRevise = n);
        });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _watchAd() async {
    setState(() => _adBusy = true);
    final watched = await AdService.instance.showRewarded();
    if (!mounted) return;
    setState(() => _adBusy = false);
    if (watched) {
      HapticFeedback.mediumImpact();
      HeartsStore.instance.gain();
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No ad right now. Try again soon.')),
      );
    }
  }

  Future<void> _practise() async {
    final nav = Navigator.of(context);
    nav.pop();
    // A finished revision gives a heart back (see RevisionScreen).
    await showRevision(nav.context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: HeartsStore.instance,
      builder: (context, _) {
        final h = HeartsStore.instance;
        final empty = h.hearts == 0;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Mascot(
                  size: 96,
                  mood: empty ? GhostMood.sad : GhostMood.love,
                  still: true,
                ),
                const SizedBox(height: 8),
                Text(
                  h.unlimited
                      ? 'Unlimited hearts'
                      : empty
                      ? 'Out of hearts'
                      : '${h.hearts} of ${HeartsStore.max} hearts',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < HeartsStore.max; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(
                          i < h.hearts
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: i < h.hearts
                              ? kHeartRed
                              : muted.withValues(alpha: 0.5),
                          size: 32,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  h.unlimited
                      ? 'Premium: mistakes never stop a lesson.'
                      : h.full
                      ? 'A wrong answer in a lesson costs a heart. '
                            'They come back over time.'
                      : h.hearts == HeartsStore.max - 1
                      ? 'Next heart in ${_wait(h.nextIn!)}.'
                      : 'Next heart in ${_wait(h.nextIn!)}, all '
                            '${HeartsStore.max} in '
                            '${_wait(h.nextIn! + HeartsStore.refill * (HeartsStore.max - h.hearts - 1))}.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                if (!h.unlimited && !h.full) ...[
                  const SizedBox(height: 18),
                  if ((_toRevise ?? 0) > 0)
                    _Option(
                      icon: Icons.replay_rounded,
                      color: const Color(0xFF2F80FF),
                      title: 'Practise to earn a heart',
                      subtitle: 'Finish a revision of your words',
                      onTap: _practise,
                    ),
                  _Option(
                    icon: Icons.smart_display_rounded,
                    color: kHeartRed,
                    title: _adBusy ? 'Loading the ad…' : 'Watch an ad',
                    subtitle: 'Get one heart now',
                    onTap: _adBusy ? null : _watchAd,
                  ),
                  _Option(
                    icon: Icons.all_inclusive_rounded,
                    color: kPremiumGold,
                    title: 'Unlimited hearts',
                    subtitle: 'With Premium, plus no ads',
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      showPremium(nav.context, reason: 'Unlimited hearts');
                    },
                  ),
                ],
                if (widget.outOfHearts && empty) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Wait for hearts'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The streak, its freezes, and a repair while a broken one still can be.
Future<void> showStreakSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _StreakSheet(),
    );

class _StreakSheet extends StatefulWidget {
  const _StreakSheet();

  @override
  State<_StreakSheet> createState() => _StreakSheetState();
}

class _StreakSheetState extends State<_StreakSheet> {
  bool _adBusy = false;

  @override
  void initState() {
    super.initState();
    AdService.instance.preloadRewarded();
  }

  /// A rewarded ad (free for Premium, who see none) then [reward].
  Future<void> _withAd(VoidCallback reward) async {
    setState(() => _adBusy = true);
    final watched = await AdService.instance.showRewarded();
    if (!mounted) return;
    setState(() => _adBusy = false);
    if (watched) {
      HapticFeedback.mediumImpact();
      reward();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No ad right now. Try again soon.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: ProgressStore.instance,
      builder: (context, _) {
        final p = ProgressStore.instance;
        final code = learningSubject();
        final streak = p.streakOf(code);
        final lost = p.repairableStreak(code);
        final doneToday = p.streakDoneToday(code);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 72,
                  color: streak > 0 ? _flame : muted.withValues(alpha: 0.5),
                ),
                Text(
                  streak == 1 ? '1 day streak' : '$streak day streak',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                if (streak > 0)
                  TextButton.icon(
                    onPressed: () => shareProgress(
                      context,
                      Brag.streak(streak, learningName(code)),
                    ),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('Share my streak'),
                  ),
                Text(
                  doneToday
                      ? 'Today counts. Come back tomorrow to keep it going.'
                      : 'Finish a lesson or a revision today to keep it.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                if (lost > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _flame.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _flame.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Your $lost-day streak ended',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Repair it today and keep every day of it.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _flame,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(46),
                          ),
                          onPressed: _adBusy
                              ? null
                              : () => _withAd(() => p.repairStreak(code)),
                          icon: const Icon(Icons.build_rounded),
                          label: Text(
                            _adBusy ? 'Loading…' : 'Repair my streak',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kFreezeBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < ProgressStore.maxFreezes; i++)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.ac_unit_rounded,
                                size: 30,
                                color: i < p.freezes
                                    ? kFreezeBlue
                                    : muted.withValues(alpha: 0.35),
                              ),
                            ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Streak freezes: ${p.freezes} of ${ProgressStore.maxFreezes}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'A freeze covers a day you miss, used automatically. '
                        'You earn one every ${ProgressStore.freezeEvery} days in a row.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      if (p.freezes < ProgressStore.maxFreezes) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                          ),
                          onPressed: _adBusy
                              ? null
                              : () => _withAd(p.addFreeze),
                          icon: const Icon(Icons.smart_display_rounded),
                          label: const Text('Watch an ad for a freeze'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows a waiting streak message once (a freeze used or earned), and on
/// opening offers the repair of a streak that just broke.
void showStreakNotices(BuildContext context) {
  final p = ProgressStore.instance;
  final notice = p.takeStreakNotice();
  if (notice != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.ac_unit_rounded, color: kFreezeBlue),
            const SizedBox(width: 10),
            Expanded(child: Text(notice)),
          ],
        ),
      ),
    );
  }
  if (_repairOffered) return;
  final lost = p.repairableStreak(learningSubject());
  if (lost > 0) {
    _repairOffered = true;
    showStreakSheet(context);
  }
}

/// The repair is offered once per app run, not on every visit.
bool _repairOffered = false;
