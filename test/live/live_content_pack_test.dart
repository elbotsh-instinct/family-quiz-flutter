/// Tagged `live`: it talks to the published site, so the gate excludes it. Run
/// it deliberately with `flutter test --tags live` after a content publish.
@Tags(<String>['live'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/bank/bank_source.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_manifest.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/content_source.dart';
import 'package:family_quiz/core/content/pack_bank_source.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

/// A real request that dies part way through, the way a phone on a bad network
/// does: bytes over TLS, then the connection goes.
class _DroppedFetcher implements ContentFetcher {
  const _DroppedFetcher(this.after);

  final int after;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final HttpClient client = HttpClient();
    final HttpClientResponse response = await (await client.getUrl(url)).close();
    final List<int> got = <int>[];
    await for (final List<int> chunk in response) {
      got.addAll(chunk);
      onProgress?.call(got.length, response.contentLength);
      if (got.length >= after) {
        client.close(force: true);
        throw const SocketException('connection dropped mid-body');
      }
    }
    client.close(force: true);
    return Uint8List.fromList(got);
  }
}

Set<String> bundledRefsFromDisk() {
  const String base = 'assets/bank/img/';
  return <String>{
    for (final FileSystemEntity e in Directory(base).listSync(recursive: true))
      if (e is File && e.path.endsWith('.webp'))
        e.path.substring(e.path.indexOf(base) + base.length).replaceAll('.webp', ''),
  };
}

/// What the device holds after an install, read off its own pointer file.
String describe(Directory root, ActivePack pack, QuestionBank bank, BankImageAudit audit) {
  final Map<String, Object?> active =
      jsonDecode(File('${root.path}/active.json').readAsStringSync()) as Map<String, Object?>;
  return 'active=${active['version']} archiveSha256=${active['archiveSha256']} '
      'bank=${bank.version} questions=${audit.bank.allQuestions.length} dropped=${audit.dropped}';
}

void main() {
  test('the live content pack: fresh install, then the two ways it can fail', () async {
    final Directory root = Directory.systemTemp.createTempSync('live-content');
    addTearDown(() => root.deleteSync(recursive: true));

    // Before: what the app ships with.
    final QuestionBank bundled = await BankLoader.load(
      StringBankSource(File('assets/bank/bank.json').readAsStringSync()),
    );
    debugPrint('BEFORE: bundled ${bundled.version}, ${bundled.allQuestions.length} questions');

    // 1. The app's own checker against the live manifest.
    final ContentCheck check = await ContentChecker(
      fetcher: const HttpClientContentFetcher(),
      manifestUrl: Uri.parse(kContentManifestUrl),
      currentVersion: bundled.version,
    ).check();
    // The site must answer: an unreachable manifest is a failure, not a skip.
    expect(check, isNot(isA<ContentCheckFailed>()), reason: 'the live manifest did not answer');
    if (check is ContentUpToDate) {
      // The app is level with the site, which happens between publishes and
      // right after one. That is not the state this test is about: it covers
      // "the app is behind the site and can catch up", so there is nothing to
      // download and nothing to prove.
      debugPrint(
        'SKIP: the app already ships ${bundled.version}, the site serves the same version',
      );
      return;
    }
    expect(check, isA<ContentAvailable>());
    final ContentManifest live = (check as ContentAvailable).manifest;
    debugPrint('MANIFEST: ${live.version} ${live.archive.bytes} B ${live.archive.sha256}');
    debugPrint('MANIFEST url: ${live.archive.url}');

    // 2. Download and install from that url, through the app's own store.
    final ContentPackStore store = ContentPackStore(
      root: root,
      fetcher: const HttpClientContentFetcher(),
    );
    final Stopwatch watch = Stopwatch()..start();
    final ActivePack pack = await store.install(live);
    watch.stop();
    debugPrint('INSTALLED in ${watch.elapsedMilliseconds} ms');
    expect(pack.version, live.version);

    // 3. What the app plays afterwards: the version it installed, every picture
    // drawable, and the hash the device recorded is the manifest's.
    final QuestionBank after = await BankLoader.load(PackBankSource(pack: pack));
    final BankImageAudit audit = auditBankImages(
      after,
      BankImageResolver(
        bundledRefs: bundledRefsFromDisk(),
        packImageRoot: Directory('${pack.directory.path}/img'),
      ),
    );
    debugPrint('AFTER: ${describe(root, pack, after, audit)}');
    expect(audit.bank.version, live.version);
    expect(audit.dropped, 0);
    final Map<String, Object?> pointer =
        jsonDecode(File('${root.path}/active.json').readAsStringSync()) as Map<String, Object?>;
    expect(pointer['archiveSha256'], live.archive.sha256);

    // 4. Opening again on the same version must not re-download anything.
    final ContentCheck second = await ContentChecker(
      fetcher: const HttpClientContentFetcher(),
      manifestUrl: Uri.parse(kContentManifestUrl),
      currentVersion: pack.version,
    ).check();
    debugPrint('CHECK FROM ${pack.version} -> ${second.runtimeType}');
    expect(second, isA<ContentUpToDate>());

    // 5. A download that dies part way leaves the installed pack alone.
    final ContentManifest next = ContentManifest.parse(
      '{"version":"v999","archive":{"url":"${live.archive.url}",'
      '"sha256":"${live.archive.sha256}","bytes":${live.archive.bytes}}}',
    );
    final ContentPackStore interrupted = ContentPackStore(
      root: root,
      fetcher: const _DroppedFetcher(200000),
    );
    Object? dropped;
    try {
      await interrupted.install(next);
    } on Object catch (error) {
      dropped = error;
    }
    debugPrint('INTERRUPTED: ${dropped.runtimeType} -> $dropped');
    expect(dropped, isNotNull);
    final ActivePack stillThere = (await interrupted.active())!;
    debugPrint('INTERRUPTED: active is still ${stillThere.version}');
    expect(stillThere.version, pack.version);
    expect(
      root
          .listSync()
          .map((FileSystemEntity e) => e.uri.pathSegments.lastWhere((String s) => s.isNotEmpty))
          .where((String name) => name.contains('v999')),
      isEmpty,
    );

    // 6. A served file that disagrees with the manifest's hash is refused.
    final ContentManifest liar = ContentManifest.parse(
      '{"version":"v999","archive":{"url":"${live.archive.url}",'
      '"sha256":"${'0' * 64}","bytes":${live.archive.bytes}}}',
    );
    Object? mismatch;
    try {
      await ContentPackStore(root: root, fetcher: const HttpClientContentFetcher()).install(liar);
    } on Object catch (error) {
      mismatch = error;
    }
    debugPrint('BAD HASH: ${mismatch.runtimeType} -> $mismatch');
    expect(mismatch, isA<ContentPackException>());
    expect((mismatch! as ContentPackException).message, contains('بصمة'));
    final ActivePack afterLie = (await store.active())!;
    final QuestionBank afterLieBank = await BankLoader.load(PackBankSource(pack: afterLie));
    debugPrint(
      'BAD HASH: still playing ${afterLieBank.version} '
      '${afterLieBank.allQuestions.length} questions',
    );
    expect(afterLie.version, pack.version);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
