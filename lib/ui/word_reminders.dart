import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/word_service.dart';
import '../services/streak.dart';
import '../services/progress_store.dart';
import '../services/profile_store.dart';
import 'revision_screen.dart';

const _violet = Color(0xFF6E4CF5);

/// Bumped when word settings or the revision change, so cards reload.
final ValueNotifier<int> wordRemindersChanged = ValueNotifier(0);

const kUnlockChoices = {
  1: 'Every unlock',
  2: 'Every 2nd unlock',
  3: 'Every 3rd unlock',
};
const kDailyCapChoices = {10: '10', 20: '20', 30: '30', 0: 'No limit'};

/// "every 2nd unlock · up to 30 a day"
String wordFrequencyLabel(WordState s) {
  final every = kUnlockChoices[s.unlockEvery] ?? kUnlockChoices[2]!;
  final cap = s.dailyWordCap == 0
      ? 'no daily limit'
      : 'up to ${s.dailyWordCap} a day';
  return '${every[0]}${every.substring(1).toLowerCase()} · $cap';
}

/// How often unlock words appear, and how many a day. The same sheet opens
/// from the Levels screen and from Profile.
Future<void> showWordFrequencySheet(
  BuildContext context, {
  WordService service = const WordService(),
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _FrequencySheet(service: service),
);

class _FrequencySheet extends StatefulWidget {
  const _FrequencySheet({required this.service});

  final WordService service;

  @override
  State<_FrequencySheet> createState() => _FrequencySheetState();
}

class _FrequencySheetState extends State<_FrequencySheet> {
  WordState? _state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await widget.service.getState();
      if (mounted) setState(() => _state = s);
    } catch (_) {
      // No native side.
    }
  }

  Future<void> _set({int? unlockEvery, int? dailyWordCap}) async {
    HapticFeedback.selectionClick();
    try {
      final s = await widget.service.update(
        unlockEvery: unlockEvery,
        dailyWordCap: dailyWordCap,
      );
      if (mounted) setState(() => _state = s);
      wordRemindersChanged.value++;
    } catch (_) {
      // No native side.
    }
  }

  Future<void> _turnOn() async {
    try {
      final state = await widget.service.getState();
      if (!state.notificationsGranted) {
        final granted = await widget.service.requestNotificationPermission();
        if (!granted) {
          await widget.service.openNotificationSettings();
          return;
        }
      }
      final s = await widget.service.update(enabled: true, onUnlock: true);
      if (mounted) setState(() => _state = s);
      wordRemindersChanged.value++;
    } catch (_) {
      // No native side.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final s = _state;
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Words on unlock',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pick how often a new word appears when you unlock your phone. '
              'After every 10 words you get a quick revision.',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            if (s == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (!s.enabled)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB627).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.notifications_off_rounded,
                          color: Color(0xFFE08A00),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(child: Text('Unlock words are off.')),
                        TextButton(
                          onPressed: _turnOn,
                          child: const Text('Turn on'),
                        ),
                      ],
                    ),
                  ),
                ),
              title('Show a word'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in kUnlockChoices.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: s.unlockEvery == e.key,
                      onSelected: (_) => _set(unlockEvery: e.key),
                    ),
                ],
              ),
              title('New words a day'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in kDailyCapChoices.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: s.dailyWordCap == e.key,
                      onSelected: (_) => _set(dailyWordCap: e.key),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _violet.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.replay_rounded, color: _violet),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Revision at 10, 20 and 30: test yourself on what '
                        'you saw today. Misses come back until you get them, '
                        'and a finished revision keeps your streak going.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// On the Levels screen: today's revision, only while one is waiting.
/// (How often words appear is set in Profile › Words on unlock.)
class WordReminderCard extends StatefulWidget {
  const WordReminderCard({super.key, this.service = const WordService()});

  final WordService service;

  @override
  State<WordReminderCard> createState() => _WordReminderCardState();
}

class _WordReminderCardState extends State<WordReminderCard>
    with WidgetsBindingObserver {
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    wordRemindersChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    wordRemindersChanged.removeListener(_load);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    var pending = 0;
    try {
      pending = (await widget.service.getState()).revisionPending;
    } catch (_) {
      // No native side: nothing to show.
    }
    if (mounted) setState(() => _pending = pending);
  }

  Future<void> _revise() async {
    await showRevision(context, service: widget.service);
    _load();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOutCubic,
    child: _pending == 0
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _RevisionReady(words: _pending, onStart: _revise),
          ),
  );
}

class _RevisionReady extends StatelessWidget {
  const _RevisionReady({required this.words, required this.onStart});

  final int words;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = (words + 9) ~/ 10;
    final profile = ProfileStore.instance;
    final things = profile.learnsLanguage || profile.exams.isEmpty
        ? 'words'
        : 'questions';
    final subject = learningSubject();
    final streak = currentStreak();
    final done = ProgressStore.instance.streakDoneToday(subject);
    // Revision is what counts: say what it does for the streak.
    final stake = done
        ? null
        : streak > 0
        ? 'Keeps your $streak-day streak going'
        : 'Finish it to start a streak';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_violet, Color(0xFF9B7BFF)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(Icons.replay_rounded, color: Colors.white, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Revision ready',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '$words $things · about $minutes min',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                if (stake != null)
                  Text(
                    '🔥 $stake',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _violet,
              // The theme's buttons fill the width; this one sits in a row.
              minimumSize: const Size(72, 40),
            ),
            onPressed: onStart,
            child: const Text(
              'Start',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
