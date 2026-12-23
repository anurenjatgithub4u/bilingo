import 'dart:math' as math;

import 'package:dmonly/services/analytics.dart';
import 'package:dmonly/services/goals_store.dart';
import 'package:dmonly/services/premium_store.dart';
import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/tutor_questions.dart';
import 'package:dmonly/services/tutor_store.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/tutor_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _de = [
  ShownWord(word: 'Katze', meaning: 'Cat.', lang: 'de', level: 1),
  ShownWord(word: 'Hund', meaning: 'Dog.', lang: 'de', level: 1),
  ShownWord(word: 'Haus', meaning: 'House.', lang: 'de', level: 1),
  ShownWord(word: 'Schule', meaning: 'School.', lang: 'de', level: 1),
  ShownWord(word: 'Freund', meaning: 'Friend.', lang: 'de', level: 1),
  ShownWord(word: 'Heimat', meaning: 'Home, homeland.', lang: 'de', level: 2),
];

class _Words extends WordService {
  const _Words();

  @override
  Future<List<ShownWord>> pathWords(String lang, {int? limit}) async =>
      _de.where((w) => w.lang == lang).toList();

  @override
  Future<List<ShownWord>> todayWords() async => _de.take(3).toList();

  @override
  Future<bool> speak(String text, String lang, {bool slow = false}) async =>
      true;
}

class _Ai extends TutorAi {
  _Ai(this.answer);

  final Future<TutorMessage> Function(TutorChat chat) answer;
  int calls = 0;

  @override
  Future<TutorMessage> reply(TutorChat chat, {required int level}) {
    calls++;
    return answer(chat);
  }
}

class _Reports extends TutorReports {
  final sent = <(TutorReportReason, String, String, String)>[];

  @override
  Future<void> send({
    required TutorMessage reply,
    required String asked,
    required String lang,
    required TutorReportReason reason,
    String? scenario,
    String note = '',
  }) async => sent.add((reason, note, reply.text, asked));
}

Future<void> _open(
  WidgetTester tester, {
  TutorAi ai = const TutorAi(),
  TutorReports reports = const TutorReports(),
  double height = 2340,
}) async {
  tester.view.physicalSize = Size(1080, height);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(Brightness.light),
      home: TutorChatScreen(
        lang: 'de',
        service: const _Words(),
        ai: ai,
        reports: reports,
      ),
    ),
  );
  await _settle(tester);
}

/// Lets the tutor finish "typing".
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 700));
  }
}

