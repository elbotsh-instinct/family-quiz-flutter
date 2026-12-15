import 'package:material_ui/material_ui.dart';

/// A dotted version, compared numerically part by part.
///
/// `0.1.10` is newer than `0.1.9`, which string comparison gets wrong, and a
/// version that does not parse is refused rather than compared as text.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.parts);

  final List<int> parts;

  static AppVersion parse(String raw) {
    final List<int> parts = <int>[];
    for (final String chunk in raw.trim().split('.')) {
      final int? value = int.tryParse(chunk);
      if (value == null || value < 0) {
        throw FormatException('not a version: "$raw"');
      }
      parts.add(value);
    }
    if (parts.isEmpty) {
      throw FormatException('not a version: "$raw"');
    }
    return AppVersion(List<int>.unmodifiable(parts));
  }

  @override
  int compareTo(AppVersion other) {
    final int length = parts.length > other.parts.length ? parts.length : other.parts.length;
    for (int i = 0; i < length; i++) {
      final int mine = i < parts.length ? parts[i] : 0;
      final int theirs = i < other.parts.length ? other.parts[i] : 0;
      if (mine != theirs) {
        return mine.compareTo(theirs);
      }
    }
    return 0;
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;

  @override
  bool operator ==(Object other) => other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hashAll(parts);

  @override
  String toString() => parts.join('.');
}
