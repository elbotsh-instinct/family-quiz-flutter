import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/mode_explain_page.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:family_quiz/features/home/widgets/mode_emblem.dart';
import 'package:material_ui/material_ui.dart';

/// A mode on the home screen: a lit card on the table.
class ModeCard extends StatelessWidget {
  const ModeCard({super.key, required this.mode, required this.onTap});

  final GameMode mode;

  /// The card hands its own context to the caller: a mode that enters on a
  /// camera move needs the rectangle the player actually tapped, and only the
  /// card knows it. A card that passed no context would leave the caller
  /// guessing at the layout it does not own.
  final void Function(BuildContext cardContext) onTap;

  @override
  Widget build(BuildContext context) {
    final bool ready = mode.isReady;
    final bool shadows = AppScope.qualityOf(context).useShadows;
    // The card itself is the hero: the same surface flies to the setup screen
    // and becomes its header, so entering a mode is a move, not a cut.
    return Hero(
      tag: 'mode-card-${mode.id}',
      transitionOnUserGestures: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[
              Color.lerp(AppColors.surfaceRaised, mode.accent.color, ready ? .29 : .04)!,
              AppColors.surfaceRaised,
              AppColors.inkSoft,
            ],
            stops: const <double>[0, .54, 1],
          ),
          border: Border.all(color: ready ? mode.accent.border : AppColors.hairline),
          boxShadow: shadows ? AppShadows.card : const <BoxShadow>[],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: ready ? () => onTap(context) : null,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            splashColor: mode.accent.wash,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  // Brass for every mode, not each mode's own accent: three
                  // cards with three coloured icons is the rainbow the board was
                  // pulled apart for, and here the colour said nothing - the
                  // icon shape and the words already tell the three apart. A
                  // mode keeps its accent inside its own screens.
                  if (ready && ModeEmblem.supports(mode.id))
                    ModeEmblem(id: mode.id, accent: mode.accent.color)
                  else
                    Icon(mode.icon, size: 42, color: AppColors.creamMuted),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            mode.title,
                            style: AppTypography.textTheme.titleLarge?.copyWith(
                              color: ready ? AppColors.cream : AppColors.creamDim,
                            ),
                            // Two lines: at 320 the widest title («مسابقات
                            // المليونير») does not fit one line beside the icon
                            // and the chevron, and it was reading «مسابقات الملي…».
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Flexible: this card is also a hero, and while it flies
                        // between the home screen and a mode's header it is laid
                        // out at the flight's own rect - shorter than the card.
                        // Without this the column overflowed by 3.7 px mid-flight.
                        Flexible(
                          child: Text(
                            mode.subtitle,
                            style: AppTypography.textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  // A mode that has an explanation carries the way to hear it on
                  // its own card: «what is this?» has to be answerable before the
                  // mode is entered, not after. It takes the chevron's place and
                  // the chevron's width, and it is an icon rather than a labelled
                  // button on purpose: at 320 the widest title needs the whole row,
                  // and a «شوف الشرح» beside it is what made it read «مسابقات الملي…».
                  // The tooltip carries the words for anyone who hesitates.
                  if (ready && mode.explainerClip != null)
                    IconButton(
                      onPressed: () => showModeExplain(
                        context,
                        clipId: mode.explainerClip!,
                        title: mode.title,
                        script: mode.explainerScript ?? '',
                        accent: mode.accent.color,
                        // The mode brings its own picture if it has one; the
                        // page's modest version is the fallback, not the plan.
                        stage: mode.explainerStage,
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      iconSize: 22,
                      color: AppColors.brassSoft,
                      tooltip: AppStrings.explainReplay,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    )
                  else if (ready)
                    const Icon(Icons.chevron_left_rounded, size: 22, color: AppColors.creamMuted)
                  else
                    const InfoPill(label: AppStrings.comingSoon, dense: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
