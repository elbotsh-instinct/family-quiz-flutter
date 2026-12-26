import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/l10n/numbers.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/widgets/dismiss_control.dart';
import 'package:family_quiz/features/quiz/quiz_game.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showScoreDetails(BuildContext context, QuizGame game) {
  final List<QuizLogEntry> log = game.log;
  final int gap = (game.team(0).score - game.team(1).score).abs();
  final String leader = game.team(game.team(0).score > game.team(1).score ? 0 : 1).name;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    gap == 0
                        ? 'الفريقين متعادلين'
                        : '$leader متقدّم بفارق ${arabicDigits('$gap')} نقطة',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                DismissControl(
                  tooltip: AppStrings.back,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            for (int index = 0; index < 2; index++)
              _TeamDetails(
                team: game.team(index),
                index: index,
                log: log,
                left: game.remainingFor(index),
              ),
            if (log.isNotEmpty) ...<Widget>[
              const Divider(),
              const Text('آخر الأدوار', style: TextStyle(color: AppColors.brass)),
              for (final QuizLogEntry entry in log.reversed.take(5))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    '${entry.category}  ·  ${game.team(entry.stealTeam ?? entry.team).name}',
                  ),
                  subtitle: Text(
                    entry.stealTeam != null
                        ? 'خطف'
                        : entry.correct
                        ? 'صح'
                        : 'غلط',
                  ),
                  trailing: Text(arabicDigits('+${entry.points + entry.stealPoints}')),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _TeamDetails extends StatelessWidget {
  const _TeamDetails({
    required this.team,
    required this.index,
    required this.log,
    required this.left,
  });
  final QuizTeam team;
  final int index;
  final List<QuizLogEntry> log;
  final int left;

  @override
  Widget build(BuildContext context) {
    final List<QuizLogEntry> plays = log.where((QuizLogEntry e) => e.team == index).toList();
    final int right = plays.where((QuizLogEntry e) => e.correct).length;
    final int steals = log.where((QuizLogEntry e) => e.stealTeam == index).length;
    final Color color = index == 0 ? AppColors.clay : AppColors.sapphire;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '${team.name}  ·  ${arabicDigits('${team.score}')} نقطة',
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: plays.isEmpty ? 0 : right / plays.length,
            color: color,
            backgroundColor: AppColors.hairline,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(arabicDigits('صح $right من ${plays.length}   ·   خطف $steals   ·   باقي $left')),
          Text(
            arabicDigits(
              'اختيارات ${team.choicesLeft}   ·   تلميح ${team.hintLeft}   ·   تغيير ${team.changeLeft}',
            ),
            style: const TextStyle(color: AppColors.creamMuted),
          ),
        ],
      ),
    );
  }
}
