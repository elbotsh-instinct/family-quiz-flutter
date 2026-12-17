import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/pack_bank_source.dart';
import 'package:flutter_test/flutter_test.dart';

/// A zip holding a bank and one image, as the release lane will publish it.
Uint8List buildPack({String version = 'v450', String question = 'سؤال'}) {
  final Archive archive = Archive();
  final List<int> bank = utf8.encode(
    jsonEncode(<String, Object?>{
      'version': version,
      'cats': <Object?>[
        <String, Object?>{
          'name': 'دين',
          'easy': <Object?>[
            <String, Object?>{
              'q': question,
              'ch': <String>['أ', 'ب'],
              'a': 'أ',
              'id': 'c01-0001',
            },
          ],
          'medium': <Object?>[],
          'hard': <Object?>[],
        },
      ],
    }),
  );
  archive.addFile(ArchiveFile('bank.json', bank.length, bank));
  final List<int> image = <int>[0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4];
  archive.addFile(ArchiveFile('img/fl/ae.webp', image.length, image));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

/// A fetcher that serves bytes it was given, or fails the way a phone does.
class FakeFetcher implements ContentFetcher {
  FakeFetcher(this.body, {this.failure});

  final Uint8List body;
  final Exception? failure;
  Uri? requested;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    requested = url;
    final Exception? fail = failure;
    if (fail != null) {
      throw fail;
    }
    onProgress?.call(body.length ~/ 2, body.length);
    onProgress?.call(body.length, body.length);
    return body;
  }
}

ContentManifest manifestFor(Uint8List bytes, {String version = 'v450'}) {
  return ContentManifest(
    version: version,
    archive: ContentArchive(
      url: Uri.parse('https://example.test/content-$version.zip'),
      sha256: sha256.convert(bytes).toString(),
      bytes: bytes.length,
    ),
  );
}

