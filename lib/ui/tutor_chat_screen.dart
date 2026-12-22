import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/ad_service.dart';
import '../services/analytics.dart';
import '../services/goals_store.dart';
import '../services/premium_store.dart';
import '../services/profile_store.dart';
import '../services/progress_store.dart';
import '../services/sound_service.dart';
import '../services/streak.dart';
import '../services/tutor_questions.dart';
import '../services/tutor_store.dart';
import '../services/vocab.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'mascot.dart';
import 'tutor_upgrade_sheet.dart';

/// Roleplays the Premium tutor plays; ids match the server's.
const kTutorRoleplays = <(String, String, String)>[
  ('cafe', 'Order at a café', 'A1 · 5 min'),
  ('neighbour', 'Meet a neighbour', 'A1 · small talk'),
  ('doctor', 'At the doctor', 'A2 · say how you feel'),
  ('flat', 'Find a flat', 'A2 · call a landlord'),
  ('interview', 'Job interview', 'A2 · your experience'),
  ('handover', 'Hospital shift handover', 'B1 · for nurses'),
];

/// One line in the chat.
class _Line {
  const _Line.mine(this.text)
    : mine = true,
      bold = '',
      after = '',
      tag = null,
      good = false,
      score = null,
      message = null;

  const _Line.tutor(
    this.text, {
    this.bold = '',
    this.after = '',
    this.tag,
    this.good = false,
    this.score,
  }) : mine = false,
       message = null;

  _Line.ai(TutorMessage this.message)
    : mine = message.mine,
      text = message.text,
      bold = '',
      after = '',
      tag = null,
      good = false,
      score = null;

  final bool mine;
  final String text;
  final String bold;
  final String after;

  /// "Richtig! +10 XP" or "Not quite", above a reply to an answer.
  final String? tag;
  final bool good;

  /// (right, out of, xp) for the end of a round.
  final (int, int, int)? score;

  /// A Premium reply, with its correction and new word.
  final TutorMessage? message;

  /// This line as saved in a chat.
  TutorMessage get saved =>
      message ??
      TutorMessage(
        mine: mine,
        text: text,
        bold: bold,
        after: after,
        tag: tag,
        good: good,
        score: score == null ? null : [score!.$1, score!.$2, score!.$3],
      );

  /// A saved line, back on screen: a Free round's line as it was, or a
  /// Premium message with its fix and new word.
  factory _Line.from(TutorMessage m, {required bool free}) {
    if (m.mine) return _Line.mine(m.text);
    if (!free) return _Line.ai(m);
    final s = m.score;
    return _Line.tutor(
      m.text,
      bold: m.bold,
      after: m.after,
      tag: m.tag,
      good: m.good,
      score: s != null && s.length == 3 ? (s[0], s[1], s[2]) : null,
    );
  }
}

enum _Step { home, busy, games, ask, build, end, offerAd }

/// The tutor chat for a language. Free learners pick a topic and answer the
/// tutor's questions by tapping; Premium learners can also type anything,
/// get corrections, play roleplays and keep their chats.
class TutorChatScreen extends StatefulWidget {
  const TutorChatScreen({
    super.key,
    required this.lang,
    this.service = const WordService(),
    this.ai = const TutorAi(),
    this.reports = const TutorReports(),
  });

  final String lang;
  final WordService service;
  final TutorAi ai;
  final TutorReports reports;

  @override
  State<TutorChatScreen> createState() => _TutorChatScreenState();
}

class _TutorChatScreenState extends State<TutorChatScreen> {
  final _store = TutorStore.instance;
  final _premium = PremiumStore.instance;
  final _scroll = ScrollController();
  final _input = TextEditingController();
  final _scaffold = GlobalKey<ScaffoldState>();
  final _maker = TutorQuestions();

  final List<_Line> _lines = [];
  final List<Timer> _timers = [];
  bool _typing = false;
  _Step _step = _Step.home;

