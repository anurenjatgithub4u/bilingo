import 'package:dmonly/services/profile_store.dart';
import 'package:dmonly/services/word_service.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/placement_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _words = [
  for (var level = 1; level <= 3; level++)
    for (var i = 0; i < 6; i++)
      ShownWord(
        word: 'word$level$i',
        meaning: 'Meaning $level $i.',
        lang: 'fr',
        level: level,
      ),
];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ProfileStore.instance.load();
  });

  testWidgets('answering every level right starts the path at Advanced', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2220);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: PlacementScreen(lang: 'fr', words: _words),
      ),
    );
    for (var i = 0; i < 12; i++) {
      final asked = _words.firstWhere(
        (w) => find.text(w.word).evaluate().isNotEmpty,
      );
      await tester.tap(find.text(asked.meaning));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Start at Advanced'), findsOneWidget);
    expect(ProfileStore.instance.placementDecided('fr'), isFalse);
    await tester.tap(find.text('Start at Advanced'));
    await tester.pumpAndSettle();
    expect(ProfileStore.instance.levelFor('fr'), 3);
    expect(ProfileStore.instance.levelFor('de'), ProfileStore.instance.level);
  });

  testWidgets("\"I don't know\" at the start keeps a beginner at Beginner", (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: PlacementScreen(lang: 'fr', words: _words),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text("I don't know"));
      await tester.pump(const Duration(milliseconds: 700));
    }
    expect(find.text('Start at Beginner'), findsOneWidget);
  });
}
