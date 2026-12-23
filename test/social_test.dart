import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/social_store.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/social_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime.utc(2026, 12, 14, 9);

  setUp(() async {
    now = DateTime.utc(2026, 12, 14, 9);
    SocialStore.clock = () => now;
    SharedPreferences.setMockInitialValues({'name': 'Anu Sudheer'});
    await ProfileStore.instance.load();
    await SocialStore.instance.load();
    SocialStore.instance.debugGroup = const [];
  });

  test('weeks match the server (functions/league_rules.test.js)', () {
    expect(leagueWeek(DateTime.utc(2026, 12, 14)), '2026-W51');
    expect(leagueWeek(DateTime.utc(2026, 12, 20, 23)), '2026-W51');
    expect(leagueWeek(DateTime.utc(2026, 12, 21)), '2026-W52');
    expect(leagueWeek(DateTime.utc(2027, 1, 1)), '2026-W53');
    expect(leagueWeek(DateTime.utc(2027, 1, 4)), '2027-W01');
    expect(leagueWeek(DateTime.utc(2024, 12, 30)), '2025-W01');
    expect(leagueDaysLeft(DateTime.utc(2026, 12, 14)), 7);
    expect(leagueDaysLeft(DateTime.utc(2026, 12, 20)), 1);
  });

  test('XP adds up through the week and starts again on Monday', () {
    final s = SocialStore.instance;
    expect(s.name, 'Anu');
    s.addXp(30);
    s.addXp(15);
    expect(s.weekXp, 45);
    now = DateTime.utc(2026, 12, 21, 1);
    expect(s.weekXp, 0);
    s.addXp(5);
    expect(s.weekXp, 5);
  });

  test('a group ranks by XP, ties in a fixed order, me marked', () {
    final r = rankGroup({
      'b': {'name': 'Bea', 'xp': 40},
      'a': {'name': 'Al', 'xp': 40},
      'me': {'name': 'Anu', 'xp': 90},
    }, 'me');
    expect(r.map((x) => x.uid), ['me', 'a', 'b']);
    expect(r.first.me, isTrue);
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: const LeaguesScreen(),
      ),
    );
    await tester.pump();
  }

  testWidgets('joining asks for a name first', (tester) async {
    await phone(tester);
    expect(find.text('Join leagues'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Anu S ');
    await tester.tap(find.text('Join leagues'));
    // Lets the save to the server (a no-op without Firebase) run.
    await tester.pump(const Duration(seconds: 1));
    expect(SocialStore.instance.optIn, isTrue);
    expect(SocialStore.instance.name, 'Anu S');
    expect(find.text('Bronze League'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a full group shows both zones and fits', (tester) async {
    await SocialStore.instance.setOptIn(true);
    SocialStore.instance.debugGroup = [
      for (var i = 0; i < 30; i++)
        Standing(
          uid: 'u$i',
          name: 'Learner number $i',
          xp: 300 - i * 10,
          me: i == 12,
        ),
    ];
    await phone(tester);
    expect(find.text('PROMOTION ZONE'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Learner number 12 (you)'), 300);
    await tester.scrollUntilVisible(find.text('DEMOTION ZONE'), 300);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