  List<ShownWord> _words = const [];
  List<ShownWord> _today = const [];

  TutorTopic _topic = TutorTopic.words;
  TutorGame _game = TutorGame.match;
  List<TutorQuestion> _round = const [];
  int _q = 0;
  int _right = 0;
  final List<int> _built = [];

  /// The Premium chat being had, saved as it grows.
  TutorChat? _chat;

  /// The Free round being played, saved as it grows.
  TutorChat? _session;

  /// Right answers in a row now, and the most this round.
  int _run = 0;
  int _bestRun = 0;
  bool _waitingAi = false;
  String? _retryText;

  String get _language => kLanguageNames[widget.lang] ?? widget.lang;
  bool get _isPremium => _premium.isPremium;

  @override
  void initState() {
    super.initState();
    _premium.addListener(_refresh);
    _load();
  }

  Future<void> _load() async {
    unawaited(_store.load());
    try {
      final words = await widget.service.pathWords(widget.lang);
      final today = await widget.service.todayWords();
      if (!mounted) return;
      setState(() {
        _words = words;
        _today = today;
      });
    } catch (_) {
      // No native side (tests): rounds use whatever words were given.
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _premium.removeListener(_refresh);
    for (final t in _timers) {
      t.cancel();
    }
    _scroll.dispose();
    _input.dispose();
    super.dispose();
  }

  void _later(Duration d, VoidCallback fn) => _timers.add(
    Timer(d, () {
      if (mounted) fn();
    }),
  );

  /// Scrolls to the newest message. A long list only estimates its full
  /// height until the last messages are laid out, so one scroll can stop
  /// short: it goes again until it really is at the end.
  void _toBottom() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd(3));

