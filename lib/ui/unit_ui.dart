import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/units.dart';
import '../services/word_service.dart';
import 'app_theme.dart';

/// The card that opens a unit on the path: its number, theme, what the
/// learner will be able to do, and its tip and phrase lesson.
class UnitHeader extends StatelessWidget {
  const UnitHeader({
    super.key,
    required this.number,
    required this.unit,
    required this.color,
    required this.phrasesDone,
    required this.onTips,
    required this.onPhrases,
  });

  /// From 1.
  final int number;
  final Unit unit;
  final Color color;
  final bool phrasesDone;
  final VoidCallback onTips;
  final VoidCallback onPhrases;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UNIT $number',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unit.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'You will be able to: ${unit.goal.toLowerCase()}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _Pill(
                icon: Icons.lightbulb_rounded,
                label: 'Tips',
                color: const Color(0xFFFFB627),
                onTap: onTips,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _Pill(
                  icon: phrasesDone
                      ? Icons.check_circle_rounded
                      : Icons.forum_rounded,
                  label: phrasesDone ? 'Phrases done' : 'Phrases',
                  color: phrasesDone ? const Color(0xFF58CC02) : color,
                  onTap: onPhrases,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color.withValues(alpha: 0.15),
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The unit's grammar tip, with examples to hear, and its phrases.
Future<void> showUnitTips(BuildContext context, Unit unit, String lang) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (context, controller) =>
            _TipsSheet(unit: unit, lang: lang, controller: controller),
      ),
    );

class _TipsSheet extends StatelessWidget {
  const _TipsSheet({
    required this.unit,
    required this.lang,
    required this.controller,
  });

  final Unit unit;
  final String lang;
  final ScrollController controller;

  void _say(String text) =>
      const WordService().speak(text, lang).catchError((_) => false);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final tip = unit.tip;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      children: [
        Row(
          children: [
            const Icon(Icons.lightbulb_rounded, color: Color(0xFFFFB627)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tip.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final p in tip.body)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              p,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
            ),
          ),
        if (tip.examples.isNotEmpty) ...[
          const SizedBox(height: 4),
          for (final (example, meaning) in tip.examples)
            _Line(
              text: example,
              meaning: meaning,
              onSpeak: () => _say(example),
            ),
        ],
        const SizedBox(height: 18),
        Text(
          'Phrases in this unit',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        for (final p in unit.phrases)
          _Line(text: p.text, meaning: p.meaning, onSpeak: () => _say(p.text)),
        const SizedBox(height: 8),
        Text(
          'Practise them with the Phrases lesson on the path.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.text,
    required this.meaning,
    required this.onSpeak,
  });

  final String text;
  final String meaning;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Listen',
            onPressed: onSpeak,
            icon: const Icon(Icons.volume_up_rounded, color: kBrandBlue),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (meaning.isNotEmpty)
                    Text(
                      meaning,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
