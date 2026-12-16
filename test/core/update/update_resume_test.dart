import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

/// A download that is cut off partway must continue from the bytes already on
/// disk, and the file it ends up with must be the file the manifest describes.
///
/// Real HTTP server, real socket, real file: the first attempt stops after half
/// the body the way a phone losing signal stops, the second one asks for the
/// rest with a `Range` header and the server answers 206. The proof is the hash
/// of the file on disk at the end, not a header that was seen on the way.
void main() {
  late HttpServer server;
  late Uint8List payload;
  late String sha;
  late Directory folder;
  final List<String?> rangesSeen = <String?>[];

  setUp(() async {
    rangesSeen.clear();
    payload = Uint8List.fromList(List<int>.generate(8 * 1024 * 1024, (int i) => (i * 31) % 251));
    sha = sha256.convert(payload).toString();
    folder = await Directory.systemTemp.createTemp('update-resume');

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String? range = request.headers.value(HttpHeaders.rangeHeader);
      rangesSeen.add(range);
      final HttpResponse response = request.response;
      if (range != null && range.startsWith('bytes=')) {
        final int from = int.parse(range.substring('bytes='.length).split('-').first);
        final List<int> tail = payload.sublist(from);
        response.statusCode = HttpStatus.partialContent;
        response.headers
            .set(HttpHeaders.contentRangeHeader, 'bytes $from-${payload.length - 1}/${payload.length}');
        response.contentLength = tail.length;
        response.add(tail);
      } else {
        response.statusCode = HttpStatus.ok;
        response.contentLength = payload.length;
        response.add(payload);
      }
      await response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
  });

  test('a dropped transfer continues from the bytes already on disk', () async {
    final Uri url = Uri.parse('http://127.0.0.1:${server.port}/app-release.apk');
    final UpdateAsset asset = UpdateAsset(url: url, sha256: sha, bytes: payload.length);
    const int cutAt = 1024 * 1024;

    // The first attempt: it reads part of the file and the connection dies,
    // which is what the downloader sees on a phone that loses signal.
    //
    // The payload is 8 MB against a 1 MB cut on purpose. At 2 MB the server
    // delivered the whole file in fewer chunks than the cut needed, so the
    // "dropped" attempt left a COMPLETE file on disk - and the retry then asked
    // for `bytes=<length>-`, which a real server answers 416. That is the bug
    // this fixture now avoids reproducing by accident.
    Stream<List<int>> drops(Uri target) async* {
      final HttpClient client = HttpClient();
      final HttpClientRequest request = await client.getUrl(target);
      final HttpClientResponse response = await request.close();
      int seen = 0;
      await for (final List<int> chunk in response) {
        seen += chunk.length;
        yield chunk;
        if (seen >= cutAt) {
          client.close(force: true);
          throw const SocketException('connection lost');
        }
      }
      client.close();
    }

    Future<ApkRangeResponse> resumes(Uri target, int from) async {
      final HttpClient client = HttpClient();
      final HttpClientRequest request = await client.getUrl(target);
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=$from-');
      final HttpClientResponse response = await request.close();
      return ApkRangeResponse(
        honoured: response.statusCode == HttpStatus.partialContent,
        bytes: response.map((List<int> chunk) => chunk).transform(
              StreamTransformer<List<int>, List<int>>.fromHandlers(
                handleData: (List<int> chunk, EventSink<List<int>> sink) => sink.add(chunk),
                handleDone: (EventSink<List<int>> sink) {
                  client.close();
                  sink.close();
                },
                handleError: (Object error, StackTrace stack, EventSink<List<int>> sink) {
                  client.close();
                  sink.addError(error, stack);
                },
              ),
            ),
      );
    }

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: drops,
      openFrom: resumes,
    );

    final List<UpdateDownload> steps =
        await downloader.download(asset, version: AppVersion.parse('0.1.11')).toList();

    final List<UpdateDownloadFailed> failures = steps.whereType<UpdateDownloadFailed>().toList();
    expect(failures, isEmpty, reason: failures.map((UpdateDownloadFailed f) => f.reason).join(' / '));

    final UpdateReadyToInstall ready = steps.whereType<UpdateReadyToInstall>().single;
    final List<int> written = await ready.file.readAsBytes();
    expect(written.length, payload.length);
    expect(sha256.convert(written).toString(), sha,
        reason: 'the resumed file has to be the file the manifest describes');

    expect(rangesSeen.length, 2, reason: 'one dropped attempt, then one resume');
    expect(rangesSeen.first, isNull, reason: 'the first attempt asks for the whole file');
    expect(rangesSeen.last, isNotNull, reason: 'the second attempt asks for the rest');
    final int from = int.parse(rangesSeen.last!.substring('bytes='.length).split('-').first);
    expect(from, greaterThan(0), reason: 'it resumes from the bytes already on disk, not from zero');
  });

  test('a server that ignores the range restarts cleanly instead of corrupting the file', () async {
    final Uri url = Uri.parse('http://127.0.0.1:${server.port}/app-release.apk');
    final UpdateAsset asset = UpdateAsset(url: url, sha256: sha, bytes: payload.length);

    // A partial that is the right length but the wrong bytes, as a file left by
    // a transfer that was mangled rather than cut.
    final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    await partial.writeAsBytes(Uint8List(cutAtLength));

    Stream<List<int>> plain(Uri target) async* {
      final HttpClient client = HttpClient();
      final HttpClientRequest request = await client.getUrl(target);
      final HttpClientResponse response = await request.close();
      await for (final List<int> chunk in response) {
        yield chunk;
      }
      client.close();
    }

    // A range request answered with 200 and the whole body, which is what a
    // server without range support does.
    Future<ApkRangeResponse> ignoresRange(Uri target, int from) async {
      final HttpClient client = HttpClient();
      final HttpClientRequest request = await client.getUrl(target);
      final HttpClientResponse response = await request.close();
      return ApkRangeResponse(
        honoured: false,
        bytes: response.map((List<int> chunk) => chunk).transform(
              StreamTransformer<List<int>, List<int>>.fromHandlers(
                handleData: (List<int> chunk, EventSink<List<int>> sink) => sink.add(chunk),
                handleDone: (EventSink<List<int>> sink) {
                  client.close();
                  sink.close();
                },
              ),
            ),
      );
    }

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: plain,
      openFrom: ignoresRange,
    );

    final List<UpdateDownload> steps =
        await downloader.download(asset, version: AppVersion.parse('0.1.11')).toList();
    final UpdateReadyToInstall ready = steps.whereType<UpdateReadyToInstall>().single;
    final List<int> written = await ready.file.readAsBytes();
    expect(sha256.convert(written).toString(), sha,
        reason: 'a restarted download is still a whole file');

    // And it says so. A bar that falls back to zero in silence is what the
    // broken updater looked like, and the person pressing the button cannot
    // tell the two apart.
    expect(
      steps.whereType<UpdateDownloadProgress>().any((UpdateDownloadProgress p) => p.restarted),
      isTrue,
      reason: 'the restart from zero has to be visible, not silent',
    );
  });

  test('a partial for a version the manifest no longer offers is deleted, the current one kept', () async {
    final Uri url = Uri.parse('http://127.0.0.1:${server.port}/app-release.apk');
    final UpdateAsset asset = UpdateAsset(url: url, sha256: sha, bytes: payload.length);
    final File current = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    final File stale = File('${folder.path}/family-quiz-aaaaaaaaaaaa.apk');
    final File stale2 = File('${folder.path}/family-quiz-bbbbbbbbbbbb.apk');
    final File other = File('${folder.path}/notes.txt');
    await current.writeAsBytes(Uint8List(1000));
    await stale.writeAsBytes(Uint8List(2000));
    await stale2.writeAsBytes(Uint8List(3000));
    await other.writeAsString('keep me');

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: (Uri target) => const Stream<List<int>>.empty(),
      openFrom: (Uri target, int from) async =>
          const ApkRangeResponse(honoured: true, bytes: Stream<List<int>>.empty()),
    );
    final int freed = await downloader.cleanStale(asset);

    expect(freed, 5000, reason: 'it reports what it removed');
    expect(current.existsSync(), isTrue, reason: 'the file for the offered version is never removed');
    expect(stale.existsSync(), isFalse);
    expect(stale2.existsSync(), isFalse);
    expect(other.existsSync(), isTrue, reason: 'nothing outside family-quiz-*.apk is touched');
  });

  test('a complete file on disk is hashed, not re-requested', () async {
    // The 416 case: the app was killed after the last write and before the hash
    // check, so the file on disk IS the whole APK. Asking for `bytes=<length>-`
    // is a request for zero bytes past the end, which a real server answers 416
    // - and that ended the update as a failure with a complete file on the
    // phone and no way out except clearing app data.
    final Directory folder = await Directory.systemTemp.createTemp('upd416');
    addTearDown(() => folder.delete(recursive: true));
    final File target = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    await target.writeAsBytes(payload);
    final UpdateAsset asset = UpdateAsset(
      url: Uri.parse('http://127.0.0.1:1/never-asked'),
      sha256: sha,
      bytes: payload.length,
    );
    int networkCalls = 0;
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: (Uri _) {
        networkCalls += 1;
        throw StateError('the network was asked for a file that is already complete');
      },
      openFrom: (Uri uri, int from) async {
        networkCalls += 1;
        throw StateError('the network was asked for a file that is already complete');
      },
    );
    final List<UpdateDownload> steps =
        await downloader.download(asset, version: AppVersion.parse('0.1.11')).toList();
    final UpdateReadyToInstall ready = steps.whereType<UpdateReadyToInstall>().single;
    expect(await ready.file.readAsBytes(), payload);
    expect(networkCalls, 0, reason: 'a complete file must not touch the network');
    expect(steps.whereType<UpdateDownloadFailed>(), isEmpty);
  });
}

const int cutAtLength = 512 * 1024;
