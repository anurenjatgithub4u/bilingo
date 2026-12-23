import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/profile_store.dart';
import '../services/speech_service.dart';
import '../services/progress_store.dart';
import '../services/streak.dart';
import '../services/vocab.dart';
import '../services/word_service.dart';
import '../services/ad_service.dart';
import '../services/answer_check.dart';
import '../services/goals_store.dart';
import '../services/hearts_store.dart';
import '../services/rating_service.dart';
import '../services/sound_service.dart';
import 'app_theme.dart';
import 'lesson_celebration.dart';
import 'mascot.dart';
import 'patrol.dart';
import 'streak_hearts.dart';

part 'lesson_exercises.dart';

const _good = Color(0xFF2F80FF);
const _bad = Color(0xFFE5484D);

/// One screen of a lesson: meet a new word, or answer a multiple-choice question.
sealed class _Step {}

class _Intro extends _Step {
  _Intro(this.word);
  final ShownWord word;
}

class _Question extends _Step {
  _Question(this.word, this.options, {required this.reverse});

  final ShownWord word;

  /// False: show the word, pick its meaning. True: show the meaning, pick the word.
  final bool reverse;
  final List<ShownWord> options;
}

/// Hear the word, pick it from written choices.
class _Listen extends _Step {
  _Listen(this.word, this.options);
  final ShownWord word;
  final List<ShownWord> options;
}

/// See the meaning, type the word.
class _Typing extends _Step {
  _Typing(this.word);
  final ShownWord word;
}

/// The word's example sentence with the word left out; pick it.
class _Fill extends _Step {
  _Fill(this.word, this.before, this.blank, this.after, this.options);
  final ShownWord word;
  final String before, blank, after;
  final List<ShownWord> options;
}

/// Say the word aloud.
class _Speak extends _Step {
  _Speak(this.word);
  final ShownWord word;
}

/// Match the lesson's words to their meanings.
class _Pairs extends _Step {
  _Pairs(this.words);
  final List<ShownWord> words;
}

/// Build the word's example sentence from word chips.
class _Build extends _Step {
  _Build(this.word, this.answer, this.bank, this.translation, this.ordered);
  final ShownWord word;
  final List<String> answer, bank;
  final String? translation;

  /// Just the sentence's own words, shuffled: used when there is nothing to
  /// hear or translate, so no extra word makes it a guess.
  final List<String> ordered;
}

