import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Usage events for Firebase Analytics: what was used, never what was typed.
/// Does nothing before Firebase starts (and in tests), and never throws.
class Analytics {
  Analytics._();

  /// Set by tests to see the events logged, newest last.
  @visibleForTesting
  static List<(String, Map<String, Object>)>? logged;

  static Future<void> log(
    String name, [
    Map<String, Object> parameters = const {},
  ]) async {
    logged?.add((name, parameters));
    try {
      if (Firebase.apps.isEmpty) return;
      await FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: parameters,
      );
    } catch (_) {
      // Analytics must never break the app.
    }
  }
}