void main() {
  late Directory temp;
  late ContentPackStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('content-pack');
    store = ContentPackStore(
      root: Directory('${temp.path}/content'),
      fetcher: FakeFetcher(Uint8List(0)),
    );
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  ContentPackStore storeWith(Uint8List body, {Exception? failure}) {
    return ContentPackStore(
      root: Directory('${temp.path}/content'),
      fetcher: FakeFetcher(body, failure: failure),
    );
  }

  group('the manifest', () {
    test('parses the published shape', () {
      final ContentManifest manifest = ContentManifest.parse(
        jsonEncode(<String, Object?>{
          'version': 'v450',
          'archive': <String, Object?>{
            'url': 'https://example.test/content-v450.zip',
            'sha256': 'a' * 64,
            'bytes': 1234,
          },
        }),
      );
      expect(manifest.version, 'v450');
      expect(manifest.archive.bytes, 1234);
      expect(manifest.archive.url.host, 'example.test');
    });

    test('refuses a version that is not a plain v<number>', () {
      String withVersion(String version) => jsonEncode(<String, Object?>{
        'version': version,
        'archive': <String, Object?>{
          'url': 'https://example.test/content.zip',
          'sha256': 'a' * 64,
          'bytes': 1,
        },
      });

      // The version becomes a directory name under the app's support folder,
      // and that folder is deleted recursively, so anything but v<digits>
      // is a path this app must not build.
      for (final String version in <String>[
        '../escape',
        'v450/../../..',
        'latest',
        'v',
        '.',
        'v450.zip',
      ]) {
        expect(
          () => ContentManifest.parse(withVersion(version)),
          throwsA(isA<ContentManifestException>()),
          reason: 'version "$version" must not become a path',
        );
      }
    });

    test('refuses a manifest it cannot trust, and says which part', () {
      String bad(Map<String, Object?> archive, {String version = 'v450'}) =>
          jsonEncode(<String, Object?>{'version': version, 'archive': archive});

      expect(
        () => ContentManifest.parse('not json'),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('JSON'),
          ),
        ),
      );
      expect(
        () => ContentManifest.parse(bad(<String, Object?>{'sha256': 'a' * 64, 'bytes': 1})),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('url'),
          ),
        ),
      );
      expect(
        () => ContentManifest.parse(
          bad(<String, Object?>{'url': '/relative.zip', 'sha256': 'a' * 64, 'bytes': 1}),
        ),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('absolute'),
          ),
        ),
      );
      expect(
        () => ContentManifest.parse(
          bad(<String, Object?>{'url': 'https://example.test/a.zip', 'sha256': 'xyz', 'bytes': 1}),
        ),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('sha256'),
          ),
        ),
      );
      expect(
        () => ContentManifest.parse(
          bad(<String, Object?>{
            'url': 'https://example.test/a.zip',
            'sha256': 'a' * 64,
            'bytes': 0,
          }),
        ),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('bytes'),
          ),
        ),
      );
      expect(
        () => ContentManifest.parse(
          bad(<String, Object?>{
            'url': 'https://example.test/a.zip',
            'sha256': 'a' * 64,
            'bytes': 1,
          }, version: ' '),
        ),
        throwsA(
          isA<ContentManifestException>().having(
            (ContentManifestException e) => e.message,
            'm',
            contains('version'),
          ),
        ),
      );
    });
  });

  group('installing a pack', () {
    test('nothing installed means the app runs on the bundle', () async {
      expect(await store.active(), isNull);
    });

    test('a good pack lands, is pointed at, and carries bank and images', () async {
      final Uint8List body = buildPack();
      final ContentPackStore packs = storeWith(body);
      final ActivePack pack = await packs.install(manifestFor(body));

      expect(pack.version, 'v450');
      expect(pack.bankFile.existsSync(), isTrue);
      expect(File('${pack.imageDirectory.path}/fl/ae.webp').existsSync(), isTrue);
      expect(await packs.active().then((ActivePack? p) => p?.version), 'v450');
    });

    test('a pack that does not match its checksum is refused, old pack untouched', () async {
      final Uint8List good = buildPack(version: 'v450');
      final ContentPackStore packs = storeWith(good);
      await packs.install(manifestFor(good));

      // A different payload of the same length, so only the checksum can catch
      // it: the manifest claims the good pack's hash with the tampered size.
      final Uint8List tampered = buildPack(version: 'v451', question: 'مُحرَّف');
      final ContentPackStore tampering = ContentPackStore(
        root: Directory('${temp.path}/content'),
        fetcher: FakeFetcher(tampered),
      );
      final ContentManifest claimsGoodHash = ContentManifest(
        version: 'v451',
        archive: ContentArchive(
          url: Uri.parse('https://example.test/content-v451.zip'),
          sha256: sha256.convert(good).toString(),
          bytes: tampered.length,
        ),
      );
      await expectLater(
        tampering.install(claimsGoodHash),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            contains('بصمة'),
          ),
        ),
      );
      expect(await packs.active().then((ActivePack? p) => p?.version), 'v450');
      expect(Directory('${temp.path}/content/v451').existsSync(), isFalse);
    });

    test('a download that dies leaves no pack and no pointer', () async {
      final Uint8List body = buildPack();
      final ContentPackStore packs = storeWith(
        body,
        failure: const ContentPackException('الشبكة قطعت'),
      );
      await expectLater(packs.install(manifestFor(body)), throwsA(isA<ContentPackException>()));
      expect(await packs.active(), isNull);
      expect(Directory('${temp.path}/content/v450').existsSync(), isFalse);
    });

    test('a pack whose size is wrong is refused before it is unpacked', () async {
      final Uint8List body = buildPack();
      final ContentManifest wrongSize = ContentManifest(
        version: 'v450',
        archive: ContentArchive(
          url: Uri.parse('https://example.test/content-v450.zip'),
          sha256: sha256.convert(body).toString(),
          bytes: body.length + 10,
        ),
      );
      await expectLater(
        storeWith(body).install(wrongSize),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            contains('بايت'),
          ),
        ),
      );
      expect(await storeWith(body).active(), isNull);
    });

    test('a pack with no bank.json is refused after unpacking', () async {
      final Archive archive = Archive();
      final List<int> image = <int>[1, 2, 3];
      archive.addFile(ArchiveFile('img/fl/ae.webp', image.length, image));
      final Uint8List body = Uint8List.fromList(ZipEncoder().encode(archive)!);
      await expectLater(
        storeWith(body).install(manifestFor(body)),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            contains('bank.json'),
          ),
        ),
      );
      expect(await storeWith(body).active(), isNull);
    });

    test('a pack whose bank is a different version from its manifest is refused', () async {
      // The manifest says v450 (manifestFor builds it from the body it is given,
      // and the bank inside says v449). A hand-assembled pack can disagree; the
      // app must refuse it rather than install a bank that contradicts its own
      // footer.
      final Uint8List body = buildPack(version: 'v449');
      final ContentPackStore packs = storeWith(body);
      await expectLater(
        packs.install(manifestFor(body)),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            allOf(contains('v449'), contains('v450')),
          ),
        ),
      );
      expect(await packs.active(), isNull);
      // Nothing was moved where the app could read it, and the staging copy is
      // gone: a refused pack leaves the folder as it found it.
      expect(
        packs.root.listSync().whereType<Directory>(),
        isEmpty,
        reason: 'a refused pack left a directory behind',
      );
    });

    test('a zip that tries to write outside the pack is refused', () async {
      final Archive archive = Archive();
      final List<int> bank = utf8.encode('{"version":"v450","cats":[]}');
      archive.addFile(ArchiveFile('bank.json', bank.length, bank));
      final List<int> evil = <int>[1, 2, 3];
      archive.addFile(ArchiveFile('../escape.webp', evil.length, evil));
      final Uint8List body = Uint8List.fromList(ZipEncoder().encode(archive)!);

      await expectLater(
        storeWith(body).install(manifestFor(body)),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            contains('مسار مرفوض'),
          ),
        ),
      );
      expect(File('${temp.path}/content/escape.webp').existsSync(), isFalse);
      expect(File('${temp.path}/escape.webp').existsSync(), isFalse);
    });

    test('a name that merely contains two dots is a name, not a climb', () async {
      // The check is about where an entry lands, not about which characters it
      // carries: `a..b.webp` is a file a pack may legitimately ship, and refusing
      // it is a defect in the check rather than a defence.
      final Archive archive = Archive();
      final List<int> bank = utf8.encode(
        jsonEncode(<String, Object?>{
          'version': 'v450',
          'cats': <Object?>[
            <String, Object?>{
              'name': 'دين',
              'easy': <Object?>[
                <String, Object?>{'q': 'سؤال', 'ch': <String>['أ', 'ب'], 'a': 'أ', 'id': 'c01-0001'},
              ],
              'medium': <Object?>[],
              'hard': <Object?>[],
            },
          ],
        }),
      );
      archive.addFile(ArchiveFile('bank.json', bank.length, bank));
      final List<int> dotted = <int>[1, 2, 3];
      archive.addFile(ArchiveFile('img/fl/a..b.webp', dotted.length, dotted));
      final Uint8List body = Uint8List.fromList(ZipEncoder().encode(archive)!);

      final ActivePack pack = await storeWith(body).install(manifestFor(body));

      expect(
        File('${pack.imageDirectory.path}/fl/a..b.webp').existsSync(),
        isTrue,
        reason: 'the picture the pack shipped is on disk under the pack',
      );
    });

    test('a name that climbs with Windows separators is refused', () async {
      final Archive archive = Archive();
      final List<int> bank = utf8.encode('{"version":"v450","cats":[]}');
      archive.addFile(ArchiveFile('bank.json', bank.length, bank));
      final List<int> evil = <int>[1, 2, 3];
      archive.addFile(ArchiveFile(r'..\..\escape.webp', evil.length, evil));
      final Uint8List body = Uint8List.fromList(ZipEncoder().encode(archive)!);

      await expectLater(
        storeWith(body).install(manifestFor(body)),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'm',
            contains('مسار مرفوض'),
          ),
        ),
      );
      expect(File('${temp.path}/escape.webp').existsSync(), isFalse);
    });

    test('a second pack replaces the first, and the old one goes at the next boot', () async {
      final Uint8List first = buildPack(version: 'v450');
      final ContentPackStore packs = storeWith(first);
      await packs.install(manifestFor(first));

      final Uint8List second = buildPack(version: 'v451');
      final ContentPackStore next = ContentPackStore(
        root: Directory('${temp.path}/content'),
        fetcher: FakeFetcher(second),
      );
      await next.install(manifestFor(second, version: 'v451'));

      expect(
        Directory('${temp.path}/content/v450').existsSync(),
        isTrue,
        reason: 'the pack this session started on is still being read',
      );
      expect(await next.active().then((ActivePack? p) => p?.version), 'v451');
      expect(
        Directory('${temp.path}/content/v450').existsSync(),
        isFalse,
        reason: 'the next boot is the first moment nothing reads the old pack',
      );
    });

    test('reinstalling the same version never deletes the pack in use', () async {
      final Uint8List first = buildPack(version: 'v450', question: 'قديم');
      final ContentPackStore packs = storeWith(first);
      await packs.install(manifestFor(first));

      final Uint8List again = buildPack(version: 'v450', question: 'جديد');
      final ContentPackStore next = ContentPackStore(
        root: Directory('${temp.path}/content'),
        fetcher: FakeFetcher(again),
      );
      await next.install(manifestFor(again));

      expect(
        Directory('${temp.path}/content/v450').existsSync(),
        isTrue,
        reason: 'the version the running app reads is still on disk',
      );
      expect(
        File('${temp.path}/content/v450.old/bank.json').existsSync(),
        isTrue,
        reason: 'the copy being replaced is set aside, not deleted',
      );
      final ActivePack pack = (await next.active())!;
      expect(pack.bankFile.readAsStringSync(), contains('جديد'));
    });

    test('the pointer is swapped in one step and leaves no half-written file', () async {
      final Uint8List body = buildPack();
      final ContentPackStore packs = storeWith(body);
      Directory('${temp.path}/content').createSync(recursive: true);
      File('${temp.path}/content/active.json.tmp').writeAsStringSync('{"version":"v4');
      await packs.install(manifestFor(body));

      final File pointer = File('${temp.path}/content/active.json');
      expect(pointer.existsSync(), isTrue);
      expect(
        jsonDecode(pointer.readAsStringSync()),
        isA<Map<String, Object?>>(),
        reason: 'the pointer is either the old one or the new one, never half',
      );
      expect(
        File('${temp.path}/content/active.json.tmp').existsSync(),
        isFalse,
        reason: 'the temporary file is renamed, not left behind',
      );
    });

    test('a pointer to a pack that vanished falls back to the bundle', () async {
      final Uint8List body = buildPack();
      final ContentPackStore packs = storeWith(body);
      final ActivePack pack = await packs.install(manifestFor(body));

      await pack.directory.delete(recursive: true);

      expect(await packs.active(), isNull);
      expect(
        File('${temp.path}/content/active.json').existsSync(),
        isFalse,
        reason: 'stale pointer cleared',
      );
    });
  });

  group('the bank source', () {
    test('reads the pack when there is one, and says so', () async {
      final Uint8List body = buildPack(question: 'من المحتوى');
      final ContentPackStore packs = storeWith(body);
      final ActivePack pack = await packs.install(manifestFor(body));

      final PackBankSource source = PackBankSource(
        pack: pack,
        bundled: const StringBankSource(
          '{"version":"v449","cats":[]}',
          label: 'assets/bank/bank.json',
        ),
      );
      expect(await source.read(), contains('من المحتوى'));
      expect(source.label, contains('pack v450'));
    });

    test('reads the bundle when there is no pack, and says so', () async {
      const PackBankSource source = PackBankSource(
        pack: null,
        bundled: StringBankSource('{"version":"v449","cats":[]}', label: 'assets/bank/bank.json'),
      );
      expect(await source.read(), contains('v449'));
      expect(source.label, contains('bundled'));
    });

    test('a pack that lost its bank fails loudly instead of falling back', () async {
      final Uint8List body = buildPack();
      final ContentPackStore packs = storeWith(body);
      final ActivePack pack = await packs.install(manifestFor(body));
      await pack.bankFile.delete();

      final PackBankSource source = PackBankSource(
        pack: pack,
        bundled: const StringBankSource('{}'),
      );
      await expectLater(source.read(), throwsA(isA<ContentPackException>()));
    });
  });
}
