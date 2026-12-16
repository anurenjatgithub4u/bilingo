import 'package:dmonly/services/profile_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the cloud copy of the profile never names the picked apps', () async {
    SharedPreferences.setMockInitialValues({});
    await ProfileStore.instance.load();
    await ProfileStore.instance.saveSetup({
      'subjects': ['en'],
      'appMonitoring': true,
      'trackedApps': ['com.instagram.android', 'com.google.android.youtube'],
      'reminderMinutes': 15,
    });
    final settings =
        ProfileStore.instance.toCloud()['settings'] as Map<String, Object?>;
    final onboarding = settings['onboarding'] as Map<String, Object?>;
    expect(onboarding.containsKey('trackedApps'), isFalse);
    expect(onboarding['trackedAppCount'], 2);
    expect(onboarding['reminderMinutes'], 15);
    expect(
      ProfileStore.instance.toCloud().toString(),
      isNot(contains('instagram')),
    );
  });
}
