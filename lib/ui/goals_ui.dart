import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/goals_store.dart';
import '../services/profile_store.dart';
import 'app_theme.dart';
import 'progress_share.dart';

const _gold = Color(0xFFFFB627);

IconData achievementIcon(String id) => switch (id) {
  'streak' => Icons.local_fire_department_rounded,
  'words' => Icons.menu_book_rounded,
  'lessons' => Icons.school_rounded,
  'perfect' => Icons.gps_fixed_rounded,
  'xp' => Icons.bolt_rounded,
  'speak' => Icons.record_voice_over_rounded,
  'chat' => Icons.chat_bubble_rounded,
  _ => Icons.emoji_events_rounded,
};

Color achievementColor(String id) => switch (id) {
  'streak' => const Color(0xFFFF9F1C),
  'words' => const Color(0xFF2F80FF),
  'lessons' => const Color(0xFF7C5CFF),
  'perfect' => const Color(0xFF2EC4B6),
  'xp' => _gold,
  'speak' => const Color(0xFFFF4B8B),
  'chat' => const Color(0xFF00A6D6),
  _ => const Color(0xFF58CC02),
};

IconData _questIcon(QuestKind k) => switch (k) {
  QuestKind.xp => Icons.bolt_rounded,
  QuestKind.lessons => Icons.school_rounded,
  QuestKind.combo => Icons.whatshot_rounded,
  QuestKind.perfect => Icons.gps_fixed_rounded,
  QuestKind.revision => Icons.replay_rounded,
  QuestKind.words => Icons.menu_book_rounded,
  QuestKind.speak => Icons.mic_rounded,
  QuestKind.chat => Icons.chat_bubble_rounded,
};

/// Shows what was just earned (quests done, badges), one after another.
void showGoalNotices(BuildContext context) {
  final notices = GoalsStore.instance.takeNotices();
  if (notices.isEmpty) return;
  HapticFeedback.mediumImpact();
  final messenger = ScaffoldMessenger.of(context);
  for (final n in notices) {
    final badge = n.title.startsWith('Badge');
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            Icon(
              badge ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
              color: badge ? _gold : const Color(0xFF58CC02),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(n.detail),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Today: the daily goal and the three daily quests.
Future<void> showTodaySheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => const _TodaySheet(),
);

class _TodaySheet extends StatelessWidget {
  const _TodaySheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ListenableBuilder(
      listenable: Listenable.merge([
        GoalsStore.instance,
        ProfileStore.instance,
      ]),
      builder: (context, _) {
        final goals = GoalsStore.instance;
        final profile = ProfileStore.instance;
        final quests = goals.quests;
        final goal = profile.dailyGoal;
        final learned = profile.learnedToday;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Today',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                _Bar(
                  icon: Icons.flag_rounded,
                  color: _gold,
                  title: learned >= goal
                      ? 'Daily goal reached'
                      : 'Daily goal: $goal words',
                  value: learned,
                  target: goal,
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Daily quests',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${goals.questsDone} of ${quests.length}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '+${GoalsStore.questXp} XP each, +${GoalsStore.allQuestsXp} '
                  'more for all three. New quests every day.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: 14),
                for (final q in quests) ...[
                  _Bar(
                    icon: _questIcon(q.kind),
                    color: kBrandBlue,
                    title: q.title,
                    value: goals.progressOf(q),
                    target: q.target,
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AchievementsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.emoji_events_rounded),
                  label: const Text('See your badges'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A goal with its icon, a progress bar and the count.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.target,
  });

  final IconData icon;
  final Color color;
  final String title;
  final int value;
  final int target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = value >= target;
    final tint = done ? const Color(0xFF58CC02) : color;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(done ? Icons.check_rounded : icon, color: tint),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          end: target == 0
                              ? 0
                              : (value / target).clamp(0.0, 1.0),
                        ),
                        duration: const Duration(milliseconds: 500),
                        builder: (context, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 10,
                          color: tint,
                          backgroundColor: tint.withValues(alpha: 0.15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$value/$target',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Every badge, its level and the way to the next one.
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Badges'),
        ),
        body: ListenableBuilder(
          listenable: GoalsStore.instance,
          builder: (context, _) {
            final g = GoalsStore.instance;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                for (final a in GoalsStore.achievements)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _BadgeCard(
                      achievement: a,
                      total: g.totalOf(a),
                      level: g.levelOf(a),
                      theme: theme,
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

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({
    required this.achievement,
    required this.total,
    required this.level,
    required this.theme,
  });

  final Achievement achievement;
  final int total;
  final int level;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final earned = level > 0;
    final maxed = level >= a.tiers.length;
    final color = earned
        ? achievementColor(a.id)
        : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4);
    final next = maxed ? a.tiers.last : a.tiers[level];
    return GlassCard(
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: earned ? 1 : 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  achievementIcon(a.id),
                  color: Colors.white,
                  size: 34,
                ),
              ),
              if (earned)
                Positioned(
                  right: -6,
                  bottom: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: color, width: 2),
                    ),
                    child: Text(
                      'L$level',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  maxed
                      ? 'Top level: ${a.count(total)}'
                      : 'Next: ${a.count(next)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (total / next).clamp(0.0, 1.0),
                    minHeight: 8,
                    color: achievementColor(a.id),
                    backgroundColor: achievementColor(a.id)
                        .withValues(alpha: 0.15),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      '${total > next ? next : total}/$next',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (earned)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () =>
                            shareProgress(context, Brag.badge(a, level)),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.share_rounded, size: 16, color: color),
                              const SizedBox(width: 4),
                              Text(
                                'Share',
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
