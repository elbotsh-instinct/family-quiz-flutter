import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The content path now runs on the split index: one file per category, each
/// with its own hash, so a publish of three categories costs three categories.
///
/// These cases hold the wiring, not the store: the store's own arithmetic is
/// tested in test/core/content/incremental_content_test.dart. What is proved
/// here is that the app asks the split index first, lands only what changed,
/// says so in the one row, and still gets questions the day the publisher has
/// not written that index yet.

/// A server that answers from a table, so a publish is a change to the table.
class _Server implements ContentFetcher {
  _Server(this.files);

  final Map<String, List<int>> files;
  final List<Uri> requests = <Uri>[];
  final Map<String, int> statuses = <String, int>{};

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    requests.add(url);
    final int? status = statuses[url.path];
    if (status != null) {
      throw ContentPackException('${url.path} answered $status', status: status);
    }
    final List<int>? body = files[url.path];
    if (body == null) {
      throw ContentPackException('${url.path} is not published', status: 404);
    }
    onProgress?.call(body.length, body.length);
    return Uint8List.fromList(body);
  }
}

void main() {
  late Directory root;
  late _Server server;

  setUp(() {
    root = Directory.systemTemp.createTempSync('split-wiring');
    server = _Server(<String, List<int>>{});
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  /// Publishes [categories] as the split index, with each category's own file
  /// beside it. The bytes are real: the hashes in the index are of what the
  /// server will send.
  void publish(String version, Map<String, String> categories) {
    final List<Map<String, Object?>> refs = <Map<String, Object?>>[];
    for (final MapEntry<String, String> entry in categories.entries) {
      final Map<String, Object?> body = <String, Object?>{
        'id': entry.key,
        'name': 'تصنيف ${entry.key}',
        // No version in the category file, exactly as the publisher writes it:
        // the file's identity is its hash, and a version in here would change
        // every file on every publish and cost the split its whole point.
        'images': <String, Object?>{},
        'easy': <Object?>[
          <String, Object?>{'q': entry.value, 'a': 'جواب'},
        ],
        'medium': <Object?>[],
        'hard': <Object?>[],
      };
      final List<int> bytes = utf8.encode(jsonEncode(body));
      final String path = '/q/${entry.key}.json';
      server.files[path] = bytes;
      refs.add(<String, Object?>{
        'id': entry.key,
        'name': 'تصنيف ${entry.key}',
        'version': version,
        'bytes': bytes.length,
        'sha256': sha256.convert(bytes).toString(),
        'url': path,
      });
    }
    server.files['/content-v2.json'] = utf8.encode(
      jsonEncode(<String, Object?>{
        'format': 2,
        'version': version,
        'imageBase': 'img',
        'categories': refs,
      }),
    );
  }

  ContentUpdater updater() => ContentUpdater(
    checker: ContentChecker(
      fetcher: server,
      manifestUrl: Uri.parse('https://example.test/content.json'),
      currentVersion: 'v501',
    ),
    store: ContentPackStore(
      root: Directory('${root.path}/content'),
      fetcher: server,
    ),
    incremental: IncrementalContentStore(
      root: Directory('${root.path}/content/split'),
      fetcher: server,
      manifestUrl: Uri.parse('https://example.test/content-v2.json'),
    ),
  );

  test('the first publish lands every category and the row says the version', () async {
    publish('v502', <String, String>{'c1': 'سؤال أول', 'c2': 'سؤال تاني'});
    final ContentUpdater subject = updater();
    addTearDown(subject.dispose);

    await subject.run();

    expect(subject.view, isA<UpdateInstalled>());
    expect(subject.view!.message, contains('v502'));
    expect(
      server.requests.map((Uri u) => u.path).toList(),
      containsAll(<String>['/content-v2.json', '/q/c1.json', '/q/c2.json']),
    );
    // The zip was never asked for: the split index answered.
    expect(server.requests.any((Uri u) => u.path == '/content.json'), isFalse);
  });

  test('the next publish asks only for the category that changed', () async {
    publish('v502', <String, String>{'c1': 'سؤال أول', 'c2': 'سؤال تاني'});
    final ContentUpdater subject = updater();
    addTearDown(subject.dispose);
    await subject.run();
    final int afterFirst = server.requests.length;

    // One category moves. The other keeps its bytes, so it keeps its file.
    publish('v503', <String, String>{'c1': 'سؤال أول', 'c2': 'سؤال تاني بس متغيّر'});
    await subject.run();

    final List<String> second = server.requests
        .skip(afterFirst)
        .map((Uri u) => u.path)
        .toList();
    expect(second, contains('/q/c2.json'));
    expect(second, isNot(contains('/q/c1.json')), reason: 'c1 did not change');
    expect(subject.view!.message, contains('v503'));
  });

  test('a category that fails still lands the rest, and the row says a part is behind', () async {
    publish('v502', <String, String>{'c1': 'سؤال أول', 'c2': 'سؤال تاني'});
    server.statuses['/q/c2.json'] = 500;
    final ContentUpdater subject = updater();
    addTearDown(subject.dispose);

    await subject.run();

    expect(subject.view, isA<UpdateInstalled>());
    expect(subject.view!.message, contains('فاضل جزء'));
    expect(File('${root.path}/content/split/q/c1.json').existsSync(), isTrue);
    expect(File('${root.path}/content/split/q/c2.json').existsSync(), isFalse);
  });

  test('with no split index published the zip path still gets questions', () async {
    // The publisher has written content.json and the zip, and nothing else.
    final Map<String, Object?> bank =
        jsonDecode(File('assets/bank/bank.json').readAsStringSync()) as Map<String, Object?>;
    bank['version'] = 'v502';
    final List<int> bankBytes = utf8.encode(jsonEncode(bank));
    final Archive archive = Archive()
      ..addFile(ArchiveFile('bank.json', bankBytes.length, bankBytes));
    final List<int> zip = ZipEncoder().encode(archive)!;
    server.files['/content.json'] = utf8.encode(
      jsonEncode(<String, Object?>{
        'version': 'v502',
        'archive': <String, Object?>{
          'url': 'https://example.test/content-v502.zip',
          'sha256': sha256.convert(zip).toString(),
          'bytes': zip.length,
        },
      }),
    );
    server.files['/content-v502.zip'] = zip;

    final ContentUpdater subject = updater();
    addTearDown(subject.dispose);

    await subject.run();

    expect(subject.view, isA<UpdateInstalled>());
    expect(subject.view!.message, contains('v502'));
    expect(
      server.requests.map((Uri u) => u.path).toList(),
      containsAll(<String>['/content-v2.json', '/content.json', '/content-v502.zip']),
    );
  });
}
