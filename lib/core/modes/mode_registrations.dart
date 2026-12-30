import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/modes/mode_registry.dart';
import 'package:family_quiz/features/hangman/hangman_mode.dart';
import 'package:family_quiz/features/millionaire/millionaire_mode.dart';
import 'package:family_quiz/features/minigames/minigames_mode.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';

/// ---------------------------------------------------------------------------
/// THE ONLY SHARED FILE A NEW MODE EDITS.
///
/// Add one line here (and your own folder under `lib/features/<id>/`). Order is
/// display order on the home screen.
/// ---------------------------------------------------------------------------
const List<GameMode> kRegisteredModes = <GameMode>[
  QuizMode(),
  MillionaireMode(),
  MiniGamesMode(),
  HangmanMode(),
];

ModeRegistry buildModeRegistry() => ModeRegistry(kRegisteredModes);
