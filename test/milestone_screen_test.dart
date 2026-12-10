import 'package:dmonly/ui/milestone_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Widget host({required VoidCallback onContinue, bool still = false}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: still,
          ),
          child: MilestoneScreen(
            correctCount: 4,
            xpEarned: 45,
            streakDays: 3,
            onContinue: onContinue,
          ),
        ),
      );

  testWidgets('plays through and shows the result', (tester) async {
    var continued = 0;
    await tester.pumpWidget(host(onContinue: () => continued++));
    // Mid-flight: the sheet is still below the screen.
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 2800));
    expect(find.text('5 correct answers'), findsOneWidget);
    expect(find.text('You got 4 right. Keep going!'), findsOneWidget);
    expect(find.text('+45'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Milestone reached, 5 correct answers'),
      findsOneWidget,
    );
    await tester.tap(find.text('Continue'));
    expect(continued, 1);
    await tester.tap(find.byTooltip('Close'));
    expect(continued, 2);
    // Loops are still running; take the screen down to stop them.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion shows the end state at once', (tester) async {
    await tester.pumpWidget(host(onContinue: () {}, still: true));
    await tester.pump();
    expect(find.text('5 correct answers'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
