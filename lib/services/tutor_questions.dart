import 'dart:math' as math;

import 'units.dart';
import 'vocab.dart';
import 'word_service.dart';

/// What the learner picked on the tutor chat's home screen.
enum TutorTopic { grammar, words, daily, games }

/// The games offered under [TutorTopic.games].
enum TutorGame {
  match('Word match'),
  gap('Fill the gap'),
  speed('Speed round');

  const TutorGame(this.label);
  final String label;
}

/// One question the tutor asks in the free chat. The learner answers by
/// tapping one of [options], or by putting [tiles] in order.
class TutorQuestion {
  const TutorQuestion({
    required this.prompt,
    required this.bold,
    this.after = '',
    this.options = const [],
    this.answer = 0,
    this.tiles = const [],
    this.answerText = '',
    required this.good,
    required this.bad,
    this.wordKey,
  });

  /// The word ("lang|word") this question tests, if it is about one.
  final String? wordKey;

  /// "What does ", then [bold] in the accent colour, then [after].
  final String prompt;
  final String bold;
  final String after;

  final List<String> options;
  final int answer;

  /// Words to tap in order; empty for a choice question.
  final List<String> tiles;
  final String answerText;

  /// The tutor's reply to a right and to a wrong answer.
  final String good;
  final String bad;

  bool get isBuild => tiles.isNotEmpty;

  /// Whether [text] (an option, or the built sentence) is right.
  bool isRight(String text) =>
      isBuild ? _same(text, answerText) : text == options[answer];

