import 'dart:io';

import 'package:family_quiz/core/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app's own version has to be the version it was built from.
///
/// It drifted once already: `AppInfo` said 0.1.5 while pubspec said 0.1.16, so
/// the app told him a number that was eleven releases old. A wrong version is
/// not cosmetic when the version is how a person knows which build is on his
/// phone. This test reads pubspec.yaml and fails when the two disagree, so the
/// next bump that forgets one of them fails here instead of in his hands.
void main() {
  test('the version the app shows is the version pubspec declares', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final RegExpMatch? match = RegExp(
      r'^version:\s*([0-9.]+)\+([0-9]+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml has no `version: x.y.z+n` line');

    final String version = match!.group(1)!;
    final String build = match.group(2)!;

    // A build that passed the values in wins over the file, so this compares
    // only when the file is what the app is using.
    if (const String.fromEnvironment('APP_VERSION').isEmpty) {
      expect(
        AppInfo.version,
        version,
        reason: 'AppInfo.version is ${AppInfo.version} and pubspec says $version',
      );
      expect(
        AppInfo.build,
        build,
        reason: 'AppInfo.build is ${AppInfo.build} and pubspec says $build',
      );
    }
  });
}
