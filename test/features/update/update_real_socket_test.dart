import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real client, in a zone of its own.
///
/// `flutter_test` installs a process-wide `HttpOverrides` that answers every
/// request with a fake 400 and never opens a connection. That is a fact about
/// the harness, and an earlier version of this file asserted it: it cleared the
/// override by assigning `HttpOverrides.global = null`, which is state shared by
/// everything in the isolate, and the case then went red on one CI run and
/// passed on the same head with nothing changed. A guard that leans on the
/// harness cannot be trusted either way, so nothing here asserts on the
/// framework.
///
/// This zone replaces the override for the work inside it and nothing else. The
/// base [HttpOverrides.createHttpClient] is the real `dart:io` client, so no
/// request in this file can be answered by the harness, and no case can inherit
/// what another case did.
class _RealSockets extends HttpOverrides {
  // Deliberately empty: an override that overrides nothing answers every request
  // with the real client, which is the whole point. Adding a member here would
  // put a fake back in front of the downloader.
}

Future<T> withRealSockets<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealSockets());

/// The downloader against a server this file owns, on loopback.
///
/// Every case binds an `HttpServer` on `127.0.0.1:0`, so the coverage is the
/// real path - a socket, an `HttpClient`, a response code, bytes on disk and a
/// hash - with the runner's network out of it: nothing here leaves the machine,
/// and nothing depends on a host being reachable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<int> payload = List<int>.generate(16 * 1024, (int i) => (i * 3) % 251);
  final String sha = sha256.convert(payload).toString();
  late Directory folder;
  late HttpServer server;

  /// Every request that reached this file's own server, as "METHOD path range".
  /// This is the proof that a request went on the wire, and the resume case
  /// reads the range back out of it.
  final List<String> wire = <String>[];

  /// True means this server answers 400 to everything: a server refusing the
  /// download. The test clears it, which is the half of the scenario that has to
  /// keep working.
  bool refuse = false;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('real-socket');
    wire.clear();
    refuse = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String? range = request.headers.value(HttpHeaders.rangeHeader);
      wire.add('${request.method} ${request.uri.path}${range == null ? '' : ' $range'}');
      if (refuse) {
        request.response.statusCode = HttpStatus.badRequest;
        request.response.contentLength = 0;
        await request.response.close();
        return;
      }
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

  Future<List<UpdateDownload>> run() => withRealSockets(
    () => downloader().download(asset(), version: AppVersion.parse('0.1.3')).toList(),
  );

  List<File> apks() =>
      folder.listSync().whereType<File>().where((File f) => f.path.endsWith('.apk')).toList();

  test('a server that answers 400 fails the download, and the same downloader '
      'finishes the file once the 400 is cleared', () async {
    refuse = true;

    final List<UpdateDownload> refused = await run();

    expect(
      refused.last,
      isA<UpdateDownloadFailed>(),
      reason: 'a 400 is a failure: not a hang, and not a pass',
    );
    final UpdateDownloadFailed failed = refused.last as UpdateDownloadFailed;
    expect(
      failed.reason,
      contains('400'),
      reason: 'the code survives into the reason, so a log can name what happened',
    );
    expect(
      failed.corrupt,
      isFalse,
      reason: 'nothing arrived, so this is "we never got it", not "the file is wrong"',
    );
    expect(wire, isNotEmpty, reason: 'the request reached this server, so the 400 is real');
    expect(
      refused.whereType<UpdateReadyToInstall>(),
      isEmpty,
      reason: 'no step ever claimed a file was ready to install',
    );
    for (final File left in apks()) {
      expect(
        left.lengthSync(),
        0,
        reason:
            'the attempt opens the file before the bytes arrive, so what is left is empty, '
            'never a partial that could pass for a download',
      );
    }
    final int whileRefusing = wire.length;

    refuse = false;

    final List<UpdateDownload> cleared = await run();

    expect(
      cleared.last,
      isA<UpdateReadyToInstall>(),
      reason: 'the same downloader, once the server stops refusing',
    );
    final File file = (cleared.last as UpdateReadyToInstall).file;
    expect(sha256.convert(file.readAsBytesSync()).toString(), sha);
    expect(
      wire.length,
      greaterThan(whileRefusing),
      reason: 'the retry after the 400 is a new request on the wire',
    );
  });

  test('a full download over a real socket ends in a verified file', () async {
    final List<UpdateDownload> steps = await run();

    expect(steps.last, isA<UpdateReadyToInstall>());
    final File file = (steps.last as UpdateReadyToInstall).file;
    expect(sha256.convert(file.readAsBytesSync()).toString(), sha);
    expect(wire, <String>['GET /app.apk'], reason: 'one request, and no range on it');
  });

  test('a resume asks for the byte it stopped at, over a real socket', () async {
    File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk')
        .writeAsBytesSync(payload.sublist(0, 5000));

    final List<UpdateDownload> steps = await run();

    expect(wire, <String>[
      'GET /app.apk bytes=5000-',
    ], reason: 'the server saw the range, so the download really resumed');
    expect(steps.last, isA<UpdateReadyToInstall>());
    expect(
      sha256.convert((steps.last as UpdateReadyToInstall).file.readAsBytesSync()).toString(),
      sha,
      reason: 'the tail was appended to the bytes already on disk',
    );
  });
}
