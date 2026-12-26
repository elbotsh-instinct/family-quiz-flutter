import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A release that cannot be installed over the copy on the phone is a release
/// that reaches nobody, and the only sign of it is "App not installed" on a
/// phone. That happened on 17 Dec 2026: v0.2.1 shipped as versionCode 25 over
/// the 2024 already installed, so the update could not land.
///
/// So the floor is a script, and this runs the script. The cases below are the
/// ways the floor can be wrong: a code that is below what is published, a code
/// equal to it, a published build that is higher than the hard floor, and a
/// manifest that cannot be read at all.
void main() {
  final String script = '${Directory.current.path}/tools/release/check_version_code_floor.sh';
  late Directory root;

  /// A published release as the API reports it, with its update.json on disk.
  void release(String tag, {int? build, bool manifest = true}) {
    final Directory dir = Directory('${root.path}/fixtures/$tag')..createSync(recursive: true);
    if (manifest) {
      // The build field is absent from the old manifests on purpose: v0.2.0
      // shipped before it existed, which is why the hard floor is in the script.
      final Map<String, Object?> manifest = <String, Object?>{'version': tag.substring(1)};
      if (build != null) {
        manifest['build'] = build;
      }
      File('${dir.path}/update.json').writeAsStringSync(jsonEncode(manifest));
    }
  }

  void releases(List<String> tags) {
    File('${root.path}/fixtures/releases.json').writeAsStringSync(
      jsonEncode(<Object>[
        for (final String tag in tags)
          <String, Object?>{
            'tag_name': tag,
            'draft': false,
            'assets': <Object>[
              <String, Object?>{
                'name': 'update.json',
                'browser_download_url': 'https://example.invalid/$tag/update.json',
              },
            ],
          },
      ]),
    );
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('version-code-floor');
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  ProcessResult run(List<String> args) => Process.runSync('bash', <String>[
    script,
    '--fixtures',
    '${root.path}/fixtures',
    ...args,
  ]);

  test('2025 passes over the published 2024, and says both numbers', () {
    // The real published state on 17 Dec 2026: v0.2.1 carries 25, v0.2.0 carries
    // no build field but shipped at 2024, which is the hard floor.
    release('v0.2.1', build: 25);
    release('v0.2.0');
    releases(<String>['v0.2.1', 'v0.2.0']);

    final ProcessResult result = run(<String>['--new-code', '2025']);

    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
    expect(result.stdout, contains('floor=2024'));
    expect(result.stdout, contains('new=2025'));
    expect(result.stdout, contains('2025 > 2024'));
  });

  test('2024 fails, and the error names the floor and the new code', () {
    release('v0.2.1', build: 25);
    release('v0.2.0');
    releases(<String>['v0.2.1', 'v0.2.0']);

    final ProcessResult result = run(<String>['--new-code', '2024']);

    expect(result.exitCode, 1);
    expect(result.stdout, contains('::error::'));
    expect(
      result.stdout,
      contains('versionCode 2024 is not above the highest published versionCode 2024'),
    );
    expect(result.stdout, contains('INSTALL_FAILED_VERSION_DOWNGRADE'));
  });

  test('a code below the floor fails even when it is above every published build', () {
    // 25 is the highest published build here, but it is below the 2024 the phone
    // already has, so it must not pass.
    release('v0.2.1', build: 25);
    releases(<String>['v0.2.1']);

    final ProcessResult result = run(<String>['--new-code', '25']);

    expect(result.exitCode, 1);
    expect(
      result.stdout,
      contains('versionCode 25 is not above the highest published versionCode 2024'),
    );
  });

  test('the highest published build wins over the hard floor', () {
    release('v0.2.1', build: 3000);
    release('v0.2.0');
    releases(<String>['v0.2.1', 'v0.2.0']);

    final ProcessResult result = run(<String>['--new-code', '2025']);

    expect(result.exitCode, 1);
    expect(result.stdout, contains('floor=3000'));
    expect(
      result.stdout,
      contains('versionCode 2025 is not above the highest published versionCode 3000'),
    );
  });

  test('the release being built is not part of its own floor, so a rerun can pass', () {
    // Re-running one tag publishes the same code again; that is not a downgrade.
    release('v0.2.2', build: 2025);
    release('v0.2.1', build: 25);
    releases(<String>['v0.2.2', 'v0.2.1']);

    final ProcessResult withoutTag = run(<String>['--new-code', '2025']);
    expect(withoutTag.exitCode, 1, reason: 'a different release at 2025 is a floor of 2025');

    final ProcessResult withTag = run(<String>['--new-code', '2025', '--tag', 'v0.2.2']);
    expect(withTag.exitCode, 0, reason: '${withTag.stdout}${withTag.stderr}');
    expect(withTag.stdout, contains('floor=2024'));
  });

  test('a published manifest that cannot be read fails closed', () {
    // A floor that cannot be read is a floor that cannot be proved, and a release
    // that cannot prove it is above the floor does not publish.
    release('v0.2.1', build: 25, manifest: false);
    releases(<String>['v0.2.1']);

    final ProcessResult result = run(<String>['--new-code', '2025']);

    expect(result.exitCode, 1);
    expect(result.stdout, contains('so the versionCode floor is unknown'));
  });

  test('a new code that is not a number fails instead of comparing', () {
    release('v0.2.1', build: 25);
    releases(<String>['v0.2.1']);

    final ProcessResult result = run(<String>['--new-code', '2025a']);

    expect(result.exitCode, 1);
    expect(result.stdout, contains('--new-code must be a whole number'));
  });
}
