import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../services/app_block_store.dart';
import '../services/arrest_store.dart';
import '../services/content_packs.dart';
import '../services/profile_store.dart';
import '../services/premium_gates.dart';
import '../services/progress_store.dart';
import '../services/reels.dart';
import '../services/streak.dart';
import '../services/usage_summary.dart';
import '../services/vocab.dart';
import '../services/word_service.dart';
import 'bold_style.dart';
import 'mascot.dart';
import 'patrol.dart';

/// What an arrest is called. Only the app and the minutes are known, so it
/// never claims to know what was watched.
String chargeTitle(Arrest a) {
  if (a.offence == Offence.goal) return 'Skipping study';
  if (a.minutes >= 60) {
    return 'Grand theft of ${formatDuration(a.minutes * 60000)}';
  }
  if (a.minutes >= 30) return 'Aggravated scrolling';
  if (a.minutes >= 15) return 'Reckless scrolling';
  return 'Loitering on ${a.app}';
}

/// "Grand theft of 1h 18m on Instagram", for a caption.
String chargeCaption(Arrest a) {
  final title = chargeTitle(a);
  return a.offence == Offence.goal || a.app.isEmpty || title.endsWith(a.app)
      ? title
      : '$title on ${a.app}';
}

/// Which arrest in the learner's life this is, counting from 1.
int arrestNumber(Arrest a) {
  final store = ArrestStore.instance;
  final at = store.arrests.indexOf(a);
  return at < 0
      ? store.totalArrests
      : store.totalArrests - (store.arrests.length - 1 - at);
}

/// The subject being practised now.
String currentSubject() => learningSubject();

/// Multiple-choice questions in the learner's subject, at their level, with
/// quick maths making up the number when there aren't enough.
Future<List<ChoiceReel>> trialQuestions({
  int count = 3,
  math.Random? random,
  WordService service = const WordService(),
}) async {
  final r = random ?? math.Random();
  final subject = currentSubject();
  final progress = ProgressStore.instance;
  await progress.ensureLoaded();
  final (tier, _) = feedDifficulty(subject);
  // Short enough to read in one look.
  bool fits(ChoiceReel q) =>
      q.prompt.length <= 140 &&
      q.options.length >= 2 &&
      q.options.length <= 4 &&
      q.options.every((o) => o.length <= 60) &&
      (q is! CodeReel || '\n'.allMatches(q.code).length < 6);
  final found = <ChoiceReel>[];
  if (subject != 'math') {
    try {
      await ContentPacks.instance.ensureLoaded(subject);
      final items = [
        for (final i in ContentPacks.instance.itemsFor(subject))
          if (i.difficulty == tier) i,
      ]..shuffle(r);
      for (final i in items.take(40)) {
        final reel = reelFromItem(i, r);
        if (reel is ChoiceReel && fits(reel)) found.add(reel);
      }
    } catch (_) {
      // No bank: the words and maths below will do.
    }
    if (kLanguageNames.containsKey(subject)) {
      try {
        final words = [
          for (final w in await service.pathWords(subject)) VocabWord(w),
        ];
        final level = [
          for (final w in words)
            if (w.level == tier) w,
        ];
        final pool = level.length >= 12 ? level : words;
        pool.shuffle(r);
        final reels = buildWordReels(
          pool.take(40).toList(),
          r,
          filter: 'quiz',
        ).whereType<ChoiceReel>().where(fits);
        // Words first: they are what a language learner practises most.
        found.insertAll(0, [...reels.take(count - 1)]);
      } catch (_) {
        // No native side.
      }
    }
  }
  final picked = found.take(count).toList()..shuffle(r);
  final maths = MathGenerator(r);
  for (var tries = 0; picked.length < count && tries < 200; tries++) {
    final q = maths.question(subject == 'math' ? tier : 1);
    if (fits(q) && picked.every((p) => p.prompt != q.prompt)) picked.add(q);
  }
  return picked;
}

