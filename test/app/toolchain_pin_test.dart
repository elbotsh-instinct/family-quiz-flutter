import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// museStructure ب١٥, the two parts of that row that no build and no phone is
/// needed for.
///
/// The README names the toolchain the app is built with and so does
/// docs/goldens.md, but nothing in the repository pins it: a clone that runs on
/// whatever Flutter the machine happens to have produces different goldens and
/// a different Android SDK default, silently. And the pubspec's own foundation
/// rule says a dependency is a shared decision that gets recorded, which is what
/// the comment above each one is for.
void main() {
  final String pubspec = File('pubspec.yaml').readAsStringSync();
  final String readme = File('README.md').readAsStringSync();

  /// The first Flutter version the README names, e.g. 3.50.3.
  String? readmeVersion() {
    final RegExpMatch? match = RegExp(r'Flutter\s+(\d+\.\d+\.\d+)').firstMatch(readme);
    return match?.group(1);
  }

  test('the toolchain the README names is pinned in the repository', () {
    final String? named = readmeVersion();
    expect(named, isNotNull, reason: 'the README has to name the Flutter version it was built with');

    final File pin = File('.fvmrc');
    expect(
      pin.existsSync(),
      isTrue,
      reason: 'nothing pins the Flutter version, so a fresh clone silently builds on another one',
    );
    final Object? decoded = jsonDecode(pin.readAsStringSync());
    expect(decoded, isA<Map<String, Object?>>(), reason: '.fvmrc is JSON');
    expect(
      (decoded! as Map<String, Object?>)['flutter'],
      named,
      reason: 'the pin and the README have to name the same version, or one of them is stale',
    );
  });

  test('the launch-intro player dependency says why it is there', () {
    final List<String> lines = pubspec.split('\n');
    final int at = lines.indexWhere((String line) => line.trimLeft().startsWith('video_player:'));
    expect(at, greaterThan(0), reason: 'video_player is a dependency of the app');

    // The nearest non-blank line above it, which is where a justification goes.
    int above = at - 1;
    while (above >= 0 && lines[above].trim().isEmpty) {
      above--;
    }
    final String comment = above >= 0 ? lines[above].trimLeft() : '';
    expect(
      comment.startsWith('#'),
      isTrue,
      reason: 'the pubspec says every dependency is a shared decision that gets recorded',
    );
    expect(
      comment.toLowerCase(),
      contains('intro'),
      reason: 'the justification has to name what the dependency is for',
    );
  });
}
