/// The cast: six family players, the host who runs the studio, and the three
/// bodies the player who types his own name can wear.
///
/// One atlas per id, file named after [wire]. A missing atlas is a loud failure,
/// never a blank space and never a silent fallback to the first atlas: the cache
/// throws a MissingCharacterAtlas and the sprite draws the id on screen, so a
/// wrong character is visible in one glance.
enum CharacterId {
  girl('girl', 'البنت'),
  youngMan('young_man', 'الشاب'),
  woman('woman', 'الست'),
  man('man', 'الراجل'),
  hijab('hijab', 'الست الكبيرة'),
  glasses('glasses', 'الراجل الكبير'),
  host('host', 'المذيع', role: CharacterRole.host),

  /// The seventh character: the player himself, in three shirt colours. Same
  /// atlas shape, same beat order, same foot line as the cast, so the playback
  /// code has no special case for him. [label] names the colour, because his
  /// name is whatever he types.
  playerIvory('player_ivory', 'عاجي', role: CharacterRole.playerBody),
  playerRust('player_rust', 'صدأ', role: CharacterRole.playerBody),
  playerSlate('player_slate', 'أردوازي', role: CharacterRole.playerBody);

  const CharacterId(this.wire, this.label, {this.role = CharacterRole.cast});

  /// Stable id: the atlas file name and the key tests use.
  final String wire;

  /// Arabic name. A colour name for the player's bodies.
  final String label;

  final CharacterRole role;

  /// Drawn like the others and spoken to like a player; false only for the host,
  /// who is presenting rather than playing.
  bool get isPlayer => role != CharacterRole.host;

  /// True for the three bodies the named player can wear.
  bool get isPlayerBody => role == CharacterRole.playerBody;

  String get atlasAsset => 'assets/characters/$wire.webp';

  /// Ids whose art has not landed yet.
  ///
  /// Empty as of the final cast. The list stays because the guard is the point:
  /// `test/features/characters/character_atlas_test.dart` fails the moment a
  /// file appears without this list being updated, and fails if a listed id
  /// actually has art. It cannot rot into a lie.
  static const Set<CharacterId> pendingAtlas = <CharacterId>{};

  bool get hasAtlas => !pendingAtlas.contains(this);

  /// The default body for a player who has not picked a colour. Ivory is the
  /// brightest figure in the cast on the dark surface, which is deliberate for
  /// the one character who is the player.
  static const CharacterId defaultPlayerBody = CharacterId.playerIvory;

  /// The six a player can pick from the family.
  static List<CharacterId> get cast =>
      values.where((CharacterId id) => id.role == CharacterRole.cast).toList(growable: false);

  /// The three shirt colours of the seventh character.
  static List<CharacterId> get playerBodies =>
      values.where((CharacterId id) => id.isPlayerBody).toList(growable: false);

  /// Everyone the playback code can draw: cast, player bodies and the host.
  static List<CharacterId> get everyone => values.toList(growable: false);

  static CharacterId? fromWire(String wire) {
    for (final CharacterId id in CharacterId.values) {
      if (id.wire == wire) {
        return id;
      }
    }
    return null;
  }
}

/// What a character is to the game.
enum CharacterRole {
  /// One of the six family members a player picks.
  cast,

  /// The host: drawn from the same grid, but never a choice and never addressed.
  host,

  /// A body for the player who types his own name.
  playerBody,
}
