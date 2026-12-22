import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../app_info.dart';
import '../services/premium_store.dart';
import '../services/progress_store.dart';
import '../services/seen_content.dart';
import '../services/word_service.dart';
import 'app_theme.dart';
import 'mascot.dart';
import 'auth_screens.dart';

/// Gold, only for the Premium badges.
const kPremiumGold = Color(0xFFF4B740);
const kPremiumInk = Color(0xFF3A2600);
const _gold = kPremiumGold;
const _goldInk = kPremiumInk;

/// Opens the Premium screen. [reason] says what the learner just ran into,
/// e.g. the free app limit.
Future<void> showPremium(BuildContext context, {String? reason}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PremiumScreen(reason: reason)),
    );

/// The screen's colours: sky blue in the light theme, wine in the dark one,
/// with gold for everything Premium in both.
class _Look {
  const _Look._(this.dark);

  factory _Look.of(BuildContext context) =>
      _Look._(Theme.of(context).brightness == Brightness.dark);

  final bool dark;

  Color get page => dark ? kWineBottom : const Color(0xFFF6F9FF);
  List<Color> get header => dark
      ? const [Color(0xFF7E1D3A), kWineTop]
      : const [Color(0xFF5A9BFF), kBrandBlue];
  Color get bar => dark ? const Color(0xFF2E0714) : Colors.white;
  Color get card => dark ? const Color(0xFF4A1424) : Colors.white;
  Color get line => dark ? const Color(0x33FFB0BD) : const Color(0xFFDCE7F7);
  Color get ink => dark ? const Color(0xFFFFF8F5) : const Color(0xFF16131F);
  Color get muted => dark ? const Color(0xFFD9AAB6) : const Color(0xFF5B6478);

  /// Gold that reads on the page: bright on wine, deeper on white.
  Color get goldText => dark ? _gold : const Color(0xFFB07800);
  Color get goldWash =>
      dark ? const Color(0x24F4B740) : const Color(0x1FF4B740);
  Color get calm => dark ? const Color(0xFF9FE1CB) : const Color(0xFF0F6E56);
  Color get flame => dark ? kCoral : const Color(0xFFE0365A);
}

/// A plan as the screen shows it: from Google Play, or a sample in debug
/// builds without Play.
class _Plan {
  const _Plan(this.id, this.raw, this.price, this.symbol)
    : details = null,
      trialDays = null;

  _Plan.of(PremiumPlan p)
    : id = p.id,
      raw = p.raw,
      price = p.price,
      symbol = p.symbol,
      details = p.details,
      trialDays = p.trialDays;

  final String id;
  final double raw;
  final String price;
  final String symbol;
  final ProductDetails? details;
  final int? trialDays;

  bool get yearly => id == kPremiumYearly;
  bool get weekly => id == kPremiumWeekly;

  /// Where the plan goes in the list: yearly, monthly, then weekly.
  int get rank => yearly ? 0 : (weekly ? 2 : 1);

  String get name => yearly ? 'Yearly' : (weekly ? 'Weekly' : 'Monthly');

  /// "year", "month" or "week", for "a year" and "per month".
  String get period => yearly ? 'year' : (weekly ? 'week' : 'month');
}

