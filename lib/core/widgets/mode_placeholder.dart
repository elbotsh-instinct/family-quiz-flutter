import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:material_ui/material_ui.dart';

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
    // The body fills the band it is given: the pieces are spaced evenly across
    // it rather than gathered in the middle with a dead area above and below.
    // The even spacing replaces the hand-written gaps between them, so there is
    // one rule for the whole column. Below the band's height it scrolls.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - AppSpacing.xl * 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: accent.wash,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: accent.border),
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: accent.glow, blurRadius: 32, spreadRadius: 2),
                  ],
                ),
                child: Icon(icon, size: 42, color: accent.color),
              ),
              Text(
                description,
                textAlign: TextAlign.center,
                style: AppTypography.textTheme.bodyLarge,
              ),
              const OrnamentDivider(),
              const InfoPill(label: 'قيد البناء', icon: Icons.construction_rounded),
              Text(note, textAlign: TextAlign.center, style: AppTypography.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
