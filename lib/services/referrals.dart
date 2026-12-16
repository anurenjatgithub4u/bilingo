import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_info.dart';
import 'premium_store.dart';

/// Invite codes: six letters and digits, without ones easy to mix up
/// (0/O, 1/I/L).
final _codePattern = RegExp(r'^[A-HJKMNP-Z2-9]{6}$');

/// [raw] tidied for checking: upper case, no spaces or dashes.
String normalizeInviteCode(String raw) =>
    raw.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

bool isInviteCode(String code) => _codePattern.hasMatch(code);

/// The Play Store link, carrying [code] for Google Play's install referrer.
String inviteLink(String? code) => code == null
    ? kPlayStoreUrl
    : '$kPlayStoreUrl&referrer='
          '${Uri.encodeComponent('utm_source=invite&utm_content=$code')}';

enum RedeemResult { sent, invalid, own, already, offline }

/// Invite a friend, both get a week of Premium.
///
/// The server (functions/referrals.js) hands out codes and grants the weeks:
/// the app only asks for a code and names the one it was invited with, and
/// Firestore rules keep it from writing the reward itself.
class Referrals extends ChangeNotifier {
  Referrals._();

  static final Referrals instance = Referrals._();

  /// Days of Premium each side gets.
  static const rewardDays = 7;

  static const _codeKey = 'invite_code';
  static const _countKey = 'invite_count';
  static const _usedKey = 'invite_used';

  SharedPreferences? _prefs;
  String? _code;
  int _count = 0;
  String? _used;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _doc;
  StreamSubscription<User?>? _auth;

  /// This learner's code, once the server made one.
  String? get code => _code;

  /// Friends who joined with it.
  int get count => _count;

  /// The code this learner joined with, if any.
  String? get usedCode => _used;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _code = _prefs!.getString(_codeKey);
    _count = _prefs!.getInt(_countKey) ?? 0;
    _used = _prefs!.getString(_usedKey);
  }

  /// Follows the learner's document for the code, friends joined and
  /// Premium weeks earned. Needs Firebase; does nothing without it.
  void start() {
    if (Firebase.apps.isEmpty) return;
    _auth ??= FirebaseAuth.instance.userChanges().listen((user) {
      _doc?.cancel();
      if (user == null) return;
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
      _doc = ref.snapshots().listen(_onDoc, onError: (_) {});
    });
  }

  void _onDoc(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data() ?? const {};
    final code = data['inviteCode'];
    if (code is String && isInviteCode(code)) {
      _code = code;
      _prefs?.setString(_codeKey, code);
    } else if (snap.exists && !_guest && data['wantsInviteCode'] != true) {
      // Asks the server for a code (see functions/referrals.js).
      snap.reference.set({'wantsInviteCode': true}, SetOptions(merge: true));
    }
    final count = data['referrals'];
    if (count is int) {
      _count = count;
      _prefs?.setInt(_countKey, count);
    }
    final until = data['bonusPremiumUntil'];
    if (until is Timestamp) {
      PremiumStore.instance.setBonusUntil(until.toDate());
    }
    notifyListeners();
  }

  /// A guest has no code: it would be lost with the phone.
  bool get _guest =>
      Firebase.apps.isEmpty ||
      (FirebaseAuth.instance.currentUser?.isAnonymous ?? true);

  /// This learner's code, waiting briefly for the server on a first visit;
  /// null for a guest.
  Future<String?> myCode() async {
    if (_guest) return null;
    for (var i = 0; i < 10 && _code == null && Firebase.apps.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return _code;
  }

  /// Names the code a friend shared; the server checks it and grants the
  /// weeks to both.
  Future<RedeemResult> redeem(String raw) async {
    final code = normalizeInviteCode(raw);
    if (!isInviteCode(code)) return RedeemResult.invalid;
    if (code == _code) return RedeemResult.own;
    if (_used != null) return RedeemResult.already;
    final user = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser;
    if (user == null) return RedeemResult.offline;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'referredBy': code,
        'referredAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      return RedeemResult.offline;
    }
    _used = code;
    await _prefs?.setString(_usedKey, code);
    notifyListeners();
    return RedeemResult.sent;
  }
}
