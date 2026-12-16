import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_sync.dart';
import 'profile_store.dart';
import 'referrals.dart';
import 'streak.dart';

/// League tiers, lowest first. The server (functions/league_rules.js) uses
/// the same list.
const kLeagueTiers = ['Bronze', 'Silver', 'Gold', 'Emerald', 'Diamond'];

/// Places that move up, and down, at the end of a week.
const kPromote = 7;
const kDemote = 5;

/// The ISO week of [date] in UTC, as "2026-W51", the server's way.
String leagueWeek(DateTime date) {
  final utc = date.toUtc();
  var d = DateTime.utc(utc.year, utc.month, utc.day);
  // The week's Thursday decides its year.
  d = d.add(Duration(days: 4 - d.weekday));
  final yearStart = DateTime.utc(d.year, 1, 1);
  final week = ((d.difference(yearStart).inDays + 1) / 7).ceil();
  return '${d.year}-W${week.toString().padLeft(2, '0')}';
}

/// Days left until the week ends (Monday 00:00 UTC), at least 1.
int leagueDaysLeft(DateTime now) {
  final utc = now.toUtc();
  return 8 - utc.weekday;
}

/// One learner in a league group or the friends list.
class Standing {
  const Standing({
    required this.uid,
    required this.name,
    required this.xp,
    this.streak = 0,
    this.me = false,
  });

  final String uid;
  final String name;
  final int xp;
  final int streak;
  final bool me;
}

/// [members] ({uid: {name, xp}}) ranked by XP, as the server ranks them.
List<Standing> rankGroup(Map<String, dynamic> members, String myUid) {
  final list = [
    for (final e in members.entries)
      Standing(
        uid: e.key,
        name: '${(e.value as Map?)?['name'] ?? 'Learner'}',
        xp: ((e.value as Map?)?['xp'] as num?)?.toInt() ?? 0,
        me: e.key == myUid,
      ),
  ];
  list.sort((a, b) {
    final byXp = b.xp.compareTo(a.xp);
    return byXp != 0 ? byXp : a.uid.compareTo(b.uid);
  });
  return list;
}

/// This week's XP for the league, the league itself and friends.
///
/// Only learners who opt in join a league, under a name they choose. The
/// server groups them, ranks them and moves them between tiers.
class SocialStore extends ChangeNotifier {
  SocialStore._();

  static final SocialStore instance = SocialStore._();

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static const _optInKey = 'league_opt_in';
  static const _nameKey = 'league_name';
  static const _weekKey = 'league_week';
  static const _xpKey = 'league_xp';

  SharedPreferences? _prefs;
  bool _optIn = false;
  String _name = '';
  String _week = '';
  int _weekXp = 0;

  int _tier = 0;
  Map<String, dynamic>? _result;
  List<Standing> _group = const [];
  final Map<String, Standing> _friends = {};

  Timer? _push;
  StreamSubscription<User?>? _auth;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDoc;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _groupDoc;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _friendList;
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _friendDocs = {};
  String? _groupId;

  bool get optIn => _optIn;
  String get name => _name;
  int get tier => _tier;
  String get tierName => kLeagueTiers[_tier];

  /// XP earned this week, the league's measure.
  int get weekXp {
    _roll();
    return _weekXp;
  }

  /// Last week's outcome: {week, rank, size, change}, once there is one.
  Map<String, dynamic>? get lastResult => _result;

  /// This week's group, ranked; empty until the first XP of the week.
  List<Standing> get group => _group;

  @visibleForTesting
  set debugGroup(List<Standing> group) {
    _group = group;
    notifyListeners();
  }

