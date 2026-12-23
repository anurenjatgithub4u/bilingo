import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play subscription ids. Create subscriptions with exactly these
/// ids in Play Console → Monetize → Subscriptions.
const kPremiumWeekly = 'bilingo_premium_weekly';
const kPremiumMonthly = 'bilingo_premium_monthly';
const kPremiumYearly = 'bilingo_premium_yearly';
const kPremiumProducts = {kPremiumWeekly, kPremiumMonthly, kPremiumYearly};

/// What the free version allows.
const kFreeTrackedApps = 3;

/// A plan on sale: the offer to buy, its regular price, and the free
/// trial when Play offers this learner one.
class PremiumPlan {
  const PremiumPlan({
    required this.details,
    required this.price,
    required this.raw,
    required this.symbol,
    this.trialDays,
  });

  /// What [PremiumStore.buy] buys: the trial offer when there is one.
  final ProductDetails details;

  /// The price after any trial, e.g. ₹599.
  final String price;
  final double raw;
  final String symbol;

  /// Days free before the first charge, when the offer starts with a trial.
  final int? trialDays;

  String get id => details.id;

  /// Reads one entry from Play. A subscription comes back once per offer;
  /// a trial offer's first phase is free, so the regular price is its last
  /// phase.
  static PremiumPlan from(ProductDetails p) {
    if (p is GooglePlayProductDetails && p.subscriptionIndex != null) {
      final offer =
          p.productDetails.subscriptionOfferDetails?[p.subscriptionIndex!];
      final phases = offer?.pricingPhases ?? const [];
      if (phases.isNotEmpty) {
        final regular = phases.last;
        final first = phases.first;
        final trial = phases.length > 1 && first.priceAmountMicros == 0
            ? periodDays(first.billingPeriod) *
                  (first.billingCycleCount < 1 ? 1 : first.billingCycleCount)
            : null;
        return PremiumPlan(
          details: p,
          price: regular.formattedPrice,
          raw: regular.priceAmountMicros / 1000000,
          symbol: p.currencySymbol,
          trialDays: trial == null || trial <= 0 ? null : trial,
        );
      }
    }
    return PremiumPlan(
      details: p,
      price: p.price,
      raw: p.rawPrice,
      symbol: p.currencySymbol,
    );
  }

  /// Days in an ISO 8601 period such as P7D, P1W, P1M or P1Y.
  static int periodDays(String period) {
    final m = RegExp(r'^P(\d+)([DWMY])$').firstMatch(period);
    if (m == null) return 0;
    final n = int.parse(m[1]!);
    return switch (m[2]) {
      'D' => n,
      'W' => n * 7,
      'M' => n * 30,
      _ => n * 365,
    };
  }
}

/// BiLingo Premium: whether the learner has it, the plans on sale, buying
/// and restoring them through Google Play.
///
/// Google Play is the source of truth: on start the app asks Play which
/// subscriptions are active, so a cancelled or expired one switches Premium
/// off. The last answer is kept on the phone for offline starts.
class PremiumStore extends ChangeNotifier {
  PremiumStore._();

  static final PremiumStore instance = PremiumStore._();

  static const _activeKey = 'premium_active';
  static const _productKey = 'premium_product';
  static const _testKey = 'premium_test';

  /// How long to wait for Play to report restored purchases.
  static const _restoreWait = Duration(seconds: 6);

  SharedPreferences? _prefs;
  bool _active = false;
  String? _product;
  bool _test = false;

  /// Premium earned by inviting friends lasts until then (server-granted).
  DateTime? _bonusUntil;

  InAppPurchase? _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _storeAvailable = false;
  List<PremiumPlan> _plans = const [];
  bool _busy = false;
  String? _error;

