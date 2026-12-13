import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/content_packs.dart';
import '../services/missed_questions.dart';
import '../services/premium_gates.dart';
import '../services/premium_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/reels.dart';
import '../services/streak.dart';
import '../services/vocab.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'premium_screen.dart';

/// Questions per round of the mistakes review.
const kMistakesRound = 10;

/// The key a mistake is kept under for [reel]: the word for word reels,
/// otherwise the question itself.
String mistakeKey(Reel reel) => switch (reel) {
  MeaningReel(:final word) => 'w|${word.id}',
  _ => reel.id,
};

/// Everything the learner got wrong in [subject] and hasn't got right
/// since, as questions to answer again, longest-waiting first.
Future<List<ChoiceReel>> mistakesFor(
  String subject, {
  WordService service = const WordService(),
  math.Random? random,
}) async {
  final r = random ?? math.Random();
  final missed = MissedQuestions.instance;
  await missed.ensureLoaded();
  final reels = <ChoiceReel>[];
  try {
    await ContentPacks.instance.ensureLoaded(subject);
    final malayalam = subject == 'psc' && ProfileStore.instance.pscMalayalam;
    reels.addAll(
      missed.missedAmong([
        for (final i in ContentPacks.instance.itemsFor(subject))
          if (reelFromItem(i, r, malayalam: malayalam) case final ChoiceReel q)
            q,
      ], mistakeKey),
    );
  } catch (_) {
    // No question bank for this subject.
  }
  if (kLanguageNames.containsKey(subject)) {
    try {
      final words = [
        for (final w in await service.pathWords(subject)) VocabWord(w),
      ];
      if (words.length >= 4) {
        reels.addAll([
          for (final w in missed.missedAmong(words, (w) => 'w|${w.id}'))
            meaningReelFor(w, words, r),
        ]);
      }
    } catch (_) {
      // No native side (tests).
    }
  }
  return reels;
}

/// Opens the mistakes review for [subject], or the Premium screen for a
/// free learner.
Future<void> openMistakes(BuildContext context, String subject) async {
  HapticFeedback.selectionClick();
  if (!premiumLearning) {
    await showPremium(
      context,
      reason: 'Practising your past mistakes is part of Premium.',
    );
    if (!context.mounted || !premiumLearning) return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MistakesReviewScreen(subject: subject),
    ),
  );
}

/// "Review mistakes (N)": a lock for free learners, the count for Premium.
class MistakesButton extends StatefulWidget {
  const MistakesButton({
    super.key,
    required this.subject,
    this.compact = false,
    this.color = Colors.white,
  });

  final String subject;

  /// A white icon with a count badge, sized to sit inside a coloured card.
  final bool compact;

  /// The compact icon's colour: white on a coloured card.
  final Color color;

  @override
  State<MistakesButton> createState() => _MistakesButtonState();
}

class _MistakesButtonState extends State<MistakesButton> {
  int? _count;

  @override
  void initState() {
    super.initState();
    PremiumStore.instance.addListener(_changed);
    _refresh();
  }

  @override
  void didUpdateWidget(MistakesButton old) {
    super.didUpdateWidget(old);
    if (old.subject != widget.subject) _refresh();
  }

