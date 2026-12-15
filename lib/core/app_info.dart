/// App identity, in one place. Keep in sync with `version:` in pubspec.yaml —
/// the build script reads pubspec, this is what the UI shows.
abstract final class AppInfo {
  static const String version = '0.1.5';
  static const String build = '6';
  static const String versionLabel = 'v$version';
}
