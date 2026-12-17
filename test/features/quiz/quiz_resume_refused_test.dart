import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:family_quiz/features/quiz/widgets/quiz_launch_sound.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/test_harness.dart';
import 'pinned_bank.dart';
import 'quiz_frame.dart';

/// A saved night the bank cannot open must be refused out loud.
///
/// Refusing it quietly is the same defect as dropping it: the family put a
/// night down, the app comes back with a fresh board and says nothing. This
/// pumps the mode with a snapshot whose categories do not exist in the bank and
/// asks for the words on screen.
void main() {
  late AppState state;

  setUpAll(() async {
    launchSound = const SilentLaunchSound();
    await loadTestFonts();
    await loadTestImages();
    state = await AppBootstrap.run(source: StringBankSource(pinnedBankJson(), label: 'pinned'));
  });

  testWidgets('a night this build cannot open says so, and offers a new one', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));

    final QuizSnapshot? gone = QuizSnapshot.decode(<String, Object?>{
      'v': 1,
      'bank': 'v-gone',
      'rows': 3,
      'turn': 0,
      'categories': <String>['مش موجودة'],
      'teams': <Map<String, Object?>>[
        <String, Object?>{
          'name': 'الأبطال',
          'players': <String>['يوسف'],
          'score': 40,
          'choicesLeft': 1,
          'hintLeft': 1,
          'changeLeft': 1,
        },
        <String, Object?>{
          'name': 'النصر',
          'players': <String>['سارة'],
          'score': 20,
          'choicesLeft': 2,
          'hintLeft': 1,
          'changeLeft': 1,
        },
      ],
      'used': <List<List<bool>>>[
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
      ],
      'log': <Object?>[],
    });
    expect(gone, isNotNull, reason: 'the fixture has to decode, or this proves nothing');

    await tester.pumpWidget(quizFrame(QuizRoot(resume: gone), state: state));
    await tester.pump();

    expect(
      find.text(QuizStrings.resumeGoneToast),
      findsOneWidget,
      reason: 'the night was refused and the screen said nothing about it',
    );
  });

  testWidgets('a night this build can open says nothing about it', (
    WidgetTester tester,
  ) async {
    await useViewport(tester, const Size(412, 915));

    // The control: the same screen with a night that DOES open must not carry
    // the line. Without it, the test above would pass on a screen that always
    // shows the words.
    final List<String> names = <String>[
      for (final BankCategory c in state.bank!.categories.take(2)) c.name,
    ];
    final QuizSnapshot? live = QuizSnapshot.decode(<String, Object?>{
      'v': 1,
      'bank': state.bank!.version,
      'rows': 3,
      'turn': 0,
      'categories': names,
      'teams': <Map<String, Object?>>[
        <String, Object?>{
          'name': 'الأبطال',
          'players': <String>['يوسف'],
          'score': 40,
          'choicesLeft': 1,
          'hintLeft': 1,
          'changeLeft': 1,
        },
        <String, Object?>{
          'name': 'النصر',
          'players': <String>['سارة'],
          'score': 20,
          'choicesLeft': 2,
          'hintLeft': 1,
          'changeLeft': 1,
        },
      ],
      'used': <List<List<bool>>>[
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
        <List<bool>>[
          <bool>[false, false, false],
          <bool>[false, false, false],
        ],
      ],
      'log': <Object?>[],
    });
    expect(live, isNotNull);
    expect(QuizGame.canRestore(state.bank!, live!), isTrue, reason: 'the control night has to open');

    await tester.pumpWidget(quizFrame(QuizRoot(resume: live), state: state));
    await tester.pump();

    expect(find.text(QuizStrings.resumeGoneToast), findsNothing);
  });
}
