import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/features/minigames/minigames_root.dart';
import 'package:family_quiz/features/minigames/minigames_strings.dart';
import 'package:material_ui/material_ui.dart';

/// مجموعة الألعاب السريعة بين الفريقين.
///
/// OWNER: agent 3. Everything this mode draws lives in this folder; the menu is
/// `minigames_root.dart`, the catalogue of games is `mini_game.dart`, and each
/// game gets a folder of its own.
class MiniGamesMode extends GameMode {
  const MiniGamesMode();

  @override
  String get id => 'minigames';

  @override
  String get title => MinigamesStrings.modeTitle;

  @override
  String get subtitle => MinigamesStrings.modeSubtitle;

  @override
  String get description => MinigamesStrings.modeDescription;

  @override
  IconData get icon => Icons.sports_esports_rounded;

  @override
  ModeAccent get accent => ModeAccent.teal;

  @override
  Widget build(BuildContext context) {
    return const MiniGamesRoot();
  }
}
