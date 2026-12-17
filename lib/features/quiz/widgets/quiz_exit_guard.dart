import 'dart:async';

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:family_quiz/features/quiz/quiz_strings.dart';
import 'package:material_ui/material_ui.dart';

/// A back gesture inside a round asks first.
///
/// The quiz keeps a round in one widget rather than in routes, so a back gesture
/// used to leave the mode and take the round with it: the board, the scores and
/// the questions already asked, gone, with nothing on screen having warned
/// about it. The host's back button and the system gesture both go through
/// `maybePop`, and a [PopScope] on the mode's route catches both.
class QuizExitGuard extends StatelessWidget {
  const QuizExitGuard({super.key, required this.guard, required this.child, this.game});

  /// False when there is nothing to lose, such as on the result screen.
  final bool guard;

  final Widget child;

  /// The round, when there is one to hold. The question clock stops while the
  /// leave dialog is up: the family is being asked a question and should not be
  /// paying seconds for it. Absent on the launch intro, where no round runs.
  final QuizGame? game;

  Future<void> _ask(BuildContext context) async {
    final NavigatorState navigator = Navigator.of(context);
    final QuizGame? game = this.game;
    final Future<bool?> asked = showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: Text(QuizStrings.leaveTitle, style: AppTypography.textTheme.titleLarge),
          content: Text(QuizStrings.leaveMsg, style: AppTypography.textTheme.bodyMedium),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(QuizStrings.leaveStay),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(QuizStrings.leaveConfirm),
            ),
          ],
        );
      },
    );
    final bool? leave = game == null ? await asked : await game.underCover<bool>(() => asked);
    if (leave == true && context.mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !guard,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop || !guard) {
          return;
        }
        unawaited(_ask(context));
      },
      child: child,
    );
  }
}