/// BiLingo Premium: the learner's progress, the plans, what Premium adds,
/// what it costs against the alternatives, common questions and checkout.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.reason});

  final String? reason;

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final _store = PremiumStore.instance;
  String _selected = kPremiumYearly;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStore);
    // Plans may not have loaded on the first start (offline, say).
    if (_store.plans.isEmpty) _store.loadPlans();
  }

  @override
  void dispose() {
    _store.removeListener(_onStore);
    super.dispose();
  }

  bool _wasPremium = PremiumStore.instance.isPremium;

  void _onStore() {
    if (!mounted) return;
    if (_store.isPremium && !_wasPremium) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Welcome to Premium! ✨')));
      // Just bought: a good moment to make sure their progress lasts too.
      if (_store.product != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) askToSignIn(context, SignInReason.premium);
        });
      }
    }
    _wasPremium = _store.isPremium;
    setState(() {});
  }

  /// Google Play's plans, yearly first and weekly last; samples in debug
  /// builds without Play so the screen can be tried.
  List<_Plan> get _plans {
    final real = [for (final p in _store.plans) _Plan.of(p)]
      ..sort((a, b) => a.rank.compareTo(b.rank));
    if (real.isNotEmpty || kReleaseMode) return real;
    return const [
      _Plan(kPremiumYearly, 999, '₹999', '₹'),
      _Plan(kPremiumMonthly, 149, '₹149', '₹'),
      _Plan(kPremiumWeekly, 49, '₹49', '₹'),
    ];
  }

  bool get _samplePlans => _store.plans.isEmpty && !kReleaseMode;

  _Plan? get _plan {
    final plans = _plans;
    for (final p in plans) {
      if (p.id == _selected) return p;
    }
    return plans.firstOrNull;
  }

  _Plan? get _yearlyPlan {
    for (final p in _plans) {
      if (p.yearly) return p;
    }
    return null;
  }

  /// How much the yearly plan saves against twelve months, when it does.
  int? get _savePercent {
    final plans = _plans;
    final year = plans.where((p) => p.yearly).firstOrNull;
    final month = plans.where((p) => p.id == kPremiumMonthly).firstOrNull;
    if (year == null || month == null || month.raw <= 0) return null;
    final save = (1 - year.raw / (month.raw * 12)) * 100;
    return save >= 5 ? save.round() : null;
  }

  static String _money(String symbol, double v) =>
      v < 10 ? '$symbol${v.toStringAsFixed(1)}' : '$symbol${v.round()}';

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "17 Dec": the last day to cancel a trial of [days] started today.
  static String _cancelBy(int days) {
    final d = DateTime.now().add(Duration(days: days - 1));
    return '${d.day} ${_months[d.month - 1]}';
  }

  /// What the learner has met so far and over how many days, when there is
  /// enough to be worth saying.
  (int, int)? get _progress {
    final seen = SeenContent.instance.count;
    final since = ProgressStore.instance.learningSince;
    if (seen < 10 || since <= 0) return null;
    final today = DateTime.now().difference(DateTime(1970)).inDays;
    final days = today - since + 1;
    if (days < 1) return null;
    return (seen, days);
  }

  Future<void> _buy() async {
    final plan = _plan;
    if (plan == null) return;
    if (plan.details == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sample prices: Google Play isn’t set up here.'),
        ),
      );
      return;
    }
    await _store.buy(plan.details!);
  }

  Future<void> _open(String url) async {
    try {
      await const WordService().openUrl(url);
    } catch (_) {
      // No native side.
    }
  }

  Future<void> _manage() => _open(
    'https://play.google.com/store/account/subscriptions'
    '?sku=${_store.product ?? ''}&package=$kPackageId',
  );

  @override
  Widget build(BuildContext context) {
    final c = _Look.of(context);
    final premium = _store.isPremium;
    final plans = _plans;
    final plan = _plan;
    final canBuy = !premium && plans.isNotEmpty;
    final progress = premium ? null : _progress;
    return Scaffold(
      backgroundColor: c.page,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _header(context, c, premium),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (premium) _thanks(c),
                      if (progress case (final seen, final days)) ...[
                        _progressCard(c, seen, days),
                        const SizedBox(height: 16),
                      ],
                      if (!premium) ..._planSection(c, plans, plan),
                      const SizedBox(height: 8),
                      _benefits(c),
                      if (_costTable(c) case final table?) ...[
                        const SizedBox(height: 22),
                        table,
                      ],
                      const SizedBox(height: 22),
                      _questions(c),
                      if (premium && _store.product != null) ...[
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _manage,
                          icon: const Icon(Icons.manage_accounts_rounded),
                          label: const Text('Manage subscription'),
                        ),
                      ],
                      if (!kReleaseMode) ...[
                        const SizedBox(height: 8),
                        SwitchListTile(
                          title: const Text('Developer: pretend Premium'),
                          subtitle: const Text(
                            'Debug and profile builds only, to try Premium '
                            'before Play is set up.',
                          ),
                          value: _store.testPremium,
                          onChanged: _store.setTestPremium,
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (canBuy) _checkout(context, c, plan),
        ],
      ),
    );
  }

  TextStyle _t(double size, Color color, [FontWeight w = FontWeight.w900]) =>
      TextStyle(
        fontFamily: 'Nunito',
        fontSize: size,
        fontWeight: w,
        color: color,
      );

  Widget _sectionTitle(_Look c, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, textAlign: TextAlign.center, style: _t(18, c.ink)),
  );

  Widget _header(BuildContext context, _Look c, bool premium) => Container(
    padding: EdgeInsets.fromLTRB(
      8,
      MediaQuery.paddingOf(context).top + 4,
      8,
      22,
    ),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: c.header,
      ),
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
    ),
    child: Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
            const Spacer(),
            if (_store.storeAvailable && !premium)
              TextButton(
                onPressed: _store.busy ? null : () => _store.restore(),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Restore'),
              ),
          ],
        ),
        SizedBox(
          width: 72,
          height: 68,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Center(
                  child: Mascot(size: 52, mood: GhostMood.love),
                ),
              ),
              const Positioned(
                top: -8,
                right: -4,
                child: CircleAvatar(
                  radius: 13,
                  backgroundColor: _gold,
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    size: 16,
                    color: _goldInk,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: _gold,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('$kAppName Premium', style: _t(12, _goldInk)),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: premium
              ? Text(
                  'You’re Premium ✨',
                  textAlign: TextAlign.center,
                  style: _t(28, Colors.white).copyWith(height: 1.1),
                )
              : Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'Learn faster.\n'),
                      TextSpan(
                        text: 'Pass sooner.',
                        style: _t(
                          28,
                          c.dark ? _gold : const Color(0xFFFFE9A8),
                        ).copyWith(height: 1.15),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: _t(28, Colors.white).copyWith(height: 1.15),
                ),
        ),
        if (!premium) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Hard questions, mistake practice and zero ads.',
              textAlign: TextAlign.center,
              style: _t(14, Colors.white, FontWeight.w700),
            ),
          ),
        ],
        if (widget.reason case final reason? when !premium) ...[
          const SizedBox(height: 10),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x26FFFFFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              reason,
              textAlign: TextAlign.center,
              style: _t(13, Colors.white, FontWeight.w800),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _thanks(_Look c) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: c.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: c.line),
    ),
    child: Text(
      'Thank you for supporting $kAppName. Everything is unlocked.',
      textAlign: TextAlign.center,
      style: _t(15, c.ink, FontWeight.w800),
    ),
  );

  Widget _progressCard(_Look c, int seen, int days) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: c.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: c.line),
    ),
    child: Row(
      children: [
        Icon(Icons.local_fire_department_rounded, size: 30, color: c.flame),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You’ve met $seen words and questions in '
                '$days ${days == 1 ? 'day' : 'days'}',
                style: _t(15, c.ink),
              ),
              const SizedBox(height: 2),
              Text(
                'Keep going at full speed',
                style: _t(12, c.muted, FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _planSection(_Look c, List<_Plan> plans, _Plan? plan) {
    if (plans.isEmpty) {
      return [
        _Note(
          look: c,
          text: _store.storeAvailable
              ? 'Premium isn’t on sale yet. Please check back soon.'
              : 'Google Play isn’t available on this phone, so Premium '
                    'can’t be bought here.',
        ),
        const SizedBox(height: 12),
      ];
    }
    return [
      for (final p in plans)
        Padding(
          padding: EdgeInsets.only(
            top: p.yearly && _savePercent != null ? 8 : 0,
            bottom: 10,
          ),
          child: _PlanRow(
            plan: p,
            save: p.yearly ? _savePercent : null,
            selected: p.id == plan?.id,
            look: c,
            onTap: () => setState(() => _selected = p.id),
          ),
        ),
      if (_samplePlans)
        Text(
          'Sample prices for this test build.',
          textAlign: TextAlign.center,
          style: _t(12, c.muted, FontWeight.w700),
        ),
      if (_store.error case final error?) ...[
        const SizedBox(height: 8),
        Text(
          error,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFE5484D)),
        ),
      ],
      const SizedBox(height: 6),
    ];
  }

  Widget _benefits(_Look c) {
    Widget row(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: c.goldWash,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, size: 16, color: c.goldText),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: _t(15, c.ink))),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          row('Practise your past mistakes until you get them right'),
          row('Hard level for every exam and language'),
          row('No ads, ever'),
          row('Limit every app, not just $kFreeTrackedApps'),
        ],
      ),
    );
  }

  /// Premium's cost a day beside a chai and a coaching class. Only in
  /// rupees, where those comparisons mean something.
  Widget? _costTable(_Look c) {
    final year = _yearlyPlan;
    if (year == null || year.symbol != '₹' || year.raw <= 0) return null;
    final perDay = _money(year.symbol, year.raw / 365);
    const yes = '✓';
    const no = '–';
    final rows = <(String, String, String, String)>[
      ('Hard exam questions', yes, no, yes),
      ('Practise your mistakes', yes, no, yes),
      ('Learn on every unlock', yes, no, no),
      ('Fits around your day', yes, yes, no),
    ];
    Widget cell(
      String text, {
      String? small,
      bool premium = false,
      bool head = false,
      bool last = false,
    }) {
      final color = premium
          ? c.goldText
          : text == no
          ? c.muted
          : c.ink;
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: premium
            ? BoxDecoration(
                color: c.goldWash,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(head ? 12 : 0),
                  bottom: Radius.circular(last ? 12 : 0),
                ),
              )
            : null,
        child: Column(
          children: [
            if (text == yes)
              Icon(Icons.check_rounded, size: 20, color: color)
            else
              Text(
                text,
                textAlign: TextAlign.center,
                style: _t(head ? 13 : 15, head && !premium ? c.muted : color),
              ),
            if (small != null)
              Text(small, style: _t(11, c.muted, FontWeight.w700)),
          ],
        ),
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Text(text, style: _t(13, c.muted, FontWeight.w800)),
    );

    TableRow line(List<Widget> cells) => TableRow(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      children: cells,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(c, 'What it costs'),
        Table(
          columnWidths: const {
            0: FlexColumnWidth(1.6),
            1: FlexColumnWidth(1),
            2: FlexColumnWidth(1),
            3: FlexColumnWidth(1.1),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              children: [
                const SizedBox(),
                cell('Premium', premium: true, head: true),
                cell('Chai', head: true),
                cell('Coaching', head: true),
              ],
            ),
            line([
              label('Cost'),
              cell(perDay, small: 'a day', premium: true),
              cell('₹10', small: 'a day'),
              cell('₹₹₹', small: 'a month'),
            ]),
            for (final (i, r) in rows.indexed)
              line([
                label(r.$1),
                cell(r.$2, premium: true, last: i == rows.length - 1),
                cell(r.$3),
                cell(r.$4),
              ]),
          ],
        ),
      ],
    );
  }

  Widget _questions(_Look c) {
    final trial = _yearlyPlan?.trialDays;
    final qa = [
      (
        'Can I cancel any time?',
        'Yes. Cancel in Google Play → Subscriptions whenever you like. '
            'Premium stays until the end of the time you paid for.'
            '${trial != null ? ' Cancel during the free trial and you pay '
                      'nothing.' : ''}',
      ),
      (
        'What stays free?',
        'A new word on every unlock, Easy and Medium questions, your '
            'streaks, and limits for up to $kFreeTrackedApps apps.',
      ),
      (
        'Do I lose progress if I stop?',
        'No. Your words, streaks and progress stay. Only the Premium extras '
            'switch off.',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(c, 'Questions'),
        for (final (q, a) in qa)
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                iconColor: c.goldText,
                collapsedIconColor: c.muted,
                expandedAlignment: Alignment.centerLeft,
                title: Text(q, style: _t(15, c.ink, FontWeight.w800)),
                children: [Text(a, style: _t(14, c.muted, FontWeight.w700))],
              ),
            ),
          ),
      ],
    );
  }

  /// The trust line, the button with the chosen plan's price, and the links.
  Widget _checkout(BuildContext context, _Look c, _Plan? plan) {
    final busy = _store.busy;
    final trial = plan?.trialDays;
    final priceLine = plan == null
        ? ''
        : trial != null
        ? 'Then ${plan.price} a ${plan.period}'
        : plan.yearly
        ? '${plan.price} for the year'
        : '${plan.price} a ${plan.period}';
    final label = trial == null
        ? 'Get Premium'
        : trial == 7
        ? 'Start my free week'
        : 'Try $trial days free';
    final small = _t(11, c.muted, FontWeight.w800);
    return Container(
      decoration: BoxDecoration(
        color: c.bar,
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        MediaQuery.paddingOf(context).bottom + 8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.verified_user_rounded, size: 14, color: c.calm),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  trial != null
                      ? 'Cancel before ${_cancelBy(trial)} and pay nothing'
                      : 'Secure with Google Play · cancel any time',
                  style: small.copyWith(color: c.calm),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _goldInk,
                minimumSize: const Size.fromHeight(58),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: busy || plan == null ? null : _buy,
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: _goldInk,
                      ),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: _t(17, _goldInk)),
                        Text(
                          priceLine,
                          style: _t(11, _goldInk, FontWeight.w800),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Renews automatically until cancelled in Google Play.',
            textAlign: TextAlign.center,
            style: small.copyWith(fontSize: 10, fontWeight: FontWeight.w700),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (kPrivacyPolicyUrl.isNotEmpty) ...[
                _link(c, 'Privacy', () => _open(kPrivacyPolicyUrl)),
                Text('·', style: small),
              ],
              _link(
                c,
                'Google Play terms',
                () => _open('https://play.google.com/about/play-terms/'),
              ),
              if (_store.storeAvailable) ...[
                Text('·', style: small),
                _link(c, 'Restore', busy ? null : () => _store.restore()),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _link(_Look c, String text, VoidCallback? onTap) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: c.muted,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    child: Text(text, style: _t(11, c.muted, FontWeight.w800)),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.look});

  final String text;
  final _Look look;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: look.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: look.line),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontFamily: 'Nunito', fontSize: 14, color: look.muted),
    ),
  );
}

