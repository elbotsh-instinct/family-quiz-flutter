/// Where a player's name becomes something the host can say.
abstract interface class PlayerNames {
  /// The clip for [name], or null when there is nothing to say for it.
  String? clipFor(String name);

  /// Whether the library can say this name at all. Empty names are always false.
  bool has(String name);
}

/// The state of the world until the library lands: every name is unspoken.
class NoPlayerNames implements PlayerNames {
  const NoPlayerNames();

  @override
  String? clipFor(String name) => null;

  @override
  bool has(String name) => false;
}

/// What the app asks. One assignment, so the day the clips arrive is one line.
PlayerNames playerNames = const NoPlayerNames();