enum _Step { caught, charge, trial, free, guilty, mugshot }

/// The whole arrest, as one short story: caught, charged, tried, then free
/// or guilty, with a mugshot to share. Nothing is ever taken away, and it
/// can be closed at any point.
class ArrestScreen extends StatefulWidget {
  const ArrestScreen({
    super.key,
    required this.arrest,
    this.service = const WordService(),
    this.questions,
  });

  final Arrest arrest;
  final WordService service;

  /// Overrides where the trial's questions come from (tests).
  final Future<List<ChoiceReel>> Function()? questions;

  /// Right answers that win the trial, and wrong ones that lose it.
  static const needed = 2;

  static const lock = Duration(minutes: 30);

  @override
  State<ArrestScreen> createState() => _ArrestScreenState();
}

class _ArrestScreenState extends State<ArrestScreen> {
  _Step _step = _Step.caught;

  List<ChoiceReel>? _questions;
  final _results = <bool>[];
  int? _picked;
  Timer? _next;

  /// XP earned by winning; 0 when bail had already been paid.
  int _xp = 0;
  bool _canBlock = true;
  Timer? _tick;

  Arrest get _a => widget.arrest;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _next?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  void _go(_Step step) {
    _tick?.cancel();
    setState(() => _step = step);
  }

  void _close() => Navigator.of(context).pop();

  Future<void> _startTrial() async {
    _next?.cancel();
    _questions = null;
    _results.clear();
    _picked = null;
    _go(_Step.trial);
    final questions = await (widget.questions ?? _ask)();
    if (!mounted || _step != _Step.trial) return;
    setState(() => _questions = questions);
  }

  Future<List<ChoiceReel>> _ask() => trialQuestions(service: widget.service);

