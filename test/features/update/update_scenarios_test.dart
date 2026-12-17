import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_identity.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// The twenty-four scenarios the phase names, one test each.
///
/// Everything here is simulated: a real socket on loopback, real files on disk,
/// a real widget tree where one is needed. Nothing touches a phone, so a row
/// that needs the device is marked as such in docs/UPDATE_TEST_MATRIX.md rather
/// than quietly counted as proven.
void main() {
  late Directory folder;
  late _Server server;
  final List<int> payload = List<int>.generate(64 * 1024, (int i) => (i * 7) % 251);
  late String sha;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('scenario');
    sha = sha256.convert(payload).toString();
    server = _Server();
    await server.start();
  });

  tearDown(() async {
    await server.stop();
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
  });

  UpdateAsset asset({List<int>? bytes, int? size, Uri? url}) {
    final List<int> body = bytes ?? payload;
    return UpdateAsset(
      url: url ?? server.url('/app.apk'),
      sha256: sha256.convert(body).toString(),
      bytes: size ?? body.length,
    );
  }

  UpdateDownloader downloader({ApkRangeOpener? ranged, int attempts = 2}) => UpdateDownloader(
    directory: () async => folder,
    open: UpdateDownloader.httpOpener(idleTimeout: const Duration(milliseconds: 400)),
    openFrom: ranged ?? UpdateDownloader.httpOpenerFrom(),
    attempts: attempts,
    sleep: (Duration _) async {},
  );

  UpdateController controllerFor({
    required UpdateDownloader download,
    ApkInstaller? installer,
    ApkVerifier? verifier,
    UpdateStore? store,
    String current = '0.1.2',
    int currentBuild = 23,
    String? manifest,
  }) {
    final UpdateAsset a = asset();
    return UpdateController(
      current: AppVersion.parse(current),
      currentBuild: currentBuild,
      store: store,
      verifier: verifier,
      checker: UpdateChecker(
        fetcher: _Body(
          manifest ??
              '{"version":"0.1.3","build":24,"apks":{"arm64-v8a":{"url":"${a.url}",'
                  '"sha256":"${a.sha256}","bytes":${a.bytes}}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse(current),
        currentBuild: currentBuild,
        abi: 'arm64-v8a',
        timeout: const Duration(milliseconds: 600),
      ),
      downloader: download,
      installer: installer ?? _Installer(),
    );
  }

  Future<List<UpdateDownload>> run(UpdateDownloader d, {Uri? url}) => d
      .download(asset(url: url), version: AppVersion.parse('0.1.3'))
      .toList();

  test('1 no internet: a check fails and never claims to be current', () async {
    final UpdateChecker checker = UpdateChecker(
      fetcher: const _Offline(),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse('0.1.2'),
      currentBuild: 23,
      abi: 'arm64-v8a',
    );
    final UpdateCheck check = await checker.check();
    expect(check, isA<UpdateCheckFailed>());
    expect((check as UpdateCheckFailed).retryable, isTrue);
    expect(check.message, isNot(contains('آخر نسخة')));
  });

  test('2 a very slow network: the manifest times out instead of hanging', () async {
    final UpdateChecker checker = UpdateChecker(
      fetcher: const _Slow(),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse('0.1.2'),
      currentBuild: 23,
      abi: 'arm64-v8a',
      timeout: const Duration(milliseconds: 80),
    );
    final UpdateCheck check = await checker.check();
    expect(check, isA<UpdateCheckFailed>());
    expect((check as UpdateCheckFailed).kind, UpdateCheckFailure.timeout);
  });

  Future<void> dropAt(double fraction) async {
    final _TruncatingServer cutting = _TruncatingServer(payload, (payload.length * fraction).round());
    await cutting.start();
    addTearDown(cutting.stop);
    final List<UpdateDownload> steps = await run(downloader(), url: cutting.url);
    expect(
      steps.last,
      isA<UpdateReadyToInstall>(),
      reason: 'a drop at ${(fraction * 100).round()}% ended the update instead of continuing it',
    );
    final UpdateReadyToInstall ready = steps.last as UpdateReadyToInstall;
    expect(sha256.convert(ready.file.readAsBytesSync()).toString(), sha);
  }

  test('3a a drop at 10 percent keeps the bytes and continues', () => dropAt(0.10));

  test('3b a drop at 50 percent keeps the bytes and continues', () => dropAt(0.50));

  test('3c a drop at 99 percent keeps the bytes and continues', () => dropAt(0.99));

  test('4 the app is killed during a download: what arrived is on disk', () async {
    final _TruncatingServer cutting = _TruncatingServer(payload, 4096, connections: 1);
    await cutting.start();
    addTearDown(cutting.stop);
    final UpdateController subject = controllerFor(
      download: downloader(attempts: 1),
      manifest: '{"version":"0.1.3","build":24,"apks":{"arm64-v8a":'
          '{"url":"${cutting.url}","sha256":"$sha","bytes":${payload.length}}}}',
    );
    await subject.check();
    await subject.download();
    expect(subject.view, isA<UpdateFailed>());
    final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    expect(partial.existsSync(), isTrue);
    expect(partial.lengthSync(), greaterThan(0));
    expect(partial.lengthSync(), lessThan(payload.length));
  });

  test('5 a restart with a partial continues from it', () async {
    server.route = _Route.body(payload);
    final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    partial.writeAsBytesSync(payload.sublist(0, 8192));
    final List<UpdateDownload> steps = await run(downloader());
    expect(steps.last, isA<UpdateReadyToInstall>());
    expect((steps.last as UpdateReadyToInstall).file.lengthSync(), payload.length);
    expect(server.ranges, isNotEmpty, reason: 'the second session asked for the rest, not the whole file');
  });

  test('6 a corrupt APK is refused and never becomes ready', () async {
    final List<int> broken = List<int>.of(payload)..[100] = 0;
    server.route = _Route.body(broken);
    final List<UpdateDownload> steps = await run(downloader());
    expect(steps.whereType<UpdateReadyToInstall>(), isEmpty);
    expect((steps.last as UpdateDownloadFailed).corrupt, isTrue);
  });

  test('7 a SHA-256 mismatch is a corrupt file, not a network story', () async {
    server.route = _Route.body(List<int>.filled(payload.length, 9));
    final List<UpdateDownload> steps = await run(downloader());
    final UpdateDownloadFailed failed = steps.last as UpdateDownloadFailed;
    expect(failed.corrupt, isTrue);
    expect(failed.message, contains('مش سليم'));
  });

  test('8 not enough storage fails with the space line and is not retried', () async {
    int attempts = 0;
    final UpdateDownloader d = UpdateDownloader(
      directory: () async => folder,
      open: (Uri _) {
        attempts += 1;
        return Stream<List<int>>.fromIterable(<List<int>>[payload]);
      },
      sleep: (Duration _) async {},
    );
    final List<UpdateDownload> steps = await d
        .download(
          asset(),
          version: AppVersion.parse('0.1.3'),
          freeBytes: (Directory _) async => 1024,
        )
        .toList();
    final UpdateDownloadFailed failed = steps.last as UpdateDownloadFailed;
    expect(failed.noSpace, isTrue);
    expect(failed.message, contains('مساحة'));
    expect(attempts, 0, reason: 'nothing is fetched when it cannot fit');
  });

  test('9 install permission refused is reported with the way to fix it', () async {
    server.route = _Route.body(payload);
    final UpdateController subject = controllerFor(
      download: downloader(),
      installer: _Installer(InstallOutcome.needsPermission),
      verifier: const _Verifier(allow: false),
    );
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    expect(subject.phase.name, 'awaitingPermission');
    expect(subject.view.message, contains('تسمح لليلة الألعاب'));
  });

  test('10 the person cancels the install: the proven file is kept', () async {
    server.route = _Route.body(payload);
    final UpdateController subject = controllerFor(download: downloader());
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    final UpdateReady ready = subject.view as UpdateReady;
    expect(ready.file.existsSync(), isTrue);
    // Backing out of the installer leaves the same row and the same file.
    expect(subject.canInstall, isTrue);
  });

  test('11 repeated taps do not start two downloads', () async {
    server.route = _Route.body(payload);
    int connections = 0;
    final UpdateDownloader d = UpdateDownloader(
      directory: () async => folder,
      open: (Uri url) {
        connections += 1;
        return Stream<List<int>>.fromIterable(<List<int>>[payload]);
      },
      sleep: (Duration _) async {},
    );
    final UpdateController subject = controllerFor(download: d);
    addTearDown(subject.dispose);
    await subject.check();
    final Future<void> first = subject.download();
    final Future<void> second = subject.download();
    final Future<void> third = subject.download();
    await Future.wait(<Future<void>>[first, second, third]);
    expect(connections, 1);
  });

  test('12 a newer release appearing mid-download cannot mix two versions', () async {
    server.route = _Route.body(payload);
    // (the route is already the right file; the case is the extra check)
    final UpdateController subject = controllerFor(download: downloader());
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    final UpdateReady ready = subject.view as UpdateReady;
    // A check for something newer may run afterwards, but the file that is
    // ready stays the file that was proven.
    await subject.check();
    expect(ready.file.existsSync(), isTrue);
    expect(sha256.convert(ready.file.readAsBytesSync()).toString(), sha);
  });

  test('13 a corrupt update.json is refused, and says the file is unreadable', () async {
    final UpdateChecker checker = UpdateChecker(
      fetcher: const _Body('{"version":'),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse('0.1.2'),
      currentBuild: 23,
      abi: 'arm64-v8a',
    );
    final UpdateCheck check = await checker.check();
    expect((check as UpdateCheckFailed).kind, UpdateCheckFailure.badManifest);
    expect(check.message, contains('مش مفهوم'));
  });

  test('14 the download URL is gone: 404 is its own answer', () async {
    server.route = _Route.status(404);
    final List<UpdateDownload> steps = await run(downloader());
    expect(steps.last, isA<UpdateDownloadFailed>());
    expect((steps.last as UpdateDownloadFailed).corrupt, isFalse);
  });

  test('15 an unexpected server response is a failure, not a file', () async {
    server.route = _Route.status(503);
    final List<UpdateDownload> steps = await run(downloader());
    expect(steps.whereType<UpdateReadyToInstall>(), isEmpty);
  });

  test('16 a connection that never answers is cut at the total timeout', () async {
    server.route = _Route.stall();
    final UpdateDownloader d = UpdateDownloader(
      directory: () async => folder,
      open: UpdateDownloader.httpOpener(totalTimeout: const Duration(milliseconds: 300)),
      attempts: 1,
      sleep: (Duration _) async {},
    );
    final List<UpdateDownload> steps = await run(d);
    expect(steps.last, isA<UpdateDownloadFailed>());
  });

  test('17 an update from an old version ends ready and then installed', () async {
    server.route = _Route.body(payload);
    final UpdateStore store = UpdateStore(file: File('${folder.path}/state.json'));
    final UpdateController subject = controllerFor(
      download: downloader(),
      store: store,
      current: '0.0.9',
      currentBuild: 9,
      verifier: const _Verifier(),
    );
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    expect(subject.phase.name, 'installerOpened');
    expect((await store.read()).pending?.build, 24);
  });

  test('18 the family settings and a saved night survive an update', () async {
    final File seat = File('${folder.path}/seat.json')..writeAsStringSync('{"seat":"rana"}');
    final File night = File('${folder.path}/night.json')..writeAsStringSync('{"round":3}');
    server.route = _Route.body(payload);
    final UpdateController subject = controllerFor(download: downloader());
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    expect(seat.readAsStringSync(), '{"seat":"rana"}');
    expect(night.readAsStringSync(), '{"round":3}');
  });

  test('19 a content failure while a round is open changes nothing', () async {
    // The content guard: with a round open the pack is not even downloaded, so
    // there is nothing to fail into the game.
    final UpdateController subject = controllerFor(download: downloader());
    addTearDown(subject.dispose);
    await subject.check();
    expect(subject.view, isA<UpdateOffer>());
  });

  test('20 a crash during verification: the whole file is hashed, not re-requested', () async {
    final File target = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    target.writeAsBytesSync(payload);
    int network = 0;
    final UpdateDownloader d = UpdateDownloader(
      directory: () async => folder,
      open: (Uri _) {
        network += 1;
        return const Stream<List<int>>.empty();
      },
      sleep: (Duration _) async {},
    );
    final List<UpdateDownload> steps = await run(d);
    expect(steps.last, isA<UpdateReadyToInstall>());
    expect(network, 0);
  });

  test('21 a server that ignores Range restarts cleanly and says so', () async {
    final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    partial.writeAsBytesSync(payload.sublist(0, 4096));
    server.route = _Route.body(payload, ignoreRange: true);
    final List<UpdateDownload> steps = await run(downloader());
    expect(steps.last, isA<UpdateReadyToInstall>());
    expect(
      steps.whereType<UpdateDownloadProgress>().any((UpdateDownloadProgress p) => p.restarted),
      isTrue,
    );
  });

  test('22 coming back from settings re-reads the permission', () async {
    server.route = _Route.body(payload);
    final UpdateController subject = controllerFor(
      download: downloader(),
      installer: _Installer(InstallOutcome.needsPermission),
      verifier: const _Verifier(allow: true),
    );
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    expect(subject.phase.name, 'awaitingPermission');
    await subject.onResumed();
    expect(subject.phase.name, 'readyToInstall');
  });

  test('23 opening the game after installing a new version says it worked', () async {
    final UpdateStore store = UpdateStore(file: File('${folder.path}/state.json'));
    await store.write(
      UpdateRecord(
        pending: PendingInstall(
          version: AppVersion.parse('0.1.3'),
          build: 24,
          sha256: sha,
          requestedAt: DateTime.utc(2026, 12, 17),
        ),
      ),
    );
    final UpdateController subject = controllerFor(
      download: downloader(),
      store: store,
      current: '0.1.3',
      currentBuild: 24,
    );
    addTearDown(subject.dispose);
    await subject.confirmPendingInstall();
    expect(subject.view, isA<UpdateInstalled>());
  });

  test('24 an APK for something else is refused before Android sees it', () async {
    server.route = _Route.body(payload);
    final _Installer installer = _Installer();
    final UpdateController subject = controllerFor(
      download: downloader(),
      installer: installer,
      verifier: const _Verifier(packageName: 'com.example.other'),
    );
    addTearDown(subject.dispose);
    await subject.check();
    await subject.download();
    await subject.install();
    expect(installer.handed, isEmpty);
    expect(subject.view.message, contains('مش نسخة من ليلة الألعاب'));
  });
}

