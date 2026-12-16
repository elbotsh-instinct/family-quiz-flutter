/// App identity, in one place.
///
/// [version] and [build] are what the UI shows. They used to be typed here by
/// hand next to `version:` in pubspec.yaml, and they drifted eleven versions
/// behind it: the app said 0.1.5 while running 0.1.16, which is worse than a
/// wrong number, because every conversation about which build is on his phone
/// then rests on a number the app told him wrong.
///
/// `test/core/app_info_test.dart` reads pubspec.yaml and fails when the two
/// disagree, so the drift cannot ship quietly. The release workflow also passes
/// both in as `--dart-define` values, and when it does those win, so a build
/// from a tag carries the version the tag says even if this file was forgotten.
abstract final class AppInfo {
  /// The version pubspec.yaml declares, e.g. `0.1.17`.
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.1.16',
  );

  /// The build number pubspec.yaml declares after the `+`, e.g. `18`.
  static const String build = String.fromEnvironment(
    'APP_BUILD',
    defaultValue: '17',
  );

  static const String versionLabel = 'v$version';
}