  void _answer(int i) {
    final q = _questions?[_results.length];
    if (q == null || _picked != null) return;
    final right = i == q.answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    setState(() => _picked = i);
    // Long enough to see the right answer.
    _next = Timer(Duration(milliseconds: right ? 800 : 1500), () {
      if (!mounted) return;
      _results.add(right);
      _picked = null;
      final good = _results.where((r) => r).length;
      final bad = _results.length - good;
      if (good >= ArrestScreen.needed) {
        _walk();
      } else if (bad >= ArrestScreen.needed) {
        _convict();
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _walk() async {
    _xp = ArrestStore.instance.release();
    await liftArrestLocks();
    if (_xp > 0) {
      await ProgressStore.instance.ensureLoaded();
      ProgressStore.instance.addXp(currentSubject(), _xp);
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    _go(_Step.free);
  }

  /// The app is locked for a while; it can be unblocked in Your Time.
  Future<void> _convict() async {
    _next?.cancel();
    final store = AppBlockStore.instance;
    final package = _a.package;
    if (package.isNotEmpty) {
      await store.ensureLoaded();
      final held = store.getBlock(package);
      // Never shortens a longer block the learner set.
      if (held == null || held.remainingDuration < ArrestScreen.lock) {
        await store.blockApps(
          apps: [(package, _a.app)],
          duration: ArrestScreen.lock,
          blockType: kArrestBlock,
        );
      }
      _canBlock = await store.canShowBlockScreen();
    }
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    _go(_Step.guilty);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: switch (_step) {
          _Step.caught => _Caught(
            onNext: () => _go(_Step.charge),
            onClose: _close,
          ),
          _Step.charge => _charge(),
          _Step.trial => _trial(),
          _Step.free => _free(),
          _Step.guilty => _guilty(),
          _Step.mugshot => MugshotPage(
            arrest: _a,
            service: widget.service,
            onDone: _close,
          ),
        },
      ),
    ),
  );

  Widget _charge() {
    const blue = Color(0xFF1B2C9E);
    const ink = Color(0xFF10142E);
    final goal = _a.offence == Offence.goal;
    final rows = [
      ('Victim', goal ? 'Your daily goal' : 'Your own day'),
      ('Scene', goal ? 'BiLingo' : _a.app),
      if (!goal) ('Time', formatDuration(_a.minutes * 60000)),
      ('Arrest', 'No. ${arrestNumber(_a)}'),
    ];
    return _Page(
      color: blue,
      onClose: _close,
      children: [
        Text(
          'You are charged with',
          style: boldType(18, const Color(0xFFC9D2FF)),
        ),
        const SizedBox(height: 8),
        Text(
          chargeTitle(_a),
          style: boldType(
            56,
            Colors.white,
            weight: FontWeight.w900,
            height: 1,
            spacing: -2.2,
          ),
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            children: [
              for (final (i, (label, value)) in rows.indexed)
                Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : const Border(
                            top: BorderSide(color: Color(0xFFE6E9F8), width: 2),
                          ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        label,
                        style: boldType(
                          16,
                          const Color(0xFF565C7C),
                          weight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          style: boldType(18, ink, weight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Spacer(),
        const Center(
          child: Mascot(
            size: 170,
            mood: GhostMood.thinking,
            style: MascotStyle.police,
          ),
        ),
        const Spacer(),
        const SizedBox(height: 14),
        BigButton(
          label: 'Stand trial',
          background: Colors.white,
          foreground: blue,
          onTap: _startTrial,
        ),
        PlainButton(
          label: 'Plead guilty',
          color: Colors.white,
          onTap: _convict,
        ),
      ],
    );
  }

  Widget _trial() {
    final all = _questions;
    const muted = Color(0xFFA3A4B5);
    if (all == null || all.isEmpty) {
      return _Page(
        color: const Color(0xFF12141F),
        onClose: _close,
        children: const [
          Spacer(),
          Center(child: CircularProgressIndicator(color: Colors.white)),
          Spacer(),
        ],
      );
    }
    final at = math.min(_results.length, all.length - 1);
    final q = all[at];
    final picked = _picked;
    final code = q is CodeReel ? q.code : null;
    return _Page(
      color: const Color(0xFF12141F),
      onClose: _close,
      children: [
        Semantics(
          label: 'Question ${at + 1} of ${all.length}',
          excludeSemantics: true,
          child: Row(
            children: [
              for (var i = 0; i < all.length; i++)
                Expanded(
                  child: Container(
                    height: 14,
                    margin: EdgeInsets.only(right: i == all.length - 1 ? 0 : 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color: i < _results.length
                          ? (_results[i]
                                ? const Color(0xFF3DDC97)
                                : const Color(0xFFE8505B))
                          : i == at
                          ? Colors.white
                          : const Color(0xFF343950),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '${ArrestScreen.needed} right answers and you walk',
          textAlign: TextAlign.center,
          style: boldType(17, muted),
        ),
        const SizedBox(height: 6),
        Center(
          child: Mascot(
            size: 150,
            style: MascotStyle.police,
            mood: picked == null
                ? GhostMood.thinking
                : picked == q.answer
                ? GhostMood.happy
                : GhostMood.shocked,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          q.kind,
          textAlign: TextAlign.center,
          style: boldType(16, const Color(0xFFC9C9D6), weight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          q.prompt,
          textAlign: TextAlign.center,
          style: boldType(
            q.prompt.length > 60 ? 22 : 30,
            Colors.white,
            weight: FontWeight.w900,
            height: 1.18,
            spacing: -0.5,
          ),
        ),
        if (code != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF262A3C),
              borderRadius: BorderRadius.circular(18),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                code,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  height: 1.4,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Spacer(),
        for (final (i, option) in q.options.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Option(
              label: option,
              state: picked == null
                  ? null
                  : i == q.answer
                  ? true
                  : i == picked
                  ? false
                  : null,
              onTap: () => _answer(i),
            ),
          ),
      ],
    );
  }

  Widget _free() => _Page(
    color: const Color(0xFF0A6A4A),
    onClose: _close,
    children: [
      const _Shout('FREE'),
      const Spacer(),
      const Center(
        child: Mascot(
          size: 290,
          mood: GhostMood.happy,
          style: MascotStyle.police,
        ),
      ),
      const Spacer(),
      Text(
        'Case dismissed.',
        textAlign: TextAlign.center,
        style: boldType(
          30,
          Colors.white,
          weight: FontWeight.w900,
          spacing: -0.7,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        '${_xp > 0 ? '+$_xp XP. ' : ''}'
        '${_a.offence == Offence.scrolling ? 'Stay off ${_a.app} for now.' : 'Now go and study.'}',
        textAlign: TextAlign.center,
        style: boldType(18, const Color(0xFFB9F5DA)),
      ),
      const SizedBox(height: 24),
      BigButton(
        label: 'Get my mugshot',
        background: const Color(0xFF3DDC97),
        foreground: const Color(0xFF04261A),
        onTap: () => _go(_Step.mugshot),
      ),
      PlainButton(label: 'Done', color: Colors.white, onTap: _close),
    ],
  );

  Widget _guilty() {
    const red = Color(0xFF8E1230);
    const tint = Color(0xFFFFC9CF);
    final held = _a.package.isEmpty
        ? null
        : AppBlockStore.instance.getBlock(_a.package);
    final left = held?.remainingDuration ?? Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final clock = left.inHours > 0
        ? formatDuration(left.inMilliseconds)
        : '${two(left.inMinutes)}:${two(left.inSeconds % 60)}';
    final bail = ArrestStore.instance.bailLeft;
    return _Page(
      color: red,
      onClose: _close,
      children: [
        const _Shout('GUILTY'),
        const SizedBox(height: 20),
        const Spacer(),
        Center(
          child: PrisonerCell(
            bars: kAlwaysCompleteAnimation,
            name: ProfileStore.instance.name.trim(),
            scale: 1.35,
          ),
        ),
        const SizedBox(height: 20),
        if (held != null) ...[
          Text(
            clock,
            textAlign: TextAlign.center,
            style: boldType(
              46,
              Colors.white,
              weight: FontWeight.w900,
              height: 1,
              spacing: -1.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _canBlock
                ? '${_a.app} is locked'
                : '${_a.app} can’t be locked until you allow “Display over '
                      'other apps”.',
            textAlign: TextAlign.center,
            style: boldType(_canBlock ? 19 : 16, tint, height: 1.3),
          ),
          if (!_canBlock)
            PlainButton(
              label: 'Allow',
              color: Colors.white,
              onTap: AppBlockStore.instance.requestBlockScreenPermission,
            ),
        ] else
          Text(
            bail == 0
                ? 'Sentence served.'
                : 'Bail: answer $bail ${bail == 1 ? 'question' : 'questions'}',
            textAlign: TextAlign.center,
            style: boldType(24, Colors.white, weight: FontWeight.w900),
          ),
        const Spacer(),
        const SizedBox(height: 20),
        BigButton(
          label: 'Appeal: 3 new questions',
          background: Colors.white,
          foreground: red,
          onTap: _startTrial,
        ),
        PlainButton(
          label: 'Get my mugshot',
          color: Colors.white,
          onTap: () => _go(_Step.mugshot),
        ),
      ],
    );
  }
}

/// One full-screen step: fills the phone, scrolls when it has to.
class _Page extends StatelessWidget {
  const _Page({
    required this.color,
    required this.children,
    required this.onClose,
  });

  final Color color;
  final List<Widget> children;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: color,
    body: SafeArea(
      child: _Spread(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
        children: [
          _CloseButton(onClose: onClose),
          ...children,
        ],
      ),
    ),
  );
}

/// A column that fills the screen, its [Spacer]s sharing the room left, and
/// scrolls instead when the content is taller than the screen.
class _Spread extends StatelessWidget {
  const _Spread({required this.padding, required this.children});

  final EdgeInsets padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final groups = <List<Widget>>[[]];
    for (final child in children) {
      child is Spacer ? groups.add([]) : groups.last.add(child);
    }
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, box.maxHeight - padding.vertical),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final g in groups)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: g,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Transform.translate(
      offset: const Offset(12, 0),
      child: IconButton(
        tooltip: 'Close',
        onPressed: onClose,
        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
      ),
    ),
  );
}

/// The one huge word of a step, stamped on.
class _Shout extends StatelessWidget {
  const _Shout(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(
      begin: MediaQuery.disableAnimationsOf(context) ? 1 : 1.8,
      end: 1,
    ),
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutBack,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: boldType(
          88,
          Colors.white,
          weight: FontWeight.w900,
          height: 1,
          spacing: -3.6,
        ),
      ),
    ),
  );
}

class _Caught extends StatefulWidget {
  const _Caught({required this.onNext, required this.onClose});

  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  State<_Caught> createState() => _CaughtState();
}

class _CaughtState extends State<_Caught> with SingleTickerProviderStateMixin {
  /// One change of colour each 0.7 s: well under what can harm anyone.
  late final _lights = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _lights.stop();
    } else if (!_lights.isAnimating) {
      _lights.repeat();
    }
  }

  @override
  void dispose() {
    _lights.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF090B18),
    body: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _lights,
              builder: (context, _) =>
                  CustomPaint(painter: _BeamPainter(_lights.value)),
            ),
          ),
        ),
        SafeArea(
          child: _Spread(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
            children: [
              _CloseButton(onClose: widget.onClose),
              const _Shout('BUSTED'),
              const Spacer(),
              const Center(
                child: Mascot(
                  size: 320,
                  mood: GhostMood.shocked,
                  style: MascotStyle.police,
                ),
              ),
              const Spacer(),
              Text(
                'Step away from the reels.',
                textAlign: TextAlign.center,
                style: boldType(
                  30,
                  Colors.white,
                  weight: FontWeight.w900,
                  height: 1.1,
                  spacing: -0.7,
                ),
              ),
              const SizedBox(height: 32),
              BigButton(
                label: 'Hands up',
                background: Colors.white,
                foreground: const Color(0xFF090B18),
                onTap: widget.onNext,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A red and a blue beam crossing from the top corners, taking turns.
class _BeamPainter extends CustomPainter {
  const _BeamPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // 1 while a beam has its turn, 0.25 while it waits, with a quick change.
    double turn(double at) {
      final p = (at % 1) * 2;
      final on = p < 0.9
          ? 1.0
          : p < 1
          ? 1 - (p - 0.9) * 10
          : p < 1.9
          ? 0.0
          : (p - 1.9) * 10;
      return 0.25 + 0.75 * on;
    }

    final w = size.width;
    final floor = size.height * 0.7;
    void beam(bool left, Color color, double alpha) {
      double x(double f) => left ? w * f : w * (1 - f);
      canvas.drawPath(
        Path()
          ..moveTo(x(-0.1), -20)
          ..lineTo(x(0.16), -20)
          ..lineTo(x(0.86), floor)
          ..lineTo(x(0.08), floor)
          ..close(),
        Paint()..color = color.withValues(alpha: alpha),
      );
    }

    beam(true, const Color(0xFFD3142F), turn(t));
    beam(false, const Color(0xFF1E45E8), turn(t + 0.5) * 0.82);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, floor),
        width: w * 0.88,
        height: 52,
      ),
      Paint()..color = const Color(0xFF05060F),
    );
  }

  @override
  bool shouldRepaint(_BeamPainter old) => old.t != t;
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;

  /// True for the right answer, false for a wrong pick, null for neither.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (state) {
      true => (const Color(0xFF3DDC97), const Color(0xFF04261A)),
      false => (const Color(0xFFE8505B), const Color(0xFF22040A)),
      null => (const Color(0xFF262A3C), Colors.white),
    };
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size.fromHeight(60),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        textStyle: boldType(18, fg),
      ),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (state != null) ...[
            Icon(state! ? Icons.check_rounded : Icons.close_rounded, size: 22),
            const SizedBox(width: 8),
          ],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// The mugshot: an optional photo, the charge and a Share button. The photo
/// stays on the phone unless the learner shares the picture.
class MugshotPage extends StatefulWidget {
  const MugshotPage({
    super.key,
    required this.arrest,
    required this.onDone,
    this.service = const WordService(),
  });

  final Arrest arrest;
  final VoidCallback onDone;
  final WordService service;

  @override
  State<MugshotPage> createState() => _MugshotPageState();
}

class _MugshotPageState extends State<MugshotPage> {
  final _card = GlobalKey();
  Uint8List? _photo;
  bool _sharing = false;

  Future<void> _pick() async {
    try {
      final photo = await widget.service.pickPhoto();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (_) {
      _say('Couldn’t open your photos.');
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final box =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await widget.service.shareImage(
        png!.buffer.asUint8List(),
        'Arrested by BiLingo Scroll Patrol: ${chargeCaption(widget.arrest)}.',
      );
    } catch (_) {
      _say('Couldn’t share your mugshot.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF12141F),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FittedBox(
                child: GestureDetector(
                  onTap: _pick,
                  child: RepaintBoundary(
                    key: _card,
                    child: MugshotCard(arrest: widget.arrest, photo: _photo),
                  ),
                ),
              ),
            ),
            PlainButton(
              label: _photo == null ? 'Add your selfie' : 'Change photo',
              color: Colors.white,
              onTap: _pick,
            ),
            BigButton(
              label: 'Share',
              background: Colors.white,
              foreground: const Color(0xFF12141F),
              onTap: _share,
            ),
            PlainButton(
              label: 'Done',
              color: const Color(0xFFC9C9D6),
              onTap: widget.onDone,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The picture that gets shared, 350 by 640.
class MugshotCard extends StatelessWidget {
  const MugshotCard({super.key, required this.arrest, this.photo});

  final Arrest arrest;
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    final name = ProfileStore.instance.name.trim();
    final at = arrest.at;
    const pale = Color(0xFFC9D2FF);
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 350,
        height: 640,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFDCE2F2),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _HeightPainter()),
            ),
            Positioned(
              left: 65,
              top: 34,
              child: photo == null
                  ? SizedBox(
                      width: 220,
                      height: 286,
                      child: Center(
                        child: PrisonerCell(
                          bars: kAlwaysDismissedAnimation,
                          name: name,
                          scale: 1.35,
                        ),
                      ),
                    )
                  : Container(
                      width: 220,
                      height: 286,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white, width: 6),
                      ),
                      child: Image.memory(photo!, fit: BoxFit.cover),
                    ),
            ),
            Positioned(
              left: 20,
              right: 20,
              top: 344,
              bottom: 20,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFF10142E),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${name.isEmpty ? 'Scroller' : name}, '
                      'arrest no. ${arrestNumber(arrest)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: boldType(17, pale),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: 262,
                            child: Text(
                              chargeTitle(arrest),
                              style: boldType(
                                40,
                                Colors.white,
                                weight: FontWeight.w900,
                                height: 1,
                                spacing: -1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (arrest.app.isNotEmpty)
                      Text(
                        'Scene: ${arrest.app}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: boldType(18, Colors.white),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${at.day} ${kShortMonths[at.month - 1]} ${at.year}',
                          style: boldType(14, pale),
                        ),
                        Text(
                          'BiLingo Scroll Patrol',
                          style: boldType(14, pale),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              right: 4,
              top: 238,
              child: Mascot(
                size: 124,
                mood: GhostMood.happy,
                style: MascotStyle.police,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The height lines on the wall behind a mugshot.
class _HeightPainter extends CustomPainter {
  const _HeightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFFA9B4D2)
      ..strokeWidth = 3;
    for (var y = 60.0; y < 340; y += 70) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_HeightPainter old) => false;
}