  /// Friends, most XP this week first.
  List<Standing> get friends =>
      _friends.values.toList()..sort((a, b) => b.xp.compareTo(a.xp));

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _optIn = _prefs!.getBool(_optInKey) ?? false;
    _name = _prefs!.getString(_nameKey) ?? _defaultName();
    _week = _prefs!.getString(_weekKey) ?? '';
    _weekXp = _prefs!.getInt(_xpKey) ?? 0;
    _roll();
  }

  String _defaultName() {
    final first = ProfileStore.instance.name.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'Learner' : first;
  }

  /// A new week starts the count from zero.
  void _roll() {
    final week = leagueWeek(clock());
    if (week == _week) return;
    _week = week;
    _weekXp = 0;
    _prefs?.setString(_weekKey, week);
    _prefs?.setInt(_xpKey, 0);
  }

  /// XP just earned anywhere in the app.
  void addXp(int xp) {
    if (xp <= 0) return;
    _roll();
    _weekXp += xp;
    _prefs?.setInt(_xpKey, _weekXp);
    notifyListeners();
    _schedulePush();
  }

  Future<void> setOptIn(bool value, {String? name}) async {
    _optIn = value;
    if (name != null && name.trim().isNotEmpty) {
      _name = name.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (_name.length > 20) _name = _name.substring(0, 20);
      await _prefs?.setString(_nameKey, _name);
    }
    await _prefs?.setBool(_optInKey, value);
    notifyListeners();
    _schedulePush(soon: true);
  }

  void _schedulePush({bool soon = false}) {
    _push?.cancel();
    _push = Timer(Duration(seconds: soon ? 0 : 4), pushNow);
  }

  /// Sends this week's XP, the chosen name and the streak to the server.
  Future<void> pushNow() async {
    // Never before the account's own week is merged in: this phone's count
    // could be lower.
    if (!await CloudSync.instance.mergeOnline()) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _roll();
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'league': {
          'week': _week,
          'xp': _weekXp,
          'optIn': _optIn,
          'name': _name,
          'streak': currentStreak(),
        },
      }, SetOptions(merge: true));
    } catch (_) {
      // Offline: the next gain tries again.
    }
  }

  /// Follows the learner's tier, group and friends. Needs Firebase.
  void start() {
    if (Firebase.apps.isEmpty) return;
    _auth ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      _stopFollowing();
      if (user == null) return;
      final users = FirebaseFirestore.instance.collection('users');
      _userDoc = users
          .doc(user.uid)
          .snapshots()
          .listen((s) => _onUser(s, user.uid), onError: (_) {});
      _friendList = users
          .doc(user.uid)
          .collection('friends')
          .snapshots()
          .listen((q) => _onFriends(q, user.uid), onError: (_) {});
      // Brings the server up to date with XP earned while offline.
      pushNow();
    });
  }

  void _stopFollowing() {
    _userDoc?.cancel();
    _groupDoc?.cancel();
    _friendList?.cancel();
    for (final s in _friendDocs.values) {
      s.cancel();
    }
    _friendDocs.clear();
    _friends.clear();
    _groupId = null;
    _group = const [];
    _tier = 0;
    _result = null;
  }

  /// The account's league as another phone left it.
  void mergeCloud(Map<String, dynamic>? data) {
    if (data == null) return;
    _roll();
    if (data['week'] == _week) {
      final xp = (data['xp'] as num?)?.toInt() ?? 0;
      if (xp > _weekXp) {
        _weekXp = xp;
        _prefs?.setInt(_xpKey, xp);
      }
    }
    if (!_optIn && data['optIn'] == true) {
      _optIn = true;
      _prefs?.setBool(_optInKey, true);
      if (data['name'] case final String name when name.isNotEmpty) {
        _name = name;
        _prefs?.setString(_nameKey, name);
      }
    }
    notifyListeners();
  }

  void _onUser(DocumentSnapshot<Map<String, dynamic>> snap, String uid) {
    final data = snap.data() ?? const {};
    final tier = (data['leagueTier'] as num?)?.toInt() ?? 0;
    _tier = tier.clamp(0, kLeagueTiers.length - 1);
    _result = (data['leagueResult'] as Map?)?.cast<String, dynamic>();
    final id = data['leagueId'];
    if (id is String && id != _groupId) {
      _groupId = id;
      _groupDoc?.cancel();
      _groupDoc = FirebaseFirestore.instance
          .collection('leagues')
          .doc(id)
          .snapshots()
          .listen((g) {
            final week = g.data()?['week'];
            _group = week == leagueWeek(clock())
                ? rankGroup(
                    (g.data()?['members'] as Map?)?.cast<String, dynamic>() ??
                        const {},
                    uid,
                  )
                : const [];
            notifyListeners();
          }, onError: (_) {});
    }
    notifyListeners();
  }

  void _onFriends(QuerySnapshot<Map<String, dynamic>> q, String uid) {
    final ids = {for (final d in q.docs) d.id};
    for (final gone
        in _friendDocs.keys.where((k) => !ids.contains(k)).toList()) {
      _friendDocs.remove(gone)?.cancel();
      _friends.remove(gone);
    }
    for (final id in ids) {
      _friendDocs[id] ??= FirebaseFirestore.instance
          .collection('publicProfiles')
          .doc(id)
          .snapshots()
          .listen((p) {
            final d = p.data();
            if (d == null) return;
            final thisWeek = d['week'] == leagueWeek(clock());
            _friends[id] = Standing(
              uid: id,
              name: '${d['name'] ?? 'Learner'}',
              xp: thisWeek ? (d['weekXp'] as num?)?.toInt() ?? 0 : 0,
              streak: (d['streak'] as num?)?.toInt() ?? 0,
            );
            notifyListeners();
          }, onError: (_) {});
    }
    notifyListeners();
  }

  /// Adds a friend by their invite code; both see each other once the server
  /// has matched it.
  Future<RedeemResult> addFriend(String raw) async {
    final code = normalizeInviteCode(raw);
    if (!isInviteCode(code)) return RedeemResult.invalid;
    if (code == Referrals.instance.code) return RedeemResult.own;
    final user = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser;
    if (user == null) return RedeemResult.offline;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('friendRequests')
          .doc(code)
          .set({'at': FieldValue.serverTimestamp()});
      return RedeemResult.sent;
    } catch (_) {
      return RedeemResult.offline;
    }
  }
}
