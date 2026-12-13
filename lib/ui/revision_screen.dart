import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/goals_store.dart';
import '../services/hearts_store.dart';
import '../services/ad_service.dart';
import '../services/premium_store.dart';
import '../services/progress_store.dart';
import '../services/reels.dart' show mathsSaveId;
import '../services/missed_questions.dart';
import '../services/streak.dart';
import '../services/word_service.dart';
import 'ad_widgets.dart';
import 'app_theme.dart';
import 'mascot.dart';

const _violet = Color(0xFF6E4CF5);
const _green = Color(0xFF2EB67D);
const _red = Color(0xFFE5484D);
const _gold = Color(0xFFFFB627);

/// XP for each word remembered at the first try.
const kRevisionXp = 2;

/// Opens today's revision.
Future<void> showRevision(
  BuildContext context, {
  WordService service = const WordService(),
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => RevisionScreen(service: service)),
);

/// One question: a word to its meaning, or a meaning to its word.
class _Question {
  _Question(this.item, {required this.toMeaning, required this.options});

  final RevisionItem item;
  final bool toMeaning;
  final List<String> options;

  String get prompt => toMeaning ? item.word : item.meaning;
  String get answer => toMeaning ? item.meaning : item.word;
}

enum _Phase { intro, quiz, result }

/// Today's words as a quiz, in three steps: what is coming, one question at
/// a time with clear feedback, and the result.
///
/// Each word is asked one way or the other; a word missed is asked again at
/// the end until it is right. Only the first answer counts towards what the
/// learner remembers.
class RevisionScreen extends StatefulWidget {
  const RevisionScreen({
    super.key,
    this.service = const WordService(),
    this.random,
  });

  final WordService service;

  /// For tests.
  final Random? random;

  @override
  State<RevisionScreen> createState() => _RevisionScreenState();
}

class _RevisionScreenState extends State<RevisionScreen> {
  late final Random _random = widget.random ?? Random();
  List<RevisionItem>? _items;
  final List<_Question> _queue = [];
  final Map<int, bool> _first = {};
  _Phase _phase = _Phase.intro;
  int _index = 0;
  String? _picked;
  int _streak = 0;
  int _bestStreak = 0;
  int _xp = 0;

