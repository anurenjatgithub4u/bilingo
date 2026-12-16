import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'premium_store.dart';
import 'profile_store.dart';

/// When a full-screen ad may show. Each is a natural break the learner just
/// finished, never something they are about to start.
enum AdMoment {
  /// Every [AdService.swipesPerAd] reels swiped.
  reels,

  /// A path lesson finished (after its celebration).
  lessonDone,

  /// A daily-goal or streak celebration closed (at most one per celebration).
  celebration,

  /// A word revision finished and its result was closed with Done.
  revisionDone,
}

/// Every ad in the app goes through here, so one set of rules holds:
///
/// * Full-screen (interstitial) ads only at an [AdMoment], at least
///   [minGap] apart and at most [maxFullScreenPerDay] a day.
/// * No full-screen or feed ads in the learner's first session (the one that
///   began with onboarding), and never when the app opens.
/// * Rewarded ads only when the learner asks for one; Premium learners get
///   the reward without an ad.
/// * Nothing at all for Premium learners.
///
/// Consent (Google's UMP form, shown where the law needs it) comes first.
class AdService {
  AdService._();
  static final AdService instance = AdService._();

  static const swipesPerAd = 10;
  static const minGap = Duration(seconds: 90);
  static const maxFullScreenPerDay = 6;

  /// A feed ad card after this many reels.
  static const reelsPerFeedAd = 12;

  // Release builds use the real units; debug and profile builds use Google's
  // test units, so tapping ads while developing can't flag the account.
  // An empty release unit switches that format off until it is created in AdMob.
  static const _interstitialUnitId = kReleaseMode
      ? 'ca-app-pub-1651818088795080/6116909602'
      : 'ca-app-pub-3940256099942544/1033173712';
  static const _rewardedUnitId = kReleaseMode
      ? 'ca-app-pub-1651818088795080/8557071779'
      : 'ca-app-pub-3940256099942544/5224354917';
  static const nativeUnitId = kReleaseMode
      ? 'ca-app-pub-1651818088795080/7036728668'
      : 'ca-app-pub-3940256099942544/2247696110';

  static const _dayKey = 'ads_day';
  static const _fullScreenKey = 'ads_full_screen_today';

  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _ready = false;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  bool _showing = false;
  bool _firstSession = false;
  int _swipes = 0;
  DateTime? _lastFullScreen;
  SharedPreferences? _prefs;

  /// When the loaded ads arrived: Google's ads can't earn after an hour.
  DateTime? _interstitialAt;
  DateTime? _rewardedAt;

  /// Failures in a row, which space out the retries.
  int _interstitialFails = 0;
  int _rewardedFails = 0;
  int _startFails = 0;
  Timer? _interstitialRetry;
  Timer? _rewardedRetry;
  Timer? _startRetry;
  bool _starting = false;
  AppLifecycleListener? _lifecycle;

  /// Loaded ads are replaced a little before Google's hour is up.
  static const adLife = Duration(minutes: 55);

  @visibleForTesting
  static bool expired(DateTime? loadedAt, DateTime now) =>
      loadedAt != null && now.difference(loadedAt) >= adLife;

  /// The wait after [fails] failures in a row: 30 seconds, doubling to
  /// eight minutes, so an ad shortage or no connection isn't hammered.
  @visibleForTesting
  static Duration retryDelay(int fails) =>
      Duration(seconds: 30 * (1 << (fails - 1).clamp(0, 4)));

  /// A full-screen or rewarded ad is on screen.
  bool get showing => _showing;

