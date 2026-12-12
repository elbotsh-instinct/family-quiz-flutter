import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../modes/game_mode.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'ornament.dart';

/// Stand-in body for a mode whose screens are not built yet.
///
/// It is deliberately plain: it exists so the skeleton runs, navigation is
/// testable, and each mode's owner replaces exactly one call site.
class ModePlaceholder extends StatelessWidget {
  const ModePlaceholder({
    super.key,
    required this.icon,
    required this.accent,
    required this.description,
    this.note = AppStrings.modePlaceholderNote,
  });

  final IconData icon;
  final ModeAccent accent;
  final String description;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: accent.wash,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: accent.border),
                boxShadow: <BoxShadow>[
                  BoxShadow(color: accent.glow, blurRadius: 32, spreadRadius: 2),
                ],
              ),
              child: Icon(icon, size: 38, color: accent.color),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTypography.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            const OrnamentDivider(),
            const SizedBox(height: AppSpacing.lg),
            const InfoPill(label: 'قيد البناء', icon: Icons.construction_rounded),
            const SizedBox(height: AppSpacing.md),
            Text(note, textAlign: TextAlign.center, style: AppTypography.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
