import 'dart:io';

import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// A download that stops moving, or that is answered with a redirect out of
/// https, has to end by itself. Before this, the fetcher waited forever on a
/// server that went quiet and followed a redirect wherever it pointed.
void main() {
  late HttpServer server;

  tearDown(() async {
    await server.close(force: true);
  });

  test('a body that stalls is abandoned at the idle timeout', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final HttpResponse response = request.response;
      response.statusCode = HttpStatus.ok;
      response.add(<int>[1, 2, 3, 4]);
      await response.flush();
      // Then nothing at all, which is what a dropped mobile connection looks
      // like after the headers arrived.
      await Future<void>.delayed(const Duration(seconds: 3));
      await response.close();
    });

    const HttpClientContentFetcher fetcher = HttpClientContentFetcher(
      idleTimeout: Duration(milliseconds: 300),
    );
    await expectLater(
      fetcher.fetch(Uri.parse('http://127.0.0.1:${server.port}/content.zip')),
      throwsA(isA<ContentPackException>()),
    );
  });

  test('a download that keeps trickling is cut at the total timeout', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final HttpResponse response = request.response;
      response.statusCode = HttpStatus.ok;
      for (int i = 0; i < 30; i += 1) {
        response.add(List<int>.filled(16, 7));
        await response.flush();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await response.close();
    });

    const HttpClientContentFetcher fetcher = HttpClientContentFetcher(
      idleTimeout: Duration(seconds: 5),
      totalTimeout: Duration(milliseconds: 400),
    );
    await expectLater(
      fetcher.fetch(Uri.parse('http://127.0.0.1:${server.port}/content.zip')),
      throwsA(isA<ContentPackException>()),
    );
  });

  test('a redirect out of https is refused before the body is read', () async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      request.response.statusCode = HttpStatus.found;
      request.response.headers.set(HttpHeaders.locationHeader, 'http://example.test/content.zip');
      await request.response.close();
    });

    await expectLater(
      const HttpClientContentFetcher().fetch(
        Uri.parse('http://127.0.0.1:${server.port}/content.zip'),
      ),
      throwsA(
        isA<ContentPackException>().having(
          (ContentPackException e) => e.message,
          'message',
          contains('https'),
        ),
      ),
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

    final List<int> bytes = await const HttpClientContentFetcher().fetch(
      Uri.parse('http://127.0.0.1:${server.port}/content.zip'),
    );
    expect(bytes, <int>[9, 8, 7]);
  });
}
