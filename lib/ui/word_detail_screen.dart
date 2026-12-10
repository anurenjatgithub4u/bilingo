import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/streak.dart';
import '../services/vocab.dart';
import '../services/word_interactions.dart';
import '../services/word_service.dart';
import 'ad_widgets.dart';
import 'app_theme.dart';
import 'malayalam_meaning.dart';
import 'bold_style.dart';

/// Full view of a word, opened from the notification's Details button or by
/// tapping it: the word and how to say it, its meaning, an example, and
/// Known / Save / Next.
class WordDetailScreen extends StatefulWidget {
  const WordDetailScreen({super.key, required this.word, this.service});

  final ShownWord word;

  /// Defaults to the real native service; tests pass a fake.
  final WordService? service;

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  static const _levels = {1: 'Beginner', 2: 'Intermediate', 3: 'Advanced'};
  bool get _dark => Theme.of(context).brightness == Brightness.dark;

  /// The header's two colours: sky blue in light, wine in dark.
  Color get _violet =>
      _dark ? const Color(0xFF7E1D3A) : const Color(0xFF5A9BFF);
  Color get _deep => _dark ? kWineTop : kBrandBlue;

  /// Soft text on the header.
  Color get _tint => _dark ? const Color(0xFFFFB0BD) : const Color(0xFFE3EEFF);

  late final WordService _service = widget.service ?? const WordService();
  late ShownWord _word = widget.word;
  WordState? _state;
  bool _loadingNext = false;

