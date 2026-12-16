import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/ad_service.dart';
import '../services/content_packs.dart';
import '../services/missed_questions.dart';
import '../services/premium_gates.dart';
import '../services/premium_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/rating_service.dart';
import '../services/reels.dart'
    show kExamNames, kExamSections, examSection, mathsSaveId;
import '../services/streak.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'mistakes_review.dart';
import 'notifications_card.dart';
import 'premium_screen.dart';
import 'word_reminders.dart';
import 'auth_screens.dart';

/// Questions per exam lesson.
const kExamLessonSize = 5;

const _levelTitles = {
  1: 'Level 1 · Basics',
  2: 'Level 2 · Exam standard',
  3: 'Level 3 · Toughest questions',
};

const _levelColors = {
  1: Color(0xFF2F80FF),
  2: Color(0xFF7A4DFF),
  3: Color(0xFFE23A5C),
};

/// A stable id for an exam question, kept in the learned list as
/// `exam|q<hash>` so it never clashes with a word.
String examKey(ContentItem item) {
  // FNV-1a: the same on every phone and every run.
  var h = 0x811c9dc5;
  for (final c
      in '${item.prompt}\u0000${item.options[item.answer]}'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return '${item.subject}|q${h.toRadixString(36)}';
}

/// The key a missed exam question is kept under: the same one its reel
/// uses in the feed, so a miss in a lesson comes back in Reels too.
String missKey(ContentItem item) =>
    mathsSaveId(item.prompt, item.options[item.answer], 'quiz');

/// One lesson of the exam path: [items] at [level], numbered from 1.
class ExamLesson {
  const ExamLesson(this.number, this.level, this.items);
  final int number;
  final int level;
  final List<ContentItem> items;
}

/// The lessons of [exam]: easy questions first, then exam standard, then
/// the hardest, each level in a fixed mixed order so every learner's path
/// stays the same between launches.
List<ExamLesson> examLessons(String exam, List<ContentItem> items) {
  final out = <ExamLesson>[];
  final sections = [
    for (final (code, _) in kExamSections[exam] ?? const []) code,
  ];
  for (final level in const [1, 2, 3]) {
    final at = [
      for (final i in items)
        if (i.difficulty == level && !i.isOrder && i.code == null) i,
    ]..sort((a, b) => examKey(a).compareTo(examKey(b)));
    at.shuffle(math.Random(level * 7919 + exam.length));
    // Sections take turns, so a lesson mixes subjects.
    final bySection = <String, List<ContentItem>>{};
    for (final i in at) {
      bySection.putIfAbsent(examSection(i.topic ?? ''), () => []).add(i);
    }
    final order = [
      ...sections.where(bySection.containsKey),
      ...bySection.keys.where((s) => !sections.contains(s)),
    ];
    final mixed = <ContentItem>[];
    for (var round = 0; mixed.length < at.length; round++) {
      for (final s in order) {
        final list = bySection[s]!;
        if (round < list.length) mixed.add(list[round]);
      }
    }
    for (var i = 0; i + kExamLessonSize <= mixed.length; i += kExamLessonSize) {
      out.add(
        ExamLesson(
          out.length + 1,
          level,
          mixed.sublist(i, i + kExamLessonSize),
        ),
      );
    }
  }
  return out;
}

/// The Levels view for an exam: lessons of five questions, grouped by level
/// like the language path. A lesson opens when the one before is done.
class ExamPath extends StatefulWidget {
  const ExamPath({super.key, required this.exam, this.onPractise});

  final String exam;
  final VoidCallback? onPractise;

  @override
  State<ExamPath> createState() => _ExamPathState();
}

class _ExamPathState extends State<ExamPath> {
  final _store = ProfileStore.instance;
  List<ExamLesson>? _lessons;
  final _scroll = ScrollController();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
    PremiumStore.instance.addListener(_changed);
    MissedQuestions.instance.ensureLoaded().then((_) => _changed());
    _load();
  }

  @override
  void didUpdateWidget(ExamPath old) {
    super.didUpdateWidget(old);
    if (old.exam != widget.exam) {
      _lessons = null;
      _scrolled = false;
      _load();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    PremiumStore.instance.removeListener(_changed);
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final exam = widget.exam;
    await ContentPacks.instance.ensureLoaded(exam);
    if (!mounted || exam != widget.exam) return;
    setState(
      () => _lessons = examLessons(exam, ContentPacks.instance.itemsFor(exam)),
    );
  }

  bool _done(ExamLesson l) =>
      l.items.every((i) => _store.isLearned(examKey(i)));

  /// Hard (Level 3) lessons are Premium.
  bool _locked(ExamLesson l) => l.level == kHardTier && !premiumLearning;

  Future<void> _open(ExamLesson lesson) async {
    HapticFeedback.selectionClick();
    if (_locked(lesson)) {
      await showPremium(
        context,
        reason: 'Level 3, the toughest questions, is part of Premium.',
      );
      return;
    }
    final finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ExamLessonScreen(
          lesson: lesson,
          malayalam: widget.exam == 'psc' && _store.pscMalayalam,
          color: _levelColors[lesson.level]!,
        ),
      ),
    );
    if (finished == true && mounted) await askToSaveProgress(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lessons = _lessons;
    if (lessons == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final current = lessons.indexWhere((l) => !_done(l));
    final doneCount = current < 0 ? lessons.length : current;
    final rows = <Object>[];
    int? level;
    for (final l in lessons) {
      if (l.level != level) {
        level = l.level;
        rows.add(level);
      }
      rows.add(l);
    }
    if (!_scrolled && current > 3) {
      _scrolled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        // Roughly where the current lesson sits; headers are a little taller.
        final y = (current + lessons[current].level - 2) * 76.0;
        _scroll.jumpTo(math.min(y, _scroll.position.maxScrollExtent));
      });
    }
    final name = kExamNames[widget.exam] ?? widget.exam.toUpperCase();
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: rows.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            children: [
              // Today's revision comes first: it's what keeps the streak.
              const WordReminderCard(),
              // Exam questions on unlock need notifications too.
              const NotificationsGate(
                padding: EdgeInsets.only(bottom: 10),
                child: SizedBox(width: double.infinity),
              ),
              _header(theme, name, doneCount, lessons.length),
            ],
          );
        }
        final row = rows[i - 1];
        if (row is int) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _levelTitles[row]!,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: _levelColors[row],
                    ),
                  ),
                ),
                if (row == kHardTier && !premiumLearning) const _PremiumBadge(),
              ],
            ),
          );
        }
        final lesson = row as ExamLesson;
        final index = lesson.number - 1;
        final done = index < doneCount && _done(lesson);
        final locked = _locked(lesson);
        final open = !locked && (done || index == current);
        final color = _levelColors[lesson.level]!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: open
                ? color.withValues(alpha: index == current ? 0.16 : 0.08)
                : theme.colorScheme.surface.withValues(alpha: 0.6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: index == current
                    ? color
                    : theme.colorScheme.outlineVariant,
                width: index == current ? 2 : 1,
              ),
            ),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              leading: CircleAvatar(
                backgroundColor: open ? color : Colors.blueGrey.shade200,
                foregroundColor: Colors.white,
                child: done
                    ? const Icon(Icons.check_rounded)
                    : open
                    ? Text(
                        '${lesson.number}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      )
                    : const Icon(Icons.lock_outline_rounded, size: 18),
              ),
              title: Text(
                'Lesson ${lesson.number}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(_sections(lesson)),
              trailing: locked && index == current
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kPremiumGold,
                        foregroundColor: kPremiumInk,
                        // The theme's buttons fill the width; this one sits
                        // in a row.
                        minimumSize: const Size(72, 40),
                      ),
                      onPressed: () => _open(lesson),
                      icon: const Icon(Icons.lock_rounded, size: 18),
                      label: const Text('Unlock'),
                    )
                  : locked
                  ? null
                  : index == current
                  ? FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        minimumSize: const Size(72, 40),
                      ),
                      onPressed: () => _open(lesson),
                      child: const Text('Start'),
                    )
                  : done
                  ? const Icon(Icons.replay_rounded)
                  : null,
              onTap: open || (locked && index == current)
                  ? () => _open(lesson)
                  : null,
            ),
          ),
        );
      },
    );
  }

  String _sections(ExamLesson lesson) {
    final labels = {
      for (final (code, label) in kExamSections[widget.exam] ?? const [])
        code: label,
    };
    final names = {
      for (final i in lesson.items)
        labels[examSection(i.topic ?? '')] ?? examSection(i.topic ?? ''),
    };
    return '$kExamLessonSize questions · ${names.join(' · ')}';
  }

  Widget _header(ThemeData theme, String name, int done, int total) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Material(
      color: theme.colorScheme.surface.withValues(alpha: 0.8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$name practice',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$done of $total lessons done · ${total * kExamLessonSize} questions',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : done / total,
                minHeight: 8,
                color: kBrandBlue,
                backgroundColor: kBrandBlue.withValues(alpha: 0.12),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.onPractise != null)
                  OutlinedButton.icon(
                    onPressed: widget.onPractise,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Practise in Reels'),
                  ),
                MistakesButton(subject: widget.exam),
                if (widget.exam == 'psc')
                  OutlinedButton.icon(
                    onPressed: () async {
                      final malayalam = !_store.pscMalayalam;
                      await _store.setPscMalayalam(malayalam);
                      try {
                        await const WordService().update(
                          pscMalayalam: malayalam,
                        );
                      } catch (_) {
                        // No native side (tests).
                      }
                    },
                    icon: const Icon(Icons.translate_rounded),
                    label: Text(
                      _store.pscMalayalam
                          ? 'മലയാളം → English'
                          : 'English → മലയാളം',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// One exam lesson: each question with its explanation; a missed question
/// comes back at the end until it is answered right.
class ExamLessonScreen extends StatefulWidget {
  const ExamLessonScreen({
    super.key,
    required this.lesson,
    required this.malayalam,
    required this.color,
  });

  final ExamLesson lesson;
  final bool malayalam;
  final Color color;

  @override
  State<ExamLessonScreen> createState() => _ExamLessonScreenState();
}

class _Shown {
  _Shown(this.item, this.prompt, this.options, this.answer, this.explanation);
  final ContentItem item;
  final String prompt;
  final List<String> options;
  final int answer;
  final String explanation;
}

class _ExamLessonScreenState extends State<ExamLessonScreen> {
  final _random = math.Random();
  late final List<ContentItem> _queue = [...widget.lesson.items];
  final _missed = <ContentItem>{};
  final _tried = <ContentItem>{};
  int _index = 0;
  int? _picked;
  late _Shown _shown = _show(_queue.first);
  bool _finished = false;
  bool _leaving = false;

  _Shown _show(ContentItem item) {
    final ml = widget.malayalam && item.hasMalayalam;
    final options = ml ? item.optionsMl : item.options;
    final order = [for (var i = 0; i < options.length; i++) i]
      ..shuffle(_random);
    return _Shown(
      item,
      ml ? item.promptMl! : item.prompt,
      [for (final i in order) options[i]],
      order.indexOf(item.answer),
      ml ? (item.explanationMl ?? item.explanation) : item.explanation,
    );
  }

  void _answer(int i) {
    if (_picked != null) return;
    final right = i == _shown.answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() => _picked = i);
    final item = _shown.item;
    // Only the first try at a question counts; a retry at the end of the
    // lesson clears it from the mistakes list when it's right.
    if (_tried.add(item)) {
      ProfileStore.instance.recordAnswer(correct: right);
      ProgressStore.instance.record(
        item.subject,
        correct: right,
        difficulty: item.difficulty,
      );
    }
    MissedQuestions.instance.record(missKey(item), correct: right);
    if (!right) {
      _missed.add(_shown.item);
      _queue.add(_shown.item);
    }
  }

  Future<void> _next() async {
    if (_index + 1 < _queue.length) {
      setState(() {
        _index++;
        _picked = null;
        _shown = _show(_queue[_index]);
      });
      return;
    }
    await ProfileStore.instance.markLearned(widget.lesson.items.map(examKey));
    countLearningDay(widget.lesson.items.first.subject);
    RatingService.instance.recordLesson();
    if (mounted) setState(() => _finished = true);
  }

  /// Continue on the result: a natural break, so a full-screen ad may show
  /// (the app-wide limits apply). After a lesson with every question right
  /// first time a rating may be asked for instead.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    final asked = _missed.isEmpty && await RatingService.instance.ask();
    if (!asked) await AdService.instance.showAt(AdMoment.lessonDone);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.color;
    return Scaffold(
      appBar: AppBar(
        title: Text('Lesson ${widget.lesson.number}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: LinearProgressIndicator(
            value: _finished ? 1 : _index / _queue.length,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _finished ? _done(theme) : _question(theme),
        ),
      ),
    );
  }

  Widget _done(ThemeData theme) {
    final first = widget.lesson.items.length - _missed.length;
    return Padding(
      key: const ValueKey('done'),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events_rounded, size: 72, color: widget.color),
          const SizedBox(height: 16),
          Text(
            'Lesson done!',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$first of ${widget.lesson.items.length} right the first time',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 28),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: widget.color,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _leave,
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Widget _question(ThemeData theme) {
    final shown = _shown;
    final picked = _picked;
    final ml = widget.malayalam && shown.item.hasMalayalam;
    final kind = ml ? (shown.item.kindMl ?? shown.item.kind) : shown.item.kind;
    return ListView(
      key: ValueKey('q$_index'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      children: [
        Text(
          kind.toUpperCase(),
          style: theme.textTheme.labelLarge?.copyWith(
            color: widget.color,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          shown.prompt,
          locale: ml ? const Locale('ml') : null,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < shown.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _option(theme, i, shown, picked, ml),
          ),
        if (picked != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (picked == shown.answer ? Colors.green : Colors.orange)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${picked == shown.answer ? (ml ? 'ശരി! ' : 'Right! ') : (ml ? 'ശരിയുത്തരം: ${shown.options[shown.answer]}. ' : 'Answer: ${shown.options[shown.answer]}. ')}'
              '${shown.explanation}',
              locale: ml ? const Locale('ml') : null,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (picked != shown.answer)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'This one comes back at the end.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: widget.color,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _next,
            child: const Text('Next'),
          ),
        ],
      ],
    );
  }

  Widget _option(ThemeData theme, int i, _Shown shown, int? picked, bool ml) {
    final isAnswer = i == shown.answer;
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
        borderRadius: BorderRadius.circular(16),
        onTap: picked == null ? () => _answer(i) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(
                'ABCD'[i],
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: widget.color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  shown.options[i],
                  locale: ml ? const Locale('ml') : null,
                  style: theme.textTheme.bodyLarge,
                ),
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

/// "Premium" in gold, beside what it unlocks.
class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: kPremiumGold,
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_rounded, size: 14, color: kPremiumInk),
        SizedBox(width: 4),
        Text(
          'Premium',
          style: TextStyle(
            color: kPremiumInk,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}
