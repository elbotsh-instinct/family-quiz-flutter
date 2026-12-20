import 'package:family_quiz/core/l10n/app_strings.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The way out of a sheet, a panel or a screen: close, back and dismiss.
///
/// One control, so the same job is the same size everywhere. It was not: the
/// round-review sheet used Flutter's stock [CloseButton], whose size comes from
/// Material's defaults rather than from this app's tokens, and it measured
/// 38x36 on the winner card while the reveal's close was 44x44. A control under
/// the floor is worst where it matters most - it is the one a player reaches for
/// when they want out.
///
/// [DismissVariant.chrome] keeps the bordered tile the mode host draws its back
/// arrow in. Same size, same icon, same tap floor; only the surface behind it
/// differs, because that tile sits on the mode's own chrome rather than in a
/// sheet.
enum DismissVariant { plain, chrome }

class DismissControl extends StatelessWidget {
  const DismissControl({
    super.key,
    required this.onTap,
    this.tooltip,
    this.icon = Icons.close_rounded,
    this.variant = DismissVariant.plain,
  });

  final VoidCallback onTap;
  final String? tooltip;
  final IconData icon;
  final DismissVariant variant;

  /// The floor. Every dismiss control is at least this, in both directions.
  static const double minimum = 44;

  /// The icon, one size, so two closes do not read as two different controls.
  static const double iconSize = 20;

  @override
  Widget build(BuildContext context) {
    final Widget button = IconButton(
      onPressed: onTap,
      iconSize: iconSize,
      // 44, not the 40 a compact IconButton gives: the audit measured 34x32 of
      // ink on the question screen's close, and a thumb on a phone held by a
      // child has to find this one.
      constraints: const BoxConstraints(minWidth: minimum, minHeight: minimum),
      padding: EdgeInsets.zero,
      // The tooltip is also the screen-reader label, so the control is named
      // once: an outer Semantics label beside it made two «رجوع» nodes on the
      // same screen and a test that tapped by label found both.
      tooltip: tooltip ?? AppStrings.back,
      icon: Icon(icon, color: AppColors.creamMuted),
    );
    return variant == DismissVariant.chrome
        ? Material(
            color: AppColors.surface.withValues(alpha: 0.7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: const BorderSide(color: AppColors.hairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(width: minimum, height: minimum, child: button),
          )
        : button;
  }
}