  Future<void> _scrollToEnd(int tries) async {
    if (!_scroll.hasClients || tries == 0) return;
    final end = _scroll.position.maxScrollExtent;
    if (_scroll.position.pixels >= end) return;
    await _scroll.animateTo(
      end,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
    if (mounted) await _scrollToEnd(tries - 1);
  }

  void _add(_Line line) {
    setState(() => _lines.add(line));
    final session = _session;
    if (_chat == null && session != null) {
      session.messages.add(line.saved);
      _store.saveChat(session);
    }
    _toBottom();
  }

  void _upgrade(String from) {
    unawaited(Analytics.log('word_boo_upgrade', {'from': from}));
    showTutorUpgrade(context);
  }

  /// The tutor "types" each line in turn, then [then] runs.
  void _say(List<_Line> lines, [VoidCallback? then]) {
    var i = 0;
    void next() {
      if (i >= lines.length) {
        setState(() => _typing = false);
        then?.call();
        return;
      }
      setState(() => _typing = true);
      _toBottom();
      final line = lines[i++];
      final pause = MediaQuery.disableAnimationsOf(context) ? 200 : 650;
      _later(Duration(milliseconds: pause), () {
        _add(line);
        next();
      });
    }

    next();
  }

  void _you(String text) {
    HapticFeedback.selectionClick();
    _built.clear();
    _step = _Step.busy;
    _add(_Line.mine(text));
  }

  // --- Free rounds ---------------------------------------------------------

  void _pickTopic(TutorTopic topic, String label) {
    _session = TutorChat(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      lang: widget.lang,
      title: label,
      free: true,
    );
    unawaited(
      Analytics.log('word_boo_topic', {
        'topic': topic.name,
        'lang': widget.lang,
      }),
    );
    _you(label);
    if (topic == TutorTopic.games) {
      _say([
        const _Line.tutor('Game time! Which one do you want to play?'),
      ], () => setState(() => _step = _Step.games));
      return;
    }
    _startRound(topic);
  }

  void _startRound(TutorTopic topic, {TutorGame game = TutorGame.match}) {
    _topic = topic;
    _game = game;
    if (!_isPremium && _store.needsAdForRound) {
      _say([
        const _Line.tutor(
          'That\u2019s your free rounds for today. Watch a short ad for one '
          'more, or go Premium for as many as you like.',
        ),
      ], () => setState(() => _step = _Step.offerAd));
      AdService.instance.preloadRewarded();
      return;
    }
    final round = _maker.round(
      topic: topic,
      lang: widget.lang,
      words: _words,
      today: _today,
      game: game,
    );
    if (round.isEmpty) {
      _say([
        _Line.tutor(
          'I don\u2019t have enough $_language for that one yet. Try another topic!',
        ),
      ], () => setState(() => _step = _Step.end));
      return;
    }
    _store.roundPlayed();
    if (topic == TutorTopic.games) {
      unawaited(Analytics.log('word_boo_game', {'game': game.name}));
    }
    _round = round;
    _right = 0;
    _run = 0;
    _bestRun = 0;
    final intro = switch (topic) {
      TutorTopic.grammar => 'Grammar it is! ${round.length} quick ones.',
      TutorTopic.words =>
        'Let\u2019s grow your words! ${round.length} questions.',
      TutorTopic.daily =>
        _today.any((w) => w.lang == widget.lang)
            ? 'Here are today\u2019s words. Let\u2019s see if they stuck!'
            : 'Let\u2019s practise your first words!',
      TutorTopic.games => '${game.label}! Ready? ${round.length} questions.',
    };
    _say([_Line.tutor(intro)], () => _ask(0));
  }

  void _ask(int q) {
    _q = q;
    final question = _round[q];
    final lead = q == _round.length - 1
        ? 'Last one! '
        : 'Question ${q + 1} of ${_round.length}. ';
    _say(
      [
        _Line.tutor(
          '$lead${question.prompt}',
          bold: question.bold,
          after: question.after,
        ),
      ],
      () => setState(() => _step = question.isBuild ? _Step.build : _Step.ask),
    );
  }

  void _answer(String text) {
    final question = _round[_q];
    final ok = question.isRight(text);
    _you(text);
    if (ok) {
      _right++;
      _run++;
      if (_run > _bestRun) _bestRun = _run;
      // XP towards the level; counts as practice, like a lesson.
      ProgressStore.instance.addBonusXp(widget.lang, 10);
    } else {
      _run = 0;
    }
    unawaited(SoundService.play(ok ? Sfx.correct : Sfx.wrong));
    _say(
      [
        _Line.tutor(
          ok ? question.good : question.bad,
          tag: ok ? 'Richtig! +10 XP' : 'Not quite',
          good: ok,
        ),
      ],
      () {
        if (_q + 1 < _round.length) return _ask(_q + 1);
        unawaited(SoundService.play(Sfx.complete));
        _roundDone();
        _say([
          _Line.tutor(
            'That\u2019s a wrap! Here is how you did:',
            score: (_right, _round.length, _right * 10),
          ),
          _Line.tutor(
            _right == _round.length
                ? 'Perfect round! What next?'
                : 'Nice work. What next?',
          ),
        ], () => setState(() => _step = _Step.end));
      },
    );
  }

  /// A finished round counts like a lesson: quests, badges and the day's
  /// streak for the language being learned.
  void _roundDone() {
    final xp = _right * 10;
    GoalsStore.instance.chatRoundDone(xp: xp, bestRun: _bestRun);
    if (learningSubject() == widget.lang) countLearningDay(widget.lang);
    unawaited(
      Analytics.log('word_boo_round_end', {
        'topic': _topic.name,
        'lang': widget.lang,
        'right': _right,
        'total': _round.length,
        'xp': xp,
      }),
    );
  }

  Future<void> _watchAdForRound() async {
    final earned = await AdService.instance.showRewarded();
    unawaited(Analytics.log('word_boo_ad_round', {'earned': earned ? 1 : 0}));
    if (!mounted) return;
    if (!earned) {
      _say([
        const _Line.tutor('No ad could load just now. Try again in a minute.'),
      ], () => setState(() => _step = _Step.offerAd));
      return;
    }
    _you('One more round');
    // The ad paid for this round: it doesn't count against the free ones.
    final round = _maker.round(
      topic: _topic,
      lang: widget.lang,
      words: _words,
      today: _today,
      game: _game,
    );
    if (round.isEmpty) return _startRound(_topic, game: _game);
    _round = round;
    _right = 0;
    _run = 0;
    _bestRun = 0;
    _say([const _Line.tutor('Los geht\u2019s!')], () => _ask(0));
  }

  void _home() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _input.clear();
    setState(() {
      _lines.clear();
      _typing = false;
      _waitingAi = false;
      _retryText = null;
      _chat = null;
      _session = null;
      _round = const [];
      _step = _Step.home;
    });
  }

