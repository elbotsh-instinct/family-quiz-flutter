import 'package:material_ui/material_ui.dart';

import '../../core/modes/game_mode.dart';
import '../../core/widgets/mode_placeholder.dart';

/// مجموعة الألعاب السريعة بين الفريقين.
///
/// OWNER: agent 3. Replace the body of [build] with the real screens in this
/// folder. Do not edit anything outside `lib/features/minigames/`.
class MiniGamesMode extends GameMode {
  const MiniGamesMode();

  @override
  String get id => 'minigames';

  @override
  String get title => 'مينيجيمز';

  @override
  String get subtitle => 'ألعاب سريعة بين الفريقين';

  @override
  String get description => 'خمس ألعاب صغيرة، كل واحدة في شاشة واحدة.';

  @override
  IconData get icon => Icons.sports_esports_rounded;

  @override
  ModeAccent get accent => ModeAccent.teal;

  @override
  Widget build(BuildContext context) {
    return const ModePlaceholder(
      icon: Icons.sports_esports_rounded,
      accent: ModeAccent.teal,
      description: 'هنا هتتبني الألعاب السريعة: كل لعبة في شاشة، بنتيجة وفايز.',
    );
  }
}
