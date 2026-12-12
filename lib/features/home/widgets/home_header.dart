import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/widgets/ornament.dart';

/// Top of the home screen: who we are, what this is, and the version chip.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.versionLabel});

  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const _BrandDot(),
            const SizedBox(width: AppSpacing.sm),
            Text(AppStrings.appSubtitle, style: AppTypography.overline),
            const Spacer(),
            InfoPill(label: versionLabel, dense: true),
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
          BoxShadow(color: Color(0x66D3A85B), blurRadius: 10, spreadRadius: 1),
        ],
      ),
    );
  }
}