  // --- Premium chat --------------------------------------------------------

  void _openChat(TutorChat chat) {
    _home();
    unawaited(
      Analytics.log('word_boo_history_open', {
        'kind': chat.free ? 'round' : 'chat',
      }),
    );
    setState(() {
      // A past round is only to look back on; a conversation goes on.
      if (!chat.free) _chat = chat;
      _lines.addAll(chat.messages.map((m) => _Line.from(m, free: chat.free)));
      _step = _Step.end;
    });
    _toBottom();
  }

  void _startRoleplay(String id, String title) {
    _home();
    unawaited(Analytics.log('word_boo_roleplay', {'id': id}));
    _chat = TutorChat(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      lang: widget.lang,
      title: title,
      scenario: id,
    );
    _send('Let\u2019s start: $title');
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _waitingAi) return;
    if (!_isPremium) return _upgrade('send');
    _input.clear();
    final chat = _chat ??= TutorChat(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      lang: widget.lang,
      title: text.length > 40 ? '${text.substring(0, 40)}…' : text,
    );
    final mine = TutorMessage(mine: true, text: text);
    chat.messages.add(mine);
    // What was used, never what was typed.
    unawaited(
      Analytics.log('word_boo_message', {
        'lang': chat.lang,
        'roleplay': chat.scenario ?? 'none',
      }),
    );
    _you(text);
    setState(() {
      _waitingAi = true;
      _typing = true;
      _retryText = null;
    });
    try {
      final reply = await widget.ai.reply(
        chat,
        level: ProfileStore.instance.levelFor(widget.lang).clamp(1, 3),
      );
      if (!mounted) return;
      chat.messages.add(reply);
      _store.saveChat(chat);
      setState(() {
        _typing = false;
        _waitingAi = false;
        _step = _Step.end;
      });
      _add(_Line.ai(reply));
    } on TutorError catch (e) {
      if (!mounted) return;
      // Not answered: take the message back out so a retry sends it once.
      chat.messages.remove(mine);
      unawaited(Analytics.log('word_boo_reply_error', {'error': e.name}));
      setState(() {
        _typing = false;
        _waitingAi = false;
        _step = _Step.end;
        _retryText = e == TutorError.offline || e == TutorError.failed
            ? text
            : null;
      });
      _add(
        _Line.tutor(switch (e) {
          TutorError.offline => 'I couldn\u2019t reach the internet. Check your connection and try again.',
          TutorError.notPremium =>
            'Your Premium isn\u2019t showing up yet. Try again in a moment.',
          TutorError.dailyLimit =>
            'We\u2019ve chatted a lot today! Let\u2019s pick it up tomorrow.',
          TutorError.failed => 'Something went wrong on my side. Try again?',
        }),
      );
    }
  }

  // --- Building the screen -------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GradientBackground(
      child: Scaffold(
        key: _scaffold,
        backgroundColor: Colors.transparent,
        drawer: _drawer(context),
        body: SafeArea(
          child: Column(
            children: [
              _header(theme),
              Expanded(
                child: _step == _Step.home && _lines.isEmpty
                    ? _homeView(theme)
                    : _thread(theme),
              ),
              _footer(theme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ThemeData theme) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Your chats',
          onPressed: () => _scaffold.currentState?.openDrawer(),
          icon: const Icon(Icons.menu_rounded),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _BooAvatar(size: 38),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Boo',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    _typing ? 'typing…' : 'Online · $_language',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _typing
                          ? brandAccent(context)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'New chat',
          onPressed: _home,
          icon: const Icon(Icons.edit_outlined),
        ),
      ],
    ),
  );

  Color _card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0x22FFFFFF)
      : Colors.white.withValues(alpha: 0.88);

  Widget _homeView(ThemeData theme) {
    final name = ProfileStore.instance.name.trim();
    final topics = [
      (
        TutorTopic.grammar,
        'Grammar',
        sub: 'Short rules, with practice',
        Icons.menu_book_rounded,
        const Color(0xFF1556BD),
      ),
      (
        TutorTopic.words,
        'Words',
        sub: 'Learn new words',
        Icons.translate_rounded,
        const Color(0xFF0E7A5A),
      ),
      (
        TutorTopic.daily,
        'Daily words',
        sub: 'Today\u2019s words from your lessons',
        Icons.today_rounded,
        const Color(0xFFB06A00),
      ),
      (
        TutorTopic.games,
        'Games',
        sub: 'Quick rounds to test yourself',
        Icons.sports_esports_rounded,
        const Color(0xFFA3214E),
      ),
    ];
    Widget tile((TutorTopic, String, IconData, Color, {String sub}) t) {
      final (topic, title, :sub, icon, ink) = t;
      return Material(
        color: _card(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _pickTopic(topic, title),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: ink, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      children: [
        const SizedBox(height: 12),
        const Center(child: Mascot(size: 96, mood: GhostMood.happy)),
        const SizedBox(height: 10),
        Text(
          name.isEmpty ? 'Hallo!' : 'Hallo, $name!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'What do you want to practise today?',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),
        for (var r = 0; r < topics.length; r += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(topics[r])),
                  const SizedBox(width: 10),
                  Expanded(child: tile(topics[r + 1])),
                ],
              ),
            ),
          ),
        if (_isPremium) ...[
          const SizedBox(height: 16),
          Text(
            'Or just type anything below, in $_language or English.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  /// Asks why the AI reply at [i] is a problem and files the report.
  Future<void> _report(int i) async {
    final reply = _lines[i].message;
    if (reply == null) return;
    var asked = '';
    for (var j = i - 1; j >= 0; j--) {
      if (_lines[j].mine) {
        asked = _lines[j].text;
        break;
      }
    }
    final picked = await showModalBottomSheet<(TutorReportReason, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ReportSheet(),
    );
    if (picked == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(Analytics.log('word_boo_report', {'reason': picked.$1.name}));
    try {
      await widget.reports.send(
        reply: reply,
        asked: asked,
        lang: widget.lang,
        scenario: _chat?.scenario,
        reason: picked.$1,
        note: picked.$2,
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Thanks for telling us. We\u2019ll look at this reply.',
          ),
        ),
      );
    } on TutorError {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Couldn\u2019t send your report. Try again?'),
        ),
      );
    }
  }

  Widget _thread(ThemeData theme) => ListView.builder(
    controller: _scroll,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    itemCount: _lines.length + (_typing ? 1 : 0),
    itemBuilder: (context, i) {
      if (i == _lines.length) return const _TypingDots();
      final line = _lines[i];
      final first = !line.mine && (i == 0 || _lines[i - 1].mine);
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: line.mine
            ? _MineBubble(text: line.text)
            : _TutorLine(
                line: line,
                showGhost: first,
                lang: widget.lang,
                service: widget.service,
                card: _card(context),
                onReport: line.message == null ? null : () => _report(i),
              ),
      );
    },
  );

  Widget _footer(ThemeData theme) {
    final chips = _chips();
    final question = _round.isNotEmpty && _q < _round.length
        ? _round[_q]
        : null;
    final building = _step == _Step.build && question != null;
    final built = building
        ? _built.map((i) => question.tiles[i]).join(' ')
        : '';
    final full = building && _built.length == question.tiles.length;
    final canType =
        _isPremium &&
        !building &&
        _step != _Step.ask &&
        _step != _Step.games &&
        !_typing;
    final accent = brandAccent(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: chips,
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
            decoration: BoxDecoration(
              color: theme.brightness == Brightness.dark
                  ? const Color(0xFF2A1A22)
                  : Colors.white,
              borderRadius: BorderRadius.circular(26),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A1E50A0),
                  blurRadius: 18,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: canType
                      ? TextField(
                          controller: _input,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Write in $_language or English…',
                            counterText: '',
                            filled: false,
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        )
                      : Semantics(
                          liveRegion: true,
                          child: Text(
                            building
                                ? (built.isEmpty
                                      ? 'Tap the words in order…'
                                      : built)
                                : _typing
                                ? 'Boo is writing…'
                                : _step == _Step.home
                                ? 'Pick a topic to start'
                                : 'Tap a reply above',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: built.isEmpty
                                  ? FontWeight.w400
                                  : FontWeight.w800,
                              color: built.isEmpty
                                  ? theme.colorScheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                ),
                if (!_isPremium)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      button: true,
                      label: 'Type your own message, Premium',
                      excludeSemantics: true,
                      child: Material(
                        color: const Color(0xFFFFE7B3),
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => _upgrade('type'),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_rounded,
                                  size: 13,
                                  color: Color(0xFF6A4300),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Type',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF6A4300),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Builder(
                  builder: (context) {
                    final ready =
                        full || (canType && _input.text.trim().isNotEmpty);
                    return IconButton.filled(
                      tooltip: 'Send',
                      style: IconButton.styleFrom(
                        backgroundColor: accent,
                        disabledBackgroundColor: accent.withValues(alpha: 0.3),
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white,
                        minimumSize: const Size(44, 44),
                      ),
                      onPressed: !ready
                          ? null
                          : full
                          ? () => _answer(built)
                          : () => _send(_input.text),
                      icon: const Icon(Icons.arrow_upward_rounded),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The reply buttons above the chat bar for the current step.
  List<Widget> _chips() {
    if (_typing) return const [];
    Widget chip(
      String label,
      VoidCallback? onTap, {
      bool primary = false,
      bool gold = false,
      bool used = false,
    }) => _Chip(
      label: label,
      onTap: used ? null : onTap,
      primary: primary,
      gold: gold,
    );
    final question = _round.isNotEmpty && _q < _round.length
        ? _round[_q]
        : null;
    switch (_step) {
      case _Step.games:
        return [
          for (final g in TutorGame.values)
            chip(g.label, () {
              _you(g.label);
              _startRound(TutorTopic.games, game: g);
            }),
        ];
      case _Step.ask:
        return [for (final o in question!.options) chip(o, () => _answer(o))];
      case _Step.build:
        return [
          for (var i = 0; i < question!.tiles.length; i++)
            chip(
              question.tiles[i],
              () => setState(() => _built.add(i)),
              used: _built.contains(i),
            ),
          if (_built.isNotEmpty) chip('Clear', () => setState(_built.clear)),
        ];
      case _Step.offerAd:
        return [
          chip('Go Premium', () => _upgrade('out_of_rounds'), gold: true),
          chip('Watch a short ad', _watchAdForRound, primary: true),
          chip('Another topic', _home),
        ];
      case _Step.end:
        if (_retryText != null) {
          final text = _retryText!;
          return [chip('Try again', () => _sendAgain(text), primary: true)];
        }
        if (_chat != null) return const [];
        if (_round.isEmpty) return [chip('Another topic', _home)];
        return [
          if (!_isPremium)
            chip('Ask why · Premium', () => _upgrade('ask_why'), gold: true),
          chip(
            _isPremium || !_store.needsAdForRound
                ? 'One more round'
                : 'One more round · ad',
            () {
              _you('One more round');
              _startRound(_topic, game: _game);
            },
          ),
          chip('Another topic', _home),
        ];
      case _Step.home:
      case _Step.busy:
        return const [];
    }
  }

  void _sendAgain(String text) {
    // The failed message is already on screen; send it without a copy.
    if (_lines.isNotEmpty && _lines.last.mine == false) _lines.removeLast();
    if (_lines.isNotEmpty && _lines.last.mine && _lines.last.text == text) {
      _lines.removeLast();
    }
    _send(text);
  }

  Widget _drawer(BuildContext context) {
    final theme = Theme.of(context);
    final chats = _store.chats(widget.lang);
    const gold = Color(0xFF7A4B00);
    Widget badge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE7B3),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'PREMIUM',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: gold,
        ),
      ),
    );
    void close() => Navigator.pop(context);
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          children: [
            Row(
              children: [
                const _BooAvatar(size: 40),
                const SizedBox(width: 10),
                Text(
                  'Boo',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: brandAccent(context),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () {
                close();
                _home();
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('New chat'),
            ),
            if (chats.isNotEmpty) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'YOUR CHATS',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final c in chats)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: c.id == _chat?.id,
                  title: Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete chat',
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    onPressed: () {
                      _store.deleteChat(c.id);
                      if (_chat?.id == c.id) _home();
                      setState(() {});
                    },
                  ),
                  onTap: () {
                    close();
                    _openChat(c);
                  },
                ),
            ],
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Text(
                    'ROLEPLAYS',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (!_isPremium) badge(),
                ],
              ),
            ),
            for (final (id, title, sub) in kTutorRoleplays)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(sub),
                trailing: Icon(
                  _isPremium ? Icons.chevron_right_rounded : Icons.lock_rounded,
                  size: 20,
                ),
                onTap: () {
                  close();
                  if (_isPremium) {
                    _startRoleplay(id, title);
                  } else {
                    _upgrade('roleplay');
                  }
                },
              ),
            if (!_isPremium) ...[
              const SizedBox(height: 16),
              Card(
                color: const Color(0xFFFFFAEE),
                child: ListTile(
                  title: const Text(
                    'Ask me anything',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF1B1D24),
                    ),
                  ),
                  subtitle: const Text(
                    'Chat freely with Boo',
                    style: TextStyle(color: Color(0xFF4B5468)),
                  ),
                  trailing: badge(),
                  onTap: () {
                    close();
                    _upgrade('drawer');
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MineBubble extends StatelessWidget {
  const _MineBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        decoration: BoxDecoration(
          color: brandAccent(context),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(6),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            height: 1.4,
          ),
        ),
      ),
    ),
  );
}