  /// Words remembered per language, for doubling the XP.
  Map<String, int> _xpByLang = const {};
  bool _doubled = false;
  bool _doubling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var items = const <RevisionItem>[];
    try {
      items = await widget.service.revisionWords();
    } catch (_) {
      // No native side.
    }
    if (!mounted) return;
    setState(() {
      _items = items;
      _queue.addAll([for (final i in items) _ask(i, items)]);
    });
  }

  /// A question about [item], with wrong answers from its own list, topped
  /// up from the other words in the revision.
  _Question _ask(RevisionItem item, List<RevisionItem> all, {bool? toMeaning}) {
    if (item.exam) {
      // A question to its answer, with its own wrong options.
      final options = [...item.wrongMeanings.take(3), item.meaning]
        ..shuffle(_random);
      return _Question(item, toMeaning: true, options: options);
    }
    var way = toMeaning ?? _random.nextBool();
    List<String> wrongFor(bool meaning) {
      final own = meaning ? item.wrongMeanings : item.wrongWords;
      final answer = meaning ? item.meaning : item.word;
      final pool = [
        ...own,
        for (final o in all)
          if (o.id != item.id) meaning ? o.meaning : o.word,
      ];
      final seen = <String>{answer.toLowerCase()};
      return [
        for (final p in pool)
          if (seen.add(p.toLowerCase())) p,
      ].take(3).toList();
    }

    var wrong = wrongFor(way);
    if (wrong.isEmpty) {
      way = !way;
      wrong = wrongFor(way);
    }
    final options = [...wrong, way ? item.meaning : item.word]
      ..shuffle(_random);
    return _Question(item, toMeaning: way, options: options);
  }

  _Question? get _current => _index < _queue.length ? _queue[_index] : null;

  void _start() {
    HapticFeedback.selectionClick();
    setState(() => _phase = _Phase.quiz);
    _speakPrompt();
  }

  /// Reads a word prompt aloud, so the learner hears it as well as sees it.
  void _speakPrompt() {
    final q = _current;
    if (q == null || !q.toMeaning || q.item.exam) return;
    _say(q.item.word, q.item.lang);
  }

  void _say(String text, String lang) =>
      unawaited(widget.service.speak(text, lang).catchError((_) => false));

  void _pick(String option) {
    final q = _current;
    if (q == null || _picked != null) return;
    final correct = option == q.answer;
    final firstTry = !_first.containsKey(q.item.id);
    setState(() {
      _picked = option;
      if (correct && firstTry) {
        _streak++;
        _bestStreak = max(_bestStreak, _streak);
      } else if (!correct) {
        _streak = 0;
      }
    });
    if (correct) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
    if (firstTry) {
      _first[q.item.id] = correct;
      unawaited(
        widget.service
            .revisionAnswer(q.item.id, correct: correct)
            .catchError((_) {}),
      );
      // An exam miss also joins the mistakes review and comes back in Reels.
      if (q.item.exam) {
        MissedQuestions.instance.record(
          mathsSaveId(q.item.word, q.item.meaning, 'quiz'),
          correct: correct,
        );
      }
    }
    if (!correct) {
      // Asked again at the end, the same way round.
      _queue.add(_ask(q.item, _items!, toMeaning: q.toMeaning));
    } else {
      // Right answers move on by themselves; Continue is there for the quick.
      final at = _index;
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _index == at && _picked != null) _next();
      });
    }
  }

  void _next() {
    if (_picked == null) return;
    setState(() {
      _picked = null;
      _index++;
    });
    if (_index >= _queue.length) {
      _finish();
    } else {
      _speakPrompt();
    }
  }

  Future<void> _finish() async {
    final right = _first.values.where((v) => v).length;
    // XP goes to each word's own language.
    final byLang = <String, int>{};
    for (final i in _items!) {
      if (_first[i.id] == true) byLang[i.lang] = (byLang[i.lang] ?? 0) + 1;
    }
    for (final e in byLang.entries) {
      ProgressStore.instance.addXp(e.key, e.value * kRevisionXp);
    }
    _xpByLang = byLang;
    // A finished revision is what grows the streak, and earns a heart back.
    countLearningDay();
    HeartsStore.instance.gain();
    GoalsStore.instance.revisionDone(xp: right * kRevisionXp);
    HapticFeedback.mediumImpact();
    setState(() {
      _phase = _Phase.result;
      _xp = right * kRevisionXp;
    });
    // The result offers double XP for an ad: load it while they read.
    AdService.instance.preloadRewarded();
    try {
      await widget.service.revisionDone();
    } catch (_) {
      // No native side.
    }
  }

  /// A rewarded ad the learner asked for doubles the revision's XP.
  Future<void> _doubleXp() async {
    if (_doubled || _doubling) return;
    setState(() => _doubling = true);
    final earned = await AdService.instance.showRewarded();
    if (!mounted) return;
    if (earned) {
      for (final e in _xpByLang.entries) {
        ProgressStore.instance.addXp(e.key, e.value * kRevisionXp);
      }
    } else {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('No ad right now. Try again in a minute.'),
        ),
      );
    }
    setState(() {
      _doubling = false;
      if (earned) {
        _doubled = true;
        _xp *= 2;
      }
    });
  }

  /// Done: a natural break, so a full-screen ad may show (the app-wide
  /// limits apply), then back to where the revision was opened.
  Future<void> _done() async {
    await AdService.instance.showAt(AdMoment.revisionDone);
    if (mounted) Navigator.of(context).maybePop();
  }

  /// Leaving mid-quiz asks first. Answers so far are kept, and the revision
  /// stays ready on the Levels screen.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop revising?'),
        content: const Text(
          'Your answers so far are saved. The revision stays ready on your '
          'Levels screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Stop'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _violet,
              minimumSize: const Size(96, 44),
            ),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep going'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final inQuiz = _phase == _Phase.quiz && items != null && items.isNotEmpty;
    return PopScope(
      canPop: !inQuiz,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: GradientBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.03),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(items == null ? 'load' : _phase.name),
                child: items == null
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                    ? _empty(context)
                    : switch (_phase) {
                        _Phase.intro => _intro(context, items),
                        _Phase.quiz => _quiz(context),
                        _Phase.result => _result(context, items),
                      },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A plain top bar: close on the left, an optional title.
  Widget _topBar(
    BuildContext context, {
    String? title,
    VoidCallback? onClose,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
          onPressed: onClose ?? () => Navigator.of(context).maybePop(),
        ),
        if (title != null)
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
      ],
    ),
  );

  // ── Empty ───────────────────────────────────────────────────────────────

  Widget _empty(BuildContext context) => Column(
    children: [
      _topBar(context, title: 'Revision'),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Mascot(size: 140, mood: GhostMood.calm, still: true),
                const SizedBox(height: 12),
                Text(
                  'Nothing to revise yet',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  'Words and questions from your unlocks show up here. Your '
                  'first revision comes after 10.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  // ── Intro ───────────────────────────────────────────────────────────────

  Widget _intro(BuildContext context, List<RevisionItem> items) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final minutes = (items.length + 9) ~/ 10;
    final exam = items.any((i) => i.exam);
    final langs = {for (final i in items) i.lang.toUpperCase()}.join(' · ');
    Widget step(IconData icon, Color color, String title, String text) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      text,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
      children: [
        _topBar(context),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              const Center(
                child: Mascot(size: 130, mood: GhostMood.happy, still: true),
              ),
              const SizedBox(height: 8),
              Text(
                'Today’s revision',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                exam
                    ? 'Check which of today’s unlock questions really stuck.'
                    : 'Check which of today’s unlock words really stuck.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(
                    icon: Icons.style_rounded,
                    text: '${items.length} ${exam ? 'questions' : 'words'}',
                    color: _violet,
                  ),
                  _Pill(
                    icon: Icons.timer_outlined,
                    text: 'about $minutes min',
                    color: _violet,
                  ),
                  _Pill(
                    icon: Icons.translate_rounded,
                    text: exam
                        ? {for (final i in items) learningName(i.lang)}
                              .join(' · ')
                        : langs,
                    color: _violet,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: [
                    step(
                      Icons.touch_app_rounded,
                      _violet,
                      'Pick the right answer',
                      exam
                          ? 'The questions you saw on unlock today.'
                          : 'A word to its meaning, or a meaning to its word.',
                    ),
                    step(
                      Icons.replay_rounded,
                      _red,
                      'Misses come back',
                      exam
                          ? 'A question you miss is asked again at the end, '
                                'and in your next revision.'
                          : 'A word you miss is asked again at the end.',
                    ),
                    step(
                      Icons.bolt_rounded,
                      const Color(0xFFE08A00),
                      '+$kRevisionXp XP ${exam ? 'a question' : 'a word'}',
                      exam
                          ? 'And a finished revision keeps your streak going.'
                          : 'For every word you get right the first time. '
                                'A finished revision keeps your streak going.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _violet),
            onPressed: _start,
            child: const Text(
              'Start revision',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  // ── Quiz ────────────────────────────────────────────────────────────────

  Widget _quiz(BuildContext context) {
    final q = _current;
    if (q == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final total = _queue.length;
    final picked = _picked;
    final answered = picked != null;
    final correct = answered && picked == q.answer;
    final retry = _first.containsKey(q.item.id) && !answered;
    final secondGo = _first[q.item.id] == false;

    return Column(
      children: [
        // Close · progress · streak
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: _confirmLeave,
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(
                      end: total == 0
                          ? 0
                          : (_index + (answered ? 1 : 0)) / total,
                    ),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      color: _violet,
                      backgroundColor: _violet.withValues(alpha: 0.15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _streak >= 2 ? 1 : 0,
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFFFF7A1A),
                      size: 20,
                    ),
                    Text(
                      '$_streak',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFF7A1A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            children: [
              Row(
                children: [
                  _Pill(
                    text: q.item.exam
                        ? learningName(q.item.lang)
                        : q.item.lang.toUpperCase(),
                    color: _violet,
                    dense: true,
                  ),
                  if (secondGo) ...[
                    const SizedBox(width: 6),
                    const _Pill(
                      icon: Icons.replay_rounded,
                      text: 'Second go',
                      color: _red,
                      dense: true,
                    ),
                  ],
                  const Spacer(),
                  Text(
                    '${_index + 1} of $total',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  children: [
                    Text(
                      retry
                          ? 'One more try'
                          : q.item.exam
                          ? 'Do you remember the answer?'
                          : q.toMeaning
                          ? 'What does this mean?'
                          : 'Which word means this?',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: retry ? _red : muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      q.prompt,
                      textAlign: TextAlign.center,
                      style:
                          (q.toMeaning && !q.item.exam
                                  ? theme.textTheme.headlineMedium
                                  : theme.textTheme.titleLarge)
                              ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    if (answered && q.item.explanation.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        q.item.explanation,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                    if (q.toMeaning && !q.item.exam) ...[
                      const SizedBox(height: 8),
                      IconButton.filledTonal(
                        tooltip: 'Listen',
                        onPressed: () => _say(q.item.word, q.item.lang),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (final (i, o) in q.options.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _Option(
                    letter: String.fromCharCode(65 + i),
                    text: o,
                    state: !answered
                        ? _OptionState.open
                        : o == q.answer
                        ? _OptionState.right
                        : o == picked
                        ? _OptionState.wrong
                        : _OptionState.faded,
                    onTap: () => _pick(o),
                  ),
                ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.topCenter,
            child: child,
          ),
          child: answered
              ? _Feedback(
                  key: ValueKey('fb$_index'),
                  correct: correct,
                  answer: q.answer,
                  xp: correct && !secondGo ? kRevisionXp : 0,
                  streak: _streak,
                  onContinue: _next,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  // ── Result ──────────────────────────────────────────────────────────────

  Widget _result(BuildContext context, List<RevisionItem> items) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final right = _first.values.where((v) => v).length;
    final missed = [
      for (final i in items)
        if (_first[i.id] == false) i,
    ];
    final share = items.isEmpty ? 0.0 : right / items.length;
    final good = share >= 0.8;
    final ringColor = good
        ? _green
        : share >= 0.5
        ? _gold
        : _red;

    return Column(
      children: [
        _topBar(context, onClose: _done),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Center(
                child: SizedBox(
                  width: 168,
                  height: 168,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: share),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, child) => Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: v,
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            color: ringColor,
                            backgroundColor: ringColor.withValues(alpha: 0.15),
                          ),
                        ),
                        child!,
                      ],
                    ),
                    child: Mascot(
                      size: 110,
                      mood: good ? GhostMood.love : GhostMood.happy,
                      still: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$right/${items.length} remembered',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                missed.isEmpty
                    ? 'Every word, first try!'
                    : good
                    ? 'Great memory. The ones you missed come back next time.'
                    : 'Keep going: the ones you missed come back next time.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      value: '$right',
                      label: 'Remembered',
                      color: _green,
                      icon: Icons.check_circle_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      value: '${missed.length}',
                      label: 'To practise',
                      color: _red,
                      icon: Icons.replay_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(
                      value: '$_bestStreak',
                      label: 'Best streak',
                      color: const Color(0xFFFF7A1A),
                      icon: Icons.local_fire_department_rounded,
                    ),
                  ),
                ],
              ),
              if (_xp > 0) ...[const SizedBox(height: 12), _xpCard(context)],
              if (missed.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Words to work on',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final m in missed)
                        ListTile(
                          title: Text(
                            m.word,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(m.meaning),
                          trailing: IconButton(
                            tooltip: 'Listen',
                            icon: const Icon(Icons.volume_up_rounded),
                            onPressed: () => _say(m.word, m.lang),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              // Shows nothing when ads are off (Premium, first session, no
              // consent).
              const Padding(
                padding: EdgeInsets.only(top: 20),
                child: Center(child: NativeAdCard()),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _violet),
            onPressed: _done,
            child: const Text(
              'Done',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  /// The XP earned, with the offer to double it.
  Widget _xpCard(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: _gold.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _gold.withValues(alpha: 0.5)),
    ),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.bolt_rounded, color: Color(0xFFE08A00), size: 26),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _doubled ? '+$_xp XP · doubled' : '+$_xp XP',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFE08A00),
                ),
              ),
            ),
          ],
        ),
        if (!_doubled) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: const Color(0xFF3A2500),
              minimumSize: const Size.fromHeight(46),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: _doubling ? null : _doubleXp,
            icon: _doubling
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_circle_fill_rounded),
            label: Text(
              PremiumStore.instance.isPremium
                  ? 'Double my XP'
                  : 'Watch an ad · Double my XP',
            ),
          ),
        ],
      ],
    ),
  );
}

/// The panel that slides up after an answer: right or not, the right
/// answer, and Continue.
class _Feedback extends StatelessWidget {
  const _Feedback({
    super.key,
    required this.correct,
    required this.answer,
    required this.xp,
    required this.streak,
    required this.onContinue,
  });

  final bool correct;
  final String answer;
  final int xp;
  final int streak;
  final VoidCallback onContinue;

  static const _praise = ['Nice!', 'Correct!', 'You got it!', 'Spot on!'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = correct ? _green : _red;
    final base = dark ? kWineBottom : Colors.white;
    final title = correct
        ? (streak >= 3 ? '$streak in a row!' : _praise[answer.length % 4])
        : 'Not quite';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.16), base),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: color.withValues(alpha: 0.6))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                color: color,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (xp > 0)
                Text(
                  '+$xp XP',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFE08A00),
                  ),
                ),
            ],
          ),
          if (!correct) ...[
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Answer: '),
                  TextSpan(
                    text: answer,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 2),
            Text(
              'It comes back at the end.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              minimumSize: const Size.fromHeight(50),
            ),
            onPressed: onContinue,
            child: const Text(
              'Continue',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String text;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: dense ? 8 : 12,
      vertical: dense ? 3 : 6,
    ),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: dense ? 14 : 16, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: dense ? 11 : 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.color,
    required this.icon,
  });

  final String value;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

enum _OptionState { open, right, wrong, faded }

class _Option extends StatelessWidget {
  const _Option({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final (border, fill, icon) = switch (state) {
      _OptionState.right => (
        _green,
        _green.withValues(alpha: 0.16),
        Icons.check_circle_rounded,
      ),
      _OptionState.wrong => (
        _red,
        _red.withValues(alpha: 0.14),
        Icons.cancel_rounded,
      ),
      _ => (
        theme.colorScheme.outlineVariant.withValues(alpha: dark ? 0.4 : 1),
        dark ? const Color(0x1FFFFFFF) : Colors.white.withValues(alpha: 0.9),
        null,
      ),
    };
    final open = state == _OptionState.open;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: state == _OptionState.faded ? 0.45 : 1,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: open ? 1 : 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: open
                          ? _violet.withValues(alpha: 0.12)
                          : border.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      letter,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: open ? _violet : border,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (icon != null) Icon(icon, color: border),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
