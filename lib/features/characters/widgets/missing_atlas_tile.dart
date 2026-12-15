import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:material_ui/material_ui.dart';

/// Loud, not blank: a character with no art says which one is missing.
class MissingAtlasTile extends StatelessWidget {
  const MissingAtlasTile({super.key, required this.id, required this.height});

  final CharacterId id;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'مفيش أطلس للشخصية ${id.label} (${id.wire})',
      child: Container(
        // Wide enough for the two words, even when the sprite box is narrow.
        constraints: const BoxConstraints(minWidth: 104),
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.person_off_rounded, color: AppColors.danger, size: 22),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'مفيش أطلس',
              style: AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.danger),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
            Text(
              id.label,
              style: AppTypography.textTheme.labelSmall?.copyWith(color: AppColors.danger),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
