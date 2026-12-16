import 'dart:convert';
import 'dart:typed_data';

import 'package:family_quiz/core/content/content_pack_store.dart'
    show ContentFetcher, ContentPackException;
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeFetcher implements ContentFetcher {
  FakeFetcher(this.body, {this.failure});

  final String body;
  final Exception? failure;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final Exception? fail = failure;
    if (fail != null) {
      throw fail;
    }
    return Uint8List.fromList(utf8.encode(body));
  }
}

Map<String, Object?> asset(String name, {int bytes = 24991045}) => <String, Object?>{
  'url': 'https://example.test/$name.apk',
  'sha256': 'a' * 64,
  'bytes': bytes,
};

String manifestJson({String version = '0.1.3', bool withArm64 = true, int? build}) {
  return jsonEncode(<String, Object?>{
    'version': version,
    'build': ?build,
    'apks': <String, Object?>{
      if (withArm64) 'arm64-v8a': asset('arm64'),
      'universal': asset('universal', bytes: 58045528),
    },
  });
}

UpdateChecker checker(
  String body, {
  String current = '0.1.2',
  String? abi = 'arm64-v8a',
  Exception? failure,
  int? currentBuild,
}) {
  return UpdateChecker(
    fetcher: FakeFetcher(body, failure: failure),
    manifestUrl: Uri.parse('https://example.test/update.json'),
    current: AppVersion.parse(current),
    abi: abi,
    currentBuild: currentBuild,
  );
}

void main() {
  // The defect this holds, from a real phone: 0.2.0+22 was published over an
  // installed 0.1.22+23. The updater compared version names, said "newer", and
  // offered it; Android compared versionCodes, refused, and the player read
  // "App not installed" as the app being broken.
  group('the build number decides, because Android does', () {
    test('a higher version with a lower build number is not an update', () async {
      final UpdateCheck result = await checker(
        manifestJson(version: '0.2.0', build: 22), current: '0.1.22', currentBuild: 23,
      ).check();
      expect(result, isA<UpdateUpToDate>());
    });

    test('a higher build number is an update even on the same version', () async {
      final UpdateCheck result = await checker(
        manifestJson(version: '0.2.0', build: 24), current: '0.2.0', currentBuild: 23,
      ).check();
      expect(result, isA<UpdateAvailable>());
    });

    test('a manifest without a build number falls back to the version name', () async {
      final UpdateCheck result = await checker(
        manifestJson(version: '0.2.0'), current: '0.1.22', currentBuild: 23,
      ).check();
      expect(result, isA<UpdateAvailable>());
    });
  });


  group('versions', () {
    test('compare numerically, not as text', () {
      expect(AppVersion.parse('0.1.10') > AppVersion.parse('0.1.9'), isTrue);
      expect(AppVersion.parse('0.2') > AppVersion.parse('0.1.9'), isTrue);
      expect(AppVersion.parse('0.1.2') > AppVersion.parse('0.1.2'), isFalse);
      expect(AppVersion.parse('0.1.2') == AppVersion.parse('0.1.2.0'), isTrue);
    });

    test('refuse anything that is not a version', () {
      expect(() => AppVersion.parse('v0.1.2'), throwsFormatException);
      expect(() => AppVersion.parse('0.x.2'), throwsFormatException);
      expect(() => AppVersion.parse(''), throwsFormatException);
    });
  });

  group('the check', () {
    test('a newer version offers the APK for this phone', () async {
      final UpdateCheck check = await checker(manifestJson()).check();
      expect(check, isA<UpdateAvailable>());
      final UpdateAvailable available = check as UpdateAvailable;
      expect(available.latest, AppVersion.parse('0.1.3'));
      expect(available.abi, 'arm64-v8a');
      expect(available.asset.url.path, '/arm64.apk');
      expect(available.megabytes, 24);
      expect(available.message, contains('0.1.3'));
      expect(available.message, contains('24 ميجا'));
    });

    test('the same version is up to date, and says which version', () async {
      final UpdateCheck check = await checker(manifestJson(version: '0.1.2')).check();
      expect(check, isA<UpdateUpToDate>());
      expect(check.message, contains('0.1.2'));
    });

    test('an older manifest is up to date too, never a downgrade', () async {
      final UpdateCheck check = await checker(manifestJson(version: '0.1.0')).check();
      expect(check, isA<UpdateUpToDate>());
    });

    test('an unknown ABI falls back to the universal APK and says so', () async {
      final UpdateCheck check = await checker(
        manifestJson(withArm64: false),
        abi: 'arm64-v8a',
      ).check();
      final UpdateAvailable available = check as UpdateAvailable;
      expect(available.abi, isNull);
      expect(available.asset.url.path, '/universal.apk');
    });

    test('a network failure is a failure, never "up to date"', () async {
      final UpdateCheck check = await checker(
        '',
        failure: const ContentPackException('الشبكة قطعت'),
      ).check();
      expect(check, isA<UpdateCheckFailed>());
      expect(check.message, contains('مش قادرين'));
      expect(check.message, isNot(contains('آخر نسخة')));
    });

    test('a broken manifest is a failure, and names what was wrong', () async {
      final UpdateCheck check = await checker('{"version":"0.1.3"}').check();
      expect(check, isA<UpdateCheckFailed>());
      expect(check.message, contains('مش مفهوم'));
    });

    test('an APK that is not an absolute URL is refused', () {
      expect(
        () => UpdateManifest.parse(
          jsonEncode(<String, Object?>{
            'version': '0.1.3',
            'apks': <String, Object?>{
              'universal': <String, Object?>{'url': '/a.apk', 'sha256': 'a' * 64, 'bytes': 1},
            },
          }),
        ),
        throwsA(isA<UpdateManifestException>()),
      );
    });

    test('a manifest with no APKs is refused', () {
      expect(
        () => UpdateManifest.parse('{"version":"0.1.3","apks":{}}'),
        throwsA(isA<UpdateManifestException>()),
      );
    });
  });
}