/// One plan: a radio, its name and note, its price, and the saving.
class _PlanRow extends StatelessWidget {
  const _PlanRow({
    required this.plan,
    required this.selected,
    required this.look,
    required this.onTap,
    this.save,
  });

  final _Plan plan;
  final bool selected;
  final _Look look;
  final VoidCallback onTap;
  final int? save;

  @override
  Widget build(BuildContext context) {
    final c = look;
    final note = [
      if (plan.yearly)
        '${plan.symbol}${(plan.raw / 12).round()} a month'
      else
        'Billed every ${plan.period}',
      if (plan.trialDays case final days?) '$days-day free trial',
    ].join(' · ');
    TextStyle t(double size, Color color, [FontWeight w = FontWeight.w900]) =>
        TextStyle(
          fontFamily: 'Nunito',
          fontSize: size,
          fontWeight: w,
          color: color,
        );
    return Semantics(
      button: true,
      selected: selected,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: selected ? c.goldWash : c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: selected ? _gold : c.line,
                width: selected ? 2 : 1.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? _gold : Colors.transparent,
                        border: Border.all(
                          color: selected ? _gold : c.muted,
                          width: 2,
                        ),
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: _goldInk,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plan.name, style: t(16, c.ink)),
                          Text(note, style: t(12, c.muted, FontWeight.w700)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(plan.price, style: t(18, c.ink)),
                        Text(
                          'per ${plan.period}',
                          style: t(11, c.muted, FontWeight.w700),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (save != null)
            Positioned(
              top: -10,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Save $save%', style: t(11, _goldInk)),
              ),
            ),
        ],
      ),
    );
  }
}
