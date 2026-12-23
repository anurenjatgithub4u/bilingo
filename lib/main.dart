import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/ad_service.dart';
import 'services/arrest_store.dart';
import 'services/cloud_sync.dart';
import 'services/content_packs.dart';
import 'services/boo_progress.dart';
import 'services/goals_store.dart';
import 'services/hearts_store.dart';
import 'services/like_counts.dart';
import 'services/premium_store.dart';
import 'services/profile_store.dart';
import 'services/progress_store.dart';
import 'services/streak.dart';
import 'services/rating_service.dart';
import 'services/referrals.dart';
import 'services/social_store.dart';
import 'services/taste_store.dart';
import 'services/malayalam_meanings.dart';
import 'services/word_interactions.dart';
import 'services/word_service.dart';
import 'ui/app_theme.dart';
import 'ui/splash_screen.dart';
import 'ui/word_links.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the system bars so the gradient fills them (Android 15+
  // does this by default; older versions show a grey status bar otherwise).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Only small settings are read before the first screen. The quiz banks,
  // what the feed has shown and the Malayalam meanings load when they are
  // first needed, so a slow phone is not left on a blank screen.
  final firebase = Firebase.initializeApp();
  await ProfileStore.instance.load();
  await WordInteractions.instance.load();
  await ProgressStore.instance.load();
  await TasteStore.instance.load();
  await ArrestStore.instance.load();
  // Before ads start, so Premium learners never see one.
  await PremiumStore.instance.load();
  await HeartsStore.instance.load();
  await GoalsStore.instance.load();
  await BooProgress.instance.load();
  // Quest rewards go to the level of whatever is being learned.
  GoalsStore.onBonusXp = (xp) =>
      ProgressStore.instance.addBonusXp(learningSubject(), xp);
  // Badges count what was learned before they existed.
  GoalsStore.instance.seed(
    words: ProfileStore.instance.learnedCount,
    xp: ProgressStore.instance.totalXp,
    streak: currentStreak(),
  );
  // Going Premium means unlimited hearts at once.
  PremiumStore.instance.addListener(HeartsStore.instance.refresh);
  await RatingService.instance.load();
  await Referrals.instance.load();
  await SocialStore.instance.load();
  // Every XP gain counts towards this week's league.
  ProgressStore.onXp = SocialStore.instance.addXp;
  await AdRewards.instance.load();
  await firebase;
  themeModeNotifier.value = ProfileStore.instance.darkTheme
      ? ThemeMode.dark
      : ThemeMode.light;
  WordLinks.instance.init();
  // The background tracker needs to know whether to arrest or just nudge.
  unawaited(
    const WordService()
        .update(mascot: ProfileStore.instance.mascot.name)
        .then((_) {}, onError: (_) {}),
  );
  startStreaks();
  runApp(const BiLingoApp(service: WordService()));
  unawaited(MalayalamMeanings.instance.load());
  // Asks Google Play what is owned; a lapsed subscription ends Premium.
  unawaited(PremiumStore.instance.start());
  CloudSync.instance.start();
  Referrals.instance.start();
  SocialStore.instance.start();
  LikeCounts.instance.start(earlierLikes: WordInteractions.instance.likedIds);
  // In the background; the feed uses what it has until this finishes.
  ContentPacks.instance.sync();
  // Ads last: their SDK is heavy, and none show when the app opens anyway.
  unawaited(_startAds());
}

/// Starts ads a few seconds after the first screen is up, so a slow phone
/// spends its first moments drawing the app.
Future<void> _startAds() async {
  await Future<void>.delayed(const Duration(seconds: 3));
  final lowMemory = await const WordService().isLowMemoryDevice();
  await AdService.instance.init(lowMemory: lowMemory);
}

class BiLingoApp extends StatelessWidget {
  const BiLingoApp({super.key, required this.service});

  final WordService service;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'BiLingo',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
                    .copyWith(
                      statusBarColor: Colors.transparent,
                      systemNavigationBarColor: Colors.transparent,
                      systemNavigationBarContrastEnforced: false,
                    ),
            child: child!,
          );
        },
        home: const SplashScreen(),
      ),
    );
  }
}
