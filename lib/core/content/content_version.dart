/// The one place the content version format is written down.
///
/// A version is `v` and digits, with an optional single lowercase letter:
/// `v501`, `v441c`. Nothing else: the version becomes a directory name under
/// the app's support folder and that folder is deleted recursively, so the
/// shape is also the path guard.
///
/// Ordering is by number, then the bare number before its letters, then the
/// letter itself: `v441 < v441a < v441c < v442`. The letters come from the
/// bank the game shipped with before this app, which numbered a re-publish of
/// the same bank that way.
final class ContentVersion implements Comparable<ContentVersion> {
  const ContentVersion(this.number, this.suffix);

  /// The digits after the `v`.
  final int number;

  /// The single lowercase letter, or the empty string when there is none.
  final String suffix;

  static final RegExp _shape = RegExp(r'^v(\d+)([a-z]?)$');

  /// The parsed version, or null when [raw] is not a version at all.
  static ContentVersion? tryParse(String raw) {
    final RegExpMatch? match = _shape.firstMatch(raw.trim());
    if (match == null) {
      return null;
    }
    final int? number = int.tryParse(match.group(1)!);
    if (number == null) {
      return null;
    }
    return ContentVersion(number, match.group(2)!);
  }

  /// The version as it is written in a manifest and a bank file.
  String get wire => 'v$number$suffix';

  @override
  int compareTo(ContentVersion other) {
    if (number != other.number) {
      return number.compareTo(other.number);
    }
    if (suffix == other.suffix) {
      return 0;
    }
    if (suffix.isEmpty) {
      return -1;
    }
    if (other.suffix.isEmpty) {
      return 1;
    }
    return suffix.compareTo(other.suffix);
  }

  bool operator >(ContentVersion other) => compareTo(other) > 0;

  bool operator <(ContentVersion other) => compareTo(other) < 0;

  bool operator >=(ContentVersion other) => compareTo(other) >= 0;

  bool operator <=(ContentVersion other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) => other is ContentVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(number, suffix);

  @override
  String toString() => wire;
}
