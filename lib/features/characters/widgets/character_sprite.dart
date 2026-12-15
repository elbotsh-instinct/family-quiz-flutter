import 'dart:ui' as ui;

import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/missing_atlas_tile.dart';
import 'package:material_ui/material_ui.dart';

/// One cell of one atlas, drawn bottom-anchored so a row of characters stands on
/// one floor line.
///
/// It never decodes: it reads [CharacterAtlasCache], which the screen fills when
/// it opens. If the atlas is not there yet it shows a quiet placeholder for a
/// frame rather than starting a decode inside paint.
class CharacterSprite extends StatelessWidget {
  const CharacterSprite({super.key, required this.id, required this.beat, required this.height});

  final CharacterId id;
  final CharacterBeat beat;

  /// Height of the drawn cell; width follows the cell's own ratio.
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!id.hasAtlas) {
      return MissingAtlasTile(id: id, height: height);
    }
    final CharacterAtlas? atlas = CharacterAtlasCache.instance.atlasOf(id);
    if (atlas == null) {
      return SizedBox(
        width: height * AtlasGeometry.nominalCellWidth / AtlasGeometry.nominalCellHeight,
        height: height,
      );
    }
    return SizedBox(
      width: height * atlas.geometry.cellAspect,
      height: height,
      child: CustomPaint(
        painter: _CellPainter(atlas: atlas, beat: beat),
      ),
    );
  }
}

class _CellPainter extends CustomPainter {
  const _CellPainter({required this.atlas, required this.beat});

  final CharacterAtlas atlas;
  final CharacterBeat beat;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect source = atlas.cellFor(beat);
    final Paint paint = Paint()..filterQuality = FilterQuality.medium;
    canvas.drawImageRect(atlas.image, source, Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(_CellPainter oldDelegate) =>
      oldDelegate.atlas != atlas || oldDelegate.beat != beat;
}

/// A row of characters sharing one baseline.
class CharacterRow extends StatelessWidget {
  const CharacterRow({
    super.key,
    required this.ids,
    this.beat = CharacterBeat.waiting,
    this.height = 160,
    this.spacing = AppSpacing.sm,
  });

  final List<CharacterId> ids;
  final CharacterBeat beat;
  final double height;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (int i = 0; i < ids.length; i++) ...<Widget>[
            if (i != 0) SizedBox(width: spacing),
            CharacterSprite(id: ids[i], beat: beat, height: height),
          ],
        ],
      ),
    );
  }
}

/// A decoded image for tests and tools that need to assert on pixels.
ui.Image? characterImageForTest(CharacterId id) => CharacterAtlasCache.instance.atlasOf(id)?.image;
