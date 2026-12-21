import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/analytics.dart';

import 'app_theme.dart';
import 'mascot.dart';
import 'premium_screen.dart';

/// Shown when a free learner wants to type to the tutor: what Premium adds
/// to the chat, and the way to it.
Future<void> showTutorUpgrade(BuildContext context) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => const _TutorUpgrade(),
  );
}

class _TutorUpgrade extends StatelessWidget {
  const _TutorUpgrade();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    const gold = Color(0xFFFFB020);
    TableRow row(String what, String free, String premium) => TableRow(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Text(what, style: theme.textTheme.bodyMedium),
        ),
        Text(
          free,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
        Text(
          premium,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
    final label = theme.textTheme.labelSmall?.copyWith(
      fontWeight: FontWeight.w900,
      color: muted,
    );
    // Scrolls on short phones and with large text.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Mascot(size: 60, mood: GhostMood.happy),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Want to ask your own questions?',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Chat freely with Word Boo in Premium.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: gold.withValues(alpha: 0.08),
                border: Border.all(color: gold, width: 2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Table(
                columnWidths: const {
                  0: FlexColumnWidth(),
                  1: FixedColumnWidth(76),
                  2: FixedColumnWidth(84),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    children: [
                      const SizedBox.shrink(),
                      Text('FREE', textAlign: TextAlign.center, style: label),
                      Text(
                        'PREMIUM',
                        textAlign: TextAlign.center,
                        style: label,
                      ),
                    ],
                  ),
                  row('Daily challenges', 'Yes', 'Yes'),
                  row('Ask anything', '–', 'Yes'),
                  row('Corrections as you type', '–', 'Yes'),
                  row('Roleplay chats', '–', 'All'),
                  row('Extra rounds', 'With ads', 'Unlimited'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: brandAccent(context),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Analytics.log('word_boo_try_premium');
                final nav = Navigator.of(context)..pop();
                nav.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PremiumScreen(
                      reason: 'Chat freely with Word Boo',
                    ),
                  ),
                );
              },
              child: const Text('Try Premium'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }
}