void main() {
  group('TutorQuestions', () {
    final maker = TutorQuestions(random: math.Random(1));

    test('every question has its right answer among the options', () {
      for (final topic in TutorTopic.values) {
        for (final game in TutorGame.values) {
          final round = maker.round(
            topic: topic,
            lang: 'de',
            words: _de,
            today: _de.take(3).toList(),
            game: game,
          );
          expect(round, isNotEmpty, reason: '$topic $game');
          expect(round.length, lessThanOrEqualTo(TutorQuestions.roundSize));
          for (final q in round) {
            if (q.isBuild) {
              expect(q.isRight(q.answerText), isTrue);
              expect(q.tiles.join(' '), isNot(q.answerText));
              expect(
                [...q.tiles]..sort(),
                [...q.answerText.split(' ')]..sort(),
              );
            } else {
              expect(q.options.toSet().length, q.options.length);
              expect(q.isRight(q.options[q.answer]), isTrue);
              expect(
                q.options.where(q.isRight).length,
                1,
                reason: q.options.join('/'),
              );
            }
          }
        }
      }
    });

    test('German grammar asks for articles from the word list', () {
      final round = maker.round(
        topic: TutorTopic.grammar,
        lang: 'de',
        words: _de,
      );
      final articles = round.where((q) => q.prompt == 'Which article? ');
      expect(articles, isNotEmpty);
      for (final q in articles) {
        expect(q.options, ['der', 'die', 'das']);
      }
    });

    test('works for every language with nothing but its words', () {
      for (final lang in ['en', 'fr', 'es', 'hi', 'ja', 'ko', 'ar']) {
        final words = [
          for (var i = 0; i < 8; i++)
            ShownWord(word: '$lang$i', meaning: 'Meaning $i.', lang: lang),
        ];
        final round = maker.round(
          topic: TutorTopic.words,
          lang: lang,
          words: words,
        );
        expect(round, isNotEmpty, reason: lang);
      }
    });

    test('too few words gives an empty round, not a broken one', () {
      expect(
        maker.round(
          topic: TutorTopic.words,
          lang: 'de',
          words: _de.take(1).toList(),
        ),
        isEmpty,
      );
    });
  });

  group('TutorStore', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      TutorStore.instance.resetForTest();
      TutorStore.clock = () => DateTime(2026, 12, 21, 9);
      await TutorStore.instance.load();
    });

    test('three free rounds a day, then an ad; a new day starts over', () {
      final store = TutorStore.instance;
      for (var i = 0; i < TutorStore.freeRoundsPerDay; i++) {
        expect(store.needsAdForRound, isFalse);
        store.roundPlayed();
      }
      expect(store.needsAdForRound, isTrue);
      TutorStore.clock = () => DateTime(2026, 12, 22, 9);
      expect(store.needsAdForRound, isFalse);
    });

    test('chats are saved and come back after a restart', () async {
      final chat = TutorChat(id: '1', lang: 'de', title: 'Hallo')
        ..messages.addAll(const [
          TutorMessage(mine: true, text: 'Ich bin müde'),
          TutorMessage(
            mine: false,
            text: 'Warum?',
            wrong: 'Ich habe müde',
            right: 'Ich bin müde',
          ),
        ]);
      TutorStore.instance.saveChat(chat);
      TutorStore.instance.saveChat(
        TutorChat(id: 'empty', lang: 'de', title: 'x'),
      );
      TutorStore.instance.resetForTest();
      await TutorStore.instance.load();
      final chats = TutorStore.instance.chats('de');
      expect(chats.map((c) => c.id), ['1']);
      expect(chats.single.messages.last.hasFix, isTrue);
      expect(TutorStore.instance.chats('fr'), isEmpty);
    });
  });

  group('TutorChatScreen', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'name': 'Anu'});
      TutorStore.instance.resetForTest();
      TutorStore.clock = DateTime.now;
      await ProfileStore.instance.load();
      await GoalsStore.instance.load();
      PremiumStore.instance.resetForTest();
      Analytics.logged = [];
    });

    tearDown(() => Analytics.logged = null);

    testWidgets('free: home cards, a full round by tapping, then the score', (
      tester,
    ) async {
      // A short phone, so the round scrolls and the end has to be kept in view.
      await _open(tester, height: 1800);
      expect(find.text('Hallo, Anu!'), findsOneWidget);
      // The path's next lesson comes first, then the practice topics.
      expect(find.text('YOUR NEXT LESSON'), findsOneWidget);
      expect(find.text('Day 1 \u00b7 Lesson 1'), findsOneWidget);
      for (final card in ['Grammar', 'Words', 'Daily words', 'Games']) {
        await tester.scrollUntilVisible(find.text(card), 100);
        expect(find.text(card), findsOneWidget);
      }
      expect(find.byType(TextField), findsNothing);
      await tester.scrollUntilVisible(find.text('Words'), -100);
      await tester.tap(find.text('Words'));
      await _settle(tester);
      expect(find.textContaining('Question 1 of'), findsOneWidget);

      for (var i = 0; i < TutorQuestions.roundSize; i++) {
        // Tap the first reply offered; right or wrong, the round goes on.
        final chip = find.descendant(
          of: find.byType(Wrap),
          matching: find.byType(InkWell),
        );
        expect(chip, findsWidgets, reason: 'question ${i + 1}');
        await tester.tap(chip.first);
        await _settle(tester);
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('That\u2019s a wrap'), findsOneWidget);
      expect(find.text('Another topic'), findsOneWidget);
      expect(find.text('Ask why · Premium'), findsOneWidget);
      // The reply buttons don't hide the end of the round.
      expect(find.text('XP').hitTestable(), findsOneWidget);
      expect(find.textContaining('What next?').hitTestable(), findsOneWidget);

      // Tracked: quests and badges count it, analytics hears what was used.
      final chat = GoalsStore.achievements.firstWhere((a) => a.id == 'chat');
      expect(GoalsStore.instance.totalOf(chat), 1);
      final events = [for (final (name, _) in Analytics.logged!) name];
      expect(
        events,
        containsAllInOrder(['word_boo_topic', 'word_boo_round_end']),
      );
      final end = Analytics.logged!.lastWhere(
        (e) => e.$1 == 'word_boo_round_end',
      );
      expect(end.$2['total'], TutorQuestions.roundSize);

      // Saved: the round is in the chats menu and opens as it was.
      final saved = TutorStore.instance.chats('de').single;
      expect(saved.free, isTrue);
      expect(saved.title, 'Words');
      await tester.tap(find.text('Another topic'));
      await _settle(tester);
      expect(find.textContaining('That\u2019s a wrap'), findsNothing);
      await tester.tap(find.byTooltip('Your chats'));
      await _settle(tester);
      await tester.tap(
        find.descendant(of: find.byType(Drawer), matching: find.text('Words')),
      );
      await _settle(tester);
      expect(find.textContaining('That\u2019s a wrap'), findsOneWidget);
      expect(find.text('XP'), findsOneWidget);
      expect(find.text('Another topic'), findsOneWidget);
    });

    testWidgets('free: the locked Type button opens the Premium sheet', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.bySemanticsLabel('Type your own message, Premium'));
      await _settle(tester);
      expect(find.text('Want to ask your own questions?'), findsOneWidget);
      expect(find.text('Try Premium'), findsOneWidget);
    });

    testWidgets('free: after three rounds the next one offers an ad', (
      tester,
    ) async {
      for (var i = 0; i < TutorStore.freeRoundsPerDay; i++) {
        TutorStore.instance.roundPlayed();
      }
      await _open(tester);
      await tester.tap(find.text('Grammar'));
      await _settle(tester);
      expect(find.text('Watch a short ad'), findsOneWidget);
      expect(find.text('Go Premium'), findsOneWidget);
    });

    testWidgets('premium: type, get a fix, and the chat is saved', (
      tester,
    ) async {
      PremiumStore.instance.resetForTest(premium: true);
      final ai = _Ai(
        (chat) async => const TutorMessage(
          mine: false,
          text: 'Fast richtig! Was machst du heute?',
          wrong: 'Ich habe müde',
          right: 'Ich bin müde',
        ),
      );
      await _open(tester, ai: ai);
      await tester.enterText(find.byType(TextField), 'Ich habe müde');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);
      expect(ai.calls, 1);
      expect(find.text('ONE SMALL FIX'), findsOneWidget);
      expect(find.text('Ich bin müde'), findsOneWidget);
      expect(TutorStore.instance.chats('de'), hasLength(1));
    });

    testWidgets('premium: an AI reply can be reported, app lines cannot', (
      tester,
    ) async {
      PremiumStore.instance.resetForTest(premium: true);
      final reports = _Reports();
      final ai = _Ai(
        (chat) async => const TutorMessage(mine: false, text: 'Na und?'),
      );
      await _open(tester, ai: ai, reports: reports);
      // The greeting and topic cards are the app's own: nothing to report.
      expect(find.byTooltip('Report this reply'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Hallo Boo');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);
      await tester.tap(find.byTooltip('Report this reply'));
      await _settle(tester);
      expect(find.text('Report this reply'), findsOneWidget);
      // A reason first; the note is optional.
      final send = find.widgetWithText(FilledButton, 'Send report');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.tap(find.text('Offensive or harmful'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Tell us more (optional)'),
        'Rude',
      );
      await tester.tap(send);
      // The thanks shows for a few seconds, so look before it goes.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(reports.sent, [
        (TutorReportReason.harmful, 'Rude', 'Na und?', 'Hallo Boo'),
      ]);
      expect(find.textContaining('Thanks for telling us'), findsOneWidget);
      final events = [for (final (name, _) in Analytics.logged!) name];
      expect(events, contains('word_boo_report'));
    });

    testWidgets('premium: a failed reply can be sent again, once', (
      tester,
    ) async {
      PremiumStore.instance.resetForTest(premium: true);
      var fail = true;
      final ai = _Ai((chat) async {
        if (fail) throw TutorError.offline;
        expect(chat.messages.where((m) => m.mine), hasLength(1));
        return const TutorMessage(mine: false, text: 'Hallo!');
      });
      await _open(tester, ai: ai);
      await tester.enterText(find.byType(TextField), 'Hallo');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await _settle(tester);
      expect(find.textContaining('couldn\u2019t reach'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await _settle(tester);
      expect(find.text('Hallo!'), findsOneWidget);
      expect(find.text('Hallo'), findsOneWidget);
      expect(ai.calls, 2);
    });
  });
}
