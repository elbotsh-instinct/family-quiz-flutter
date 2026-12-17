import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The defects Phase 1.5 was opened for, written as tests that fail on the tree
/// they were found on.
///
/// Each case states the behaviour a phone needs, not the behaviour the code has,
/// so the same file is the reproduction and the regression guard: red before the
/// fix, green after it.
void main() {
  group('D5 - the offer ignores the build number', () {
    test('a manifest with a newer name and an older build is not an update', () async {
      // The phone is 0.1.21 build 23. The release says 0.2.0 build 22: the name
      // is newer and the versionCode is older, which is exactly the pair Android
      // answers with INSTALL_FAILED_VERSION_DOWNGRADE. Offering it costs the
      // player a 24 MB download that can never install.
      final UpdateChecker subject = UpdateChecker(
        fetcher: _Body(
          '{"version":"0.2.0","build":22,"apks":{"arm64-v8a":'
          '{"url":"https://example.test/a.apk","sha256":"${'a' * 64}","bytes":10}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse('0.1.21'),
        currentBuild: 23,
        abi: 'arm64-v8a',
      );

      final UpdateCheck check = await subject.check();

      expect(
        check,
        isA<UpdateUpToDate>(),
        reason: 'a build older than the installed versionCode was offered as an update',
      );
    });

  });

  group('a stale check may not overwrite a newer one', () {
    test('a quiet check that resolves late cannot replace a newer answer', () async {
      final _GatedFetcher fetcher = _GatedFetcher();
      final UpdateController subject = UpdateController(
        current: AppVersion.parse('0.1.2'),
        checker: UpdateChecker(
          fetcher: fetcher,
          manifestUrl: Uri.parse('https://example.test/update.json'),
          current: AppVersion.parse('0.1.2'),
          currentBuild: 24,
          abi: 'arm64-v8a',
        ),
        downloader: _deadDownloader(),
        installer: _Recorder(),
      );
      addTearDown(subject.dispose);

      // The launch check goes out first and hangs.
      final Future<void> quiet = subject.checkQuietly();
      // The person presses "check" a moment later; that one answers with an
      // offer of 0.1.4.
      final Future<void> manual = subject.check();
      fetcher.release(
        1,
        '{"version":"0.1.4","build":25,"apks":{"arm64-v8a":'
        '{"url":"https://example.test/a.apk","sha256":"${'a' * 64}","bytes":10}}}',
      );
      await manual;
      // Now the older request answers with "you are current".
      fetcher.release(
        0,
        '{"version":"0.1.2","build":24,"apks":{"arm64-v8a":'
        '{"url":"https://example.test/a.apk","sha256":"${'a' * 64}","bytes":10}}}',
      );
      await quiet;

      expect(
        subject.view,
        isA<UpdateOffer>(),
        reason: 'the answer to a request that started earlier replaced the newer one',
      );
    });
  });

  group('download recovery', () {
    test('a server that answers 416 to a range request is recovered, not a dead end', () async {
      final List<int> payload = List<int>.generate(4096, (int i) => i % 251);
      final String sha = sha256.convert(payload).toString();
      final Directory folder = Directory.systemTemp.createTempSync('repro416');
      addTearDown(() => folder.deleteSync(recursive: true));

      final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((HttpRequest request) async {
        final String? range = request.headers.value(HttpHeaders.rangeHeader);
        if (range != null) {
          // The bytes the app holds are past what this server has: a re-uploaded
          // or replaced asset, or a truncated body. Range is not satisfiable.
          request.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.ok;
        request.response.contentLength = payload.length;
        request.response.add(payload);
        await request.response.close();
      });

      final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
      partial.writeAsBytesSync(payload.sublist(0, 1000));

      final UpdateDownloader downloader = UpdateDownloader(
        directory: () async => folder,
        open: UpdateDownloader.httpOpener(),
        openFrom: UpdateDownloader.httpOpenerFrom(),
        attempts: 2,
      );

      final List<UpdateDownload> steps = await downloader
          .download(
            UpdateAsset(
              url: Uri.parse('http://127.0.0.1:${server.port}/app.apk'),
              sha256: sha,
              bytes: payload.length,
            ),
            version: AppVersion.parse('0.1.4'),
          )
          .toList();

      final List<UpdateDownloadFailed> failures = steps.whereType<UpdateDownloadFailed>().toList();
      expect(
        failures,
        isEmpty,
        reason: 'a 416 leaves the update permanently failed: ${failures.map((UpdateDownloadFailed f) => f.reason).join(' / ')}',
      );
      expect(steps.whereType<UpdateReadyToInstall>(), hasLength(1));
    });
  });

  group('checking', () {
    test('two quiet checks in the same minute fetch the manifest once', () async {
      final _CountingFetcher fetcher = _CountingFetcher(
        '{"version":"0.1.2","build":24,"apks":{"arm64-v8a":'
        '{"url":"https://example.test/a.apk","sha256":"${'a' * 64}","bytes":10}}}',
      );
      final UpdateController subject = UpdateController(
        current: AppVersion.parse('0.1.2'),
        checker: UpdateChecker(
          fetcher: fetcher,
          manifestUrl: Uri.parse('https://example.test/update.json'),
          current: AppVersion.parse('0.1.2'),
          currentBuild: 24,
          abi: 'arm64-v8a',
        ),
        downloader: _deadDownloader(),
        installer: _Recorder(),
      );
      addTearDown(subject.dispose);

      final DateTime now = DateTime.utc(2026, 12, 17, 1, 0);
      await withClock(Clock.fixed(now), subject.checkQuietly);
      await withClock(Clock.fixed(now.add(const Duration(minutes: 1))), subject.checkQuietly);

      expect(
        fetcher.calls,
        1,
        reason: 'every launch of the home screen hits the release endpoint again',
      );
    });
  });
}

class _Body implements ContentFetcher {
  _Body(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(body.codeUnits);
}

class _CountingFetcher implements ContentFetcher {
  _CountingFetcher(this.body);

  final String body;
  int calls = 0;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    calls += 1;
    return Uint8List.fromList(body.codeUnits);
  }
}

/// Answers in whatever order the test releases it, so "older request lands
/// last" is a fact of the test rather than a race.
class _GatedFetcher implements ContentFetcher {
  final List<Completer<Uint8List>> _gates = <Completer<Uint8List>>[];

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) {
    final Completer<Uint8List> gate = Completer<Uint8List>();
    _gates.add(gate);
    return gate.future;
  }

  void release(int index, String body) {
    _gates[index].complete(Uint8List.fromList(body.codeUnits));
  }
}

UpdateDownloader _deadDownloader() => UpdateDownloader(
  directory: () async => Directory.systemTemp.createTempSync('repro-dead'),
  open: (Uri _) => const Stream<List<int>>.empty(),
);

class _Recorder implements ApkInstaller {
  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}
