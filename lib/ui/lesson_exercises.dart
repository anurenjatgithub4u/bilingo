part of 'lesson_screen.dart';

// The lesson's exercise types beyond "pick the meaning": typing, matching
// pairs, building a sentence and speaking. Each reports its own result; the
// lesson screen keeps score, shows the feedback and requeues misses.

/// The question line at the top of an exercise.
class _Prompt extends StatelessWidget {
  const _Prompt(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w700),
  );
}

/// The green or blue "Check" button under an exercise that is typed or built.
class _CheckButton extends StatelessWidget {
  const _CheckButton({
    required this.enabled,
    required this.color,
    required this.onPressed,
  });

  final bool enabled;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 200),
    opacity: enabled ? 1 : 0.45,
    child: IgnorePointer(
      ignoring: !enabled,
      child: _BottomButton(label: 'Check', color: color, onPressed: onPressed),
    ),
  );
}

// ---------------------------------------------------------------------------
// Type it

/// Shows a meaning; the learner types the word. A first-letter hint keeps it
/// fair for words with synonyms.
class _TypingView extends StatefulWidget {
  const _TypingView({
    required this.word,
    required this.color,
    required this.locked,
    required this.onSubmit,
  });

  final ShownWord word;
  final Color color;
  final bool locked;
  final void Function(AnswerGrade grade, String typed) onSubmit;

  @override
  State<_TypingView> createState() => _TypingViewState();
}