/// A lesson from the learning path. In learn mode every word is introduced, then
/// asked about; wrong answers come back at the end. In [test] mode (a level
/// checkpoint) there are only questions and the learner needs 75% to pass.
///
/// Pops with true when the lesson is finished (or the test passed).
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.words,
    required this.pool,
    required this.color,
    this.test = false,
    this.day,
    this.phrases = false,
  });

  final List<ShownWord> words;

  /// Words to draw wrong answers from (normally the whole language).
  final List<ShownWord> pool;
  final Color color;
  final bool test;

  /// The path day this lesson belongs to, for the celebration's title.
  final int? day;

  /// A unit's everyday phrases rather than path words: nothing is marked
  /// learned, and only short phrases are typed.
  final bool phrases;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _started = Stopwatch()..start();
  static const _testQuestions = 8;

  final _random = math.Random();
  late List<_Step> _steps;
  int _index = 0;
  int _answered = 0;
  int _correct = 0;

  /// Right answers in a row now, and the most this lesson.
  int _run = 0;
  int _bestRun = 0;

  /// The option picked for the current question, or null while still choosing.
  ShownWord? _picked;

  /// The current step's result once answered; null while still on it.
  bool? _result;

  /// More to say about the answer: a spelling slip, what was heard.
  String? _note;

  /// "Can't speak now" pauses speaking exercises in every lesson until then.
  static DateTime? _speakingPausedUntil;

  bool get _canSpeak {
    final until = _speakingPausedUntil;
    return until == null || DateTime.now().isAfter(until);
  }

  String get _lang => widget.words.isEmpty
      ? ProfileStore.instance.language
      : widget.words.first.lang;
  bool _finished = false;
  bool _passed = false;

  final _voice = const WordService();

  /// The intro step last read aloud, so each new word is said once on its own.
  int _spoken = -1;

  /// The phone has no voice for this language: say so once, not on every word.
  bool _noVoice = false;

  /// The "no voice" message was shown: once a lesson is enough.
  bool _voiceWarned = false;

  /// Says [text] in the lesson's language; [slow] for a clearer listen.
  Future<void> _say(String text, String lang, {bool slow = false}) async {
    final ok = await _voice.speak(text, lang, slow: slow);
    if (!mounted) return;
    // A voice that failed once (the system restarting its speech service)
    // can work again: then listening exercises go back to sound.
    if (ok && _noVoice) setState(() => _noVoice = false);
    if (ok || _noVoice) return;
    setState(() => _noVoice = true);
    if (_voiceWarned) return;
    _voiceWarned = true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'No voice for this language on your phone. Add one in '
            'Settings > Text-to-speech.',
          ),
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    _steps = _buildSteps();
    SoundService.preload();
    // No hearts left: a lesson can't start until one is back.
    if (_usesHearts && HeartsStore.instance.hearts == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _outOfHearts());
    }
  }

  /// Lessons cost a heart per mistake; level tests have their own pass mark.
  bool get _usesHearts => !widget.test;

  /// Offers ways to get a heart; without one the lesson ends here.
  Future<bool> _outOfHearts() async {
    final ok = await showHeartsSheet(context, outOfHearts: true);
    if (!ok && mounted) Navigator.pop(context, false);
    return ok;
  }

  List<_Step> _buildSteps() {
    final words = widget.words;
    if (widget.test) {
      final shuffled = List.of(words)..shuffle(_random);
      return [
        for (var i = 0; i < math.min(_testQuestions, shuffled.length); i++)
          _testStep(shuffled[i], i),
      ];
    }
    // Meet each word and check it once; then a quick round of pairs, mixed
    // practice that rotates through the exercise kinds, and a sentence.
    final steps = <_Step>[
      for (final w in words) ...[_Intro(w), _question(w, reverse: false)],
    ];
    if (words.length >= 3) {
      steps.add(_Pairs((List.of(words)..shuffle(_random)).take(5).toList()));
    }
    final practice = List.of(words)..shuffle(_random);
    for (var i = 0; i < practice.length; i++) {
      steps.add(_practice(practice[i], i));
    }
    if (_buildFor(words) case final build?) steps.add(build);
    return steps;
  }

  /// A practice exercise for [w]; [i] rotates the kinds so a lesson mixes them.
  _Step _practice(ShownWord w, int i) {
    final kinds = <_Step Function()>[
      () => _listen(w),
      if (_canType(w)) () => _Typing(w),
      if (_fill(w) case final fill?) () => fill,
      if (_canSpeak) () => _Speak(w),
      () => _question(w, reverse: true),
    ];
    return kinds[i % kinds.length]();
  }

  /// A level test asks in several ways too, but never needs the microphone.
  _Step _testStep(ShownWord w, int i) {
    final kinds = <_Step Function()>[
      () => _question(w, reverse: false),
      () => _listen(w),
      () => _question(w, reverse: true),
      if (_fill(w) case final fill?) () => fill,
      if (_canType(w)) () => _Typing(w),
    ];
    return kinds[i % kinds.length]();
  }

  /// Typing is asked in Latin-script languages, and for phrases only when
  /// they are short.
  bool _canType(ShownWord w) =>
      kTypableLanguages.contains(w.lang) &&
      (!widget.phrases || w.word.split(' ').length <= 2);

  _Question _question(ShownWord word, {required bool reverse}) =>
      _Question(word, _optionsFor(word), reverse: reverse);

  _Listen _listen(ShownWord word) => _Listen(word, _optionsFor(word));

  _Fill? _fill(ShownWord word) {
    final vocab = VocabWord(word);
    final example = vocab.example;
    if (example == null) return null;
    final parts = splitExample(example, vocab.word);
    if (parts == null) return null;
    return _Fill(word, parts.$1, parts.$2, parts.$3, _optionsFor(word));
  }

  /// A sentence to build from one of [words]' examples, with two extra
  /// chips from the others; null when no example fits.
  _Build? _buildFor(List<ShownWord> words) {
    for (final w in List.of(words)..shuffle(_random)) {
      // Japanese writes no spaces between words: nothing to split into chips.
      if (w.lang == 'ja') continue;
      final vocab = VocabWord(w);
      final example = vocab.example;
      if (example == null) continue;
      final answer = sentenceChips(example);
      if (answer.length < 3 || answer.length > 10) continue;
      final have = {for (final a in answer) cleanAnswer(a)};
      final extras = <String>{
        for (final o in words)
          if (o.key != w.key)
            for (final c in switch (VocabWord(o).example) {
              final e? => sentenceChips(e),
              null => [VocabWord(o).word],
            })
              if (!have.contains(cleanAnswer(c))) c,
      }.toList()..shuffle(_random);
      final bank = [...answer, ...extras.take(2)]..shuffle(_random);
      final ordered = List.of(answer)..shuffle(_random);
      return _Build(w, answer, bank, vocab.translation, ordered);
    }
    return null;
  }

  /// The same exercise again, freshly shuffled, for a word answered wrong.
  _Step? _again(_Step step) => switch (step) {
    _Question(:final word, :final reverse) => _question(word, reverse: reverse),
    _Listen(:final word) => _listen(word),
    _Typing(:final word) => _Typing(word),
    _Fill(:final word) => _fill(word),
    // Asked again without the microphone, so one bad recording can't loop.
    _Speak(:final word) => _question(word, reverse: true),
    _Build(
      :final word,
      :final answer,
      :final bank,
      :final translation,
      :final ordered,
    ) =>
      _Build(
        word,
        answer,
        List.of(bank)..shuffle(_random),
        translation,
        List.of(ordered)..shuffle(_random),
      ),
    _Pairs() || _Intro() => null,
  };

  /// Four choices: [word] and three others, same level first.
  List<ShownWord> _optionsFor(ShownWord word) {
    bool fits(ShownWord w) => w.key != word.key && w.meaning != word.meaning;
    final pool = widget.pool;
    var others = <ShownWord>[];
    if (pool.length > 200) {
      // A few random picks from a long list, rather than shuffling and
      // sorting thousands of words for every question.
      final same = <ShownWord>[], other = <ShownWord>[];
      final keys = <String>{};
      for (var tries = 0; tries < 60 && same.length < 3; tries++) {
        final w = pool[_random.nextInt(pool.length)];
        if (fits(w) && keys.add(w.key)) {
          (w.level == word.level ? same : other).add(w);
        }
      }
      others = [...same, ...other];
    }
    if (others.length < 3) {
      // Wrong answers from the same level first, so the choices feel fair.
      others = pool.where(fits).toList()..shuffle(_random);
      others.sort(
        (a, b) => (a.level == word.level ? 0 : 1).compareTo(
          b.level == word.level ? 0 : 1,
        ),
      );
    }
    return [word, ...others.take(3)]..shuffle(_random);
  }

  double get _progress => _finished ? 1 : _index / _steps.length;

  /// Scores the current step and, in a lesson, brings a miss back later.
  void _grade(bool right, {String? note}) {
    if (_result != null) return;
    final step = _steps[_index];
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() {
      _result = right;
      _note = note;
      _answered++;
      if (right) _correct++;
      _run = right ? _run + 1 : 0;
      _bestRun = math.max(_bestRun, _run);
      if (!right && _usesHearts) HeartsStore.instance.lose();
      // In a lesson a missed word comes back later; a test counts it as lost.
      if (!right && !widget.test) {
        if (_again(step) case final again?) _steps.add(again);
      }
    });
    ProfileStore.instance.recordAnswer(correct: right);
    final lang = widget.words.isEmpty
        ? ProfileStore.instance.language
        : widget.words.first.lang;
    payBailWithAnswer(context, lang);
    SoundService.play(
      !right
          ? Sfx.wrong
          : _comboMilestone(_run)
          ? Sfx.combo
          : Sfx.correct,
    );
  }

  /// 3, 5, 10, then every 5 right in a row: worth a fanfare.
  static bool _comboMilestone(int run) =>
      run == 3 || (run >= 5 && run % 5 == 0);

  /// Bonus XP for the lesson's longest run of right answers.
  int get _comboXp => _bestRun >= 10
      ? 10
      : _bestRun >= 5
      ? 5
      : 0;

  /// A tap on one of the written choices.
  void _answer(ShownWord option) {
    if (_result != null) return;
    final word = switch (_steps[_index]) {
      _Question(:final word) ||
      _Listen(:final word) ||
      _Fill(:final word) => word,
      _ => null,
    };
    if (word == null) return;
    _picked = option;
    _grade(option.key == word.key);
  }

  /// "Can't speak now": no speaking for 15 minutes, and this one is skipped
  /// without counting against the learner.
  void _skipSpeaking() {
    _speakingPausedUntil = DateTime.now().add(const Duration(minutes: 15));
    for (var i = _index + 1; i < _steps.length; i++) {
      if (_steps[i] case _Speak(:final word)) {
        _steps[i] = _question(word, reverse: true);
      }
    }
    _next();
  }

  Future<void> _next() async {
    HapticFeedback.selectionClick();
    // The last heart went on that answer: stop until there is one again.
    if (_usesHearts &&
        _index + 1 < _steps.length &&
        HeartsStore.instance.hearts == 0 &&
        !await _outOfHearts()) {
      return;
    }
    if (_index + 1 < _steps.length) {
      setState(() {
        _index++;
        _picked = null;
        _result = null;
        _note = null;
      });
      return;
    }
    final passed = !widget.test || _correct >= (_steps.length * 0.75).ceil();
    final profile = ProfileStore.instance;
    // The day's first finished lesson or test grows the streak: show that
    // at the end.
    final firstToday = passed && countLearningDay();
    if (passed && !widget.test) {
      if (!widget.phrases) {
        await profile.markLearned(widget.words.map((w) => w.key));
      }
      // Capped, in case the lesson sat open for a while.
      ProgressStore.instance.addLearning(
        math.min(_started.elapsedMilliseconds, 20 * 60000),
      );
    }
    if (passed) {
      GoalsStore.instance.lessonDone(
        xp: _lessonXp,
        words: widget.test || widget.phrases ? 0 : widget.words.length,
        perfect: _correct == _answered,
        bestRun: _bestRun,
      );
    }
    if (!mounted) return;
    setState(() {
      _finished = true;
      _passed = passed;
    });
    if (passed) {
      SoundService.play(Sfx.complete);
      await _celebrate(streakGrew: firstToday);
    }
  }

  /// XP for a finished lesson: a little per right answer, plus a bonus for finishing.
  int get _lessonXp => _correct * 5 + (widget.test ? 30 : 15) + _comboXp;

  Future<void> _celebrate({required bool streakGrew}) async {
    _started.stop();
    final accuracy = _answered == 0 ? 0 : (_correct * 100 / _answered).round();
    final lang = widget.words.isEmpty
        ? ProfileStore.instance.language
        : widget.words.first.lang;
    final xp = _lessonXp;
    final streak = currentStreak();
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => LessonCelebration(
          title: widget.test
              ? 'Level test passed!'
              : widget.day != null
              ? 'Day ${widget.day} lesson done!'
              : 'Lesson complete!',
          subtitle: widget.test
              ? 'You unlocked the next part of your path.'
              : widget.phrases
              ? 'You practised ${widget.words.length} everyday phrases. Nice work!'
              : 'You learned ${widget.words.length} new words. Nice work!',
          xp: xp,
          accuracy: accuracy,
          elapsed: _started.elapsed,
          streak: streak,
          streakGrew: streakGrew,
          onClaim: (amount) => ProgressStore.instance.addBonusXp(lang, amount),
          onDoubleXp: AdService.instance.showRewarded,
        ),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
    // A natural break: the lesson and its celebration are done. After a
    // lesson that went really well a rating may be asked for, and then no ad.
    RatingService.instance.recordLesson();
    final wentWell =
        widget.test || _correct == _answered || (streakGrew && streak >= 3);
    final asked = wentWell && await RatingService.instance.ask();
    if (!asked) await AdService.instance.showAt(AdMoment.lessonDone);
    if (mounted) Navigator.pop(context, true);
  }

  void _restart() => setState(() {
    _steps = _buildSteps();
    _index = 0;
    _answered = 0;
    _correct = 0;
    _run = 0;
    _bestRun = 0;
    _picked = null;
    _result = null;
    _note = null;
    _finished = false;
    _spoken = -1;
  });

  Future<void> _close() async {
    if (_finished) {
      Navigator.pop(context, _passed);
      return;
    }
    if (_index == 0 && _result == null) {
      Navigator.pop(context, false);
      return;
    }
    final quit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the lesson?'),
        content: const Text('Your progress in this lesson will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep going'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (quit == true && mounted) Navigator.pop(context, false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: GradientBackground(
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _close,
                        icon: const Icon(Icons.close_rounded),
                      ),
                      Expanded(
                        child: _ProgressBar(
                          value: _progress,
                          color: widget.color,
                        ),
                      ),
                      if (_usesHearts) ...[
                        const SizedBox(width: 8),
                        const HeartsCounter(size: 24),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0.15, 0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_finished ? 'done' : '$_index'),
                      child: _finished ? _results(context) : _stepView(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepView(BuildContext context) {
    final step = _steps[_index];
    // A new word, or one to listen for, is heard the moment it appears, once.
    if (_spoken != _index) {
      _spoken = _index;
      final text = switch (step) {
        _Intro(:final word) || _Listen(:final word) => VocabWord(word).headword,
        _Build(:final answer, translation: null) => answer.join(' '),
        _ => null,
      };
      if (text != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _say(text, _lang);
        });
      }
    }
    final locked = _result != null;
    return switch (step) {
      _Intro() => _introView(context, step),
      _Question() => _questionView(context, step),
      _Listen() => _listenView(context, step),
      _Fill() => _fillView(context, step),
      _Typing(:final word) => _withFeedback(
        _TypingView(
          word: word,
          color: widget.color,
          locked: locked,
          onSubmit: (grade, typed) => _grade(
            grade != AnswerGrade.wrong,
            note: grade == AnswerGrade.close
                ? 'Watch the spelling: ${VocabWord(word).word}'
                : null,
          ),
        ),
        answer: VocabWord(word).headword,
      ),
      _Pairs(:final words) => _withFeedback(
        _PairsView(
          words: words,
          color: widget.color,
          onSpeak: (w) => _say(VocabWord(w).headword, w.lang),
          onDone: (mistakes) => _grade(
            mistakes <= 1,
            note: switch (mistakes) {
              0 => null,
              1 => '1 wrong match',
              _ => '$mistakes wrong matches',
            },
          ),
        ),
        answer: '',
      ),
      _Build(:final answer, :final bank, :final translation, :final ordered) =>
        _withFeedback(
          _BuildView(
            // A fresh board if the voice turns out to be missing mid-step.
            key: ValueKey(_noVoice),
            answer: answer,
            bank: translation == null && _noVoice ? ordered : bank,
            translation: translation,
            canHear: !_noVoice,
            color: widget.color,
            locked: locked,
            onListen: () => _say(answer.join(' '), _lang),
            onSubmit: (right, _) => _grade(right),
          ),
          answer: answer.join(' '),
        ),
      _Speak(:final word) => _withFeedback(
        _SpeakView(
          word: word,
          color: widget.color,
          locked: locked,
          onPlay: ({bool slow = false}) =>
              _say(VocabWord(word).headword, word.lang, slow: slow),
          onResult: (right, heard) {
            if (right) GoalsStore.instance.spoke();
            _grade(right, note: 'I heard: "$heard"');
          },
          onSkip: _skipSpeaking,
        ),
        answer: VocabWord(word).headword,
      ),
    };
  }

  /// [body] with the result panel sliding up under it once answered.
  Widget _withFeedback(Widget body, {required String answer}) => Column(
    children: [
      Expanded(child: body),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => SizeTransition(
          sizeFactor: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          alignment: Alignment.topCenter,
          child: child,
        ),
        child: _result != null
            ? _Feedback(
                key: const ValueKey('feedback'),
                right: _result!,
                answer: answer,
                note: _note,
                run: _run,
                onContinue: _next,
              )
            : const SizedBox(key: ValueKey('none'), width: double.infinity),
      ),
    ],
  );

  GhostMood get _mood => _result == null
      ? GhostMood.thinking
      : (_result! ? GhostMood.happy : GhostMood.sad);

  /// Written choices; after an answer the right one turns blue, a wrong pick red.
  Widget _choices(
    List<ShownWord> options,
    ShownWord word,
    String Function(ShownWord) label,
  ) => Column(
    children: [
      for (final option in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _OptionTile(
            text: label(option),
            state: _result == null
                ? _OptionState.idle
                : option.key == word.key
                ? _OptionState.right
                : option.key == _picked?.key
                ? _OptionState.wrong
                : _OptionState.dimmed,
            onTap: () => _answer(option),
          ),
        ),
    ],
  );

  Widget _introView(BuildContext context, _Intro step) {
    final theme = Theme.of(context);
    final vocab = VocabWord(step.word);
    final lang = step.word.lang;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              Row(
                children: [
                  const Mascot(
                    size: 96,
                    talking: true,
                    mood: GhostMood.surprised,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Bubble(
                      text: 'New word! Read it, then I will quiz you.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              GlassCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _Tag(
                      text: widget.phrases ? 'NEW PHRASE' : 'NEW WORD',
                      color: widget.color,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      step.word.headword,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SpeakButton(
                          icon: Icons.volume_up_rounded,
                          label: 'Listen',
                          color: widget.color,
                          onTap: () => _say(vocab.headword, lang),
                        ),
                        const SizedBox(width: 10),
                        _SpeakButton(
                          icon: Icons.slow_motion_video_rounded,
                          label: 'Slow',
                          color: widget.color,
                          onTap: () => _say(vocab.headword, lang, slow: true),
                        ),
                      ],
                    ),
                    if (step.word.pluralLine case final plural?)
                      Text(
                        plural,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text(
                      step.word.meaning,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              if (vocab.example case final example?) ...[
                const SizedBox(height: 14),
                _ExampleCard(
                  example: example,
                  word: vocab.word,
                  translation: vocab.translation,
                  color: widget.color,
                  onSpeak: () => _say(example, lang),
                ),
              ],
            ],
          ),
        ),
        _BottomButton(label: 'Got it', color: widget.color, onPressed: _next),
      ],
    );
  }

  Widget _questionView(BuildContext context, _Question step) => _withFeedback(
    ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      children: [
        _Prompt(
          step.reverse ? 'Which word means this?' : 'What does this mean?',
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Mascot(size: 84, talking: _result != null, mood: _mood),
            const SizedBox(width: 8),
            Expanded(
              child: _Bubble(
                text: step.reverse ? step.word.meaning : step.word.headword,
                large: !step.reverse,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _choices(
          step.options,
          step.word,
          (o) => step.reverse ? o.headword : o.meaning,
        ),
      ],
    ),
    answer: step.reverse ? step.word.headword : step.word.meaning,
  );

  Widget _listenView(BuildContext context, _Listen step) {
    final theme = Theme.of(context);
    final headword = VocabWord(step.word).headword;
    return _withFeedback(
      ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        children: [
          const _Prompt('Tap what you hear'),
          const SizedBox(height: 16),
          Row(
            children: [
              Mascot(size: 84, talking: true, mood: _mood),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _SpeakButton(
                          icon: Icons.volume_up_rounded,
                          label: 'Play',
                          color: widget.color,
                          onTap: () => _say(headword, step.word.lang),
                        ),
                        _SpeakButton(
                          icon: Icons.slow_motion_video_rounded,
                          label: 'Slow',
                          color: widget.color,
                          onTap: () =>
                              _say(headword, step.word.lang, slow: true),
                        ),
                      ],
                    ),
                    // No voice on this phone: read it instead of hearing it.
                    if (_noVoice) ...[
                      const SizedBox(height: 8),
                      Text(
                        'No voice on this phone. The word is: $headword',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _choices(step.options, step.word, (o) => o.headword),
        ],
      ),
      answer: headword,
    );
  }

  Widget _fillView(BuildContext context, _Fill step) {
    final theme = Theme.of(context);
    final translation = VocabWord(step.word).translation;
    return _withFeedback(
      ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        children: [
          const _Prompt('Fill in the blank'),
          const SizedBox(height: 16),
          GlassCard(
            padding: const EdgeInsets.all(20),
            child: Text.rich(
              TextSpan(
                style: theme.textTheme.titleLarge?.copyWith(height: 1.5),
                children: [
                  TextSpan(text: step.before),
                  TextSpan(
                    text: _result == null ? ' _______ ' : step.blank,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: widget.color,
                    ),
                  ),
                  TextSpan(text: step.after),
                ],
              ),
            ),
          ),
          if (translation != null) ...[
            const SizedBox(height: 8),
            Text(
              translation,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 24),
          _choices(step.options, step.word, (o) => o.headword),
        ],
      ),
      answer: '${step.before}${step.blank}${step.after}',
    );
  }

  Widget _results(BuildContext context) {
    final theme = Theme.of(context);
    final store = ProfileStore.instance;
    final accuracy = _answered == 0 ? 0 : (_correct * 100 / _answered).round();
    final title = widget.test
        ? (_passed ? 'Level test passed!' : 'Almost there')
        : 'Lesson complete!';
    final subtitle = widget.test
        ? (_passed
              ? 'You unlocked the next part of your path.'
              : 'You need ${(_steps.length * 0.75).ceil()} of ${_steps.length} right. Have another go!')
        : 'You learned ${widget.words.length} new words.';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            children: [
              Center(
                child: Mascot(
                  size: 170,
                  talking: _passed,
                  mood: _passed ? GhostMood.love : GhostMood.sad,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _passed ? widget.color : null,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      icon: widget.test
                          ? Icons.quiz_rounded
                          : Icons.menu_book_rounded,
                      label: widget.test ? 'SCORE' : 'WORDS',
                      value: widget.test
                          ? '$_correct/${_steps.length}'
                          : '+${widget.words.length}',
                      color: widget.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatBox(
                      icon: Icons.track_changes_rounded,
                      label: 'ACCURACY',
                      value: '$accuracy%',
                      color: _good,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.learnedToday >= store.dailyGoal
                          ? 'Daily goal reached!'
                          : 'Daily goal',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _ProgressBar(
                      value: store.learnedToday / store.dailyGoal,
                      color: const Color(0xFFFF9F1C),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${store.learnedToday} of ${store.dailyGoal} words today',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.test && !_passed)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Back to path'),
            ),
          ),
        _BottomButton(
          label: widget.test && !_passed ? 'Try again' : 'Continue',
          color: widget.color,
          onPressed: widget.test && !_passed
              ? _restart
              : () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final track = Theme.of(context).colorScheme.onSurfaceVariant
        .withValues(alpha: 0.15);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Container(
        height: 16,
        decoration: BoxDecoration(
          color: track,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            // The light streak on top gives the bar a glossy, raised look.
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Speech bubble next to the mascot.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, this.large = false});

  final String text;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
          width: 2,
        ),
      ),
      child: Text(
        text,
        style: large
            ? theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              )
            : theme.textTheme.bodyLarge,
      ),
    );
  }
}

