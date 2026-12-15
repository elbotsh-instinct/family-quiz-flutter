import 'dart:convert';

import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

/// A download the app starts on its own must travel over TLS. Both manifests
/// used to accept any scheme, so a plain http link would have been followed.
void main() {
  Map<String, Object?> content(String url) => <String, Object?>{
    'version': 'v450',
    'archive': <String, Object?>{'url': url, 'sha256': 'a' * 64, 'bytes': 1024},
  };

  Map<String, Object?> update(String url) => <String, Object?>{
    'version': '0.1.6',
    'apks': <String, Object?>{
      'arm64-v8a': <String, Object?>{'url': url, 'sha256': 'a' * 64, 'bytes': 1024},
    },
  };

  group('content archive url', () {
    test('plain http is refused', () {
      expect(
        () => ContentManifest.parse(jsonEncode(content('http://example.test/a.zip'))),
        throwsA(isA<ContentManifestException>()),
      );
    });

    test('https is taken', () {
      final ContentManifest manifest = ContentManifest.parse(
        jsonEncode(content('https://example.test/a.zip')),
      );
      expect(manifest.archive.url.scheme, 'https');
    });

    test('plain http to this machine is still allowed, for a local server', () {
      final ContentManifest manifest = ContentManifest.parse(
        jsonEncode(content('http://127.0.0.1:8080/a.zip')),
      );
      expect(manifest.archive.url.host, '127.0.0.1');
    });
  });

  group('update asset url', () {
    test('plain http is refused', () {
      expect(
        () => UpdateManifest.parse(jsonEncode(update('http://example.test/app.apk'))),
        throwsA(isA<UpdateManifestException>()),
      );
    });

    test('https is taken', () {
      final UpdateManifest manifest = UpdateManifest.parse(
        jsonEncode(update('https://example.test/app.apk')),
      );
      expect(manifest.apks['arm64-v8a']!.url.scheme, 'https');
    });

    test('plain http to this machine is still allowed, for a local server', () {
      final UpdateManifest manifest = UpdateManifest.parse(
        jsonEncode(update('http://127.0.0.1:8080/app.apk')),
      );
      expect(manifest.apks['arm64-v8a']!.url.host, '127.0.0.1');
    });
  });

  group('the http exception stops at loopback', () {
    test('a private range over http is refused', () {
      expect(
        () => ContentManifest.parse(jsonEncode(content('http://192.168.1.5/a.zip'))),
        throwsA(isA<ContentManifestException>()),
      );
      expect(
        () => UpdateManifest.parse(jsonEncode(update('http://192.168.1.5/app.apk'))),
        throwsA(isA<UpdateManifestException>()),
      );
      expect(
        () => ContentManifest.parse(jsonEncode(content('http://10.0.0.7/a.zip'))),
        throwsA(isA<ContentManifestException>()),
      );
    });

    test('a host that only ends in localhost is refused', () {
      expect(
        () => UpdateManifest.parse(jsonEncode(update('http://localhost.example.test/app.apk'))),
        throwsA(isA<UpdateManifestException>()),
      );
      expect(
        () => ContentManifest.parse(jsonEncode(content('http://127.0.0.1.example.test/a.zip'))),
        throwsA(isA<ContentManifestException>()),
      );
    });

    test('a scheme that is not http at all is refused', () {
      expect(
        () => ContentManifest.parse(jsonEncode(content('ftp://example.test/a.zip'))),
        throwsA(isA<ContentManifestException>()),
      );
    });
  });
}
