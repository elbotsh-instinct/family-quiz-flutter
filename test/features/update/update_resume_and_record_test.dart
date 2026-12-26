import 'dart:io';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/storage_probe.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// B1, B2 and B7: the questions he asked about the update system's stability,
/// each answered by a test that would fail if the answer stopped being true.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  final List<int> payload = List<int>.generate(16 * 1024, (int i) => (i * 3) % 251);
  late String sha;
  late HttpServer server;
  final List<String?> ranges = <String?>[];

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('resume-record');
    sha = sha256.convert(payload).toString();
    ranges.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String? range = request.headers.value(HttpHeaders.rangeHeader);
      ranges.add(range);
      if (range != null) {
        final int from = int.parse(range.substring('bytes='.length).split('-').first);
        final List<int> tail = payload.sublist(from);
        request.response.statusCode = HttpStatus.partialContent;
        request.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $from-${payload.length - 1}/${payload.length}',
        );
        request.response.contentLength = tail.length;
        request.response.add(tail);
      } else {
        request.response.statusCode = HttpStatus.ok;
        request.response.contentLength = payload.length;
        request.response.add(payload);
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
  });

  File partial() => File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');

  UpdateAsset asset() => UpdateAsset(
    url: Uri.parse('http://127.0.0.1:${server.port}/app.apk'),
    sha256: sha,
    bytes: payload.length,
  );

  UpdateDownloader downloader() => UpdateDownloader(
    directory: () async => folder,
    open: UpdateDownloader.httpOpener(),
    openFrom: UpdateDownloader.httpOpenerFrom(),
    sleep: (Duration _) async {},
  );

  UpdateController controllerFor({
    UpdateStore? store,
    Future<int?> Function(Directory)? freeBytes,
    String current = '0.1.2',
    int currentBuild = 23,
    UpdateDownloader? download,
  }) => UpdateController(
    current: AppVersion.parse(current),
    currentBuild: currentBuild,
    store: store,
    freeBytes: freeBytes,
    checker: UpdateChecker(
      fetcher: _Manifest(
        '{"version":"0.1.3","build":24,"apks":{"arm64-v8a":{"url":"${asset().url}",'
        '"sha256":"$sha","bytes":${payload.length}}}}',
      ),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse(current),
      currentBuild: currentBuild,
      abi: 'arm64-v8a',
    ),
    downloader: download ?? downloader(),
    installer: const _Installer(),
  );

  UpdateStore storeAt() => UpdateStore(file: File('${folder.path}/state.json'));

  group('B1 - the free-space check reaches the downloader', () {
    test('a phone with no room fails with the space class before a byte is fetched', () async {
      int connections = 0;
      final UpdateController subject = controllerFor(
        freeBytes: (Directory _) async => 1024,
        download: UpdateDownloader(
          directory: () async => folder,
          open: (Uri _) {
            connections += 1;
            return Stream<List<int>>.fromIterable(<List<int>>[payload]);
          },
          sleep: (Duration _) async {},
        ),
      );
      addTearDown(subject.dispose);
      await subject.check();
      await subject.download();

      expect(subject.view, isA<UpdateFailed>());
      expect((subject.view as UpdateFailed).kind, UpdateFailureKind.noSpace);
      expect(connections, 0, reason: 'the probe is wired through the controller to the downloader');
    });

    test('the platform probe reads Android and treats a refusal as "do not block"', () async {
      const MethodChannel channel = MethodChannel('family_quiz/installer');
      Future<int?> Function() probe() =>
          const PlatformStorageProbe().freeBytes;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            expect(call.method, 'freeBytes');
            return 123456789;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      expect(await probe()(), 123456789);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async => -1);
      expect(await probe()(), isNull, reason: 'a phone that cannot answer must not block an update');
    });
  });

  group('B2 - a download survives the app closing and a reboot', () {
    test('the next launch offers to continue from the bytes on disk', () async {
      partial().writeAsBytesSync(payload.sublist(0, 5000));
      final UpdateStore store = storeAt();
      await store.write(
        UpdateRecord(
          download: PendingDownload(
            version: AppVersion.parse('0.1.3'),
            build: 24,
            sha256: sha,
            bytes: payload.length,
            url: asset().url.toString(),
            abi: 'arm64-v8a',
            startedAt: DateTime.utc(2026, 12, 17, 1),
          ),
        ),
      );

      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);
      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdatePaused>());
      expect((subject.view as UpdatePaused).received, 5000);
      expect(subject.view.message, contains('واقف'));
    });

    test('continuing asks for the rest of the file, not the whole of it', () async {
      partial().writeAsBytesSync(payload.sublist(0, 5000));
      final UpdateStore store = storeAt();
      await store.write(
        UpdateRecord(
          download: PendingDownload(
            version: AppVersion.parse('0.1.3'),
            build: 24,
            sha256: sha,
            bytes: payload.length,
            url: asset().url.toString(),
            abi: 'arm64-v8a',
            startedAt: DateTime.utc(2026, 12, 17, 1),
          ),
        ),
      );
      // The range the downloader asks for is the evidence: it is the byte the
      // previous session stopped at, which is what makes a relaunch cost nothing.
      int? askedFrom;
      final UpdateController subject = controllerFor(
        store: store,
        download: UpdateDownloader(
          directory: () async => folder,
          open: (Uri _) => Stream<List<int>>.fromIterable(<List<int>>[payload]),
          openFrom: (Uri _, int from) async {
            askedFrom = from;
            return ApkRangeResponse(
              honoured: true,
              bytes: Stream<List<int>>.fromIterable(<List<int>>[payload.sublist(from)]),
            );
          },
          sleep: (Duration _) async {},
        ),
      );
      addTearDown(subject.dispose);
      await subject.confirmPendingInstall();
      await subject.resume();

      expect(askedFrom, 5000, reason: 'the resume did not continue from the bytes on disk');
      expect(subject.view, isA<UpdateReady>());
      expect(sha256.convert((subject.view as UpdateReady).file.readAsBytesSync()).toString(), sha);
      expect((await store.read()).download, isNull, reason: 'a proven file is no longer pending');
    });

    test('a record whose partial is gone is dropped instead of promising a resume', () async {
      final UpdateStore store = storeAt();
      await store.write(
        UpdateRecord(
          download: PendingDownload(
            version: AppVersion.parse('0.1.3'),
            build: 24,
            sha256: sha,
            bytes: payload.length,
            url: asset().url.toString(),
            startedAt: DateTime.utc(2026, 12, 17, 1),
          ),
        ),
      );
      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);
      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).download, isNull);
    });

    test('a download for a build the phone already has is dropped', () async {
      partial().writeAsBytesSync(payload.sublist(0, 5000));
      final UpdateStore store = storeAt();
      await store.write(
        UpdateRecord(
          download: PendingDownload(
            version: AppVersion.parse('0.1.2'),
            build: 23,
            sha256: sha,
            bytes: payload.length,
            url: asset().url.toString(),
            startedAt: DateTime.utc(2026, 12, 17, 1),
          ),
        ),
      );
      final UpdateController subject = controllerFor(store: store, current: '0.1.2', currentBuild: 23);
      addTearDown(subject.dispose);
      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).download, isNull);
    });
  });

  group('B7 - the pending install record', () {
    PendingInstall pendingFor(String version, int build, {DateTime? at}) => PendingInstall(
      version: AppVersion.parse(version),
      build: build,
      sha256: sha,
      requestedAt: at ?? DateTime.utc(2026, 12, 17, 1),
    );

    test('a launch on the handed-over build proves it, once', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pendingFor('0.1.3', 24)));
      final UpdateController subject = controllerFor(store: store, current: '0.1.3', currentBuild: 24);
      addTearDown(subject.dispose);
      await subject.confirmPendingInstall();

      expect(subject.view, isA<UpdateInstalled>());
      expect((await store.read()).pending, isNull);
    });

    test('cancelling the install keeps the record for the next launch', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pendingFor('0.1.3', 24)));
      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);
      // The record carries a fixed requestedAt, so the clock has to be fixed with
      // it. Left on the wall clock this test aged: it was green on the day it was
      // written and went red eight days later, when the record crossed
      // pendingInstallMaxAge and the staleness rule dropped it - a correct
      // decision, read as a failure. What this test is about is a launch on the
      // OLD build while the record is still young.
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 17, 2)), subject.confirmPendingInstall);

      // Same old build still running: nothing is claimed, and the record stays so
      // a later launch can still prove the install.
      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).pending, isNotNull);
    });

    test('installing a different, newer version later clears the record', () async {
      final UpdateStore store = storeAt();
      await store.write(UpdateRecord(pending: pendingFor('0.1.3', 24)));
      // He ended up on 0.1.5, which came from somewhere else entirely.
      final UpdateController subject = controllerFor(store: store, current: '0.1.5', currentBuild: 26);
      addTearDown(subject.dispose);
      // A young record and a fixed clock, or this passes because the record went
      // stale rather than because it was superseded - it would stay green with
      // the superseded rule removed entirely.
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 17, 2)), subject.confirmPendingInstall);

      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).pending, isNull, reason: 'a record that can never come true');
    });

    test('a record older than a week is dropped rather than believed', () async {
      final UpdateStore store = storeAt();
      final DateTime long = DateTime.utc(2026, 12, 1);
      await store.write(UpdateRecord(pending: pendingFor('0.1.3', 24, at: long)));
      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);
      await withClock(Clock.fixed(DateTime.utc(2026, 12, 17)), subject.confirmPendingInstall);

      expect(subject.view, isA<UpdateIdle>());
      expect((await store.read()).pending, isNull);
    });

    test('an install that was handed over is written before the installer opens', () async {
      partial().writeAsBytesSync(payload);
      final UpdateStore store = storeAt();
      final UpdateController subject = controllerFor(store: store);
      addTearDown(subject.dispose);
      await subject.check();
      await subject.download();
      await subject.install();

      final UpdateRecord record = await store.read();
      expect(record.pending?.version.toString(), '0.1.3');
      expect(record.pending?.build, 24);
      expect(subject.phase.name, 'installerOpened');
    });
  });
}

class _Manifest implements ContentFetcher {
  _Manifest(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(body.codeUnits);
}

class _Installer implements ApkInstaller {
  const _Installer();

  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}