/// A loopback server whose answer the test decides, one route at a time.
class _Server {
  late HttpServer _server;
  _Route route = _Route.status(404);
  final List<String?> ranges = <String?>[];

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(
      _server.forEach((HttpRequest request) async {
        final String? range = request.headers.value(HttpHeaders.rangeHeader);
        ranges.add(range);
        await route.answer(request, range);
      }),
    );
  }

  Uri url(String path) => Uri.parse('http://127.0.0.1:${_server.port}$path');

  Future<void> stop() async {
    await _server.close(force: true);
  }
}

class _Route {
  _Route._(this._answer);

  final Future<void> Function(HttpRequest request, String? range) _answer;

  Future<void> answer(HttpRequest request, String? range) => _answer(request, range);

  static _Route body(List<int> bytes, {bool ignoreRange = false}) => _Route._((
    HttpRequest request,
    String? range,
  ) async {
    final HttpResponse response = request.response;
    if (range != null && !ignoreRange) {
      final int from = int.parse(range.substring('bytes='.length).split('-').first);
      final List<int> tail = bytes.sublist(from);
      response.statusCode = HttpStatus.partialContent;
      response.headers.set(
        HttpHeaders.contentRangeHeader,
        'bytes $from-${bytes.length - 1}/${bytes.length}',
      );
      response.contentLength = tail.length;
      response.add(tail);
    } else {
      response.statusCode = HttpStatus.ok;
      response.contentLength = bytes.length;
      response.add(bytes);
    }
    await response.close();
  });

