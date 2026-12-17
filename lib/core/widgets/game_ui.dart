/// The shared controls, and the floor under them.
///
/// Phase 2A measured what a finger has to hit and found the same answer on four
/// screens: the control is as big as its label, so it shrinks when the text is
/// small. Character pick had eleven targets at 39 px tall and none under 44 at
/// 130 % text, because 15 px of label at height 1.4 plus 9 px of padding is 39,
/// and nothing in the chain declared a minimum.
///
/// So the minimum is not a fix applied screen by screen. It lives in the
/// component, and a control built from here cannot be too small.
library;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';



/// The smallest comfortable target, in logical pixels.
///
/// 44 is the smaller of the two platforms' own numbers and 48 is the larger.
/// The floor is 48: a family plays this on a tablet propped on a table, at arm's
/// length, with one hand holding tea.
const double kMinTapTarget = 48;

/// A tappable that is never smaller than [minSize], whatever is inside it.
///
/// The tap belongs to this widget, not to the child: an `IconButton` wrapped in
/// a bigger box still has a 40 px hit area, which is exactly the bug 2A found.
/// Here the ink fills the floor and the child is centred inside it.
class HitFloor extends StatelessWidget {
  const HitFloor({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.minSize = kMinTapTarget,
    this.borderRadius,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double minSize;
  final BorderRadius? borderRadius;

  /// Spoken by a screen reader in place of the child's own words, for an icon
  /// whose meaning is a picture.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = borderRadius ?? BorderRadius.circular(AppRadius.r12);
    Widget body = Center(widthFactor: 1, heightFactor: 1, child: child);
    if (semanticLabel != null) {
      body = Semantics(label: semanticLabel, button: onTap != null, child: body);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          splashColor: AppColors.brassWash,
          child: body,
        ),
      ),
    );
  }
}

/// What a button is for. Three, because the app has three: the thing you came to
/// do, the thing you might do, and a way out.
enum GameButtonKind { primary, secondary, ghost }

/// What a button is doing. The seven states 2.6 asks for, with pressed and
/// focused held by the widget itself because they are gestures, not facts the
/// caller knows.
enum GameButtonStatus { idle, loading, success, error }

/// The game's button.
///
/// One widget for every action on every screen: same height, same corner, same
/// press response, same disabled look. The three kinds differ in weight, not in
/// shape, so a row of them reads as one family.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = GameButtonKind.primary,
    this.icon,
    this.status = GameButtonStatus.idle,
    this.selected = false,
    this.expand = false,
    this.minHeight = kMinTapTarget,
  });

  final String label;

  /// Null disables the button. A disabled button is the same shape, dimmed, so
  /// the layout does not move when an action becomes available.
  final VoidCallback? onPressed;

  final GameButtonKind kind;
  final IconData? icon;
  final GameButtonStatus status;

  /// Selected is not pressed: a chosen option stays chosen.
  final bool selected;

  /// True fills the width its parent gives it.
  final bool expand;

  final double minHeight;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null && widget.status != GameButtonStatus.loading;

  Color get _background {
    if (!_enabled) {
      return AppColors.surfaceHigh;
    }
    if (widget.status == GameButtonStatus.success) {
      return AppColors.success;
    }
    if (widget.status == GameButtonStatus.error) {
      return AppColors.danger;
    }
    switch (widget.kind) {
      case GameButtonKind.primary:
        return AppColors.brass;
      case GameButtonKind.secondary:
        return AppColors.surfaceRaised;
      case GameButtonKind.ghost:
        return AppColors.transparent;
    }
  }

  Color get _foreground {
    if (!_enabled) {
      return AppColors.creamMuted;
    }
    if (widget.status == GameButtonStatus.success || widget.status == GameButtonStatus.error) {
      return AppColors.cream;
    }
    return widget.kind == GameButtonKind.primary ? AppColors.onBrass : AppColors.cream;
  }

  @override
  Widget build(BuildContext context) {
    final bool outlined = widget.kind == GameButtonKind.secondary || widget.selected;
    final BorderRadius radius = BorderRadius.circular(AppRadius.r12);

    final Widget content = widget.status == GameButtonStatus.loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: _foreground),
          )
        : Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null) ...<Widget>[
                Icon(widget.icon, size: 20, color: _foreground),
                const SizedBox(width: AppSpacing.s8),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.textTheme.labelLarge?.copyWith(
                    color: _foreground,
                    fontSize: AppType.button,
                    height: AppType.heightOf(AppType.button),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );

    return FocusableActionDetector(
      onShowFocusHighlight: (bool value) => setState(() => _focused = value),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: AppMotion.instant,
        curve: AppMotion.standard,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          constraints: BoxConstraints(minHeight: widget.minHeight, minWidth: widget.minHeight),
          width: widget.expand ? double.infinity : null,
          decoration: BoxDecoration(
            color: _background,
            borderRadius: radius,
            border: Border.all(
              color: _focused
                  ? AppColors.brassSoft
                  : outlined
                  ? (widget.selected ? AppColors.brass : AppColors.hairlineStrong)
                  : AppColors.transparent,
              width: _focused ? 2 : 1,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _enabled ? widget.onPressed : null,
              onHighlightChanged: (bool value) => setState(() => _pressed = value),
              borderRadius: radius,
              splashColor: AppColors.brassWash,
              // The floor is on the ink itself, not only on the box around it:
              // a button measured 40x46 because the InkWell sized to its padded
              // child inside a 48 box, and the tap went with the child.
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.minHeight, minWidth: widget.minHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s20,
                    vertical: AppSpacing.s8,
                  ),
                  child: Center(widthFactor: widget.expand ? 1 : 0, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A heading over a block of a screen, with the count or the action that belongs
/// to that block on the other side.
///
/// The audit found the same heading drawn at 19 on one screen, 16.5 on the next
/// and as a raw `overline` at 12 on the home screen. This is the one place that
/// decides.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: AppTypography.textTheme.titleLarge?.copyWith(
                    fontSize: AppType.sectionHeader,
                    height: AppType.heightOf(AppType.sectionHeader),
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    subtitle!,
                    style: AppTypography.textTheme.bodySmall?.copyWith(
                      fontSize: AppType.caption,
                      height: AppType.heightOf(AppType.caption),
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
