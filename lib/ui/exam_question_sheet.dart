import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/streak.dart';
import 'revision_screen.dart';

const _violet = Color(0xFF6E4CF5);
const _green = Color(0xFF2EB67D);

/// The exam question from an unlock notification's Details: the question,
/// its answer and the explanation. It's already in today's revision, which
/// is where the learner is tested on it.
Future<void> showExamQuestion(BuildContext context, Map<String, String> q) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ExamQuestionSheet(question: q),
    );

class ExamQuestionSheet extends StatelessWidget {
  const ExamQuestionSheet({super.key, required this.question});

  /// exam, prompt, answer, explanation, kind.
  final Map<String, String> question;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final exam = learningName(question['exam'] ?? '');
    final kind = question['kind'] ?? '';
    final explanation = question['explanation'] ?? '';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              kind.isEmpty ? exam.toUpperCase() : '$exam · $kind'.toUpperCase(),
              style: theme.textTheme.labelLarge?.copyWith(
                color: _violet,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              question['prompt'] ?? '',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _green, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: _green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      question['answer'] ?? '',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (explanation.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(explanation, style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 14),
            Text(
              'It’s in today’s revision: get it right there to keep your '
              'streak going.',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _violet,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                final nav = Navigator.of(context)..pop();
                showRevision(nav.context);
              },
              child: const Text('Revise now'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('👍  Got it'),
            ),
          ],
        ),
      ),
    );
  }
}