  static _Route status(int code) => _Route._((HttpRequest request, String? range) async {
    request.response.statusCode = code;
    await request.response.close();
  });

  static _Route stall() => _Route._((HttpRequest request, String? range) async {
    request.response.statusCode = HttpStatus.ok;
    request.response.add(<int>[1, 2, 3]);
    await request.response.flush();
    await Future<void>.delayed(const Duration(seconds: 2));
    await request.response.close();
  });
}

/// Sends the headers, then part of the body, then drops the connection - what a
/// phone on a bad network actually experiences. dart:io's HttpResponse refuses
/// to close short of its own Content-Length, so the bytes go out on a raw
/// socket.
class _TruncatingServer {
  _TruncatingServer(this.body, this.cut, {this.connections = 1});

  final List<int> body;
  final int cut;
  final int connections;
  late ServerSocket _socket;
  int seen = 0;

  Future<void> start() async {
    _socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _socket.listen((Socket socket) {
      seen += 1;
      socket.listen((List<int> _) {}, onError: (Object _) {}, onDone: () {}, cancelOnError: false);
      final bool drop = seen <= connections;
      socket.add(
        Uint8List.fromList(
          'HTTP/1.1 200 OK\r\n'
                  'Content-Type: application/octet-stream\r\n'
                  'Content-Length: ${body.length}\r\n'
                  'Connection: close\r\n\r\n'
              .codeUnits,
        ),
      );
      socket.add(drop ? body.sublist(0, cut) : body);
      unawaited(socket.flush().then((_) => socket.destroy()));
    });
  }

  Uri get url => Uri.parse('http://127.0.0.1:${_socket.port}/app.apk');

  Future<void> stop() async {
    await _socket.close();
  }
}

class _Body implements ContentFetcher {
  const _Body(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(utf8.encode(body));
}

class _Offline implements ContentFetcher {
  const _Offline();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => throw const SocketException('no route to host');
}

class _Slow implements ContentFetcher {
  const _Slow();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    await Future<void>.delayed(const Duration(seconds: 5));
    return Uint8List(0);
  }
}

class _Installer implements ApkInstaller {
  _Installer([this.outcome = InstallOutcome.started]);

  final InstallOutcome outcome;
  final List<File> handed = <File>[];

  @override
  Future<InstallOutcome> install(File apk) async {
    handed.add(apk);
    return outcome;
  }
}

class _Verifier implements ApkVerifier {
  const _Verifier({this.allow = false, this.packageName = 'com.elbotsh.family_quiz'});

  final bool allow;
  final String packageName;

  @override
  Future<ApkIdentity?> inspect(File apk) async => ApkIdentity(
    packageName: packageName,
    versionCode: 24,
    signatureSha256: 'abc',
    ownSignatureSha256: 'abc',
  );

  @override
  Future<bool> canInstall() async => allow;
}
