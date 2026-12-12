import 'package:material_ui/material_ui.dart';

import '../../core/modes/game_mode.dart';
import '../../core/widgets/mode_placeholder.dart';

/// طور منفصل: من سيربح المليون، بسلم جوائز ووسائل مساعدة خاصة.
///
/// OWNER: agent 2. Replace the body of [build] with the real screens in this
/// folder. Do not edit anything outside `lib/features/millionaire/`.
class MillionaireMode extends GameMode {
  const MillionaireMode();

  @override
  String get id => 'millionaire';

  @override
  String get title => 'المليونير';

  @override
  String get subtitle => 'من سيربح المليون';

  @override
  String get description => 'طور منفصل بسلم جوائز ووسائل مساعدة خاصة بيه.';

  @override
  IconData get icon => Icons.emoji_events_rounded;

  @override
  ModeAccent get accent => ModeAccent.sapphire;

  @override
  Widget build(BuildContext context) {
    return const ModePlaceholder(
      icon: Icons.emoji_events_rounded,
      accent: ModeAccent.sapphire,
      description:
          'هنا هتتبني شاشة المليونير: السؤال، الاختيارات الأربعة، سلم الجوائز، '
          'والوسائل.',
    );
  }
}
