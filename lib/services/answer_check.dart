import 'dart:math' as math;

// How a learner's answer is checked: typed words, spoken words and sentences.
// Kept apart from the UI so the rules can be tested.

/// Languages written in Latin script, where typing a word is fair to ask.
const kTypableLanguages = {'en', 'de', 'fr', 'es'};

/// How an answer compares with the expected one.
enum AnswerGrade {
  /// Right.
  exact,

  /// Right apart from an accent or one slip of the keyboard.
  close,
  wrong,
}

const _accentFolds = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', //
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', //
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', //
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', 'ß': 'ss',
};

final _punctuationMarks = RegExp(r'''[.,!?¿¡;:"'“”‘’()«»。、？！،؟…\-–—]''');
final _spaces = RegExp(r'\s+');

/// Lower case, punctuation out, single spaces.
String cleanAnswer(String s) => s
    .toLowerCase()
    .replaceAll(_punctuationMarks, ' ')
    .replaceAll(_spaces, ' ')
    .trim();

/// [s] without accents, for a forgiving comparison.
String foldAccents(String s) {
  final out = StringBuffer();
  for (final ch in s.split('')) {
    out.write(_accentFolds[ch] ?? ch);
  }
  return out.toString();
}

/// Edit distance between [a] and [b], counting two neighbouring letters
/// swapped ("humbel") as one slip, the commonest typing mistake.
int typoDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  final d = List.generate(
    a.length + 1,
    (i) =>
        List<int>.generate(b.length + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)),
  );
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = math.min(
        math.min(d[i][j - 1] + 1, d[i - 1][j] + 1),
        d[i - 1][j - 1] + cost,
      );
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
        v = math.min(v, d[i - 2][j - 2] + 1);
      }
      d[i][j] = v;
    }
  }
  return d[a.length][b.length];
}

/// Grades a typed answer against the forms that count as right.
AnswerGrade gradeTyped(String typed, Iterable<String> accepted) {
  final t = cleanAnswer(typed);
  if (t.isEmpty) return AnswerGrade.wrong;
  final forms = [for (final a in accepted) cleanAnswer(a)];
  if (forms.contains(t)) return AnswerGrade.exact;
  final folded = foldAccents(t);
  for (final f in forms) {
    if (foldAccents(f) == folded) return AnswerGrade.close;
    // One slip in a word of four letters or more.
    if (f.length >= 4 && typoDistance(foldAccents(f), folded) <= 1) {
      return AnswerGrade.close;
    }
  }
  return AnswerGrade.wrong;
}

/// Whether the recogniser's [heard] text contains one of [accepted], allowing
/// for the small slips speech recognition makes.
bool heardRight(String heard, Iterable<String> accepted) {
  final h = foldAccents(cleanAnswer(heard));
  if (h.isEmpty) return false;
  final words = h.split(' ');
  for (final a in accepted) {
    final target = foldAccents(cleanAnswer(a));
    if (target.isEmpty) continue;
    if (' $h '.contains(' $target ')) return true;
    // Scripts without spaces between words (Japanese) or a run-together result.
    if (!target.contains(' ') && h.replaceAll(' ', '').contains(target)) {
      return true;
    }
    final n = target.split(' ').length;
    for (var i = 0; i + n <= words.length; i++) {
      final window = words.sublist(i, i + n).join(' ');
      final longest = math.max(window.length, target.length);
      if (1 - typoDistance(window, target) / longest >= 0.75) return true;
    }
  }
  return false;
}

/// [example] split around the first use of [word] (any case, any ending), or
/// null when the word is not in it.
(String, String, String)? splitExample(String example, String word) {
  if (word.isEmpty) return null;
  final at = example.toLowerCase().indexOf(word.toLowerCase());
  if (at < 0) return null;
  // Take the whole word, so "empathy's" or "humbled" stays in one piece.
  var end = at + word.length;
  while (end < example.length && RegExp(r'\w').hasMatch(example[end])) {
    end++;
  }
  return (
    example.substring(0, at),
    example.substring(at, end),
    example.substring(end),
  );
}

/// A sentence's words as chips: split on spaces, punctuation trimmed.
List<String> sentenceChips(String sentence) => [
  for (final t in sentence.split(_spaces))
    if (t.replaceAll(_punctuationMarks, '').isNotEmpty)
      t.replaceAll(
        RegExp(r'''^[.,!?¿¡;:"'“”‘’()«»]+|[.,!?¿¡;:"'“”‘’()«»]+$'''),
        '',
      ),
];