/// A small pill that says the word aloud.
class _SpeakButton extends StatelessWidget {
  const _SpeakButton({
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
    color: color.withValues(alpha: 0.14),
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "In a sentence": the word used in real life, the word picked out in bold,
/// with its translation when there is one, and a button to hear it.
class _ExampleCard extends StatelessWidget {
  const _ExampleCard({
    required this.example,
    required this.word,
    required this.translation,
    required this.color,
    required this.onSpeak,
  });

  final String example;
  final String word;
  final String? translation;
  final Color color;
  final VoidCallback onSpeak;

  /// The sentence with each use of [word] (any case, any ending) in bold.
  List<TextSpan> _spans(TextStyle bold) {
    final parts = splitExample(example, word);
    if (parts == null) return [TextSpan(text: example)];
    return [
      TextSpan(text: parts.$1),
      TextSpan(text: parts.$2, style: bold),
      TextSpan(text: parts.$3),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final body = theme.textTheme.titleMedium?.copyWith(height: 1.45);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Tag(text: 'IN A SENTENCE', color: color),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    style: body,
                    children: _spans(
                      TextStyle(fontWeight: FontWeight.w800, color: color),
                    ),
                  ),
                ),
                if (translation case final t?) ...[
                  const SizedBox(height: 6),
                  Text(
                    t,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hear the sentence',
            onPressed: () {
              HapticFeedback.selectionClick();
              onSpeak();
            },
            icon: Icon(Icons.volume_up_rounded, color: color),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        fontSize: 12,
      ),
    ),
  );
}

/// [picked] is chosen but not yet checked, [done] a pair already found
/// (Match pairs).
enum _OptionState { idle, picked, right, wrong, dimmed, done }

/// An answer choice with a raised bottom edge that presses down when tapped.
class _OptionTile extends StatefulWidget {
  const _OptionTile({
    required this.text,
    required this.state,
    required this.onTap,
    this.compact = false,
    this.maxLines,
  });

  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  /// Smaller and centred, for the Match pairs grid.
  final bool compact;
  final int? maxLines;

  @override
  State<_OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<_OptionTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final idleBorder = theme.colorScheme.onSurfaceVariant.withValues(
      alpha: 0.25,
    );
    final (border, fill) = switch (widget.state) {
      _OptionState.right ||
      _OptionState.done => (_good, _good.withValues(alpha: 0.15)),
      _OptionState.wrong => (_bad, _bad.withValues(alpha: 0.15)),
      _OptionState.picked => (_good, _good.withValues(alpha: 0.08)),
      _ => (
        idleBorder,
        dark ? const Color(0x14FFFFFF) : Colors.white.withValues(alpha: 0.8),
      ),
    };
    final idle =
        widget.state == _OptionState.idle ||
        widget.state == _OptionState.picked;
    final pressed = _down && idle;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: switch (widget.state) {
        _OptionState.dimmed => 0.45,
        _OptionState.done => 0.35,
        _ => 1,
      },
      child: GestureDetector(
        onTapDown: idle ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: idle
            ? (_) {
                setState(() => _down = false);
                widget.onTap();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          margin: EdgeInsets.only(top: pressed ? 3 : 0),
          padding: widget.compact
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 12)
              : const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border(
              top: BorderSide(color: border, width: 2),
              left: BorderSide(color: border, width: 2),
              right: BorderSide(color: border, width: 2),
              bottom: BorderSide(color: border, width: pressed ? 2 : 5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.text,
                  textAlign: widget.compact ? TextAlign.center : null,
                  maxLines: widget.maxLines,
                  overflow: widget.maxLines == null
                      ? null
                      : TextOverflow.ellipsis,
                  style: widget.compact
                      ? theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        )
                      : theme.textTheme.bodyLarge,
                ),
              ),
              if (widget.compact)
                const SizedBox.shrink()
              else if (widget.state == _OptionState.right)
                const Icon(Icons.check_circle, color: _good)
              else if (widget.state == _OptionState.wrong)
                const Icon(Icons.cancel, color: _bad),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slides up under the options once an answer is picked.
/// A little more praise the longer the run of right answers.
String _praise(int run) => switch (run) {
  >= 10 => 'Unstoppable!',
  >= 5 => 'On fire!',
  >= 3 => 'Great!',
  _ => 'Nice one!',
};

class _Feedback extends StatelessWidget {
  const _Feedback({
    super.key,
    required this.right,
    required this.answer,
    required this.onContinue,
    this.note,
    this.run = 0,
  });

  /// Right answers in a row, counting this one: shown from 3.
  final int run;

  final bool right;
  final String answer;
  final VoidCallback onContinue;

  /// A spelling slip, what the recogniser heard, or how many pairs missed.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = right ? _good : _bad;
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.14),
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                right ? Icons.check_circle : Icons.cancel,
                color: color,
                size: 28,
              ),
              const SizedBox(width: 10),
              Text(
                right ? _praise(run) : 'Not quite',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (right && run >= 3)
            // The run so far: a small flame that grows with it.
            TweenAnimationBuilder<double>(
              key: ValueKey(run),
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 450),
              curve: Curves.elasticOut,
              builder: (context, s, child) => Transform.scale(
                scale: s,
                alignment: Alignment.centerLeft,
                child: child,
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: 4, left: 38),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFFFF9F1C),
                      size: 22,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$run in a row',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: const Color(0xFFFF9F1C),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!right && answer.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Correct answer: $answer',
              style: theme.textTheme.bodyMedium?.copyWith(color: color),
            ),
          ],
          if (note case final n?) ...[
            const SizedBox(height: 4),
            Text(
              n,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 4),
          _BottomButton(
            label: 'Continue',
            color: color,
            onPressed: onContinue,
            horizontal: 0,
          ),
        ],
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({
    required this.label,
    required this.color,
    required this.onPressed,
    this.horizontal = 24,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;
  final double horizontal;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 20),
    child: FilledButton(
      style: FilledButton.styleFrom(backgroundColor: color),
      onPressed: onPressed,
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(letterSpacing: 1),
      ),
    ),
  );
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 6),
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