  /// Purchases seen during the current restore.
  bool _restoring = false;
  bool _seenActive = false;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _active = _prefs!.getBool(_activeKey) ?? false;
    _product = _prefs!.getString(_productKey);
    _test = !kReleaseMode && (_prefs!.getBool(_testKey) ?? false);
    final bonus = _prefs!.getInt(_bonusKey);
    _bonusUntil = bonus == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(bonus);
    notifyListeners();
  }

  static const _bonusKey = 'premium_bonus_until';

  /// Premium from invites runs until [until] (as the server granted it).
  void setBonusUntil(DateTime until) {
    if (_bonusUntil == until) return;
    _bonusUntil = until;
    _prefs?.setInt(_bonusKey, until.millisecondsSinceEpoch);
    notifyListeners();
  }

  /// When invite Premium ends; null when there is none running.
  DateTime? get bonusUntil {
    final until = _bonusUntil;
    return until != null && until.isAfter(DateTime.now()) ? until : null;
  }

  /// Has Premium, from Google Play or (in debug and profile builds only)
  /// the developer switch on the Premium screen.
  bool get isPremium => _active || _test || bonusUntil != null;

  /// The subscription that gives Premium, when bought.
  String? get product => _product;

  /// Google Play billing works on this phone.
  bool get storeAvailable => _storeAvailable;

  /// The plans Play offers, monthly first; empty until Play Console has them.
  List<PremiumPlan> get plans => _plans;

  bool get busy => _busy;

  /// The last billing problem to show, if any.
  String? get error => _error;

  /// Developer switch, for trying Premium before Play is set up.
  bool get testPremium => _test;

  Future<void> setTestPremium(bool value) async {
    if (kReleaseMode) return;
    _test = value;
    await _prefs?.setBool(_testKey, value);
    notifyListeners();
  }

  /// Connects to Google Play, loads the plans and checks what is owned.
  Future<void> start() async {
    if (_iap != null) return;
    try {
      _iap = InAppPurchase.instance;
      _storeAvailable = await _iap!.isAvailable();
      if (!_storeAvailable) {
        notifyListeners();
        return;
      }
      _sub = _iap!.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) {
          _error = 'Google Play: $e';
          notifyListeners();
        },
      );
      await loadPlans();
      await restore(silent: true);
    } catch (e) {
      // No Play Store (tests, some emulators): the free version runs.
      debugPrint('PremiumStore: $e');
      _storeAvailable = false;
      notifyListeners();
    }
  }

  Future<void> loadPlans() async {
    final iap = _iap;
    if (iap == null || !_storeAvailable) return;
    final response = await iap.queryProductDetails(kPremiumProducts);
    // A subscription comes back once per offer; one card per plan, on the
    // free-trial offer when Play gives this learner one (Play only lists
    // offers they can take).
    final byId = <String, PremiumPlan>{};
    for (final p in response.productDetails) {
      final plan = PremiumPlan.from(p);
      final kept = byId[p.id];
      if (kept == null || (kept.trialDays == null && plan.trialDays != null)) {
        byId[p.id] = plan;
      }
    }
    _plans = [
      for (final id in [kPremiumYearly, kPremiumMonthly, kPremiumWeekly])
        ?byId[id],
    ];
    notifyListeners();
  }

  /// Opens Google Play's checkout for [plan].
  Future<void> buy(ProductDetails plan) async {
    final iap = _iap;
    if (iap == null || _busy) return;
    _error = null;
    _busy = true;
    notifyListeners();
    try {
      // Subscriptions are bought as non-consumables on Google Play.
      await iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: plan),
      );
    } catch (e) {
      _busy = false;
      _error = 'Couldn’t start the purchase. Please try again.';
      notifyListeners();
    }
  }

  /// Asks Play which subscriptions are active. Without one, Premium ends.
  /// [silent] keeps quiet about problems (the check on every start).
  Future<void> restore({bool silent = false}) async {
    final iap = _iap;
    if (iap == null || !_storeAvailable) return;
    _restoring = true;
    _seenActive = false;
    if (!silent) {
      _busy = true;
      _error = null;
      notifyListeners();
    }
    try {
      await iap.restorePurchases();
      await Future<void>.delayed(_restoreWait);
      if (_restoring && !_seenActive) await _setActive(false, null);
    } catch (e) {
      // Offline or Play busy: keep the last known state.
      if (!silent) _error = 'Couldn’t reach Google Play. Please try again.';
    } finally {
      _restoring = false;
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (!kPremiumProducts.contains(p.productID)) continue;
      switch (p.status) {
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          _seenActive = true;
          await _setActive(true, p.productID);
          _busy = false;
        case PurchaseStatus.pending:
          _busy = true;
        case PurchaseStatus.error:
          _busy = false;
          _error = p.error?.message ?? 'The purchase didn’t go through.';
        case PurchaseStatus.canceled:
          _busy = false;
      }
      // Play refunds purchases that are never acknowledged.
      if (p.pendingCompletePurchase) await _iap?.completePurchase(p);
    }
    notifyListeners();
  }

  Future<void> _setActive(bool active, String? product) async {
    if (_active == active && _product == product) return;
    _active = active;
    _product = product;
    await _prefs?.setBool(_activeKey, active);
    if (product == null) {
      await _prefs?.remove(_productKey);
    } else {
      await _prefs?.setString(_productKey, product);
    }
    notifyListeners();
  }

  /// Kept with the learner's profile, for support and counting subscribers.
  /// The developer switch counts too, so Boo's server lets a debug build
  /// chat; it can't be on in a release build.
  Map<String, Object?> toCloud() => {
    'active': _active || _test,
    'product': _test && !_active ? 'developer-test' : _product,
  };

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @visibleForTesting
  void resetForTest({bool premium = false}) {
    _active = premium;
    _product = null;
    _test = false;
    _plans = const [];
    _storeAvailable = false;
    _error = null;
    _busy = false;
    notifyListeners();
  }
}
