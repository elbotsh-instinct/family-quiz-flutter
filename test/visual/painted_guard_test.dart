import 'package:family_quiz/core/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/painted.dart';
import '../support/test_harness.dart';

/// The painted check has to be able to fail, or it is the thing it replaces.
///
/// This is the same shape as the placeholder and frame-fill guards: one case
/// that proves the instrument throws on the bad screen, one that proves it
/// passes on a good one. Without the first, `expectPainted` would be another
/// green light wired to nothing.
void main() {
  setUpAll(loadTestFonts);

  testWidgets('the painted check fails on an empty box', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.ink,
          body: RepaintBoundary(
            key: key,
            child: const SizedBox(width: 300, height: 200),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      expectPainted(tester, key),
      throwsA(isA<TestFailure>()),
      reason: 'an empty box is exactly what the update row drew for three commits',
    );
  });

  testWidgets('and passes on a card with a sentence on it', (WidgetTester tester) async {
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.ink,
          body: RepaintBoundary(
            key: key,
            child: Container(
              width: 300,
              height: 80,
              color: AppColors.surface,
              padding: const EdgeInsets.all(12),
              child: const Text('نزلت أسئلة جديدة (v548)', textDirection: TextDirection.rtl),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await expectPainted(tester, key);
  });
}
