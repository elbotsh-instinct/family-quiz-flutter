import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/app/bootstrap.dart';
import 'package:family_quiz/core/bank/file_bank_source.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_harness.dart' show kBankAssetPath;

/// A pack that installs but cannot be read is worse than no pack: the app used
/// to end up with no bank at all. It now drops the pack and plays the bundle,
/// and a pack is only ever activated once its bank has parsed.

class _Fetcher implements ContentFetcher {
  _Fetcher(this.body);

  final Uint8List body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => body;
}

Uint8List packWithBank(String bankJson) {
  final Archive archive = Archive();
  final List<int> bank = utf8.encode(bankJson);
  archive.addFile(ArchiveFile('bank.json', bank.length, bank));
  final List<int> image = <int>[0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4];
  archive.addFile(ArchiveFile('img/fl/ae.webp', image.length, image));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

ContentManifest manifestFor(Uint8List bytes) => ContentManifest(
  version: 'v450',
  archive: ContentArchive(
    url: Uri.parse('https://example.test/content-v450.zip'),
    sha256: sha256.convert(bytes).toString(),
    bytes: bytes.length,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fq-fallback');
  });

  tearDown(() async {
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  test('a pack whose bank will not parse is dropped and the bundle plays', () async {
    final Directory packDirectory = Directory('${root.path}/v450')..createSync(recursive: true);
    File('${packDirectory.path}/bank.json').writeAsStringSync('{"version":"v450","cats":');
    Directory('${packDirectory.path}/img').createSync(recursive: true);
    File('${root.path}/active.json').writeAsStringSync(
      jsonEncode(<String, Object?>{'version': 'v450', 'archiveSha256': 'a' * 64}),
    );

    final ContentPackStore store = ContentPackStore(
      root: root,
      fetcher: _Fetcher(Uint8List(0)),
    );
    final ActivePack? pack = await store.active();
    expect(pack, isNotNull);

    final AppState state = await AppBootstrap.run(
      source: const FileBankSource(kBankAssetPath),
      pack: pack,
      store: store,
    );

    expect(state.bank, isNotNull, reason: 'the bundled bank has to carry the app');
    expect(state.bankError, isNull);
    expect(state.contentVersion, isNull, reason: 'the pack is not in use any more');
    expect(
      File('${root.path}/active.json').existsSync(),
      isFalse,
      reason: 'a pointer to a pack that cannot be read is cleared',
    );
  });

  test('a pack whose bank will not parse is refused before it is activated', () async {
    final Uint8List bytes = packWithBank('{"version":"v450","cats":[]}');
    final ContentPackStore store = ContentPackStore(root: root, fetcher: _Fetcher(bytes));

    await expectLater(store.install(manifestFor(bytes)), throwsA(isA<ContentPackException>()));

    expect(File('${root.path}/active.json').existsSync(), isFalse);
    expect(Directory('${root.path}/v450').existsSync(), isFalse);
    expect(Directory('${root.path}/v450.unpacking').existsSync(), isFalse);
  });
}