  @override
  void dispose() {
    PremiumStore.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    final subject = widget.subject;
    final found = await mistakesFor(subject);
    if (mounted && subject == widget.subject) {
      setState(() => _count = found.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final premium = premiumLearning;
    final count = _count;
    Future<void> open() async {
      await openMistakes(context, widget.subject);
      _refresh();
    }

    if (widget.compact) {
      final label = count == null || count == 0
          ? 'Review mistakes'
          : 'Review mistakes ($count)';
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkWell(
            onTap: open,
            child: Center(
              child: Badge(
                isLabelVisible: count != null && count > 0,
                label: Text('$count'),
                backgroundColor: widget.color == Colors.white
                    ? Colors.white
                    : const Color(0xFFE23A5C),
                textColor: widget.color == Colors.white
                    ? const Color(0xFFE23A5C)
                    : Colors.white,
                child: Icon(
                  premium ? Icons.replay_rounded : Icons.lock_rounded,
                  color: widget.color,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: open,
      icon: Icon(premium ? Icons.replay_rounded : Icons.lock_rounded),
      label: Text(
        count == null || count == 0
            ? 'Review mistakes'
            : 'Review mistakes ($count)',
      ),
    );
  }
}

/// Premium: the learner's past mistakes in [subject], a round at a time.
/// A right answer clears a mistake; a wrong one comes back at the end of
/// the round and stays on the list.
class MistakesReviewScreen extends StatefulWidget {
  const MistakesReviewScreen({
    super.key,
    required this.subject,
    this.service = const WordService(),
  });

  final String subject;
  final WordService service;

  @override
  State<MistakesReviewScreen> createState() => _MistakesReviewScreenState();
}

class _MistakesReviewScreenState extends State<MistakesReviewScreen> {
  static const _color = Color(0xFFE23A5C);

  /// Mistakes not yet in a round.
  List<ChoiceReel> _waiting = const [];
  List<ChoiceReel> _queue = [];
  final _tried = <String>{};
  final _cleared = <String>{};
  bool _loading = true;
  bool _finished = false;
  int _index = 0;
  int? _picked;

  /// Questions the round started with; any after these are retries.
  int _roundSize = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await mistakesFor(widget.subject, service: widget.service);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _waiting = all;
      _startRound();
    });
  }

  void _startRound() {
    _queue = _waiting.take(kMistakesRound).toList();
    _waiting = _waiting.skip(kMistakesRound).toList();
    _roundSize = _queue.length;
    _tried.clear();
    _cleared.clear();
    _index = 0;
    _picked = null;
    _finished = false;
  }

  ChoiceReel get _shown => _queue[_index];

  void _answer(int i) {
    if (_picked != null) return;
    final reel = _shown;
    final key = mistakeKey(reel);
    final right = i == reel.answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() => _picked = i);
    MissedQuestions.instance.record(key, correct: right);
    if (_tried.add(key)) {
      ProfileStore.instance.recordAnswer(correct: right);
      ProgressStore.instance.record(
        widget.subject,
        correct: right,
        wordId: reel is MeaningReel ? reel.word.id : null,
        difficulty: reelLevel(reel),
      );
    }
    if (right) {
      _cleared.add(key);
    } else {
      _queue.add(reel);
    }
  }

  void _next() {
    setState(() {
      if (_index + 1 < _queue.length) {
        _index++;
        _picked = null;
      } else {
        _finished = true;
        countLearningDay(widget.subject);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_queue.isEmpty) {
      body = _empty(theme);
    } else if (_finished) {
      body = _done(theme);
    } else {
      body = _question(theme);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your mistakes'),
        bottom: _loading || _queue.isEmpty
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(6),
                child: LinearProgressIndicator(
                  value: _finished ? 1 : _index / _queue.length,
                  color: _color,
                  backgroundColor: _color.withValues(alpha: 0.15),
                ),
              ),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: body,
        ),
      ),
    );
  }

  Widget _empty(ThemeData theme) => Padding(
    key: const ValueKey('empty'),
    padding: const EdgeInsets.all(28),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.verified_rounded, size: 72, color: Colors.green),
        const SizedBox(height: 16),
        Text(
          'No mistakes to practise',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Anything you get wrong in lessons or Reels shows up here, '
          'until you get it right.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 28),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kBrandBlue,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Back'),
        ),
      ],
    ),
  );

  Widget _done(ThemeData theme) {
    final left =
        _waiting.length + _tried.where((k) => !_cleared.contains(k)).length;
    return Padding(
      key: const ValueKey('done'),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.emoji_events_rounded, size: 72, color: _color),
          const SizedBox(height: 16),
          Text(
            'Round done!',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_cleared.length} mistake${_cleared.length == 1 ? '' : 's'} fixed'
            '${left > 0 ? ' · $left still to practise' : ''}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 28),
          if (_waiting.isNotEmpty) ...[
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _color,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => setState(_startRound),
              child: const Text('Next round'),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _question(ThemeData theme) {
    final reel = _shown;
    final picked = _picked;
    final retry = _index >= _roundSize;
    return ListView(
      key: ValueKey('q$_index'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Text(
          (retry ? 'Try again · ${reel.kind}' : reel.kind).toUpperCase(),
          style: theme.textTheme.labelLarge?.copyWith(
            color: _color,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          reel.prompt,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < reel.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _option(theme, reel, i, picked),
          ),
        if (picked != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (picked == reel.answer ? Colors.green : Colors.orange)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${picked == reel.answer ? 'Fixed! ' : 'Answer: ${reel.options[reel.answer]}. '}'
              '${reel.explanation}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (picked != reel.answer)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'This one comes back at the end of the round.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _color,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _next,
            child: const Text('Next'),
          ),
        ],
      ],
    );
  }

  Widget _option(ThemeData theme, ChoiceReel reel, int i, int? picked) {
    final isAnswer = i == reel.answer;
    final Color border;
    Color? fill;
    if (picked == null) {
      border = theme.colorScheme.outlineVariant;
    } else if (isAnswer) {
      border = Colors.green;
      fill = Colors.green.withValues(alpha: 0.12);
    } else if (i == picked) {
      border = Colors.red;
      fill = Colors.red.withValues(alpha: 0.10);
    } else {
      border = theme.colorScheme.outlineVariant;
    }
    return Material(
      color: fill ?? theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: border,
          width: picked != null && (isAnswer || i == picked) ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: ValueKey('mistake-option-$i'),
        borderRadius: BorderRadius.circular(16),
        onTap: picked == null ? () => _answer(i) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(
                'ABCD'[i],
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: _color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(reel.options[i], style: theme.textTheme.bodyLarge),
              ),
              if (picked != null && isAnswer)
                const Icon(Icons.check_circle_rounded, color: Colors.green),
              if (picked != null && i == picked && !isAnswer)
                const Icon(Icons.cancel_rounded, color: Colors.red),
            ],
          ),
        ),
      ),
    );
  }
}
