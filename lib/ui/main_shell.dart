import 'package:flutter/material.dart';

import '../services/analytics.dart';
import '../services/premium_store.dart';
import '../services/profile_store.dart';
import '../services/vocab.dart';
import 'app_theme.dart';
import 'life_clock_view.dart';
import 'patrol.dart';
import 'profile_tab.dart';
import 'tutor_chat_screen.dart';
import 'word_flow_tab.dart';
import 'word_links.dart';
import '../services/goals_store.dart';
import 'goals_ui.dart';

/// Holds WordFlow (Reels), the tutor chat and Profile with a floating pill
/// navigation bar.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  /// Opens on the learning tab (Levels), the app's home.
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shellTabRequest.addListener(_onTabRequest);
    GoalsStore.instance.addListener(_onGoals);
    WordLinks.instance.shellReady();
    WidgetsBinding.instance.addPostFrameCallback((_) => _greet());
  }

  /// Scroll Patrol catches up when the app opens. (Today's unlock words are
  /// revised from the Levels screen, not shown in a popup.)
  Future<void> _greet() async {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    await Patrol.instance.check(nav);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shellTabRequest.removeListener(_onTabRequest);
    GoalsStore.instance.removeListener(_onGoals);
    WordLinks.instance.shellGone();
    super.dispose();
  }

  /// Back from another app: Scroll Patrol may have made an arrest meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final nav = navigatorKey.currentState;
    if (state == AppLifecycleState.resumed && nav != null) _greet();
  }

  /// A quest finished or a badge unlocked, on whatever screen is showing.
  void _onGoals() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showGoalNotices(context);
    });
  }

  /// Another screen asked for a tab, e.g. "Pay bail" goes to the feed.
  void _onTabRequest() {
    final tab = shellTabRequest.value;
    if (tab == null) return;
    shellTabRequest.value = null;
    if (mounted && tab != _index) setState(() => _index = tab);
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _index,
            // Keyed so Profile reloads its stats each time the tab is opened.
            children: [
              const WordFlowTab(),
              // The tutor, in the language the path follows; a new language
              // starts a new chat.
              ListenableBuilder(
                listenable: ProfileStore.instance,
                builder: (context, _) {
                  final lang = ProfileStore.instance.language;
                  final tutorLang = kLanguageNames.containsKey(lang)
                      ? lang
                      : 'en';
                  return TutorChatScreen(
                    key: ValueKey(tutorLang),
                    lang: tutorLang,
                  );
                },
              ),
              ProfileTab(
                key: ValueKey(_index == 2),
                onBack: () => setState(() => _index = 1),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _PillNav(
              index: _index,
              // The feed is only dark in the dark theme.
              onReels:
                  _index == 0 &&
                  Theme.of(context).brightness == Brightness.dark,
              onChanged: (i) {
                if (i == 1 && _index != 1) {
                  Analytics.log('word_boo_open', {
                    'premium': PremiumStore.instance.isPremium ? 1 : 0,
                  });
                }
                setState(() => _index = i);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNav extends StatelessWidget {
  const _PillNav({
    required this.index,
    required this.onReels,
    required this.onChanged,
  });

  /// Over the dark-theme reel feed: a dark bar.
  final bool onReels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    // The dark theme has the wine bar on every tab; light is white + blue,
    // the Life Clock included.
    final wine = onReels || Theme.of(context).brightness == Brightness.dark;
    final dark = wine;
    final bar = wine ? const Color(0xFF5A1530) : Colors.white;
    final idle = wine ? LifeColors.muted : const Color(0xFF6B7280);
    final accent = wine ? LifeColors.coral : kBrandBlue;
    final button = wine
        ? const [Color(0xFFFF7A8E), Color(0xFFE23A5C)]
        : const [Color(0xFF5A9BFF), kBrandBlue];

    Widget side(int i, IconData off, IconData on, String label) {
      final selected = i == index;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: SizedBox(
              height: double.infinity,
              child: Icon(
                selected ? on : off,
                size: 28,
                color: !selected
                    ? idle
                    : wine
                    ? LifeColors.pink
                    : kBrandBlue,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 80,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            Container(
              height: 62,
              decoration: BoxDecoration(
                color: bar,
                borderRadius: BorderRadius.circular(31),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: dark ? 0.4 : 0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  side(
                    0,
                    Icons.smart_display_outlined,
                    Icons.smart_display_rounded,
                    'Reels',
                  ),
                  // Room for the raised button in the middle.
                  const SizedBox(width: 84),
                  side(
                    2,
                    Icons.person_outline,
                    Icons.person_rounded,
                    'Profile',
                  ),
                ],
              ),
            ),
            // The tutor chat: a raised round button in the middle.
            Positioned(
              top: 0,
              child: Semantics(
                button: true,
                selected: index == 1,
                label: 'Chat with Word Boo',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => onChanged(1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: button,
                      ),
                      border: Border.all(color: bar, width: 5),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(
                            alpha: index == 1 ? 0.55 : 0.35,
                          ),
                          blurRadius: index == 1 ? 22 : 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.chat_bubble_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
