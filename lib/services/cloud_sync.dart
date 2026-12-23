import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'arrest_store.dart';
import 'auth_service.dart';
import 'boo_progress.dart';
import 'goals_store.dart';
import 'hearts_store.dart';
import 'passage_service.dart';
import 'premium_store.dart';
import 'profile_store.dart';
import 'progress_store.dart';
import 'reading_session.dart';
import 'social_store.dart';
import 'word_interactions.dart';
import 'word_service.dart';

/// Keeps the learner's details and progress in Firestore.
///
/// Every install has a Firebase user (anonymous until the learner signs in),
/// so progress is stored from the first session. Layout:
///
/// * `users/{uid}`: profile, settings, lesson progress, reading totals and
///   WordFlow likes and saved words.
/// * `users/{uid}/readingSessions/{id}`: one document per Read & Speak attempt.
/// * `users/{uid}/daily/{yyyy-MM-dd}`: reading totals per day.
///
/// Writes go through Firestore's offline queue, so nothing waits on the
/// network and results reach the server once the phone is back online.
class CloudSync {
  CloudSync._();

  static final CloudSync instance = CloudSync._();

  Timer? _debounce;
  StreamSubscription<User?>? _userSub;

  /// The user whose online progress is merged into this phone. Nothing is
  /// uploaded for anyone else: an upload before the merge could replace a
  /// fuller online copy with what this phone has.
  String? _merged;
  String? _mergingUid;
  Future<bool>? _merging;
  Timer? _retry;
  int _failures = 0;
  AppLifecycleListener? _lifecycle;

  /// True while signing out or deleting the account: nothing may be written.
  bool _held = false;

  /// False in tests and anywhere Firebase was not initialised.
  bool get _ready => Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// True while the learner has not signed in (anonymous or no user yet).
  bool get isGuest =>
      _ready && (FirebaseAuth.instance.currentUser?.isAnonymous ?? true);

