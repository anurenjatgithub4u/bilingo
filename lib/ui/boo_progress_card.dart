import 'package:flutter/material.dart';

import '../services/boo_progress.dart';
import 'app_theme.dart';

/// How the learner is doing with Boo in [lang]: lessons, words, tests,
/// accuracy, and the words to work on. Updates as they learn.
class BooProgressCard extends StatelessWidget {
  const BooProgressCard({super.key, required this.lang, this.color});

  final String lang;

  /// The card's background; the theme's surface when null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: BooProgress.instance,
      builder: (context, _) {
        final store = BooProgress.instance;
        final s = store.statsOf(lang);
        final weak = store.weakWords(lang, limit: 4);
        Widget stat(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: brandAccent(context),
                ),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: color ?? theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your progress with Boo',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              if (s.lessons == 0 && s.answers == 0)
                Text(
                  'Learn your first lesson with Boo to see your progress here.',
                  style: theme.textTheme.bodyMedium,
                )
              else ...[
                Row(
                  children: [
                    stat('${s.lessons}', 'lessons'),
                    stat('${s.wordsTaught}', 'words taught'),
                    stat(
                      s.accuracy == null ? '–' : '${s.accuracy}%',
                      'right answers',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    stat('${s.testsPassed}/${s.tests}', 'tests passed'),
                    stat('${s.strong}', 'words strong'),
                    stat('${s.due}', 'to revise'),
                  ],
                ),
                if (weak.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Words to work on',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final key in weak)
                        Chip(
                          label: Text(key.substring(key.indexOf('|') + 1)),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
