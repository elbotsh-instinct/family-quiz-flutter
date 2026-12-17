import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:flutter_test/flutter_test.dart';

/// The content pack is the second update system, and it must not be able to
/// spoil the first one or the game: one install at a time, never under an open
/// round, and never a failure that reaches the screen nobody asked from.
void main() {
  late Directory root;
  late Uint8List pack;
  late String sha;

  setUp(() {
    root = Directory.systemTemp.createTempSync('content-guard');
    // The pack the manifest describes and the pack the server sends have to be
    // the same bytes, or every case here fails on the hash instead of the thing
    // it is testing.
    // The real bank with its version moved on: a pack whose bank the app cannot
    // parse is refused by the store, which would hide the case under test.
    final Map<String, Object?> realBank =
        jsonDecode(File('assets/bank/bank.json').readAsStringSync()) as Map<String, Object?>;
    realBank['version'] = 'v502';
    final List<int> bankBytes = utf8.encode(jsonEncode(realBank));
    final Archive archive = Archive()
      ..addFile(ArchiveFile('bank.json', bankBytes.length, bankBytes));
    pack = Uint8List.fromList(ZipEncoder().encode(archive)!);
    sha = sha256.convert(pack).toString();
  });

  tearDown(() {
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  ContentUpdater updater({
    required ContentFetcher fetcher,
    bool Function()? activeRound,
    Directory? storeRoot,
  }) => ContentUpdater(
    activeRound: activeRound,
    checker: ContentChecker(
      fetcher: fetcher,
      manifestUrl: Uri.parse('https://example.test/content.json'),
      currentVersion: 'v501',
    ),
    store: ContentPackStore(root: storeRoot ?? Directory('${root.path}/content'), fetcher: fetcher),
  );

  test('two runs at once fetch the manifest once', () async {
    final _Gated fetcher = _Gated();
    final ContentUpdater subject = updater(fetcher: fetcher);
    addTearDown(subject.dispose);

    final Future<void> first = subject.run();
    final Future<void> second = subject.run();
    fetcher.release('{"version":"v501","archive":{"url":"https://example.test/p.zip",'
        '"sha256":"${'a' * 64}","bytes":1}}');
    await Future.wait(<Future<void>>[first, second]);

    expect(fetcher.calls, 1, reason: 'two checks ran side by side');
  });

  test('an open round stops the pack before anything is downloaded', () async {
    final _Body fetcher = _Body(
      '{"version":"v502","archive":{"url":"https://example.test/p.zip","sha256":"$sha",'
      '"bytes":${pack.length}}}',
    );
    final ContentUpdater subject = updater(fetcher: fetcher, activeRound: () => true);
    addTearDown(subject.dispose);

    await subject.run(announce: true);

    expect(fetcher.fetches, 1, reason: 'only the manifest, never the pack');
    expect(subject.view, isA<ContentQuiet>());
    expect(Directory('${root.path}/content').existsSync(), isFalse);
  });

  test('a pack that arrives while no round is open is installed', () async {
    final _Body fetcher = _Body(
      '{"version":"v502","archive":{"url":"https://example.test/p.zip","sha256":"$sha",'
      '"bytes":${pack.length}}}',
      pack: pack,
    );
    final ContentUpdater subject = updater(fetcher: fetcher, activeRound: () => false);
    addTearDown(subject.dispose);

    await subject.run();

    expect(subject.view, isA<ContentInstalled>());
    expect(subject.view.message, contains('v502'));
  });

  test('a quiet failure says nothing, and a failure that was asked for says why', () async {
    final _Body broken = _Body('{"version":"v502"');
    final ContentUpdater quiet = updater(fetcher: broken);
    addTearDown(quiet.dispose);
    await quiet.run();
    expect(quiet.view, isA<ContentQuiet>());

    final ContentUpdater loud = updater(fetcher: broken);
    addTearDown(loud.dispose);
    await loud.run(announce: true);
    expect(loud.view, isA<ContentFailed>());
    expect(loud.view.message, contains('مش مفهوم'));
  });

  test('an answer that arrives after the widget is gone changes nothing', () async {
    final _Gated fetcher = _Gated();
    final ContentUpdater subject = updater(fetcher: fetcher);
    final Future<void> run = subject.run();
    subject.dispose();
    fetcher.release('{"version":"v501","archive":{"url":"https://example.test/p.zip",'
        '"sha256":"${'a' * 64}","bytes":1}}');
    await run;

    expect(subject.view, isA<ContentQuiet>());
  });
}

class _Gated implements ContentFetcher {
  int calls = 0;
  Completer<Uint8List> _gate = Completer<Uint8List>();

  void release(String body) {
    _gate.complete(Uint8List.fromList(utf8.encode(body)));
  }

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) {
    calls += 1;
    if (calls == 1) {
      _gate = Completer<Uint8List>();
    }
    return _gate.future;
  }
}

class _Body implements ContentFetcher {
  _Body(this.body, {this.pack = const <int>[]});

  final String body;
  final List<int> pack;
  int fetches = 0;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    fetches += 1;
    if (url.path.endsWith('p.zip')) {
      return Uint8List.fromList(pack);
    }
    return Uint8List.fromList(utf8.encode(body));
  }

}