  /// Ads only load while the app is open: the word service keeps the process
  /// alive long after the learner has left.
  static bool get _inFront {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  static bool get _premium => PremiumStore.instance.isPremium;

  /// Whether feed and word-detail ad cards may show right now.
  bool get cardsEnabled =>
      _ready && !_premium && !_firstSession && nativeUnitId.isNotEmpty;

  /// A phone with little memory: ads load shortly before they may show
  /// rather than straight away, since each loaded ad keeps a web view in
  /// memory.
  bool _lowMemory = false;

  Future<void> init({bool lowMemory = false}) async {
    _lowMemory = lowMemory;
    _prefs = await SharedPreferences.getInstance();
    // The session that starts with onboarding stays ad-free.
    _firstSession = !ProfileStore.instance.onboarded;
    // Back in the app: try again if ads never started, and swap ads that
    // went stale while it was away.
    _lifecycle ??= AppLifecycleListener(onResume: _onResume);
    // Premium ran out (or an invite week ended): ads start then.
    PremiumStore.instance.addListener(() => _start(showForm: false));
    await _start();
  }

  void _onResume() {
    if (!_ready) {
      unawaited(_start());
      return;
    }
    _dropExpired();
    if (_lowMemory || _premium) return;
    _loadInterstitial();
    _loadRewarded();
  }

  /// Gets consent and starts the ad SDK. Without a connection (or an answer
  /// to the form) it tries again later, so one bad start doesn't cost the
  /// whole session.
  Future<void> _start({bool showForm = true}) async {
    if (_ready || _starting || _premium) return;
    _starting = true;
    _startRetry?.cancel();
    try {
      if (await _gatherConsent(showForm: showForm)) {
        await MobileAds.instance.initialize();
        _ready = true;
      }
    } catch (_) {
      // No ad SDK (tests).
    } finally {
      _starting = false;
    }
    if (_ready) {
      _startFails = 0;
      if (!_lowMemory) {
        _loadInterstitial();
        _loadRewarded();
      }
      return;
    }
    _startFails++;
    // Never with the form: it must not pop up in the middle of a lesson. It
    // comes back when the app is next opened.
    _startRetry = Timer(retryDelay(_startFails), () {
      if (_inFront) unawaited(_start(showForm: false));
    });
  }

  void _dropExpired() {
    final now = DateTime.now();
    if (_interstitial != null && expired(_interstitialAt, now)) {
      _interstitial!.dispose();
      _interstitial = null;
    }
    if (_rewarded != null && expired(_rewardedAt, now)) {
      _rewarded!.dispose();
      _rewarded = null;
    }
  }

  /// Starts loading a rewarded ad the learner is being offered, so it is
  /// ready by the time they say yes.
  void preloadRewarded() {
    if (!_premium) _loadRewarded();
  }

  /// Asks Google whether consent is needed here (EU, UK, some US states) and,
  /// with [showForm], shows its form if so; elsewhere it returns at once.
  /// False when ads can't be requested.
  Future<bool> _gatherConsent({required bool showForm}) async {
    final consent = ConsentInformation.instance;
    try {
      final updated = Completer<void>();
      void done() {
        if (!updated.isCompleted) updated.complete();
      }

      consent.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        done,
        (_) => done(),
      );
      // Only the lookup is timed: reading the form takes as long as it takes.
      await updated.future.timeout(
        const Duration(seconds: 12),
        onTimeout: done,
      );
      if (showForm) await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
      return await consent.canRequestAds();
    } catch (_) {
      // No consent SDK (tests): no ads.
      return false;
    }
  }

