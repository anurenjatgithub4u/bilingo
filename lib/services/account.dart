import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'arrest_store.dart';
import 'auth_service.dart';
import 'cloud_sync.dart';
import 'goals_store.dart';
import 'hearts_store.dart';
import 'like_counts.dart';
import 'missed_questions.dart';
import 'premium_store.dart';
import 'profile_store.dart';
import 'progress_store.dart';
import 'referrals.dart';
import 'seen_content.dart';
import 'social_store.dart';
import 'taste_store.dart';
import 'word_interactions.dart';
import 'word_service.dart';

/// Settings that belong to the phone, not to whoever is learning on it: app
/// blocking and screen time, Google Play's Premium, ad and rating limits,
/// downloaded questions, and how the app looks and sounds.
const _phoneKeys = {
  'bilingo_blocked_apps',
  'dismissed_block_recommendation_date',
  'dismissed_block_recommendation_app',
  'usage_history',
  'usage_baseline',
  'hints_used',
  'dark_theme',
  'sound_effects',
  'notificationsCardSnoozedUntil',
  'like_backfilled',
  'premium_active',
  'premium_product',
  'premium_test',
};
const _phonePrefixes = [
  'screen_time_',
  'ads_',
  'reward_',
  'rating_',
  'content_pack_',
];

/// Whether [key] stays when the learner signs out. Anything not listed is
/// theirs and goes, so a new kind of progress can never leak by default.
@visibleForTesting
bool staysOnPhone(String key) =>
    _phoneKeys.contains(key) || _phonePrefixes.any(key.startsWith);

/// Signing out and deleting the account: both leave the phone as a fresh
/// start, so the next learner's account never receives this one's progress.
abstract final class Account {
  /// Uploads what is on this phone. False when that could not be confirmed,
  /// so signing out now could lose the latest progress.
  static Future<bool> save() => CloudSync.instance.saveNow();

  /// Throws [AuthException] when it could not be done.
  static Future<void> signOut() => _leave(() => AuthService.instance.signOut());

  /// Deletes the account and its data for good. [password] confirms it for
  /// an email account; a Google one confirms with Google. Throws
  /// [AuthException] when it could not be done, and the account stays.
  static Future<void> delete({String? password}) async {
    await AuthService.instance.confirmIdentity(password: password);
    await _leave(
      () => AuthService.instance.deleteUser(
        before: CloudSync.instance.deleteOnlineData,
      ),
    );
  }

  /// Runs [end], which ends the session, with uploads stopped; then clears
  /// the phone and starts a fresh guest.
  static Future<void> _leave(Future<void> Function() end) async {
    CloudSync.instance.hold();
    try {
      await end();
      await clearLearner();
    } finally {
      CloudSync.instance.release();
    }
    // Not waited for: without a connection it can take a while.
    unawaited(AuthService.instance.ensureUser());
  }

  /// Removes the learner's progress and settings from this phone and reloads
  /// every store empty.
  @visibleForTesting
  static Future<void> clearLearner({
    WordService service = const WordService(),
  }) async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (!staysOnPhone(key)) await prefs.remove(key);
    }
    try {
      await service.resetLearner();
    } catch (_) {
      // No native side (tests).
    }
    await LikeCounts.instance.forgetPending();
    await ProfileStore.instance.load();
    await WordInteractions.instance.load();
    await ProgressStore.instance.load();
    await TasteStore.instance.load();
    await ArrestStore.instance.load();
    await SeenContent.instance.load();
    await MissedQuestions.instance.load();
    await PremiumStore.instance.load();
    await HeartsStore.instance.load();
    await GoalsStore.instance.load();
    await Referrals.instance.load();
    await SocialStore.instance.load();
    ProfileStore.instance.refresh();
    HeartsStore.instance.refresh();
  }
}
