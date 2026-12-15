import 'package:family_quiz/core/modes/game_mode.dart';

/// The list of modes the app knows about, in display order.
///
/// The registry is the only thing the home screen reads. It is built from
/// the registration list at boot, so a new mode never touches navigation,
/// the home screen or this class.
class ModeRegistry {
  ModeRegistry(Iterable<GameMode> modes) : modes = List<GameMode>.unmodifiable(modes) {
    final Set<String> ids = <String>{};
    for (final GameMode mode in this.modes) {
      if (!ids.add(mode.id)) {
        throw ArgumentError('Mode id registered twice: ${mode.id}');
      }
    }
  }

  final List<GameMode> modes;

  int get length => modes.length;
  bool get isEmpty => modes.isEmpty;

  /// Modes the player can open today.
  List<GameMode> get ready => modes.where((GameMode mode) => mode.isReady).toList(growable: false);

  GameMode? byId(String id) {
    for (final GameMode mode in modes) {
      if (mode.id == id) {
        return mode;
      }
    }
    return null;
  }

  GameMode require(String id) {
    final GameMode? mode = byId(id);
    if (mode == null) {
      throw ArgumentError.value(id, 'id', 'Unknown mode');
    }
    return mode;
  }

  List<String> get ids => modes.map((GameMode mode) => mode.id).toList(growable: false);
}
