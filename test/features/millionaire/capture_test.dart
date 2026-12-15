import 'dart:io';
import 'dart:math';

import 'package:family_quiz/features/millionaire/millionaire_bank.dart';
import 'package:family_quiz/features/millionaire/millionaire_game.dart';
import 'package:family_quiz/features/millionaire/screens/millionaire_question_screen.dart';
import 'package:family_quiz/features/millionaire/widgets/stage/millionaire_lozenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart' show loadTestFonts, settleImages;
import 'millionaire_golden_test.dart' show millionaireFrame, useViewport;

/// Renders the play screen at the sizes real phones report, with a pick made so
/// the host's confirm bubble is on screen. Not a regression test: the images are
/// looked at, not compared.
void main() {
  late MillionaireBank bank;

  setUpAll(() async {
    await loadTestFonts();
    bank = MillionaireBank.parse(
      File(kMillionaireBankAsset).readAsStringSync(),
    );
  });

  for (final (String tag, Size size) in <(String, Size)>[
    ('360x640', const Size(360, 640)),
    ('390x844', const Size(390, 844)),
    ('384x832', const Size(384, 832)),
    ('412x915', const Size(412, 915)),
    ('360x800', const Size(360, 800)),
  ]) {
    testWidgets('capture $tag, asking', (WidgetTester tester) async {
      await useViewport(tester, size);
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(11)),
        random: Random(11),
      )..setName('يوسف');
      await tester.pumpWidget(
        millionaireFrame(MillionaireQuestionScreen(game: game)),
      );
      await tester.pumpAndSettle();
      await settleImages(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/cap_${tag}_ask.png'),
      );
    });

    testWidgets('capture $tag, picked', (WidgetTester tester) async {
      await useViewport(tester, size);
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(11)),
        random: Random(11),
      )..setName('يوسف');
      await tester.pumpWidget(
        millionaireFrame(MillionaireQuestionScreen(game: game)),
      );
      await tester.pumpAndSettle();
      await settleImages(tester);
      await tester.tap(find.byType(LozengePlate).at(2));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/cap_${tag}_pick.png'),
      );
    });
    testWidgets('capture $tag, banked rung', (WidgetTester tester) async {
      await useViewport(tester, size);
      final MillionaireGame game = MillionaireGame(
        bank: bank,
        round: bank.deal(random: Random(11)),
        random: Random(11),
      )..setName('يوسف');
      for (int i = 1; i <= 5; i += 1) {
        game.pick(game.question!.correctIndex);
        game.lock();
        game.reveal();
        if (i < 5) {
          game.next();
        }
      }
      await tester.pumpWidget(
        millionaireFrame(MillionaireQuestionScreen(game: game)),
      );
      await tester.pumpAndSettle();
      await settleImages(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/cap_${tag}_banked.png'),
      );
    });
  }
}