  /// What is being said aloud: 'word', 'slow' or 'example'.
  String? _speaking;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final s = await _service.getState();
      if (mounted) setState(() => _state = s);
    } catch (_) {
      // Progress is optional here; the word itself still shows.
    }
  }

  Future<void> _next() async {
    setState(() => _loadingNext = true);
    try {
      final next = await _service.showWordNow();
      if (next != null && mounted) setState(() => _word = next);
      await _loadState();
    } catch (_) {
      // Stay on this word.
    } finally {
      if (mounted) setState(() => _loadingNext = false);
    }
  }

  /// Retires the word, offers Undo, and moves on.
  Future<void> _known() async {
    final word = _word;
    HapticFeedback.selectionClick();
    try {
      await _service.setWordStatus(word, WordStatus.known);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Nice! “${VocabWord(word).word}” won’t come back.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await _service.setWordStatus(word, WordStatus.active);
              await _loadState();
            },
          ),
        ),
      );
    await _next();
  }

  Future<void> _say(String what, String text, {bool slow = false}) async {
    HapticFeedback.selectionClick();
    setState(() => _speaking = what);
    final ok = await _service.speak(text, _word.lang, slow: slow);
    if (!mounted) return;
    // Clear the highlight after roughly the time it takes to say it.
    Future<void>.delayed(
      Duration(milliseconds: 700 + text.length * (slow ? 110 : 70)),
      () {
        if (mounted && _speaking == what) setState(() => _speaking = null);
      },
    );
    if (!ok) {
      setState(() => _speaking = null);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'No ${VocabWord(_word).languageName} voice on this phone yet. '
              'Add one in Settings › Text-to-speech.',
            ),
          ),
        );
    }
  }

  void _copy(VocabWord v) {
    Clipboard.setData(
      ClipboardData(text: '${v.headwordWithPlural} - ${v.meaning}'),
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Copied')));
  }

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    final v = VocabWord(_word);
    final interactions = WordInteractions.instance;
    return Scaffold(
      backgroundColor: c.sheet,
      appBar: AppBar(
        backgroundColor: c.sheet,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.ink,
        title: Text(
          'Word',
          style: boldType(20, c.ink, weight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: 'Copy',
            onPressed: () => _copy(v),
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  _hero(v),
                  const SizedBox(height: 22),
                  _label('MEANING', c),
                  const SizedBox(height: 6),
                  MalayalamMeaning(
                    lang: v.lang,
                    word: v.source.word,
                    maxLines: 3,
                    padding: const EdgeInsets.only(bottom: 6),
                    style: boldType(
                      23,
                      c.accent,
                      weight: FontWeight.w900,
                      height: 1.3,
                    ),
                  ),
                  Text(
                    v.meaning,
                    style: boldType(
                      21,
                      c.ink,
                      weight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  if (v.example case final example?) ...[
                    const SizedBox(height: 22),
                    _label('EXAMPLE', c),
                    const SizedBox(height: 8),
                    _example(example, v.translation, c),
                  ],
                  if (_state case final s?) ...[
                    const SizedBox(height: 22),
                    _progress(s, v, c),
                  ],
                  // An ad card below the word, never in the way of it.
                  const SizedBox(height: 24),
                  const Center(child: NativeAdCard()),
                ],
              ),
            ),
            _actions(v, interactions, c),
          ],
        ),
      ),
    );
  }

  Widget _label(String text, BoldPalette c) => Text(
    text,
    style: boldType(13, c.muted, weight: FontWeight.w900, spacing: 1.4),
  );

  Widget _hero(VocabWord v) {
    final gender = v.gender;
    final level = _levels[v.level];
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_violet, _deep],
        ),
        boxShadow: [
          BoxShadow(
            color: _violet.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(v.languageName),
              if (level != null) _chip(level),
              if (gender != null)
                _chip('${gender.article} · ${gender.label}', dot: gender.color),
            ],
          ),
          const SizedBox(height: 18),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  if (v.article case final article?)
                    TextSpan(
                      text: '$article ',
                      style: boldType(
                        44,
                        Colors.white.withValues(alpha: 0.72),
                        weight: FontWeight.w900,
                      ),
                    ),
                  TextSpan(
                    text: v.word,
                    style: boldType(
                      44,
                      Colors.white,
                      weight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (v.romanised case final r?)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(r, style: boldType(18, _tint)),
            ),
          if (v.pluralLine case final plural?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(plural, style: boldType(16, _tint)),
            ),
          const SizedBox(height: 18),
          // Wraps rather than overflows on narrow phones or large text.
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _speakButton(
                label: 'Listen',
                icon: Icons.volume_up_rounded,
                active: _speaking == 'word',
                onTap: () => _say('word', v.headword),
                primary: true,
              ),
              _speakButton(
                label: 'Slowly',
                icon: Icons.slow_motion_video_rounded,
                active: _speaking == 'slow',
                onTap: () => _say('slow', v.headword, slow: true),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text, {Color? dot}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(text, style: boldType(13, Colors.white)),
        ],
      ),
    ),
  );

  Widget _speakButton({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final bg = primary ? Colors.white : Colors.white.withValues(alpha: 0.16);
    final fg = primary ? _deep : Colors.white;
    return Semantics(
      button: true,
      label: label == 'Listen' ? 'Listen to the word' : 'Listen slowly',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: ShapeDecoration(
              shape: StadiumBorder(
                side: BorderSide(
                  color: active ? const Color(0xFFFFD66B) : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: fg, size: 22),
                  const SizedBox(width: 8),
                  Text(label, style: boldType(16, fg, weight: FontWeight.w900)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _example(String example, String? translation, BoldPalette c) =>
      Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
        decoration: BoxDecoration(
          color: c.soft,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.format_quote_rounded,
                color: c.accent,
                size: 26,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    example,
                    style: boldType(
                      18,
                      c.ink,
                      weight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  if (translation != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      translation,
                      style: boldType(15, c.muted, weight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Listen to the example',
              onPressed: () => _say('example', example),
              icon: Icon(
                Icons.volume_up_rounded,
                color: _speaking == 'example' ? c.accent : c.muted,
              ),
            ),
          ],
        ),
      );

  Widget _progress(WordState s, VocabWord v, BoldPalette c) {
    final learned = s.learned[v.lang] ?? 0;
    final available = s.available[v.lang] ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: c.soft, width: 2),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${v.languageName} words',
                  style: boldType(15, c.ink, weight: FontWeight.w900),
                ),
              ),
              Text(
                '$learned / $available seen',
                style: boldType(14, c.muted, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: available == 0 ? 0 : learned / available,
              minHeight: 10,
              color: c.accent,
              backgroundColor: c.soft,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Today ${s.shownToday}'
            '${currentStreak() > 0 ? '  ·  🔥 ${currentStreak()}-day streak' : ''}',
            style: boldType(14, c.muted, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _actions(VocabWord v, WordInteractions interactions, BoldPalette c) =>
      Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        decoration: BoxDecoration(
          color: c.sheet,
          border: Border(top: BorderSide(color: c.soft)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: _outline(
                    icon: Icons.check_circle_outline_rounded,
                    label: 'Known',
                    onPressed: _loadingNext ? null : _known,
                    c: c,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ListenableBuilder(
                    listenable: interactions,
                    builder: (context, _) {
                      final saved = interactions.isSaved(v.id);
                      return _outline(
                        icon: saved
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        label: saved ? 'Saved' : 'Save',
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          interactions.toggleSave(v.id);
                        },
                        c: c,
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: brandAccent(context),
                foregroundColor: _dark ? kWineBottom : Colors.white,
                minimumSize: const Size.fromHeight(56),
                shape: const StadiumBorder(),
                textStyle: boldType(17, Colors.white, weight: FontWeight.w900),
              ),
              onPressed: _loadingNext ? null : _next,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Next word'),
            ),
          ],
        ),
      );

  Widget _outline({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    required BoldPalette c,
  }) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      foregroundColor: c.ink,
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      side: BorderSide(color: c.soft, width: 2),
      shape: const StadiumBorder(),
      textStyle: boldType(16, c.ink, weight: FontWeight.w900),
    ),
    onPressed: onPressed,
    // Shrinks rather than overflows with large text.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [Icon(icon, size: 22), const SizedBox(width: 8), Text(label)],
      ),
    ),
  );
}
