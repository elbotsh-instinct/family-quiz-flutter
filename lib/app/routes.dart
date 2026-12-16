import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/widgets/mode_host.dart';
import 'package:family_quiz/features/characters/character_lab_mode.dart';
import 'package:family_quiz/features/characters/character_pick_mode.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:family_quiz/features/quiz/quiz_mode.dart';
import 'package:family_quiz/features/quiz/quiz_resume.dart';
import 'package:material_ui/material_ui.dart';

/// Navigation between the home screen and a mode.
///
/// Modes never push the home↔mode route themselves; they call [openMode].
/// System back (Android gesture / button) pops to home for free because the mode
/// lives on a normal route.
abstract final class AppRoutes {
  static Route<void> modeRoute(GameMode mode) {
    return MaterialPageRoute<void>(
      settings: RouteSettings(name: '/mode/${mode.id}'),
      builder: (BuildContext context) => ModeHost(mode: mode, showBar: mode.showsModeBar),
    );
  }

  /// Which seat the family's own picker writes. One family, one seat, for now.
  static const int familySeat = 0;

  /// The player-facing character picker: who you are, and the name the host
  /// calls you. Reached on first launch and from the home screen's «أنت».
  static Future<void> openCharacterPicker(
    BuildContext context, {
    required SeatStore store,
    int seat = familySeat,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: '/character/$seat'),
        builder: (BuildContext context) => ModeHost(
          mode: CharacterPickMode(seat: seat, store: store),
        ),
      ),
    );
  }

  /// The character lab, reachable from the home screen in debug builds only.
  static Future<void> openCharacterLab(BuildContext context, {SeatStore? store}) {
    return openMode(context, CharacterLabMode(store: store));
  }

  /// The quiz, opened on a saved night when there is one. Kept here so the
  /// home screen never has to know how a mode is constructed.
  static Future<void> openQuiz(BuildContext context, {QuizSnapshot? resume}) {
    return openMode(context, QuizMode(resume: resume));
  }

  static Future<void> openMode(BuildContext context, GameMode mode) {
    if (!mode.isReady) {
      return Future<void>.value();
    }
    // A mode may bring its own entrance; the default push is the fallback, so a
    // mode that does not override route() opens exactly as it always did.
    final Route<void>? entrance = mode.route(context);
    return Navigator.of(context).push<void>(entrance ?? modeRoute(mode));
  }
}
