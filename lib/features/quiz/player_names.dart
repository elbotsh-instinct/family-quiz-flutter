/// Where a player's name becomes something the host can say.
///
/// The library is a set of vocalised clips - one per name - and it is an audio
/// asset job that has not landed. So the app asks this interface and gets a clip
/// or nothing, and **nothing is a normal answer, not an error**:
///
///  * a name that was never typed,
///  * a name the family typed that the library does not have,
///
/// are the same case and get the same behaviour: the host says his line without
/// the name rather than mangling one or inventing one. One rule, no exceptions,
/// because the first exception is where it starts branching.
///
/// Nothing here invents audio: a missing clip stays missing, and the line simply
/// reads whole without it.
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
