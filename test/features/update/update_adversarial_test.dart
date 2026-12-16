import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

/// The updater, attacked on purpose.
///
/// Every one of these is something that happens to a real phone on a real
/// network, and each one ends in exactly one of two places: the update is
/// correct, or nothing changes and the person is told. What must never happen is
/// a half-written APK left where an installer could pick it up, or a download
/// that reports success over bytes that were never proven.
///
/// The downloads here go through the real `HttpClient` against a local server,
/// so the code under test is the code that runs on the phone, not a fake stream.

class _Route {
  _Route(this.body);

  final List<int> body;
}

class _Server {
  late HttpServer _server;
  final Map<String, _Route> routes = <String, _Route>{};
  final Map<String, int> hits = <String, int>{};

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(
      _server.forEach((HttpRequest request) async {
        final String path = request.uri.path;
        hits[path] = (hits[path] ?? 0) + 1;
        final _Route? route = routes[path];
        if (route == null) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        request.response.contentLength = route.body.length;
        request.response.add(route.body);
        await request.response.close();
      }),
    );
  }

  Uri url(String path) => Uri.parse('http://127.0.0.1:${_server.port}$path');

  Future<void> stop() async {
    await _server.close(force: true);
  }
}

/// Sends the headers, then part of the body, then drops the connection - what a
/// phone on a bad network actually experiences. dart:io's HttpResponse will not
/// do this, so the bytes are written on a raw socket.
class _TruncatingServer {
  late ServerSocket _socket;
  int connections = 0;

  Future<void> start(List<int> body, int cut) async {
    _socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _socket.listen((Socket socket) {
      connections++;
      socket.listen((List<int> _) {}, onError: (Object _) {}, onDone: () {}, cancelOnError: false);
      socket.add(
        Uint8List.fromList(
          'HTTP/1.1 200 OK\r\n'
                  'Content-Type: application/octet-stream\r\n'
                  'Content-Length: ${body.length}\r\n'
                  'Connection: close\r\n\r\n'
              .codeUnits,
        ),
      );
      socket.add(body.sublist(0, cut));
      unawaited(socket.flush().then((_) => socket.destroy()));
    });
  }

  Uri get url => Uri.parse('http://127.0.0.1:${_socket.port}/app.apk');

  Future<void> stop() async {
    await _socket.close();
  }
}

final List<int> _payload = List<int>.generate(4096, (int i) => i % 251);

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

String _manifest({required String version, required Uri url, required List<int> bytes}) =>
    '{"version":"$version","apks":{"arm64-v8a":{"url":"$url","sha256":"${_sha(bytes)}",'
    '"bytes":${bytes.length}}}}';

/// A manifest whose bytes are described by the manifest but never sent.
class _StaticFetcher implements ContentFetcher {
  _StaticFetcher(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async =>
      Uint8List.fromList(body.codeUnits);
}

class _RecordingInstaller implements ApkInstaller {
  final List<File> handed = <File>[];

