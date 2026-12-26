import 'package:family_quiz/core/modes/game_mode.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/theme/typography.dart';
import 'package:family_quiz/core/widgets/game_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A mode on the home screen: one of three bands, each owning a third of it.
///
/// Phase 2B replaced the lit card with this, for one reason he stated: the
/// player should know which mode it is from its shape before reading its name.
/// A card is a rectangle with a word in it, and three of them are three
/// rectangles. A band carries its mode's own mark as a texture and its own
/// colour as the whole surface, so the quiz band, the millionaire band and the
/// mini-games band are three different places rather than three rows of a menu.
///
/// The mark is drawn, not an icon font: a three-by-two grid is a board of
/// questions, a ladder narrowing upward is a climb for money, a scatter of
/// three unlike pieces is a box of small games. At 24 px in one colour they are
/// still three different silhouettes.
class ModeBand extends StatelessWidget {
  const ModeBand({super.key, required this.mode, required this.onTap, this.onExplain});

  final GameMode mode;

  /// The band hands its own context to the caller: entering a mode is a camera
  /// move from the rectangle the player actually tapped, and only the band knows
  /// where that is.
  final void Function(BuildContext bandContext) onTap;

  /// «إيه ده؟» — answerable before the mode is entered, not after.
  final VoidCallback? onExplain;

  @override
  Widget build(BuildContext context) {
    final bool ready = mode.isReady;
    final Color accent = mode.accent.color;

    return Hero(
      tag: 'mode-card-${mode.id}',
      transitionOnUserGestures: true,
      child: Material(
        color: AppColors.transparent,
        child: InkWell(
          onTap: ready ? () => onTap(context) : null,
          borderRadius: BorderRadius.circular(AppRadius.r16),
          splashColor: accent.withValues(alpha: 0.18),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.r16),
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerEnd,
                end: AlignmentDirectional.centerStart,
                colors: <Color>[
                  Color.alphaBlend(
                    accent.withValues(alpha: ready ? 0.20 : 0.05),
                    AppColors.surface,
                  ),
                  AppColors.surfaceRaised,
                ],
              ),
              border: Border.all(color: ready ? accent.withValues(alpha: 0.45) : AppColors.hairline),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.r16),
              child: Stack(
                children: <Widget>[
                  // The texture: many small marks, not three big ones. Three
                  // big shapes read as blocks and competed with the name; a
                  // dense field at low alpha reads as the material the band is
                  // made of, and stays out of the way of the words.
                  PositionedDirectional(
                    end: 0,
                    top: 0,
                    bottom: 0,
                    width: 132,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: ready ? 0.13 : 0.05,
                        child: CustomPaint(painter: _TexturePainter(mark: _markOf(mode.id), color: accent)),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.s16,
                      AppSpacing.s16,
                      AppSpacing.s16,
                      AppSpacing.s16,
                    ),
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints band) {
                      // At 320 the widest mode name («مسابقات المليونير») does not
                      // fit one line at 22 beside the mark, and an ellipsis on a
                      // mode's own name defeats the point of the band. The ladder
                      // steps down instead, and the name is allowed a second line.
                      final double titleSize = band.maxWidth < 300 ? 18 : 22;
                      return Row(
                      children: <Widget>[
                        _ModeMark(id: mode.id, color: accent, size: 26),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                mode.title,
                                maxLines: 2,
                                style: AppTypography.textTheme.titleLarge?.copyWith(
                                  fontSize: titleSize,
                                  color: ready ? AppColors.cream : AppColors.creamDim,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                mode.subtitle,
                                // Two lines, and the words are chosen to fit in
                                // two: a description that needs an ellipsis is a
                                // sentence that is too long for a band, not a
                                // band that is too narrow.
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  height: 1.4,
                                  color: AppColors.creamMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (onExplain != null)
                          HitFloor(
                            onTap: onExplain,
                            semanticLabel: 'إيه ده؟',
                            child: const Icon(
                              Icons.info_outline_rounded,
                              size: 20,
                              color: AppColors.creamMuted,
                            ),
                          ),
                      ],
                    );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Mark { grid, ladder, scatter }

_Mark _markOf(String id) {
  switch (id) {
    case 'quiz':
      return _Mark.grid;
    case 'millionaire':
      return _Mark.ladder;
    default:
      return _Mark.scatter;
  }
}

class _ModeMark extends StatelessWidget {
  const _ModeMark({required this.id, required this.color, required this.size});

  final String id;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(mark: _markOf(id), color: color)),
    );
  }
}

/// One mark, at whatever size the caller gives it.
class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.mark, required this.color});

  final _Mark mark;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint fill = Paint()..color = color;
    switch (mark) {
      case _Mark.grid:
        final double gap = size.width * 0.1;
        final double w = (size.width - gap * 2) / 3;
        final double h = (size.height - gap) / 2;
        for (int c = 0; c < 3; c++) {
          for (int r = 0; r < 2; r++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(c * (w + gap), r * (h + gap), w, h),
                Radius.circular(w * 0.24),
              ),
              fill,
            );
          }
        }
      case _Mark.ladder:
        final double step = size.height / 5;
        for (int i = 0; i < 5; i++) {
          final double w = size.width * (0.42 + 0.145 * i);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH((size.width - w) / 2, size.height - step * (i + 1), w, step * 0.55),
              Radius.circular(size.width * 0.05),
            ),
            fill,
          );
        }
      case _Mark.scatter:
        final double u = size.width / 3;
        canvas.drawCircle(Offset(u * 0.55, size.height * 0.36), u * 0.32, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(u * 1.48, size.height * 0.54, u * 0.7, u * 0.7),
            Radius.circular(u * 0.16),
          ),
          fill,
        );
        final Path triangle = Path()
          ..moveTo(u * 2.7, size.height * 0.22)
          ..lineTo(u * 2.34, size.height * 0.84)
          ..lineTo(u * 2.98, size.height * 0.84)
          ..close();
        canvas.drawPath(triangle, fill);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.mark != mark || old.color != color;
}

/// The band's material: the mark repeated small and dense, so the edge of the
/// band reads as texture rather than as a few large shapes.
class _TexturePainter extends CustomPainter {
  const _TexturePainter({required this.mark, required this.color});

  final _Mark mark;
  final Color color;

  static const double _cell = 26;
  static const double _mark = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final _MarkPainter one = _MarkPainter(mark: mark, color: color);
    for (double y = 6; y < size.height; y += _cell) {
      for (double x = 4; x < size.width; x += _cell) {
        canvas.save();
        canvas.translate(x, y);
        one.paint(canvas, const Size(_mark, _mark));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_TexturePainter old) => old.mark != mark || old.color != color;
}