  /// Whether the learner must be offered a way to change their ad consent.
  Future<bool> privacyChoicesRequired() async {
    try {
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  /// Google's form to change ad consent. False when it couldn't be shown.
  Future<bool> showPrivacyChoices() async {
    try {
      FormError? error;
      await ConsentForm.showPrivacyOptionsForm((e) => error = e);
      return error == null;
    } catch (_) {
      return false;
    }
  }

  // ── Full-screen ─────────────────────────────────────────────────────────

  int get _shownToday {
    final today = _today();
    return _prefs?.getString(_dayKey) == today
        ? (_prefs?.getInt(_fullScreenKey) ?? 0)
        : 0;
  }

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  bool get _mayShowFullScreen {
    if (!_ready || _premium || _firstSession || _showing) return false;
    final last = _lastFullScreen;
    if (last != null && DateTime.now().difference(last) < minGap) return false;
    return _shownToday < maxFullScreenPerDay;
  }

  /// Call when the learner swipes to another reel.
  void onReelSwiped() {
    if (_premium) return;
    _dropExpired();
    _swipes++;
    // Low memory: the ad loads a few reels before it may show.
    if (_lowMemory && _swipes >= swipesPerAd - 3) _loadInterstitial();
    if (_swipes < swipesPerAd) return;
    // Waits (keeps counting) until an ad is loaded and the rules allow one.
    if (_interstitial == null) {
      _loadInterstitial();
      return;
    }
    if (!_mayShowFullScreen) return;
    _swipes = 0;
    unawaited(_showInterstitial());
  }

  /// A full-screen ad at [moment] if one is ready and the rules allow it.
  /// Completes once the ad is closed (or at once when none shows).
  Future<void> showAt(AdMoment moment) async {
    _dropExpired();
    if (!_mayShowFullScreen || _interstitial == null) {
      _loadInterstitial();
      return;
    }
    await _showInterstitial();
  }

  void _loadInterstitial() {
    if (!_ready || _loadingInterstitial || _interstitial != null) return;
    _interstitialRetry?.cancel();
    _loadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: _interstitialUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingInterstitial = false;
          _interstitial = ad;
          _interstitialAt = DateTime.now();
          _interstitialFails = 0;
        },
        onAdFailedToLoad: (_) {
          _loadingInterstitial = false;
          _interstitialFails++;
          // Low memory: it loads again when it is nearly due.
          if (_lowMemory) return;
          _interstitialRetry = Timer(retryDelay(_interstitialFails), () {
            if (_inFront && !_premium) _loadInterstitial();
          });
        },
      ),
    );
  }

  Future<void> _showInterstitial() async {
    final ad = _interstitial;
    if (ad == null || _showing) return;
    _interstitial = null;
    _showing = true;
    final closed = Completer<void>();
    void finish(Ad ad) {
      _showing = false;
      ad.dispose();
      // Low memory: the next one loads when it is nearly due.
      if (!_lowMemory) _loadInterstitial();
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _countFullScreen(),
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    await ad.show();
    await closed.future;
  }

  void _countFullScreen() {
    _lastFullScreen = DateTime.now();
    final count = _shownToday + 1;
    _prefs?.setString(_dayKey, _today());
    _prefs?.setInt(_fullScreenKey, count);
  }

  // ── Rewarded ────────────────────────────────────────────────────────────

  /// Shows a rewarded ad the learner asked for. True when they earned the
  /// reward (always true for Premium learners, who skip the ad). False when
  /// no ad could be shown or they closed it early.
  Future<bool> showRewarded() async {
    if (_premium) return true;
    if (!_ready || _rewardedUnitId.isEmpty) return false;
    _dropExpired();
    if (_rewarded == null) {
      _loadRewarded();
      // A short wait for one that is on its way.
      for (var i = 0; i < 12 && _rewarded == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    final ad = _rewarded;
    if (ad == null || _showing) return false;
    _rewarded = null;
    _showing = true;
    var earned = false;
    final closed = Completer<void>();
    void finish(Ad ad) {
      _showing = false;
      ad.dispose();
      // Low memory: the next one loads when it is offered.
      if (!_lowMemory) _loadRewarded();
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    await ad.show(onUserEarnedReward: (_, _) => earned = true);
    await closed.future;
    return earned;
  }

  void _loadRewarded() {
    if (!_ready || _loadingRewarded || _rewarded != null) return;
    if (_rewardedUnitId.isEmpty) return;
    _rewardedRetry?.cancel();
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: _rewardedUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          _rewarded = ad;
          _rewardedAt = DateTime.now();
          _rewardedFails = 0;
        },
        onAdFailedToLoad: (_) {
          _loadingRewarded = false;
          _rewardedFails++;
          // Low memory: it loads again when it is next offered.
          if (_lowMemory) return;
          _rewardedRetry = Timer(retryDelay(_rewardedFails), () {
            if (_inFront && !_premium) _loadRewarded();
          });
        },
      ),
    );
  }
}

/// What rewarded ads have unlocked today: extra reels past the daily cap,
/// puzzle hints, and blocked-app slots. Resets each day.
class AdRewards extends ChangeNotifier {
  AdRewards._();
  static final AdRewards instance = AdRewards._();

  /// Free puzzle hints a day before a hint costs an ad.
  static const freeHintsPerDay = 3;

  /// What one ad gives.
  static const reelsPerAd = 10;
  static const hintsPerAd = 3;

  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    notifyListeners();
  }

  static String _today() => DateTime.now().toIso8601String().substring(0, 10);

  int _get(String key) => _prefs?.getString('reward_day') == _today()
      ? (_prefs?.getInt(key) ?? 0)
      : 0;

  Future<void> _add(String key, int by) async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    if (prefs.getString('reward_day') != _today()) {
      await prefs.setString('reward_day', _today());
      for (final k in const [
        'reward_reels',
        'reward_hints',
        'hints_used',
        'reward_apps',
      ]) {
        await prefs.remove(k);
      }
    }
    await prefs.setInt(key, _get(key) + by);
    notifyListeners();
  }

  /// Reels added to today's cap.
  int get extraReels => _get('reward_reels');
  Future<void> addReels() => _add('reward_reels', reelsPerAd);

  /// Blocked-app slots added for today.
  int get extraApps => _get('reward_apps');
  Future<void> addApp() => _add('reward_apps', 1);

  /// Hints still free today (the daily ones plus any from ads).
  int get hintsLeft =>
      (freeHintsPerDay + _get('reward_hints') - _get('hints_used')).clamp(
        0,
        999,
      );
  Future<void> useHint() => _add('hints_used', 1);
  Future<void> addHints() => _add('reward_hints', hintsPerAd);
}
