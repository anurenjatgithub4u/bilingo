import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/placement.dart';
import '../services/profile_store.dart';
import '../services/sound_service.dart';
import '../services/vocab.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'mascot.dart';

/// Finds the learner's level in [lang] with a few questions, then starts
/// their path there. Pops true when a level was saved.
class PlacementScreen extends StatefulWidget {
  const PlacementScreen({super.key, required this.lang, required this.words});

  final String lang;

  /// The language's path words, which carry their levels.
  final List<ShownWord> words;

  @override
  State<PlacementScreen> createState() => _PlacementScreenState();
}

class _PlacementScreenState extends State<PlacementScreen> {
  late final PlacementTest _test = PlacementTest(widget.words);

  /// The option just tapped, shown right or wrong for a moment.
  ShownWord? _picked;

  String get _language => kLanguageNames[widget.lang] ?? widget.lang;

  void _pick(ShownWord? option) {
    if (_picked != null || _test.done) return;
    final right = option?.key == _test.question.key;
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    SoundService.play(right ? Sfx.correct : Sfx.wrong);
    setState(() => _picked = option ?? _test.question);
    Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      // "I don't know" counts as a miss.
      _test.answer(option ?? _wrongOption());
      setState(() => _picked = null);
      if (_test.done) SoundService.play(Sfx.complete);
    });
  }

  ShownWord _wrongOption() =>
      _test.options.firstWhere((o) => o.key != _test.question.key);

  Future<void> _start() async {
    await ProfileStore.instance.setPlacement(widget.lang, _test.startLevel);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => GradientBackground(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: _test.done ? _result(context) : _question(context)),
    ),
  );

  Widget _question(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final q = _test.question;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context, false),
                icon: const Icon(Icons.close_rounded),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _test.asked / _test.total,
                    minHeight: 14,
                    color: kBrandBlue,
                    backgroundColor: muted.withValues(alpha: 0.15),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              Text(
                '${kLevelNames[_test.level]} · what does it mean?',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                q.headword,
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 28),
              for (final o in _test.options)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Choice(
                    text: o.meaning,
                    state: _picked == null
                        ? null
                        : o.key == q.key
                        ? true
                        : o.key == _picked!.key
                        ? false
                        : null,
                    onTap: () => _pick(o),
                  ),
                ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: () => _pick(null),
                  child: const Text("I don't know"),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _result(BuildContext context) {
    final theme = Theme.of(context);
    final level = _test.startLevel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        children: [
          const Spacer(),
          Mascot(size: 150, mood: level > 1 ? GhostMood.love : GhostMood.happy),
          const SizedBox(height: 18),
          Text(
            level > 1
                ? 'You know some $_language!'
                : 'Let\'s start at the beginning',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            level > 1
                ? 'Your path starts at ${kLevelNames[level]}. The lessons '
                      'before it stay open if you want them.'
                : 'Beginner lessons will build it up from the first words.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kBrandBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _start,
            child: Text('Start at ${kLevelNames[level]}'),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.text, required this.state, required this.onTap});

  final String text;

  /// True right, false a wrong pick, null not shown yet.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = switch (state) {
      true => const Color(0xFF2F80FF),
      false => const Color(0xFFE5484D),
      null => theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
    };
    return Material(
      color: state == null
          ? theme.colorScheme.surface.withValues(alpha: 0.6)
          : color.withValues(alpha: 0.15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color, width: 2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Text(text, style: theme.textTheme.bodyLarge),
        ),
      ),
    );
  }
}
