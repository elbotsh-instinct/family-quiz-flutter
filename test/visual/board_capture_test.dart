import 'dart:io';

import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/features/characters/widgets/host_figure.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/screens/quiz_board_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/quiz_frame.dart';
import '../support/test_harness.dart';

void main() {
  late AppState state;
  late QuestionBank bank;

  setUpAll(() async {
    state = await prepareTestApp();
    bank = state.bank!;
  });

  testWidgets('board 412x915', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final QuizGame game = QuizGame(bank: bank, seed: 7)..startGame();
    await tester.pumpWidget(quizFrame(QuizBoardScreen(game: game, onToast: (_) {}), state: state));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settleImages(tester);
    stdout.writeln('HOST ${tester.getRect(find.byType(HostFigure))}');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/board_capture.png'));
  });
}