class _TypingViewState extends State<_TypingView> {
  final _field = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _field.addListener(() => setState(() {}));
    // After the page slides in, so the keyboard does not fight the animation.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted && !widget.locked) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (_field.text.trim().isEmpty || widget.locked) return;
    final vocab = VocabWord(widget.word);
    _focus.unfocus();
    widget.onSubmit(
      gradeTyped(_field.text, {vocab.word, vocab.headword}),
      _field.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vocab = VocabWord(widget.word);
    final word = vocab.word;
    final hint = [
      word.characters.first,
      for (final ch in word.characters.skip(1)) ch == ' ' ? ' ' : '_',
    ].join(' ');
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              const _Prompt('Type the word'),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Mascot(size: 84, mood: GhostMood.thinking),
                  const SizedBox(width: 8),
                  Expanded(child: _Bubble(text: vocab.meaning)),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                '$hint   (${word.characters.length} letters)',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _field,
                focusNode: _focus,
                enabled: !widget.locked,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                decoration: InputDecoration(
                  hintText: 'Type in ${kLanguageNames[widget.word.lang] ?? ''}',
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: widget.color, width: 2),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!widget.locked)
          _CheckButton(
            enabled: _field.text.trim().isNotEmpty,
            color: widget.color,
            onPressed: _submit,
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Match pairs

/// Words on the left, meanings on the right: tap one of each to pair them.
class _PairsView extends StatefulWidget {
  const _PairsView({
    required this.words,
    required this.color,
    required this.onSpeak,
    required this.onDone,
  });

  final List<ShownWord> words;
  final Color color;
  final void Function(ShownWord word) onSpeak;

  /// Called once every pair is found, with the number of wrong pairings.
  final void Function(int mistakes) onDone;

  @override
  State<_PairsView> createState() => _PairsViewState();
}

class _PairsViewState extends State<_PairsView> {
  final _random = math.Random();
  late final List<ShownWord> _left = List.of(widget.words)..shuffle(_random);
  late final List<ShownWord> _right = List.of(widget.words)..shuffle(_random);
  final Set<String> _matched = {};
  String? _pickedLeft;
  String? _pickedRight;

  /// The pair just tried and missed, shown red for a moment.
  (String, String)? _miss;
  int _mistakes = 0;
  bool _reported = false;

  void _tapLeft(ShownWord w) {
    if (_matched.contains(w.key)) return;
    HapticFeedback.selectionClick();
    widget.onSpeak(w);
    setState(() => _pickedLeft = w.key);
    _tryPair();
  }

  void _tapRight(ShownWord w) {
    if (_matched.contains(w.key)) return;
    HapticFeedback.selectionClick();
    setState(() => _pickedRight = w.key);
    _tryPair();
  }

  void _tryPair() {
    final l = _pickedLeft, r = _pickedRight;
    if (l == null || r == null) return;
    if (l == r) {
      HapticFeedback.lightImpact();
      setState(() {
        _matched.add(l);
        _pickedLeft = _pickedRight = null;
      });
      if (_matched.length == widget.words.length && !_reported) {
        _reported = true;
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          if (mounted) widget.onDone(_mistakes);
        });
      }
      return;
    }
    HapticFeedback.heavyImpact();
    setState(() {
      _mistakes++;
      _miss = (l, r);
      _pickedLeft = _pickedRight = null;
    });
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _miss = null);
    });
  }

  _OptionState _state(String key, {required bool left}) {
    if (_matched.contains(key)) return _OptionState.done;
    final miss = _miss;
    if (miss != null && (left ? miss.$1 : miss.$2) == key) {
      return _OptionState.wrong;
    }
    if ((left ? _pickedLeft : _pickedRight) == key) return _OptionState.picked;
    return _OptionState.idle;
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
    children: [
      const _Prompt('Match the pairs'),
      const SizedBox(height: 6),
      Text(
        'Tap a word, then its meaning.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 18),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Column(
              children: [
                for (final w in _left)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OptionTile(
                      text: w.headword,
                      compact: true,
                      state: _state(w.key, left: true),
                      onTap: () => _tapLeft(w),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Column(
              children: [
                for (final w in _right)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OptionTile(
                      text: VocabWord(w).meaning,
                      compact: true,
                      maxLines: 2,
                      state: _state(w.key, left: false),
                      onTap: () => _tapRight(w),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Build the sentence

/// Builds a sentence from a bank of word chips, with a couple of extra words
/// that do not belong.
class _BuildView extends StatefulWidget {
  const _BuildView({
    super.key,
    required this.answer,
    required this.bank,
    required this.translation,
    required this.canHear,
    required this.color,
    required this.locked,
    required this.onListen,
    required this.onSubmit,
  });

  /// The sentence's chips in order.
  final List<String> answer;

  /// The chips to pick from, shuffled, extras included.
  final List<String> bank;

  /// The sentence in the learner's language; null means "listen and build".
  final String? translation;

  /// False when the phone has no voice: then it is "put the words in order".
  final bool canHear;
  final Color color;
  final bool locked;
  final VoidCallback onListen;
  final void Function(bool right, String built) onSubmit;

  @override
  State<_BuildView> createState() => _BuildViewState();
}

class _BuildViewState extends State<_BuildView> {
  /// Indexes into [_BuildView.bank], in the order tapped.
  final List<int> _chosen = [];

  void _submit() {
    if (_chosen.isEmpty || widget.locked) return;
    final built = [for (final i in _chosen) widget.bank[i]].join(' ');
    final want = widget.answer.join(' ');
    final right =
        cleanAnswer(built) == cleanAnswer(want) ||
        foldAccents(cleanAnswer(built)) == foldAccents(cleanAnswer(want));
    widget.onSubmit(right, built);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            children: [
              _Prompt(
                widget.translation != null
                    ? 'Translate this sentence'
                    : widget.canHear
                    ? 'Build the sentence you hear'
                    : 'Put the words in order',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Mascot(size: 84, talking: true),
                  const SizedBox(width: 8),
                  Expanded(
                    child: widget.translation == null && !widget.canHear
                        ? const _Bubble(
                            text: 'Make a sentence with every word.',
                          )
                        : widget.translation == null
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: _SpeakButton(
                              icon: Icons.volume_up_rounded,
                              label: 'Play again',
                              color: widget.color,
                              onTap: widget.onListen,
                            ),
                          )
                        : _Bubble(text: widget.translation!),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              // The sentence so far, on a ruled line.
              Container(
                constraints: const BoxConstraints(minHeight: 108),
                padding: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: muted.withValues(alpha: 0.3)),
                  ),
                ),
                alignment: Alignment.topLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in _chosen)
                      _Chip(
                        text: widget.bank[i],
                        color: widget.color,
                        onTap: widget.locked
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() => _chosen.remove(i));
                              },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < widget.bank.length; i++)
                    _chosen.contains(i)
                        ? _Chip(text: widget.bank[i], color: muted, ghost: true)
                        : _Chip(
                            text: widget.bank[i],
                            color: widget.color,
                            onTap: widget.locked
                                ? null
                                : () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _chosen.add(i));
                                  },
                          ),
                ],
              ),
            ],
          ),
        ),
        if (!widget.locked)
          _CheckButton(
            enabled: _chosen.isNotEmpty,
            color: widget.color,
            onPressed: _submit,
          ),
      ],
    );
  }
}

