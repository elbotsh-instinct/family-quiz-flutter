import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/warm_background.dart';
import 'package:material_ui/material_ui.dart';

/// Shared chrome for every mode: warm background, safe area, a top bar with the
/// mode name and a back button, then the mode's own content.
///
/// Modes get a consistent frame for free and cannot accidentally lose the way
/// back home. A mode that is its own set and needs the whole screen says so on
/// itself ([GameMode.showsModeBar] false), and every route that hosts it passes
/// that through as [ModeHost.showBar].
class ModeHost extends StatelessWidget {
  const ModeHost({super.key, required this.mode, this.showBar = true});

  final GameMode mode;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: WarmBackground(
        accent: mode.accent,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (showBar) _ModeTopBar(mode: mode),
              Expanded(child: mode.build(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTopBar extends StatelessWidget {
  const _ModeTopBar({required this.mode});

  final GameMode mode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          // arrow_back is auto-mirrored by the icon's matchTextDirection, so in
          // RTL it points right — the correct direction for "back" in Arabic.
          _BackButton(onTap: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  mode.title,
                  style: AppTypography.textTheme.titleMedium?.copyWith(color: AppColors.cream),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  mode.subtitle,
                  style: AppTypography.textTheme.labelSmall,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppStrings.back,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.arrow_back_rounded, size: 20, color: AppColors.creamDim),
          ),
        ),
      ),
    );
  }
}
