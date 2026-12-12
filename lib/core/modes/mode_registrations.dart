import '../../features/millionaire/millionaire_mode.dart';
import '../../features/minigames/minigames_mode.dart';
import '../../features/quiz/quiz_mode.dart';
import 'game_mode.dart';
import 'mode_registry.dart';

/// ---------------------------------------------------------------------------
/// THE ONLY SHARED FILE A NEW MODE EDITS.
///
/// Add one line here (and your own folder under `lib/features/<id>/`). Order is
/// display order on the home screen.
/// ---------------------------------------------------------------------------
const List<GameMode> kRegisteredModes = <GameMode>[QuizMode(), MillionaireMode(), MiniGamesMode()];

ModeRegistry buildModeRegistry() => ModeRegistry(kRegisteredModes);