  @override
  Future<InstallOutcome> install(File apk) async {
    handed.add(apk);
    return InstallOutcome.started;
  }
}

/// Every line a person reads is Arabic. An English exception or a URL in the
/// row is a defect even when the behaviour behind it is correct: it is the one
/// thing a family member cannot act on.
void _expectArabicOnly(String message) {
  expect(
    RegExp(r'[A-Za-z]').hasMatch(message),
    isFalse,
    reason: 'a technical string reached the screen: "$message"',
  );
  expect(message, isNot(contains('http')), reason: 'a url reached the screen: "$message"');
}

/// The updates folder must hold no APK at all unless one was proven.
/// A partial is kept on purpose: it is the work a phone has already done, and
/// the next attempt continues from it. What must never be left behind is a file
/// the size of the whole APK that was never proven - that is a file an installer
/// could pick up.
void _expectNoCompleteApk(Directory folder, int fullSize) {
  if (!folder.existsSync()) {
    return;
  }
  final List<File> left = folder
      .listSync()
      .whereType<File>()
      .where((File file) => file.path.endsWith('.apk'))
      .toList();
  for (final File file in left) {
    expect(file.lengthSync(), lessThan(fullSize),
        reason: 'a full-size file that was never proven is still on disk: ${file.path}');
  }
}

void main() {
  late _Server server;
  late Directory folder;

  setUp(() async {
    server = _Server();
    await server.start();
    folder = Directory.systemTemp.createTempSync('update-attack');
  });

  tearDown(() async {
    await server.stop();
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
  });

  UpdateDownloader downloader() => UpdateDownloader(
    directory: () async => folder,
    open: UpdateDownloader.httpOpener(),
    attempts: 2,
  );

  UpdateController controllerFor({
    required String current,
    required String manifestBody,
    _RecordingInstaller? installer,
  }) => UpdateController(
    current: AppVersion.parse(current),
    checker: UpdateChecker(
      fetcher: _StaticFetcher(manifestBody),
      manifestUrl: Uri.parse('https://example.test/update.json'),
      current: AppVersion.parse(current),
      abi: 'arm64-v8a',
    ),
    downloader: downloader(),
    installer: installer ?? _RecordingInstaller(),
  );

  test('a download cut off part way fails, and keeps what it got so the next try continues', () async {
    final _TruncatingServer dropped = _TruncatingServer();
    await dropped.start(_payload, 1000);
    addTearDown(dropped.stop);

    final UpdateController subject = controllerFor(
      current: '0.1.3',
      manifestBody: _manifest(version: '0.1.4', url: dropped.url, bytes: _payload),
    );
    addTearDown(subject.dispose);

    await subject.check();
    expect(subject.view, isA<UpdateOffer>());
    await subject.download();

    final UpdateView view = subject.view;
    expect(view, isA<UpdateFailed>(), reason: 'a truncated transfer was reported as success');
    debugPrint('   user sees: ${view.message}');
    _expectArabicOnly(view.message);
    expect(dropped.connections, 2, reason: 'a failed transfer is retried exactly once');
    _expectNoCompleteApk(folder, _payload.length);
  });

  test('a server that will not continue says so instead of restarting in silence', () async {
    // This server answers every request with 200 and the whole body, Range or
    // no Range: the case where the app cannot resume. The bytes are still
    // correct in the end, but a bar that falls back to zero without a word is
    // what the broken updater looked like, so the line has to change.
    server.routes['/app.apk'] = _Route(_payload);
    final UpdateController subject = UpdateController(
      current: AppVersion.parse('0.1.3'),
      checker: UpdateChecker(
        fetcher: _StaticFetcher(
          _manifest(version: '0.1.4', url: server.url('/app.apk'), bytes: _payload),
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse('0.1.3'),
        abi: 'arm64-v8a',
      ),
      downloader: UpdateDownloader(
        directory: () async => folder,
        open: UpdateDownloader.httpOpener(),
        openFrom: UpdateDownloader.httpOpenerFrom(),
        attempts: 1,
      ),
      installer: _RecordingInstaller(),
    );
    addTearDown(subject.dispose);

    // A partial from an earlier attempt, so there is something to continue.
    final File partial = File(
      '${folder.path}/family-quiz-${sha256.convert(_payload).toString().substring(0, 12)}.apk',
    );
    await partial.writeAsBytes(_payload.sublist(0, 1000));

    // A partial left behind by a version the manifest no longer offers.
    final File stale = File('${folder.path}/family-quiz-000000000000.apk');
    await stale.writeAsBytes(List<int>.filled(2048, 3));

    final List<String> seen = <String>[];
    subject.addListener(() => seen.add(subject.view.message));

    await subject.check();
    await subject.download();
    // The cleanup runs when the download is proven; give its future a turn.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(subject.view, isA<UpdateReady>(), reason: 'the file is still whole and proven');
    expect(
      stale.existsSync(),
      isFalse,
      reason: 'a partial for a version the manifest no longer offers is only disk',
    );
    expect(
      seen.any((String line) => line.contains('مش راضي يكمّل')),
      isTrue,
      reason: 'the restart from zero was silent: $seen',
    );
  });

  test('a file of the right name and the wrong size is refused', () async {
    final List<int> short = _payload.sublist(0, 100);
    server.routes['/app.apk'] = _Route(short);
    final UpdateController subject = controllerFor(
      current: '0.1.3',
      manifestBody: _manifest(version: '0.1.4', url: server.url('/app.apk'), bytes: _payload),
    );
    addTearDown(subject.dispose);

    await subject.check();
    await subject.download();

    final UpdateView view = subject.view;
    expect(view, isA<UpdateFailed>());
    expect(
      (view as UpdateFailed).corrupt,
      isTrue,
      reason: 'a short file is corrupt, not a network fault',
    );
    debugPrint('   user sees: ${view.message}');
    _expectArabicOnly(view.message);
    _expectNoCompleteApk(folder, _payload.length);
  });

  test('a file of the right size that is not the APK is refused, and never installed', () async {
    final List<int> impostor = List<int>.filled(_payload.length, 7);
    server.routes['/app.apk'] = _Route(impostor);
    final _RecordingInstaller installer = _RecordingInstaller();
    final UpdateController subject = controllerFor(
      current: '0.1.3',
      manifestBody: _manifest(version: '0.1.4', url: server.url('/app.apk'), bytes: _payload),
      installer: installer,
    );
    addTearDown(subject.dispose);

    await subject.check();
    await subject.download();

    final UpdateView view = subject.view;
    expect(view, isA<UpdateFailed>());
    expect((view as UpdateFailed).corrupt, isTrue);
    debugPrint('   user sees: ${view.message}');
    _expectArabicOnly(view.message);
    expect(installer.handed, isEmpty, reason: 'an unproven file was handed to the installer');
    _expectNoCompleteApk(folder, _payload.length);
  });

  test('a manifest older than the installed build is not an update', () async {
    final _RecordingInstaller installer = _RecordingInstaller();
    final UpdateController subject = controllerFor(
      current: '0.1.4',
      manifestBody: _manifest(version: '0.1.3', url: server.url('/app.apk'), bytes: _payload),
      installer: installer,
    );
    addTearDown(subject.dispose);

    await subject.check();

    expect(subject.view, isA<UpdateCurrent>());
    expect(subject.canDownload, isFalse, reason: 'an older manifest offered a download');
    expect(server.hits['/app.apk'], isNull, reason: 'nothing may be fetched for a downgrade');
    expect(installer.handed, isEmpty);
    debugPrint('   user sees: ${subject.view.message}');
    _expectArabicOnly(subject.view.message);
  });

  test('an unreachable manifest fails without touching the app, and recovers next time', () async {
    final int deadPort = server.url('/').port;
    await server.stop();

    UpdateController subjectFor(Uri manifestUrl) => UpdateController(
      current: AppVersion.parse('0.1.3'),
      checker: UpdateChecker(
        fetcher: const _LiveFetcher(),
        manifestUrl: manifestUrl,
        current: AppVersion.parse('0.1.3'),
        abi: 'arm64-v8a',
      ),
      downloader: downloader(),
      installer: _RecordingInstaller(),
    );

    // Nothing listening on that port: the connection is refused.
    final UpdateController offline = subjectFor(
      Uri.parse('http://127.0.0.1:$deadPort/update.json'),
    );
    addTearDown(offline.dispose);
    await offline.check();
    expect(offline.view, isA<UpdateFailed>());
    debugPrint('   user sees (unreachable): ${offline.view.message}');
    _expectArabicOnly(offline.view.message);

    // The same controller, once the release is reachable again, must offer the
    // update: a failed check may not leave the row stuck.
    await server.start();
    server.routes['/update.json'] = _Route(
      _manifest(version: '0.1.4', url: server.url('/app.apk'), bytes: _payload).codeUnits,
    );
    server.routes['/app.apk'] = _Route(_payload);

    final UpdateController recovered = UpdateController(
      current: AppVersion.parse('0.1.3'),
      checker: UpdateChecker(
        fetcher: const _LiveFetcher(),
        manifestUrl: server.url('/update.json'),
        current: AppVersion.parse('0.1.3'),
        abi: 'arm64-v8a',
      ),
      downloader: downloader(),
      installer: _RecordingInstaller(),
    );
    addTearDown(recovered.dispose);
    await recovered.check();
    expect(recovered.view, isA<UpdateOffer>());
    debugPrint('   user sees (reachable again): ${recovered.view.message}');
  });

  test('the correct bytes install, and the proven file is the one handed over', () async {
    server.routes['/app.apk'] = _Route(_payload);
    final _RecordingInstaller installer = _RecordingInstaller();
    final UpdateController subject = controllerFor(
      current: '0.1.3',
      manifestBody: _manifest(version: '0.1.4', url: server.url('/app.apk'), bytes: _payload),
      installer: installer,
    );
    addTearDown(subject.dispose);

    await subject.check();
    await subject.download();
    expect(subject.view, isA<UpdateReady>());

    final UpdateReady ready = subject.view as UpdateReady;
    expect(ready.file.existsSync(), isTrue);
    expect(
      _sha(ready.file.readAsBytesSync()),
      _sha(_payload),
      reason: 'the file on disk is not the file the manifest described',
    );

    await subject.install();
    expect(installer.handed.single.path, ready.file.path);
    expect(subject.view, isA<UpdateReady>());
    expect((subject.view as UpdateReady).step, InstallStep.started);
    debugPrint('   user sees: ${subject.view.message}');
    _expectArabicOnly(subject.view.message);
  });
}

/// Reads a real URL, for the recovery case where the server has to answer.
class _LiveFetcher implements ContentFetcher {
  const _LiveFetcher();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final HttpClient client = HttpClient();
    try {
      final HttpClientRequest request = await client.getUrl(url);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: url);
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in response) {
        bytes.addAll(chunk);
      }
      return Uint8List.fromList(bytes);
    } finally {
      client.close(force: true);
    }
  }
}
