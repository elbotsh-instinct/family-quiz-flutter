import 'package:family_quiz/features/characters/character_id.dart';
import 'package:material_ui/material_ui.dart';

/// Who is on screen: one of the six family members, or the player himself.
///
/// The player has three atlases of his own ([body], one per shirt colour), so
/// he draws like any other character. What makes him the player is [name]: the
/// name he typed, which the host uses to address him. The name is trimmed,
/// collapsed and bounded here rather than at every call site.
@immutable
class PlayerCharacter {
  const PlayerCharacter.cast(this.body) : name = null;

  PlayerCharacter.named(String name, {required CharacterId body})
    : body = _checkedBody(body),
      name = normaliseName(name),
      assert(name.trim().isNotEmpty, 'a named player needs a name');

  /// Longest name the picker accepts. Long enough for "عبد الرحمن", short
  /// enough that the host's line and the caption under the figure do not wrap.
  static const int maxNameLength = 20;

  /// The atlas drawn for him.
  final CharacterId body;

  /// The typed name, or null for a cast member.
  final String? name;

  bool get isNamed => name != null;

  /// What the host says, and what is written under the figure.
  String get displayName => name ?? body.label;

  static CharacterId _checkedBody(CharacterId body) {
    assert(body.isPlayerBody, '${body.wire} is not one of the player bodies');
    return body;
  }

  /// Trims, collapses inner runs of spaces and clamps the length.
  static String normaliseName(String raw) {
    final String collapsed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    return collapsed.length <= maxNameLength ? collapsed : collapsed.substring(0, maxNameLength);
  }

  /// Null instead of an assert, for a text field that is still empty.
  static PlayerCharacter? tryNamed(String raw, {required CharacterId body}) {
    final String name = normaliseName(raw);
    if (name.isEmpty) {
      return null;
    }
    return PlayerCharacter.named(name, body: body);
  }

  @override
  bool operator ==(Object other) =>
      other is PlayerCharacter && other.body == body && other.name == name;

  @override
  int get hashCode => Object.hash(body, name);

  @override
  String toString() =>
      isNamed ? 'PlayerCharacter(${body.wire}, "$name")' : 'PlayerCharacter(${body.wire})';
}
