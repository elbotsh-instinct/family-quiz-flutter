import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

/// The downloader against a real socket, not a fake opener.
///
/// This exists because of a defect that was reported and then explained: a test
/// that drove the downloader through `httpOpener` got `HttpException: HTTP 400`
/// while the server recorded no request at all. The cause was the test harness,
/// not the downloader - `flutter_test` installs an `HttpOverrides` that answers
/// every request with a fake 400 and never opens a connection, which is why the
/// server saw nothing. The first case below proves it by binding a plain
/// `ServerSocket` and asserting it receives bytes once the override is cleared;
/// the rest keep the real path honest.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<int> payload = List<int>.generate(16 * 1024, (int i) => (i * 3) % 251);
  final String sha = sha256.convert(payload).toString();
  late Directory folder;
  late HttpServer server;
  final List<String?> ranges = <String?>[];

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('real-socket');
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

  /// flutter_test answers every HTTP request with a fake 400 and never opens a
  /// connection. Clearing the override is what makes a real socket possible.
  void realSockets() {
    HttpOverrides.global = null;
  }

  test('the harness fakes a 400, and clearing it puts the request on the wire', () async {
    final ServerSocket raw = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final List<String> wire = <String>[];
    raw.listen((Socket socket) {
      socket.listen((List<int> data) {
        wire.add(String.fromCharCodes(data));
        socket.destroy();
      });
    });
    addTearDown(raw.close);
    final UpdateDownloader subject = downloader();

    // With the harness override in place: no bytes on the wire, and a 400 that
    // looks exactly like a server refusing the download.
    Object? harnessError;
    try {
      await subject.open(Uri.parse('http://127.0.0.1:${raw.port}/app.apk')).toList();
    } catch (error) {
      harnessError = error;
    }
    expect(harnessError, isA<HttpException>());
    expect('$harnessError', contains('400'));
    expect(wire, isEmpty, reason: 'the 400 came from the harness, not from a server');

    realSockets();
    Object? realError;
    try {
      await subject.open(Uri.parse('http://127.0.0.1:${raw.port}/app.apk')).toList();
    } catch (error) {
      realError = error;
    }
    expect(wire, isNotEmpty, reason: 'the same opener does reach a real socket');
    expect('$realError', isNot(contains('400')));
  });

  test('a full download over a real socket ends in a verified file', () async {
    realSockets();
    final List<UpdateDownload> steps = await downloader()
        .download(asset(), version: AppVersion.parse('0.1.3'))
        .toList();

    expect(steps.last, isA<UpdateReadyToInstall>());
    final File file = (steps.last as UpdateReadyToInstall).file;
    expect(sha256.convert(file.readAsBytesSync()).toString(), sha);
    expect(ranges, <String?>[null]);
  });

  test('a resume asks for the byte it stopped at, over a real socket', () async {
    realSockets();
    File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk')
        .writeAsBytesSync(payload.sublist(0, 5000));

    final List<UpdateDownload> steps = await downloader()
        .download(asset(), version: AppVersion.parse('0.1.3'))
        .toList();

    expect(ranges, <String?>['bytes=5000-'], reason: 'the server saw the range');
    expect(steps.last, isA<UpdateReadyToInstall>());
    expect(
      sha256.convert((steps.last as UpdateReadyToInstall).file.readAsBytesSync()).toString(),
      sha,
      reason: 'the tail was appended to the bytes already on disk',
    );
  });
}
