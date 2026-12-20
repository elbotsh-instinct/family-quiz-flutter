import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The content pack is the second update system, and it must not be able to
/// spoil the first one or the game: one install at a time, never under an open
/// round, and nothing announced over a game. A failure is still recorded,
/// because the settings row is the one place a person can learn that the check
/// never got an answer - it is not a line over the game.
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

    await subject.run();

    expect(fetcher.fetches, 1, reason: 'only the manifest, never the pack');
    expect(subject.view, isNull);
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

    expect(subject.view, isA<UpdateInstalled>());
      expect(subject.view, isNotNull);
    expect(subject.view!.message, contains('v502'));
  });

  test('a failed check is recorded, so the settings row can say it', () async {
    // The row lives in settings and nowhere else, so recording the failure puts
    // nothing in front of a player; saying nothing is what leaves a person on an
    // old bank with no way to find out why.
    final _Body broken = _Body('{"version":"v502"');
    final ContentUpdater subject = updater(fetcher: broken);
    addTearDown(subject.dispose);
    await subject.run();
    expect(subject.view, isA<UpdateFailed>());
    expect(subject.view!.message, contains('ما قدرناش نفحص'));
  });

  test('a check that gets an answer clears a recorded failure', () async {
    final ContentUpdater subject = updater(fetcher: _Body('{"version":"v502"'));
    addTearDown(subject.dispose);
    await subject.run();
    expect(subject.view, isA<UpdateFailed>());

    // The same updater, a manifest that parses and matches the running bank: the
    // line has nothing left to say.
    final ContentUpdater healed = updater(
      fetcher: _Body(
        '{"version":"v501","archive":{"url":"https://example.test/p.zip",'
        '"sha256":"${'a' * 64}","bytes":1}}',
      ),
    );
    addTearDown(healed.dispose);
    await healed.run();
    expect(healed.view, isNull);
  });

  test('an answer that arrives after the widget is gone changes nothing', () async {
    final _Gated fetcher = _Gated();
    final ContentUpdater subject = updater(fetcher: fetcher);
    final Future<void> run = subject.run();
    subject.dispose();
    fetcher.release('{"version":"v501","archive":{"url":"https://example.test/p.zip",'
        '"sha256":"${'a' * 64}","bytes":1}}');
    await run;

    expect(subject.view, isNull);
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
