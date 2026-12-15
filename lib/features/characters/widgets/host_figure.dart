import 'dart:async';

import 'package:family_quiz/features/characters/character_atlas.dart';
import 'package:family_quiz/features/characters/character_beat.dart';
import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/widgets/character_sprite.dart';
import 'package:family_quiz/features/characters/widgets/missing_atlas_tile.dart';
import 'package:material_ui/material_ui.dart';

/// The host on a screen: one cell of `assets/characters/host.webp`.
///
/// The atlas is 1152x1536 - six 384x768 cells in a 3x2 grid, row-major - and
/// every cell shares one ground line (measured on the delivered file: ink from
/// y 17 to y 754 in all six, so the feet sit 14 px above the cell's bottom). A
/// figure drawn at [height] therefore stands on the bottom edge of its box the
/// same way on every screen.
///
/// The pose is read through `cellOf` in character_beat.dart, never hard-coded
/// here: that map is the one place that says which cell is which, and it was
/// checked cell by cell against the art.
///
/// The figure keeps the cell's 1:2 ratio, so [height] is the only number a
/// screen chooses and the width follows. Nothing squashes.
///
/// It loads itself: the first frame of a screen that shows the host would
/// otherwise be an empty box that never repaints, because a sprite only reads
/// the cache and nothing rebuilds it. One decode per app run, shared by every
/// screen through [CharacterAtlasCache].
class HostFigure extends StatefulWidget {
  const HostFigure({super.key, required this.beat, required this.height, this.opacity = 1});

  /// What the host is doing. The six beats are the atlas's six cells.
  final CharacterBeat beat;

  /// Height of the drawn cell; the width follows the cell's 1:2 ratio.
  final double height;

  /// Dimmed while the set is pushed back (a lock, a silence).
  final double opacity;

  /// The box a host of [height] occupies, for a screen laying out around him.
  static Size boxOf(double height) =>
      Size(height * AtlasGeometry.nominalCellWidth / AtlasGeometry.nominalCellHeight, height);

  @override
  State<HostFigure> createState() => _HostFigureState();
}

class _HostFigureState extends State<HostFigure> {
  late bool _ready = CharacterAtlasCache.instance.atlasOf(CharacterId.host) != null;

  /// The atlas could not be decoded. Without this the box stayed empty for ever:
  /// the figure loads itself, the load failed, and nothing on screen said so.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    try {
      await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
      if (mounted) {
        setState(() => _ready = true);
      }
    } on Object {
      // A missing file, a broken grid or a decode failure all end the same way
      // here, and all of them are the loud kind: the project's rule is that a
      // character with no art says which one is missing, never a blank space.
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size box = HostFigure.boxOf(widget.height);
    if (_failed) {
      return MissingAtlasTile(id: CharacterId.host, height: widget.height);
    }
    if (!_ready) {
      // Exactly the figure's box, so nothing jumps when he lands.
      return SizedBox(width: box.width, height: box.height);
    }
    final Widget figure = CharacterSprite(
      id: CharacterId.host,
      beat: widget.beat,
      height: widget.height,
    );
    if (widget.opacity >= 1) {
      return figure;
    }
    return Opacity(opacity: widget.opacity.clamp(0.0, 1.0), child: figure);
  }
}
