import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'pinned_bank.dart';
import 'quiz_frame.dart';

void main() {
  late AppState state;
  late QuizGame game;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
  });

  setUp(() {
    game = QuizGame(bank: state.bank!, seed: 7);
  });

  test('a moved player keeps the name that was typed', () {
    game.setPlayer(0, 0, 'يوسف');
    expect(game.team(0).players.first, 'يوسف');

    expect(game.movePlayer(0, 0), isFalse, reason: 'the only player in a team cannot leave it');

    game.addPlayer(0);
    game.setPlayer(0, 1, 'مريم');
    expect(game.movePlayer(0, 1), isTrue);

    expect(game.team(1).players, contains('مريم'));
    expect(game.team(0).players, isNot(contains('مريم')));
    expect(game.team(1).players.last, 'مريم', reason: 'the name travels with the player');
  });

  test('a move is refused when the other team is full', () {
    game.setPlayer(0, 0, 'أ');
    game.addPlayer(0);
    game.setPlayer(0, 1, 'ب');
    // Fill team two to the limit.
    for (int i = 0; i < QuizGame.maxPlayersPerTeam; i++) {
      game.addPlayer(1);
    }
    expect(game.team(1).players.length, QuizGame.maxPlayersPerTeam);
    expect(game.movePlayer(0, 1), isFalse);
    expect(game.team(0).players[1], 'ب', reason: 'a refused move changes nothing');
  });

  test('a game starts with no names at all, and says no name rather than a position', () {
    expect(game.setupBlocker, isNull);
    expect(game.team(0).players, <String>['']);
    game.startGame();
    expect(game.phase, QuizPhase.board);
    expect(game.currentPlayer(0), '');
    expect(game.team(0).name, 'الفريق الأول');
  });

  testWidgets('the setup screen starts with unnamed players', (WidgetTester tester) async {
    await useViewport(tester, const Size(412, 915));
    await tester.pumpWidget(quizFrame(const QuizRoot(), state: state));
    await tester.pumpAndSettle();

    final Finder start = find.widgetWithText(GameButton, 'يلا نبدأ، ٧ تصنيفات');
    expect(start, findsOneWidget, reason: 'the start button is there with no names typed');
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.byType(QuizRoot), findsOneWidget);
  }, tags: 'golden');
}
