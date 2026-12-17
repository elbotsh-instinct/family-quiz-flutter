/// The manifest writer is a bash script, so this file cannot run on a host with
/// no bash. This is a platform tag, not a skip and not a deletion: the tests run
/// on Linux and macOS and on CI, which is where a release actually happens.
/// Windows has no supported path to the release pipeline, and `docs/TESTING.md`
/// says so out loud instead of leaving nine silent passes.
@TestOn('!windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The release pipeline is the one place a mistake reaches every phone at once,
/// and it runs where nobody is watching: on a tag, at night, in a runner. So the
/// manifest writer is a script, and this runs the script.
///
/// No tag is pushed and nothing is published here: the cases are the ways a
/// release goes wrong quietly, and each one has to fail before a file is named.
void main() {
  final String script = '${Directory.current.path}/tools/release/make_update_json.sh';
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('release-manifest');
    File('${root.path}/pubspec.yaml').writeAsStringSync('''
name: family_quiz
version: 0.2.1+25
environment:
  sdk: ^3.14.0
''');
    Directory('${root.path}/apks').createSync();
    File('${root.path}/apks/app-arm64-v8a-release.apk').writeAsBytesSync(List<int>.filled(2048, 7));
    File('${root.path}/apks/app-release.apk').writeAsBytesSync(List<int>.filled(4096, 9));
    File('${root.path}/notes.md').writeAsStringSync('شاشة تحديثات جديدة');
    File('${root.path}/badging.txt').writeAsStringSync(
      "package: name='com.elbotsh.family_quiz' versionCode='25' versionName='0.2.1' "
      'platformBuildVersionName=\'15\'\n'
      "sdkVersion:'23'\n",
    );
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  ProcessResult run(List<String> extra) => Process.runSync('bash', <String>[
    script,
    '--pubspec',
    '${root.path}/pubspec.yaml',
    '--apk-dir',
    '${root.path}/apks',
    '--out',
    '${root.path}/update.json',
    '--repository',
    'elbotsh-instinct/family-quiz-flutter',
    ...extra,
  ]);

  test('a matching tag writes version, build, size and hash from the files', () {
    final ProcessResult result = run(<String>[
      '--tag',
      'v0.2.1',
      '--notes-file',
      '${root.path}/notes.md',
      '--published-at',
      '2026-12-20T18:04:00Z',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    final Map<String, Object?> manifest =
        jsonDecode(File('${root.path}/update.json').readAsStringSync()) as Map<String, Object?>;
    expect(manifest['version'], '0.2.1');
    expect(manifest['build'], 25, reason: 'the build number is what Android checks');
    expect(manifest['publishedAt'], '2026-12-20T18:04:00Z');
    expect(manifest['notes'], 'شاشة تحديثات جديدة');
    final Map<String, Object?> apks = manifest['apks']! as Map<String, Object?>;
    expect(apks.keys, containsAll(<String>['arm64-v8a', 'universal']));
    expect(apks.keys, isNot(contains('x86_64')), reason: 'an APK that was not built is not listed');
    final Map<String, Object?> arm = apks['arm64-v8a']! as Map<String, Object?>;
    expect(arm['bytes'], 2048);
    expect(
      arm['url'],
      'https://github.com/elbotsh-instinct/family-quiz-flutter/releases/download/v0.2.1/'
      'app-arm64-v8a-release.apk',
    );
    expect((arm['sha256']! as String).length, 64);
  });

  test('the APK says the same version and build as pubspec', () {
    final ProcessResult result = run(<String>[
      '--tag',
      'v0.2.1',
      '--badging-file',
      '${root.path}/badging.txt',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
  });

  test('an APK whose versionCode is not the pubspec build fails the release', () {
    File('${root.path}/badging.txt').writeAsStringSync(
      "package: name='com.elbotsh.family_quiz' versionCode='22' versionName='0.2.1'\n",
    );
    final ProcessResult result = run(<String>[
      '--tag',
      'v0.2.1',
      '--badging-file',
      '${root.path}/badging.txt',
    ]);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('versionCode 22'));
    expect(File('${root.path}/update.json').existsSync(), isFalse);
  });

  test('an APK for another package fails the release', () {
    File('${root.path}/badging.txt').writeAsStringSync(
      "package: name='com.example.other' versionCode='25' versionName='0.2.1'\n",
    );
    final ProcessResult result = run(<String>[
      '--tag',
      'v0.2.1',
      '--badging-file',
      '${root.path}/badging.txt',
    ]);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('com.example.other'));
  });

  test('a tag that disagrees with pubspec fails instead of publishing', () {
    final ProcessResult result = run(<String>['--tag', 'v0.2.2']);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('does not match'));
    expect(File('${root.path}/update.json').existsSync(), isFalse);
  });

  test('a missing required APK fails before a manifest is written', () {
    File('${root.path}/apks/app-release.apk').deleteSync();
    final ProcessResult result = run(<String>['--tag', 'v0.2.1']);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('required APK is missing'));
    expect(File('${root.path}/update.json').existsSync(), isFalse);
  });

  test('an empty APK is not a release', () {
    File('${root.path}/apks/app-arm64-v8a-release.apk').writeAsBytesSync(<int>[]);
    final ProcessResult result = run(<String>['--tag', 'v0.2.1']);
    expect(result.exitCode, isNot(0));
    expect(File('${root.path}/update.json').existsSync(), isFalse);
  });

  test('a pubspec with no build number is refused', () {
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: family_quiz\nversion: 0.2.1\n');
    final ProcessResult result = run(<String>['--tag', 'v0.2.1']);
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('no +build'));
  });
}
