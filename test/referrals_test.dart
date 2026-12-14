import 'package:dmonly/services/goals_store.dart';
import 'package:dmonly/services/referrals.dart';
import 'package:dmonly/ui/app_theme.dart';
import 'package:dmonly/ui/progress_share.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('codes are tidied and checked like the server makes them', () {
    expect(normalizeInviteCode(' abc-234 '), 'ABC234');
    expect(isInviteCode('ABC234'), isTrue);
    // No 0, O, 1, I or L: too easy to misread.
    for (final bad in [
      'ABC230',
      'ABCO23',
      'ABC123',
      'ABCI23',
      'ABCL23',
      'AB234',
      'ABC2345',
    ]) {
      expect(isInviteCode(bad), isFalse, reason: bad);
    }
  });

  test('the invite link carries the code to Google Play', () {
    expect(inviteLink(null), isNot(contains('referrer')));
    expect(
      inviteLink('ABC234'),
      endsWith('&referrer=utm_source%3Dinvite%26utm_content%3DABC234'),
    );
  });

  test('share text names the code and the reward', () {
    final brag = Brag.streak(12, 'German');
    expect(brag.shareText('ABC234'), contains('ABC234'));
    expect(brag.shareText('ABC234'), contains('week of Premium'));
    expect(brag.shareText(null), contains('Learn with me'));
  });

  testWidgets('progress cards lay out for a streak and a long badge name', (
    tester,
  ) async {
    final wordBadge = GoalsStore.achievements.firstWhere(
      (a) => a.id == 'words',
    );
    for (final brag in [
      Brag.streak(365, 'English'),
      Brag.badge(wordBadge, 4),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Center(
            child: ProgressCard(brag: brag, code: 'ABC234'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(
        find.text('Invite code ABC234 · a week of Premium for both of us'),
        findsOneWidget,
      );
    }
  });
}