/// One word in the sentence builder. [ghost] is the empty slot a used word
/// leaves in the bank.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.text,
    required this.color,
    this.onTap,
    this.ghost = false,
  });

  final String text;
  final Color color;
  final VoidCallback? onTap;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Text(
      text,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: ghost ? Colors.transparent : null,
      ),
    );
    return Material(
      color: ghost ? color.withValues(alpha: 0.12) : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: ghost ? Colors.transparent : color.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: label,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Speak it

enum _MicState { idle, listening, checking }

/// Shows a word; the learner says it. Speech recognition checks the words, not
/// the accent, so this is "say it" practice rather than a pronunciation score.
class _SpeakView extends StatefulWidget {
  const _SpeakView({
    required this.word,
    required this.color,
    required this.locked,
    required this.onPlay,
    required this.onResult,
    required this.onSkip,
  });

  final ShownWord word;
  final Color color;
  final bool locked;
  final void Function({bool slow}) onPlay;
  final void Function(bool right, String heard) onResult;

  /// "Can't speak now": no speaking for a while, and no penalty.
  final VoidCallback onSkip;

  @override
  State<_SpeakView> createState() => _SpeakViewState();
}

class _SpeakViewState extends State<_SpeakView> {
  final _engine = DeviceSpeechEngine.instance;
  StreamSubscription<SpeechEvent>? _events;
  _MicState _mic = _MicState.idle;
  String _heard = '';
  double _level = 0;

  /// A problem to show under the button, such as no microphone access.
  String? _problem;

  /// The phone cannot listen in this language at all.
  bool _blocked = false;
  bool _reported = false;

  @override
  void dispose() {
    _events?.cancel();
    if (_mic != _MicState.idle) _engine.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (widget.locked || _mic != _MicState.idle) return;
    HapticFeedback.selectionClick();
    _engine.language = widget.word.lang;
    final ready = await _engine.prepare();
    if (!mounted) return;
    if (ready != SpeechAvailability.ready) {
      setState(() {
        _blocked = ready == SpeechAvailability.unavailable;
        _problem = ready == SpeechAvailability.denied
            ? 'Allow the microphone to practise speaking.'
            : 'Speech recognition is not available on this phone.';
      });
      return;
    }
    _heard = '';
    _events?.cancel();
    _events = _engine.events.listen(_onEvent);
    setState(() {
      _mic = _MicState.listening;
      _problem = null;
    });
    try {
      await _engine.listen(hints: [VocabWord(widget.word).word]);
    } catch (_) {
      if (mounted) setState(() => _mic = _MicState.idle);
    }
  }

  Future<void> _stop() async {
    if (_mic != _MicState.listening) return;
    setState(() => _mic = _MicState.checking);
    await _engine.stop();
  }

  void _onEvent(SpeechEvent e) {
    if (!mounted) return;
    switch (e) {
      case SpeechWords(:final words, :final isFinal):
        setState(() => _heard = words);
        if (isFinal) _finish();
      case SpeechLevel(:final level):
        setState(() => _level = level);
      case SpeechDone():
        // A final result may still be on its way; give it a moment.
        Future<void>.delayed(const Duration(milliseconds: 400), _finish);
      case SpeechFailure() when e.isSilence:
        setState(() {
          _mic = _MicState.idle;
          _problem = "I didn't catch that. Tap the mic and try again.";
        });
      case SpeechFailure() when e.isLanguage:
        setState(() {
          _mic = _MicState.idle;
          _blocked = true;
          _problem =
              "Your phone can't listen in ${kLanguageNames[widget.word.lang] ?? 'this language'} yet.";
        });
      case SpeechFailure() when e.isPermission:
        setState(() {
          _mic = _MicState.idle;
          _problem = 'Allow the microphone to practise speaking.';
        });
      case SpeechFailure() when e.isNetwork:
        setState(() {
          _mic = _MicState.idle;
          _problem = 'Speech needs a connection on this phone. Try again.';
        });
      case SpeechFailure():
        setState(() {
          _mic = _MicState.idle;
          _problem = 'Something went wrong. Tap the mic to try again.';
        });
    }
  }

  void _finish() {
    if (!mounted || _reported || _mic == _MicState.idle) return;
    if (_heard.trim().isEmpty) {
      setState(() {
        _mic = _MicState.idle;
        _problem = "I didn't catch that. Tap the mic and try again.";
      });
      return;
    }
    _reported = true;
    _events?.cancel();
    final vocab = VocabWord(widget.word);
    setState(() => _mic = _MicState.idle);
    widget.onResult(heardRight(_heard, {vocab.word, vocab.headword}), _heard);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vocab = VocabWord(widget.word);
    final muted = theme.colorScheme.onSurfaceVariant;
    final listening = _mic == _MicState.listening;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      children: [
        const _Prompt('Say this word'),
        const SizedBox(height: 18),
        GlassCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Text(
                vocab.headword,
                textAlign: TextAlign.center,
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                vocab.meaning,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SpeakButton(
                    icon: Icons.volume_up_rounded,
                    label: 'Listen',
                    color: widget.color,
                    onTap: () => widget.onPlay(),
                  ),
                  const SizedBox(width: 10),
                  _SpeakButton(
                    icon: Icons.slow_motion_video_rounded,
                    label: 'Slow',
                    color: widget.color,
                    onTap: () => widget.onPlay(slow: true),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        Center(
          child: GestureDetector(
            onTap: widget.locked || _blocked
                ? null
                : listening
                ? _stop
                : _start,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 96 + (listening ? _level * 22 : 0),
              height: 96 + (listening ? _level * 22 : 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _blocked ? muted.withValues(alpha: 0.3) : widget.color,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(
                      alpha: listening ? 0.45 : 0.25,
                    ),
                    blurRadius: listening ? 28 : 12,
                    spreadRadius: listening ? 4 : 0,
                  ),
                ],
              ),
              child: Icon(
                listening ? Icons.stop_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 44,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          switch (_mic) {
            _MicState.listening => _heard.isEmpty ? 'Listening…' : _heard,
            _MicState.checking => 'Checking…',
            _MicState.idle =>
              _problem ?? (widget.locked ? '' : 'Tap the mic and say it'),
          },
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: _problem != null && _mic == _MicState.idle ? _bad : muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (!widget.locked) ...[
          const SizedBox(height: 18),
          Center(
            child: TextButton.icon(
              onPressed: widget.onSkip,
              icon: const Icon(Icons.mic_off_rounded),
              label: Text(_blocked ? 'Skip speaking' : "Can't speak now"),
            ),
          ),
        ],
      ],
    );
  }
}
