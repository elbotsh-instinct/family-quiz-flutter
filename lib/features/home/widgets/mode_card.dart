import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/modes/game_mode.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/widgets/ornament.dart';

/// A mode on the home screen: a lit card on the table.
class ModeCard extends StatelessWidget {
  const ModeCard({super.key, required this.mode, required this.onTap});

  final GameMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool ready = mode.isReady;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        gradient: AppGradients.cardSheen,
        border: Border.all(color: ready ? AppColors.hairlineStrong : AppColors.hairline),
        boxShadow: AppShadows.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: ready ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          splashColor: mode.accent.wash,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: mode.accent.wash,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: mode.accent.border),
                  ),
                  child: Icon(
                    mode.icon,
                    size: 26,
                    color: ready ? mode.accent.color : AppColors.creamMuted,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        mode.title,
                        style: AppTypography.textTheme.titleLarge?.copyWith(
                          color: ready ? AppColors.cream : AppColors.creamDim,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        mode.subtitle,
                        style: AppTypography.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                if (ready)
                  Icon(Icons.chevron_left_rounded, size: 22, color: AppColors.creamMuted)
                else
                  const InfoPill(label: AppStrings.comingSoon, dense: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
