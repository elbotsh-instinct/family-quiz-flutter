import 'dart:async';
import 'dart:io';

import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:flutter_test/flutter_test.dart';

/// The updater is the one thing that has to work: one download, then everything
/// else is online. A server that goes quiet, or a redirect that leaves https,
/// used to leave it waiting forever or following anywhere it was told.
void main() {
  late HttpServer server;

  tearDown(() async {
    await server.close(force: true);
  });

  Future<List<int>> drain(Stream<List<int>> stream) async {
    final List<int> bytes = <int>[];
    await for (final List<int> chunk in stream) {
      bytes.addAll(chunk);
    }
    return bytes;
  }

  test('a body that stalls is abandoned', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.add(<int>[1, 2, 3]);
      await request.response.flush();
      await Future<void>.delayed(const Duration(seconds: 3));
      await request.response.close();
    });

    final ApkStreamOpener open = UpdateDownloader.httpOpener(
      idleTimeout: const Duration(milliseconds: 300),
    );
    await expectLater(
      drain(open(Uri.parse('http://127.0.0.1:${server.port}/app.apk'))),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('a download that keeps trickling is cut at the total timeout', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      request.response.statusCode = HttpStatus.ok;
      for (int i = 0; i < 30; i += 1) {
        request.response.add(List<int>.filled(8, 7));
        await request.response.flush();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await request.response.close();
    });

    final ApkStreamOpener open = UpdateDownloader.httpOpener(
      idleTimeout: const Duration(seconds: 5),
      totalTimeout: const Duration(milliseconds: 400),
    );
    await expectLater(
      drain(open(Uri.parse('http://127.0.0.1:${server.port}/app.apk'))),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('a redirect out of https is refused', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      request.response.statusCode = HttpStatus.found;
      request.response.headers.set(HttpHeaders.locationHeader, 'http://example.test/app.apk');
      await request.response.close();
    });

    final ApkStreamOpener open = UpdateDownloader.httpOpener();
    await expectLater(
      drain(open(Uri.parse('http://127.0.0.1:${server.port}/app.apk'))),
      throwsA(isA<HttpException>()),
    );
  });

  test('a redirect to another address on this machine is followed', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      if (request.uri.path == '/final') {
        request.response.statusCode = HttpStatus.ok;
        request.response.add(<int>[9, 8, 7]);
        await request.response.close();
        return;
      }
      request.response.statusCode = HttpStatus.movedTemporarily;
      request.response.headers.set(HttpHeaders.locationHeader, '/final');
      await request.response.close();
    });

    final ApkStreamOpener open = UpdateDownloader.httpOpener();
    final List<int> bytes = await drain(open(Uri.parse('http://127.0.0.1:${server.port}/app.apk')));
    expect(bytes, <int>[9, 8, 7]);
  });
}