  static bool _same(String a, String b) =>
      a.replaceAll(RegExp(r'\s+'), ' ').trim() ==
      b.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Makes the free chat's questions from the app's own words, example
/// sentences, German articles and unit phrases, so every language works
/// with no AI and no extra content.
class TutorQuestions {
  TutorQuestions({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;

  /// Questions in a round.
  static const roundSize = 5;

  /// A round on [topic] in [lang], or fewer than [roundSize] questions
  /// (possibly none) when the language lacks the material.
  ///
  /// [words] are the language's path words, easiest first; [today] the
  /// words shown today, which [TutorTopic.daily] prefers.
  List<TutorQuestion> round({
    required TutorTopic topic,
    required String lang,
    required List<ShownWord> words,
    List<ShownWord> today = const [],
    TutorGame game = TutorGame.match,
  }) {
    final pool = _usable(words, lang);
    final out = <TutorQuestion>[];
    void addAll(Iterable<TutorQuestion?> qs) {
      for (final q in qs) {
        if (q != null && out.length < roundSize) out.add(q);
      }
    }

    switch (topic) {
      case TutorTopic.grammar:
        final articles = lang == 'de'
            ? _shuffled(pool.where((w) => VocabWord(w).article != null))
            : const <ShownWord>[];
        addAll(articles.take(2).map(_article));
        addAll(_grammarExamples(lang).take(2));
        addAll(_phrases(lang).take(1).map(_build));
        addAll(_shuffled(pool).map((w) => _gap(w, pool)).take(8));
      case TutorTopic.words:
        // Words the learner has met or is about to: the start of the path.
        final near = _shuffled(pool.take(150));
        for (var i = 0; i < near.length && out.length < roundSize; i++) {
          final w = near[i];
          addAll([
            switch (i % 3) {
              0 => _meaning(w, pool),
              1 => _word(w, pool),
              _ => _gap(w, pool) ?? _meaning(w, pool),
            },
          ]);
        }
      case TutorTopic.daily:
        final mine = _usable(today, lang);
        final daily = mine.length >= 3
            ? _shuffled(mine)
            : _shuffled(pool.take(30));
        for (var i = 0; i < daily.length && out.length < roundSize; i++) {
          final w = daily[i];
          addAll([
            i.isEven ? _meaning(w, pool) : (_gap(w, pool) ?? _word(w, pool)),
          ]);
        }
      case TutorTopic.games:
        final near = _shuffled(pool.take(200));
        addAll(
          near.map(
            (w) => switch (game) {
              TutorGame.match => _word(w, pool),
              TutorGame.gap => _gap(w, pool),
              TutorGame.speed => _meaning(w, pool),
            },
          ),
        );
    }
    return out;
  }

  /// Questions on a lesson's new [words]: one on each word's meaning or
  /// its word, then a few gap sentences. [pool] gives the wrong options.
  List<TutorQuestion> lesson({
    required List<ShownWord> words,
    required List<ShownWord> pool,
    required String lang,
  }) {
    final mine = _usable(words, lang);
    final others = _usable(pool, lang);
    final options = others.length >= 3 ? others : [...mine, ...others];
    final out = <TutorQuestion>[];
    for (var i = 0; i < mine.length; i++) {
      final q = i.isEven
          ? _meaning(mine[i], options) ?? _word(mine[i], options)
          : _word(mine[i], options) ?? _meaning(mine[i], options);
      if (q != null) out.add(q);
    }
    var gaps = 0;
    for (final w in _shuffled(mine)) {
      if (gaps == 3) break;
      if (_gap(w, options) case final q?) {
        out.add(q);
        gaps++;
      }
    }
    return out;
  }

  /// [count] questions across [words], for a level test or a revision.
  List<TutorQuestion> mixed({
    required List<ShownWord> words,
    required List<ShownWord> pool,
    required String lang,
    int count = 10,
  }) {
    final mine = _shuffled(_usable(words, lang));
    final others = _usable(pool, lang);
    final options = others.length >= 3 ? others : [...mine, ...others];
    final out = <TutorQuestion>[];
    for (var i = 0; i < mine.length && out.length < count; i++) {
      final w = mine[i];
      final q = switch (i % 3) {
        0 => _meaning(w, options),
        1 => _word(w, options),
        _ => _gap(w, options) ?? _meaning(w, options),
      };
      if (q != null) out.add(q);
    }
    return out;
  }

  /// Words of [lang] with a meaning, once each.
  List<ShownWord> _usable(List<ShownWord> words, String lang) {
    final seen = <String>{};
    return [
      for (final w in words)
        if (w.lang == lang && w.meaning.trim().isNotEmpty && seen.add(w.key)) w,
    ];
  }

  List<T> _shuffled<T>(Iterable<T> items) => items.toList()..shuffle(_random);

  /// [right] and up to [count] other values from [others], shuffled, with
  /// the index of [right]; null when there are not enough others.
  (List<String>, int)? _choices(
    String right,
    Iterable<String> others, {
    int count = 2,
  }) {
    final wrong = <String>[];
    for (final o in _shuffled(others)) {
      final t = o.trim();
      if (t.isEmpty || t.toLowerCase() == right.toLowerCase()) continue;
      if (wrong.any((w) => w.toLowerCase() == t.toLowerCase())) continue;
      wrong.add(t);
      if (wrong.length == count) break;
    }
    if (wrong.length < count) return null;
    final all = [right, ...wrong]..shuffle(_random);
    return (all, all.indexOf(right));
  }

  static String _clip(String meaning) {
    final m = meaning.trim();
    final first = m.split(RegExp(r'[;]')).first.trim();
    return first.endsWith('.') ? first.substring(0, first.length - 1) : first;
  }

  TutorQuestion? _meaning(ShownWord w, List<ShownWord> pool) {
    final v = VocabWord(w);
    final right = _clip(v.meaning);
    final c = _choices(right, pool.map((o) => _clip(VocabWord(o).meaning)));
    if (c == null) return null;
    return TutorQuestion(
      prompt: 'What does ',
      bold: v.headword,
      after: ' mean?',
      options: c.$1,
      answer: c.$2,
      good: v.example == null
          ? '${v.headword} means “$right”.'
          : 'In a sentence: “${v.example}”',
      bad: '${v.headword} means “$right”.',
      wordKey: w.key,
    );
  }

  TutorQuestion? _word(ShownWord w, List<ShownWord> pool) {
    final v = VocabWord(w);
    final c = _choices(v.headword, pool.map((o) => VocabWord(o).headword));
    if (c == null) return null;
    final meaning = _clip(v.meaning);
    return TutorQuestion(
      prompt: 'Which word means ',
      bold: '“$meaning”',
      after: '?',
      options: c.$1,
      answer: c.$2,
      good: 'Yes, ${v.headword} is “$meaning”.',
      bad: 'It is ${v.headword}.',
      wordKey: w.key,
    );
  }

  /// The word's example sentence with the word blanked out; null when the
  /// sentence doesn't contain the word as written.
  TutorQuestion? _gap(ShownWord w, List<ShownWord> pool) {
    final v = VocabWord(w);
    final example = v.example;
    if (example == null) return null;
    final at = example.toLowerCase().indexOf(v.word.toLowerCase());
    if (at < 0 || v.word.length < 2) return null;
    final shown = example.substring(at, at + v.word.length);
    final gapped =
        '${example.substring(0, at)}___${example.substring(at + v.word.length)}';
    final c = _choices(shown, pool.map((o) => VocabWord(o).word));
    if (c == null) return null;
    final meaning = v.translation == null
        ? ''
        : ' It means: “${v.translation}”';
    return TutorQuestion(
      prompt: 'Fill the gap: ',
      bold: gapped,
      options: c.$1,
      answer: c.$2,
      good: '“$example”$meaning',
      bad: 'It is “$shown”: $example',
      wordKey: w.key,
    );
  }

  TutorQuestion _article(ShownWord w) {
    final v = VocabWord(w);
    final article = v.article!;
    const options = ['der', 'die', 'das'];
    return TutorQuestion(
      prompt: 'Which article? ',
      bold: '___ ${v.word}',
      options: options,
      answer: options.indexOf(article),
      good: 'It is $article ${v.word}: “${_clip(v.meaning)}”.',
      bad: 'It is $article ${v.word}. Learn each noun with its article.',
      wordKey: w.key,
    );
  }

  /// The language's unit phrases with three to six words.
  List<Phrase> _phrases(String lang) => _shuffled([
    for (final u in unitsFor(lang))
      for (final p in u.phrases)
        if (_tokens(p.text).length >= 3 && _tokens(p.text).length <= 6) p,
  ]);

  static List<String> _tokens(String text) =>
      text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  TutorQuestion _build(Phrase p) {
    final tokens = _tokens(p.text);
    var tiles = List.of(tokens);
    // Never hand over the answer already in order.
    for (var i = 0; i < 5 && tiles.join(' ') == tokens.join(' '); i++) {
      tiles.shuffle(_random);
    }
    if (tiles.join(' ') == tokens.join(' ')) tiles = tiles.reversed.toList();
    return TutorQuestion(
      prompt: 'Put the words in order to say ',
      bold: '“${_clip(p.meaning)}”',
      after: '. Tap them, then send.',
      tiles: tiles,
      answerText: tokens.join(' '),
      good: 'Perfekt! “${p.text}”',
      bad: 'It is “${p.text}”.',
    );
  }

  /// "Which one means …?" from the examples in the units' grammar tips.
  List<TutorQuestion> _grammarExamples(String lang) {
    final examples = [for (final u in unitsFor(lang)) ...u.tip.examples];
    final out = <TutorQuestion>[];
    for (final (text, meaning) in _shuffled(examples)) {
      final c = _choices(text, examples.map((e) => e.$1));
      if (c == null) continue;
      out.add(
        TutorQuestion(
          prompt: 'Which one means ',
          bold: '“${_clip(meaning)}”',
          after: '?',
          options: c.$1,
          answer: c.$2,
          good: 'Right: “$text”.',
          bad: 'It is “$text”.',
        ),
      );
    }
    return out;
  }
}
