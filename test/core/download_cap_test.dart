import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

/// Both downloads know, before the first byte, how many bytes they expect. None
/// of them used to act on it until the whole body was already in memory or on
/// disk, so a server could hand over any amount it liked.

class _Fetcher implements ContentFetcher {
  _Fetcher(this.body);

  final Uint8List body;
  int? maxBytes;
  Uri? requested;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    requested = url;
    this.maxBytes = maxBytes;
    return body;
  }
}

Uint8List buildPack({List<int>? filler}) {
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
  if (filler != null) {
    archive.addFile(ArchiveFile('img/fl/ae.webp', filler.length, filler));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

ContentManifest manifestFor(Uint8List bytes) {
  return ContentManifest(
    version: 'v450',
    archive: ContentArchive(
      url: Uri.parse('https://example.test/content-v450.zip'),
      sha256: sha256.convert(bytes).toString(),
      bytes: bytes.length,
    ),
  );
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fq-cap');
  });

  tearDown(() async {
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  test('the fetcher stops reading once the body passes the size it was given', () async {
    final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final List<int> chunk = List<int>.filled(64 * 1024, 7);
    unawaited(() async {
      await for (final HttpRequest request in server) {
        final HttpResponse response = request.response;
        response.statusCode = HttpStatus.ok;
        try {
          for (int i = 0; i < 512; i += 1) {
            response.add(chunk);
            await response.flush();
          }
        } on Object {
          // The client hung up, which is the point of the test.
        }
        await response.close();
      }
    }());

    await expectLater(
      const HttpClientContentFetcher().fetch(
        Uri.parse('http://127.0.0.1:${server.port}/content.zip'),
        maxBytes: 1024 * 1024,
      ),
      throwsA(isA<ContentPackException>()),
    );
  });

  test('the install tells the fetcher the size the manifest declares', () async {
    final Uint8List body = buildPack();
    final _Fetcher fetcher = _Fetcher(body);
    final ContentPackStore store = ContentPackStore(root: root, fetcher: fetcher);
    await store.install(manifestFor(body));
    expect(fetcher.maxBytes, body.length);
  });

  test('a pack that unpacks far past its own size is refused before anything is written', () async {
    final Uint8List body = buildPack(filler: List<int>.filled(4 * 1024 * 1024, 0));
    expect(body.length, lessThan(256 * 1024), reason: 'the zip itself is tiny');
    final ContentPackStore store = ContentPackStore(root: root, fetcher: _Fetcher(body));
    await expectLater(store.install(manifestFor(body)), throwsA(isA<ContentPackException>()));
    expect(Directory('${root.path}/v450').existsSync(), isFalse);
  });

  test('the apk download stops reading once it passes the size it was promised', () async {
    int pulled = 0;
    Stream<List<int>> opener(Uri url) async* {
      for (int i = 0; i < 40; i += 1) {
        pulled += 1;
        yield List<int>.filled(1000, 1);
      }
    }

    final UpdateAsset asset = UpdateAsset(
      url: Uri.parse('https://example.test/app.apk'),
      sha256: 'a' * 64,
      bytes: 2500,
    );
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => root,
      open: opener,
      attempts: 1,
    );
    final List<UpdateDownload> states = await downloader
        .download(asset, version: AppVersion.parse('0.1.6'))
        .toList();
    expect(states.last, isA<UpdateDownloadFailed>());
    expect(
      pulled,
      lessThanOrEqualTo(4),
      reason: 'it has to stop at the chunk that passes the promise, not read the lot',
    );
    expect(root.listSync().whereType<File>(), isEmpty, reason: 'nothing proven stays');
  });
}
