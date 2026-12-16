import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/minigames/intro/intro_beats.dart';
import 'package:family_quiz/features/minigames/intro/mini_identity.dart';
import 'package:family_quiz/features/minigames/intro/mini_intro.dart';
import 'package:material_ui/material_ui.dart';

/// The explainer, opened from outside the game.
///
/// The mini-games list has to answer «what is this game?» before somebody
/// commits to entering it, so the explanation the ready screen replays is also
/// reachable from the game's own card. One clip, one set of beats, one place
/// that plays them: this page. It is a route rather than state inside the menu
/// because the explanation takes the whole screen while it runs, and the menu
/// underneath must not move while it does.
Future<void> showMiniExplain(BuildContext context, String gameId) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (BuildContext context) => MiniExplainPage(gameId: gameId),
    ),
  );
}

/// The same explanation the game plays, with the recording.
class MiniExplainPage extends StatelessWidget {
  const MiniExplainPage({super.key, required this.gameId});

  /// The mini-game id, which is the id the menu, the beats and the clip are all
  /// keyed by.
  final String gameId;

  @override
  Widget build(BuildContext context) {
    final MiniIdentity identity = kMiniIdentities[gameId] ?? kMiniIdentities['road']!;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: MiniIntro(
        identity: identity,
        beats: introBeatsFor(gameId),
        narrate: true,
        onDone: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
