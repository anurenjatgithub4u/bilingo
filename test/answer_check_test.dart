import 'package:dmonly/services/answer_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('typed answers', () {
    test('exact, ignoring case, spaces and punctuation', () {
      expect(gradeTyped('  Humble ', ['humble']), AnswerGrade.exact);
      expect(gradeTyped('humble!', ['humble']), AnswerGrade.exact);
    });

    test('the German article is optional when either form is accepted', () {
      expect(gradeTyped('Apfel', ['Apfel', 'der Apfel']), AnswerGrade.exact);
      expect(gradeTyped('der apfel', ['Apfel', 'der Apfel']), AnswerGrade.exact);
    });

    test('a missing accent or one slip is close, not wrong', () {
      expect(gradeTyped('cafe', ['café']), AnswerGrade.close);
      expect(gradeTyped('strasse', ['straße']), AnswerGrade.close);
      expect(gradeTyped('humbel', ['humble']), AnswerGrade.close);
      expect(gradeTyped('humbe', ['humble']), AnswerGrade.close);
    });

    test('short words get no slip, and other words are wrong', () {
      expect(gradeTyped('cat', ['car']), AnswerGrade.wrong);
      expect(gradeTyped('proud', ['humble']), AnswerGrade.wrong);
      expect(gradeTyped('', ['humble']), AnswerGrade.wrong);
    });
  });

  group('spoken answers', () {
    test('the word anywhere in what was heard', () {
      expect(heardRight('reluctant', ['reluctant']), isTrue);
      expect(heardRight('I said reluctant', ['reluctant']), isTrue);
      expect(heardRight('Reluctant.', ['reluctant']), isTrue);
    });

    test('small recognition slips still pass', () {
      expect(heardRight('reluctent', ['reluctant']), isTrue);
      expect(heardRight('der apfel', ['der Apfel']), isTrue);
    });

    test('a different word, or nothing, fails', () {
      expect(heardRight('relevant', ['reluctant']), isFalse);
      expect(heardRight('', ['reluctant']), isFalse);
    });

    test('scripts without spaces match inside the text', () {
      expect(heardRight('ありがとうございます', ['ありがとう']), isTrue);
    });
  });

  group('sentences', () {
    test('the example is split around the word, with its ending', () {
      expect(
        splitExample('Despite her success, she stayed humble.', 'humble'),
        ('Despite her success, she stayed ', 'humble', '.'),
      );
      expect(
        splitExample('He was humbled by the result.', 'humble'),
        ('He was ', 'humbled', ' by the result.'),
      );
      expect(splitExample('No match here.', 'humble'), isNull);
    });

    test('chips drop punctuation at the edges only', () {
      expect(sentenceChips('Despite her success, she stayed humble.'), [
        'Despite',
        'her',
        'success',
        'she',
        'stayed',
        'humble',
      ]);
      expect(sentenceChips("It's fine."), ["It's", 'fine']);
    });

    test('swapped neighbours count as one edit', () {
      expect(typoDistance('humble', 'humbel'), 1);
      expect(typoDistance('abc', 'abc'), 0);
      expect(typoDistance('', 'abc'), 3);
    });
  });
}
