import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/ornament.dart';
import 'package:material_ui/material_ui.dart';

/// Top of the home screen: who we are, what this is, and the version chip.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.versionLabel, this.onSettings});

  /// The version lives in the settings sheet now; it is kept here so the
  /// header and the sheet cannot disagree about it.
  final String versionLabel;

  /// Opens the settings sheet. Null draws no button, which is what tests
  /// that only want the header do.
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const _BrandDot(),
            const SizedBox(width: AppSpacing.sm),
            const Text(AppStrings.appSubtitle, style: AppTypography.overline),
            const Spacer(),
            // The version, the update check and the bank count moved into
            // this sheet: they are for whoever maintains the app, and they
            // were sitting in the middle of the family's table.
            if (onSettings != null) _SettingsButton(onTap: onSettings!),
            if (onSettings == null) InfoPill(label: versionLabel, dense: true),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(AppStrings.appTitle, style: AppTypography.display(size: 36)),
        const SizedBox(height: AppSpacing.sm),
        Text(
          AppStrings.homeTagline,
          style: AppTypography.textTheme.bodyMedium?.copyWith(color: AppColors.creamMuted),
        ),
        const SizedBox(height: AppSpacing.lg),
        const OrnamentDivider(),
      ],
    );
  }
}

class _BrandDot extends StatelessWidget {
  const _BrandDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: const BoxDecoration(
        color: AppColors.brass,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppColors.brassGlow, blurRadius: 10, spreadRadius: 1),
        ],
      ),
    );
  }
}

/// The one control the home screen keeps for the app itself: a gear, 44 px,
/// which opens the sheet holding the version, the update check and the bank
/// count. The player's screen is the three modes and the night they are
/// continuing; everything about the build lives one tap away.
class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppStrings.settings,
      child: Material(
        color: AppColors.surface.withValues(alpha: 0.7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // 48, not 44: the floor every control on this screen now shares.
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.settings_rounded, size: 20, color: AppColors.creamDim),
          ),
        ),
      ),
    );
  }
}
