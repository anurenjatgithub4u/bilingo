import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../home_screen.dart';
import '../services/arrest_store.dart';
import '../services/auth_service.dart';
import '../services/malayalam_meanings.dart';
import '../services/profile_store.dart';
import '../services/word_interactions.dart';
import '../services/word_service.dart';
import 'about_screen.dart';
import 'app_theme.dart';
import 'arrest_screen.dart';
import 'auth_screens.dart';
import 'bold_style.dart';
import 'mascot.dart';
import 'path_tab.dart';
import 'premium_screen.dart';
import 'tracked_apps_screen.dart';
import 'patrol.dart';
import 'saved_words_screen.dart';
import 'word_status_screen.dart';
import 'revision_screen.dart';
import 'word_reminders.dart';
import '../services/premium_store.dart';
import '../services/progress_store.dart';
import '../services/streak.dart';
import '../services/reels.dart' show kCodeNames;
import '../services/vocab.dart' show kLanguageNames;
import '../services/goals_store.dart';
import 'goals_ui.dart';
import 'invite_ui.dart';
import '../services/social_store.dart';
import 'social_ui.dart';
import 'account_ui.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, this.onBack});

  /// Switches back to the Home tab.
  final VoidCallback? onBack;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _store = ProfileStore.instance;
  final _words = const WordService();
  bool _wordsOn = false;
  WordState? _stats;

  @override
  void initState() {
    super.initState();
    _loadWordState();
  }

  Future<void> _loadWordState() async {
    try {
      final s = await _words.getState();
      if (mounted) {
        setState(() {
          _stats = s;
          _wordsOn = s.enabled && s.notificationsGranted;
        });
      }
    } catch (_) {
      // Native side unavailable; keep the switch off.
    }
  }

  Future<void> _setWordsOn(bool value) async {
    if (value) {
      final state = await _words.getState();
      if (!state.notificationsGranted) {
        final granted = await _words.requestNotificationPermission();
        if (!granted) {
          await _words.openNotificationSettings();
          return;
        }
      }
    }
    final s = await _words.update(enabled: value, onUnlock: true);
    if (mounted) setState(() => _wordsOn = s.enabled);
  }

  Future<void> _editName() async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(name: _store.name),
    );
    if (value != null && value.trim().isNotEmpty) await _store.setName(value);
  }

  void _openNotificationSettings() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          const GradientBackground(child: HomeScreen(service: WordService())),
    ),
  );

  /// The path for the subject being practised; from its current stop,
  /// Practise goes back to the feed.
  void _openLearningPath() {
    final code =
        _store.flowCode ?? (_store.flowMaths ? 'math' : _store.language);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => GradientBackground(
          child: Scaffold(
            appBar: AppBar(title: Text('Learning Path · ${subjectName(code)}')),
            body: SafeArea(
              top: false,
              child: PathTab(
                onPractise: () async {
                  if (code == 'math') {
                    await _store.setFlowMaths(true);
                  } else if (kCodeNames.containsKey(code)) {
                    await _store.setFlowCode(code);
                  } else {
                    if (code != _store.language) {
                      await _store.setLanguage(code);
                    }
                    await _store.setFlowMaths(false);
                  }
                  shellTabRequest.value = 0;
                  if (routeContext.mounted) {
                    Navigator.of(routeContext).popUntil((r) => r.isFirst);
                  }
                  widget.onBack?.call();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The signed-in user, or null (also when Firebase isn't running).
  dynamic get _user {
    try {
      return AuthService.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  void _open(Widget page) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => page))
          .then((_) => _loadWordState());

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _store,
          ProgressStore.instance,
          ArrestStore.instance,
          PremiumStore.instance,
          WordInteractions.instance,
        ]),
        builder: (context, _) {
          final arrests = ArrestStore.instance;
          // The ghost has no patrol, unless bail is still open.
          final jail = arrests.serving;
          final look = jail ? HeroLook.crimson : HeroLook.brand(context);
          final view = View.of(context);
          final top = view.padding.top / view.devicePixelRatio;
          final bottom = -view.padding.bottom / view.devicePixelRatio;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // The hero colour runs on behind the status bar.
              Positioned(
                top: -top,
                left: 0,
                right: 0,
                bottom: bottom,
                child: ColoredBox(color: look.hero),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: bottom,
                child: ColoredBox(color: c.sheet),
              ),
              ListView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 130),
                children: [
                  _hero(look, jail),
                  ColoredBox(
                    color: look.hero,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                      decoration: BoxDecoration(
                        color: c.sheet,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: _sheet(c, jail),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _hero(HeroLook look, bool jail) {
    final level = ProgressStore.instance.levelOf(currentSubject());
    final bail = ArrestStore.instance.bailLeft;
    return Container(
      color: look.hero,
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Profile',
                    style: boldType(
                      20,
                      Colors.white,
                      weight: FontWeight.w900,
                      spacing: -0.3,
                    ),
                  ),
                ),
                BoldPill(
                  label: 'Edit',
                  semantics: 'Edit your name',
                  background: look.pill,
                  foreground: Colors.white,
                  onTap: _editName,
                ),
              ],
            ),
          ),
          Semantics(
            image: true,
            label:
                '${level.xpIntoLevel} of ${level.xpNeeded} XP to level '
                '${level.level + 1}',
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: 180,
              child: CustomPaint(
                painter: RingPainter(
                  fraction: level.fraction,
                  color: look.ring,
                  track: look.pill,
                  width: 16,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Mascot(
                      size: 150,
                      mood: jail ? GhostMood.sad : GhostMood.happy,
                    ),
                    if (jail)
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(painter: _RingBarsPainter()),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _store.name.isEmpty ? 'Learner' : _store.name,
                maxLines: 1,
                style: boldType(
                  46,
                  Colors.white,
                  weight: FontWeight.w900,
                  height: 1.1,
                  spacing: -1.5,
                ),
              ),
            ),
          ),
          Text(
            jail ? 'You’re in jail' : 'Level ${level.level} ${level.rank}',
            textAlign: TextAlign.center,
            style: boldType(
              21,
              Colors.white,
              weight: FontWeight.w900,
              spacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            jail
                ? 'Answer $bail ${bail == 1 ? 'reel' : 'reels'} to walk free.'
                : '${level.xpNeeded - level.xpIntoLevel} XP to level '
                      '${level.level + 1}',
            textAlign: TextAlign.center,
            style: boldType(
              16,
              look.tint,
              weight: FontWeight.w700,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheet(BoldPalette c, bool jail) {
    final progress = ProgressStore.instance;
    final subject = currentSubject();
    final level = progress.levelOf(subject);
    final isLanguage = kLanguageNames.containsKey(subject);
    final streak = currentStreak();
    final count = isLanguage
        ? _stats?.learned[subject] ?? 0
        : progress.correctIn(subject);
    final accuracy = progress.accuracyIn(subject);
    final bail = ArrestStore.instance.bailLeft;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final premium = PremiumStore.instance.isPremium;
    final saved = WordInteractions.instance.savedIds.length;
    final tracked = _stats?.trackedApps.length ?? 0;
    final user = _user;
    final guest = user == null || user.isAnonymous == true;

    Widget stat(String value, String label) => Expanded(
      child: MergeSemantics(
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: boldType(
                  32,
                  c.ink,
                  weight: FontWeight.w900,
                  height: 1.1,
                  spacing: -1,
                ),
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: boldType(15, c.muted, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (jail) ...[
          BigButton(
            label: 'Pay bail: $bail ${bail == 1 ? 'reel' : 'reels'} left',
            background: c.urge,
            foreground: c.urgeInk,
            onTap: () => widget.onBack?.call(),
          ),
          if (ArrestStore.instance.current case final arrest?)
            PlainButton(
              label: 'Stand trial',
              color: c.ink,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => ArrestScreen(arrest: arrest),
                ),
              ),
            ),
          const SizedBox(height: 14),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            stat('$streak', 'day streak'),
            stat('$count', isLanguage ? 'words' : 'solved'),
            stat(
              accuracy == null ? '–' : '$accuracy%',
              isLanguage ? 'correct' : 'accuracy',
            ),
          ],
        ),
        const SizedBox(height: 22),
        Semantics(
          button: true,
          label:
              '${subjectName(subject)}, ${level.xpIntoLevel} of '
              '${level.xpNeeded} XP. Open learning path',
          excludeSemantics: true,
          child: InkWell(
            onTap: _openLearningPath,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subjectName(subject),
                          style: boldType(20, c.ink, weight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${level.xpIntoLevel} / ${level.xpNeeded} XP',
                        style: boldType(16, c.muted),
                      ),
                      Icon(Icons.chevron_right_rounded, color: c.muted),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      height: 18,
                      color: c.soft,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: level.fraction.clamp(0.0, 1.0),
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.within,
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const RapSheetCard(),
        const SizedBox(height: 12),
        Material(
          color: const Color(0xFFFFC53D),
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showPremium(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          premium ? 'BiLingo Premium' : 'Go Premium',
                          style: boldType(
                            19,
                            const Color(0xFF2B1C00),
                            weight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          premium
                              ? 'Thanks for supporting BiLingo'
                              : 'No ads, and limit every app you want',
                          style: boldType(
                            15,
                            const Color(0xFF2B1C00),
                            weight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF2B1C00),
                    size: 28,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (guest)
          _Row(
            icon: Icons.cloud_upload_outlined,
            label: 'Sign in',
            value: 'Save progress',
            onTap: () => _open(const LoginScreen()),
          ),
        _group('Learning', c),
        _Row(
          icon: Icons.shield_outlined,
          label: 'Leagues',
          value: SocialStore.instance.optIn
              ? '${SocialStore.instance.tierName} League'
              : 'Join',
          onTap: () => _open(const LeaguesScreen()),
        ),
        _Row(
          icon: Icons.people_outline_rounded,
          label: 'Friends',
          value: '${SocialStore.instance.friends.length}',
          onTap: () => _open(const FriendsScreen()),
        ),
        _Row(
          icon: Icons.card_giftcard_rounded,
          label: 'Invite friends',
          value: 'Get Premium',
          onTap: () => showInviteSheet(context),
        ),
        _Row(
          icon: Icons.emoji_events_outlined,
          label: 'Badges',
          value:
              '${GoalsStore.achievements.where((a) => GoalsStore.instance.levelOf(a) > 0).length}'
              ' of ${GoalsStore.achievements.length}',
          onTap: () => _open(const AchievementsScreen()),
        ),
        _Row(
          icon: Icons.flag_outlined,
          label: 'Daily quests',
          value: '${GoalsStore.instance.questsDone} of 3',
          onTap: () => showTodaySheet(context),
        ),
        _Row(
          icon: Icons.bookmark_outline_rounded,
          label: isLanguage ? 'Saved words' : 'Saved questions',
          value: '$saved',
          onTap: () => _open(const SavedWordsScreen()),
        ),
        // Marking known or hidden is for words only.
        if (isLanguage)
          _Row(
            icon: Icons.visibility_off_outlined,
            label: 'Known and hidden words',
            onTap: () => _open(const WordStatusScreen()),
          ),
        _Row(
          icon: Icons.notifications_none_rounded,
          label: isLanguage ? 'Word notifications' : 'Question notifications',
          onTap: _openNotificationSettings,
        ),
        _Row(
          icon: Icons.lock_open_rounded,
          label: isLanguage ? 'Words on unlock' : 'Questions on unlock',
          value: _stats == null
              ? ''
              : kUnlockChoices[_stats!.unlockEvery] ?? '',
          onTap: () async {
            await showWordFrequencySheet(context, service: _words);
            _loadWordState();
          },
        ),
        _Row(
          icon: Icons.replay_rounded,
          label: isLanguage
              ? 'Revise today’s words'
              : 'Revise today’s questions',
          value: (_stats?.revisionPending ?? 0) > 0 ? 'Ready' : '',
          onTap: () async {
            await showRevision(context, service: _words);
            _loadWordState();
          },
        ),
        if (isLanguage)
          _Row(
            icon: Icons.translate_rounded,
            label: 'Meanings in Malayalam',
            on: MalayalamMeanings.instance.enabled.value,
            onTap: () async {
              final ml = MalayalamMeanings.instance;
              await ml.setEnabled(!ml.enabled.value, service: _words);
              if (mounted) setState(() {});
            },
          )
        else if (subject == 'psc')
          _Row(
            icon: Icons.translate_rounded,
            label: 'Questions in Malayalam',
            on: ProfileStore.instance.pscMalayalam,
            onTap: () async {
              final p = ProfileStore.instance;
              await p.setPscMalayalam(!p.pscMalayalam);
              if (mounted) setState(() {});
            },
          ),
        _group('App', c),
        _Row(
          icon: Icons.apps_rounded,
          label: 'Tracked apps',
          value: tracked == 0
              ? 'Choose'
              : '$tracked ${tracked == 1 ? 'app' : 'apps'}',
          onTap: () => _open(const TrackedAppsScreen()),
        ),
        _Row(
          icon: Icons.cake_outlined,
          label: 'Age',
          value: _store.age == null ? 'Not set' : '${_store.age}',
          onTap: () => _pickNumber(
            'Your age',
            'Life Clock counts from it. It never leaves your phone.',
            _store.age ?? 24,
            kMinAge,
            kMaxAge,
            _store.setAge,
          ),
        ),
        _Row(
          icon: Icons.hourglass_bottom_rounded,
          label: 'Life expectancy',
          value: '${_store.lifeExpectancy}',
          onTap: () => _pickNumber(
            'Life expectancy',
            'Life Clock counts to this age. About $kDefaultLifeExpectancy is '
                'the average in India.',
            _store.lifeExpectancy,
            kMinLifeExpectancy,
            kMaxLifeExpectancy,
            _store.setLifeExpectancy,
          ),
        ),
        _Row(
          icon: Icons.lock_open_rounded,
          label: 'Word on unlock',
          on: _wordsOn,
          onTap: () => _setWordsOn(!_wordsOn),
        ),
        _Row(
          icon: Icons.volume_up_outlined,
          label: 'Sound effects',
          on: _store.soundEffects,
          onTap: () => _store.setSoundEffects(!_store.soundEffects),
        ),
        _Row(
          icon: Icons.dark_mode_outlined,
          label: 'Dark theme',
          on: dark,
          onTap: () {
            themeModeNotifier.value = dark ? ThemeMode.light : ThemeMode.dark;
            _store.setDarkTheme(!dark);
          },
        ),
        // Guests have an anonymous Firebase user; they can still sign in.
        if (!guest) ...[
          _Row(
            icon: Icons.logout_rounded,
            label: 'Sign out',
            value: user.email as String? ?? '',
            onTap: () => confirmSignOut(context),
          ),
          _Row(
            icon: Icons.delete_outline_rounded,
            label: 'Delete account',
            onTap: () => _open(
              DeleteAccountScreen(
                email: user.email as String? ?? '',
                needsPassword: AuthService.instance.confirmsWithPassword,
              ),
            ),
          ),
        ],
        _Row(
          icon: Icons.info_outline_rounded,
          label: 'About BiLingo',
          onTap: () => _open(const AboutScreen()),
        ),
      ],
    );
  }

  Future<void> _pickNumber(
    String title,
    String note,
    int start,
    int min,
    int max,
    Future<void> Function(int) save,
  ) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _NumberDialog(
        title: title,
        note: note,
        start: start,
        min: min,
        max: max,
      ),
    );
    if (value != null) await save(value);
  }

  Widget _group(String title, BoldPalette c) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 30, 0, 6),
    child: Text(
      title,
      style: boldType(22, c.ink, weight: FontWeight.w900, spacing: -0.4),
    ),
  );
}

/// Asks for a name. Owns its controller, which must outlive the dialog's
/// closing animation.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.name});

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your name'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(hintText: 'Name'),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Save'),
      ),
    ],
  );
}

/// A number with minus and plus, for age and life expectancy.
class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.note,
    required this.start,
    required this.min,
    required this.max,
  });

  final String title;
  final String note;
  final int start;
  final int min;
  final int max;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late int _value = widget.start;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'One less',
              onPressed: _value > widget.min
                  ? () => setState(() => _value--)
                  : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 80,
              child: Text(
                '$_value',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'One more',
              onPressed: _value < widget.max
                  ? () => setState(() => _value++)
                  : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(widget.note, textAlign: TextAlign.center),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
        onPressed: () => Navigator.pop(context, _value),
        child: const Text('Save'),
      ),
    ],
  );
}

/// One option: an icon, a name, and its value or a switch.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value = '',
    this.on,
  });

  final IconData icon;
  final String label;
  final String value;

  /// For a switch: whether it is on.
  final bool? on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = BoldPalette.of(context);
    return MergeSemantics(
      child: Semantics(
        button: on == null,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.soft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 22, color: c.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 3,
                  child: Text(label, style: boldType(17, c.ink)),
                ),
                if (on != null)
                  Switch(
                    value: on!,
                    onChanged: (_) => onTap(),
                    activeTrackColor: brandAccent(context),
                    activeThumbColor: Colors.white,
                  )
                else if (value.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: Text(
                      value,
                      maxLines: 1,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: boldType(15, c.muted, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Four bars across the ring, for a learner in jail.
class _RingBarsPainter extends CustomPainter {
  const _RingBarsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Paint()
      ..color = const Color(0xFFFFC9CF)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 18;
    for (final dx in [-0.6, -0.2, 0.2, 0.6]) {
      final x = r * dx;
      final y = math.sqrt(r * r - x * x) - 4;
      canvas.drawLine(center + Offset(x, -y), center + Offset(x, y), bar);
    }
  }

  @override
  bool shouldRepaint(_RingBarsPainter old) => false;
}