  /// Starts syncing: makes sure there is a user, then follows profile changes.
  Future<void> start() async {
    if (!_ready || _userSub != null) return;
    ProfileStore.instance.addListener(_schedulePush);
    WordInteractions.instance.addListener(_schedulePush);
    ProgressStore.instance.addListener(_schedulePush);
    ArrestStore.instance.addListener(_schedulePush);
    PremiumStore.instance.addListener(_schedulePush);
    GoalsStore.instance.addListener(_schedulePush);
    HeartsStore.instance.addListener(_schedulePush);
    BooProgress.instance.addListener(_schedulePush);
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        _failures = 0;
        if (_merged == null) _schedulePush();
      },
    );
    _userSub = FirebaseAuth.instance.userChanges().listen(_onUser);
    await AuthService.instance.ensureUser();
  }

  Future<void> _onUser(User? user) async {
    if (user == null) {
      _merged = null;
      return;
    }
    await pushProfile();
  }

  void _schedulePush() {
    if (_held) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), pushProfile);
  }

  /// Stops all uploads until [release].
  void hold() {
    _held = true;
    _debounce?.cancel();
    _retry?.cancel();
    _merged = null;
  }

  void release() {
    _held = false;
    if (_userSub != null) _schedulePush();
  }

  /// Uploads now and waits for the server. False when that was not confirmed
  /// in time (no connection).
  Future<bool> saveNow() async {
    _debounce?.cancel();
    try {
      return await pushProfile(wait: true)
          .timeout(const Duration(seconds: 12), onTimeout: () => false);
    } catch (_) {
      return false;
    }
  }

  /// Brings the signed-in user's online progress onto this phone, once per
  /// user. False when it could not be loaded; it is tried again later.
  Future<bool> mergeOnline() async {
    if (_held) return false;
    final uid = await _currentUid();
    if (uid == null || _held) return false;
    if (_merged == uid) return true;
    final running = _merging;
    if (running != null && _mergingUid == uid) return running;
    _mergingUid = uid;
    final merge = _pullProfile(uid);
    _merging = merge;
    final ok = await merge;
    if (identical(_merging, merge)) _merging = null;
    _retry?.cancel();
    if (ok) {
      _failures = 0;
    } else if (!_held && _failures < 5) {
      // A few tries with growing waits; opening the app starts them again.
      _retry = Timer(Duration(seconds: 15 << _failures++), pushProfile);
    }
    return ok;
  }

  Future<String?> _currentUid() async {
    if (!_ready) return null;
    if (FirebaseAuth.instance.currentUser == null) {
      // The first launch may have been offline; try again now.
      await AuthService.instance.ensureUser();
    }
    return FirebaseAuth.instance.currentUser?.uid;
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  Future<bool> _pullProfile(String uid) async {
    try {
      // From the server: an old cached copy must not pass for the latest.
      final snap = await _userDoc(uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 20));
      // Signed out or switched account meanwhile: not this learner's phone.
      if (_held || FirebaseAuth.instance.currentUser?.uid != uid) return false;
      final data = snap.data();
      if (data != null) {
        Map<String, dynamic>? part(String key) =>
            (data[key] as Map?)?.cast<String, dynamic>();
        await ProfileStore.instance.mergeCloud(data);
        ArrestStore.instance.mergeCloud(part('scrollPatrol'));
        await ProgressStore.instance.mergeCloud(part('reelProgress'));
        await WordInteractions.instance.mergeCloud(part('interactions'));
        HeartsStore.instance.mergeCloud(part('hearts'));
        GoalsStore.instance.mergeCloud(data['goals']);
        BooProgress.instance.mergeCloud(part('booProgress'));
        SocialStore.instance.mergeCloud(part('league'));
      }
      _merged = uid;
      return true;
    } catch (e) {
      debugPrint('CloudSync: could not load profile: $e');
      return false;
    }
  }

  /// Writes the learner's details, settings and progress to `users/{uid}`,
  /// after merging what is already there. With [wait] it completes once the
  /// server has it; otherwise the write is queued. True when written.
  Future<bool> pushProfile({bool wait = false}) async {
    if (!await mergeOnline()) return false;
    WordState? words;
    try {
      words = await const WordService().getState();
    } catch (_) {
      // Native side unavailable.
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _held || user.uid != _merged) return false;
    final created = user.metadata.creationTime;
    final write = _userDoc(user.uid).set({
      'uid': user.uid,
      'email': user.email,
      'displayName': user.displayName,
      'isAnonymous': user.isAnonymous,
      'providers': [for (final p in user.providerData) p.providerId],
      if (created != null) 'createdAt': Timestamp.fromDate(created),
      'lastSeenAt': FieldValue.serverTimestamp(),
      'platform': defaultTargetPlatform.name,
      ...ProfileStore.instance.toCloud(),
      'interactions': WordInteractions.instance.toCloud(),
      'reelProgress': ProgressStore.instance.toCloud(),
      'scrollPatrol': ArrestStore.instance.toCloud(),
      'premium': PremiumStore.instance.toCloud(),
      'hearts': HeartsStore.instance.toCloud(),
      'goals': GoalsStore.instance.toCloud(),
      'booProgress': BooProgress.instance.toCloud(),
      if (words != null)
        'wordNotifications': {
          'enabled': words.enabled,
          'onScreenOn': words.onScreenOn,
          'onUnlock': words.onUnlock,
          'languages': words.languages.toList(),
          // Which apps someone limits is sensitive usage data: only the
          // count leaves the phone.
          'trackedAppCount': words.trackedApps.length,
          'limitMinutes': words.limitMinutes,
          'shownToday': words.shownToday,
          'totalShown': words.totalShown,
          'streak': words.streak,
          'learned': words.learned,
        },
    }, SetOptions(merge: true));
    if (wait) {
      await write;
    } else {
      unawaited(
        write.catchError((Object e) => debugPrint('CloudSync: profile: $e')),
      );
    }
    return true;
  }

  /// Deletes everything stored for [uid] that the app may delete. What only
  /// the server can reach (league group, public profile, invite code, the
  /// friends' lists) goes when the account itself is deleted
  /// (functions/accounts.js).
  Future<void> deleteOnlineData(String uid) async {
    final user = _userDoc(uid);
    for (final name in const ['readingSessions', 'daily', 'friendRequests']) {
      while (true) {
        final page = await user
            .collection(name)
            .limit(400)
            .get(const GetOptions(source: Source.server));
        if (page.docs.isEmpty) break;
        final batch = _db.batch();
        for (final d in page.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await user.delete();
  }

  /// Saves one finished Read & Speak attempt and adds it to the totals.
  Future<void> recordReading(Passage passage, ReadingResult r) async {
    final uid = await _currentUid();
    if (uid == null) return;
    final now = DateTime.now();
    final day =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final seconds = r.duration.inSeconds;
    final user = _userDoc(uid);
    final batch = _db.batch()
      ..set(user.collection('readingSessions').doc(), {
        'topic': passage.request.topic,
        'difficulty': passage.request.difficulty.name,
        'length': passage.request.length.name,
        'practice': passage.practice,
        'totalWords': r.total,
        'matchedWords': r.matched,
        'missedWords': r.unmatched - r.notReached,
        'notReachedWords': r.notReached,
        'accuracy': r.accuracy,
        'wordsPerMinute': r.wordsPerMinute,
        'durationSeconds': seconds,
        'completed': r.completed,
        'missedWordList': r.missedWords.take(50).toList(),
        'day': day,
        'createdAt': FieldValue.serverTimestamp(),
      })
      ..set(user, {
        'reading': {
          'sessions': FieldValue.increment(1),
          'completedSessions': FieldValue.increment(r.completed ? 1 : 0),
          'wordsMatched': FieldValue.increment(r.matched),
          'wordsTotal': FieldValue.increment(r.total),
          'secondsRead': FieldValue.increment(seconds),
          'accuracySum': FieldValue.increment(r.accuracy),
          'lastTopic': passage.request.topic,
          'lastDifficulty': passage.request.difficulty.name,
          'lastReadAt': FieldValue.serverTimestamp(),
        },
        'lastSeenAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true))
      ..set(user.collection('daily').doc(day), {
        'day': day,
        'readingSessions': FieldValue.increment(1),
        'wordsMatched': FieldValue.increment(r.matched),
        'secondsRead': FieldValue.increment(seconds),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    // Not awaited: offline, commit only completes once the server has it.
    unawaited(
      batch.commit().catchError(
        (Object e) => debugPrint('CloudSync: reading: $e'),
      ),
    );
  }

  /// Reads the guest's reading history before signing in to an existing
  /// account, which replaces the guest user. Null when not a guest.
  Future<GuestData?> takeGuestData() async {
    final user = _ready ? FirebaseAuth.instance.currentUser : null;
    if (user == null || !user.isAnonymous) return null;
    try {
      final doc = _userDoc(user.uid);
      final results = await Future.wait([
        doc.get(),
        doc.collection('readingSessions').limit(300).get(),
        doc.collection('daily').limit(90).get(),
      ]);
      final profile = results[0] as DocumentSnapshot<Map<String, dynamic>>;
      final sessions = results[1] as QuerySnapshot<Map<String, dynamic>>;
      final daily = results[2] as QuerySnapshot<Map<String, dynamic>>;
      return GuestData(
        user.uid,
        (profile.data()?['reading'] as Map<String, dynamic>?) ?? const {},
        [for (final d in sessions.docs) d.data()],
        {for (final d in daily.docs) d.id: d.data()},
      );
    } catch (e) {
      debugPrint('CloudSync: could not read guest data: $e');
      return null;
    }
  }

  /// Adds a former guest's reading history to the account now signed in.
  Future<void> adoptGuestData(GuestData guest) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid == guest.uid) return;
    final user = _userDoc(uid);
    final writes = <void Function(WriteBatch)>[
      for (final s in guest.sessions)
        (b) => b.set(user.collection('readingSessions').doc(), {
          ...s,
          'fromGuest': guest.uid,
        }),
      for (final e in guest.daily.entries)
        (b) => b.set(user.collection('daily').doc(e.key), {
          'day': e.key,
          for (final k in const [
            'readingSessions',
            'wordsMatched',
            'secondsRead',
          ])
            k: FieldValue.increment((e.value[k] as num?) ?? 0),
        }, SetOptions(merge: true)),
      (b) => b.set(user, {
        'reading': {
          for (final e in guest.reading.entries)
            if (e.value is num) e.key: FieldValue.increment(e.value as num),
        },
      }, SetOptions(merge: true)),
    ];
    // A batch holds at most 500 writes.
    for (var i = 0; i < writes.length; i += 450) {
      final batch = _db.batch();
      for (final w in writes.skip(i).take(450)) {
        w(batch);
      }
      unawaited(
        batch.commit().catchError(
          (Object e) => debugPrint('CloudSync: guest data: $e'),
        ),
      );
    }
  }
}

/// A guest's reading history, carried over when they sign in to an
/// account that already existed.
class GuestData {
  const GuestData(this.uid, this.reading, this.sessions, this.daily);

  final String uid;
  final Map<String, dynamic> reading;
  final List<Map<String, dynamic>> sessions;
  final Map<String, Map<String, dynamic>> daily;
}