class _TutorLine extends StatelessWidget {
  const _TutorLine({
    required this.line,
    required this.showGhost,
    required this.lang,
    required this.service,
    required this.card,
    this.onReport,
  });

  final _Line line;
  final bool showGhost;
  final String lang;
  final WordService service;
  final Color card;

  /// Reports this AI reply; null for the app's own lines.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = brandAccent(context);
    final message = line.message;
    final base = theme.textTheme.bodyLarge?.copyWith(height: 1.5);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 30,
          child: showGhost ? const _BooAvatar(size: 30) : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (line.tag != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: line.good
                          ? const Color(0xFFDDF5EA)
                          : const Color(0xFFFDE3E4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      line.tag!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: line.good
                            ? const Color(0xFF0E5A44)
                            : const Color(0xFF9B1C24),
                      ),
                    ),
                  ),
                ),
              if (message != null && message.hasFix)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ONE SMALL FIX',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: Color(0xFFB4232A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message.wrong!,
                        style: base?.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        message.right!,
                        style: base?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0E7A5A),
                        ),
                      ),
                    ],
                  ),
                ),
              Text.rich(
                TextSpan(
                  style: base,
                  children: [
                    TextSpan(text: line.text),
                    if (line.bold.isNotEmpty)
                      TextSpan(
                        text: line.bold,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    if (line.after.isNotEmpty) TextSpan(text: line.after),
                  ],
                ),
              ),
              if (line.score case (final right, final total, final xp))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      _Stat(value: '$right/$total', label: 'right', card: card),
                      const SizedBox(width: 8),
                      _Stat(value: '+$xp', label: 'XP', card: card),
                    ],
                  ),
                ),
              if (message != null && message.hasWord)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.volume_up_rounded,
                      size: 18,
                      color: accent,
                    ),
                    label: Text(
                      message.wordMeaning == null
                          ? message.word!
                          : '${message.word} · ${message.wordMeaning}',
                    ),
                    onPressed: () => service.speak(message.word!, lang),
                  ),
                ),
              if (message != null)
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Listen',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => service.speak(message.text, lang),
                      icon: const Icon(Icons.volume_up_outlined, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Copy',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: message.text));
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(const SnackBar(content: Text('Copied')));
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                    if (onReport != null)
                      IconButton(
                        tooltip: 'Report this reply',
                        visualDensity: VisualDensity.compact,
                        onPressed: onReport,
                        icon: const Icon(Icons.flag_outlined, size: 19),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.card});

  final String value;
  final String label;
  final Color card;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: brandAccent(context),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.onTap,
    this.primary = false,
    this.gold = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final accent = brandAccent(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final used = onTap == null;
    final bg = gold
        ? const Color(0xFFFFF4DA)
        : primary
        ? accent
        : used
        ? (dark ? const Color(0x14FFFFFF) : const Color(0xFFEEF1F7))
        : (dark ? const Color(0x22FFFFFF) : Colors.white);
    final fg = gold
        ? const Color(0xFF6A4300)
        : primary
        ? Colors.white
        : used
        ? const Color(0xFF9AA5B8)
        : (dark ? Colors.white : const Color(0xFF1556BD));
    final border = gold
        ? const Color(0xFFFFD27A)
        : primary
        ? accent
        : used
        ? Colors.transparent
        : accent.withValues(alpha: 0.45);
    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border, width: 1.5)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Boo is typing',
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          const _BooAvatar(size: 30),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0x22FFFFFF)
                  : Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: Opacity(
                        opacity:
                            0.35 +
                            0.65 *
                                (0.5 +
                                    0.5 *
                                        math.sin(
                                          (_c.value - i * 0.15) * 2 * math.pi,
                                        )),
                        child: const CircleAvatar(
                          radius: 3.5,
                          backgroundColor: Color(0xFF7A8AA6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Boo inside a soft round badge, like a chat app's avatar.
class _BooAvatar extends StatelessWidget {
  const _BooAvatar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dark
              ? Colors.white.withValues(alpha: 0.10)
              : const Color(0xFFCFE6F0).withValues(alpha: 0.55),
        ),
        child: Mascot(size: size * 0.78),
      ),
    );
  }
}

/// Why an AI reply is being reported, with an optional note. Pops the
/// reason and the note.
class _ReportSheet extends StatefulWidget {
  const _ReportSheet();

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  TutorReportReason? _reason;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = brandAccent(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Report this reply',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Boo\u2019s replies are written by AI and can be wrong. '
              'Tell us what went wrong and we\u2019ll look at it.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final r in TutorReportReason.values)
              Semantics(
                selected: _reason == r,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _reason == r
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: _reason == r ? accent : null,
                  ),
                  title: Text(r.label),
                  onTap: () => setState(() => _reason = r),
                ),
              ),
            const SizedBox(height: 4),
            TextField(
              controller: _note,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Tell us more (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _reason == null
                  ? null
                  : () => Navigator.pop(context, (_reason!, _note.text)),
              child: const Text('Send report'),
            ),
          ],
        ),
      ),
    );
  }
}
