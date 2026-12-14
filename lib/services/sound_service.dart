import 'package:flutter/services.dart';

import 'profile_store.dart';

/// Lesson sound effects, played by the Android side (see MainActivity).
enum Sfx { correct, wrong, combo, complete }

class SoundService {
  const SoundService._();

  static const _channel = MethodChannel('com.dmonly.app/words');

  /// Loads the sounds ahead of the first one, so it plays on time.
  static Future<void> preload() => _call('preloadSounds');

  /// Plays [sfx] unless the learner turned sound effects off.
  static Future<void> play(Sfx sfx) {
    if (!ProfileStore.instance.soundEffects) return Future.value();
    return _call('playSound', {'name': sfx.name});
  }

  static Future<void> _call(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod<void>(method, args);
    } on PlatformException {
      // A missing sound is never worth interrupting a lesson for.
    } on MissingPluginException {
      // No native side (tests).
    }
  }
}
