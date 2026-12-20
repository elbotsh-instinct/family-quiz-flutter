import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// The content fetch will meet a cross-host redirect in production: the index is
/// moving to a release asset, and a release asset answers 302 to
/// release-assets.githubusercontent.com with a signed, expiring url before the
/// bytes start.
///
/// The fetcher follows redirects by hand and refuses any hop that is not secure,
/// which is the right shape. These cases make it tested rather than merely
/// right, because the first time it goes wrong it goes wrong on his phone during
/// a family game.
///
/// What is real here: a socket, dart:io's HttpClient, a 302 with a Location
/// header, the hand-rolled follow, the bytes and their length. What is not: TLS.
/// A loopback https server would need a certificate the client trusts, and
/// teaching production code to trust a test certificate is a worse trade than
/// testing the rule on loopback, where `isSecureDownloadUrl` allows http for the
/// same reason it exists - the host is this machine. The cross-host hop below is
/// a real change of host (127.0.0.1 to localhost), and the refusal case is a hop
/// to a host that is not secure by any reading.
class _RealSockets extends HttpOverrides {
  // Empty on purpose: an override that overrides nothing answers with the real
  // client, so nothing here can be satisfied by the test harness's fake 400.
}

Future<T> withRealSockets<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealSockets());

/// What the origin answers with, per path. Top level so the listener registered
/// in setUp can call it without depending on declaration order.
String _locationFor(String path, {required int assetPort}) {
  switch (path) {
    case '/cross-host':
      // A different host and a different port: exactly what a release asset
      // does, minus TLS.
      return 'http://localhost:$assetPort/content.zip';
    case '/downgrade':
      return 'http://example.test/content.zip';
    default:
      return '';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final Uint8List payload = Uint8List.fromList(List<int>.generate(9000, (int i) => (i * 7) % 256));
  late HttpServer origin;
  late HttpServer asset;
  final List<String> wire = <String>[];

  setUp(() async {
    wire.clear();
    asset = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    asset.listen((HttpRequest request) {
      wire.add('asset ${request.uri.path}');
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.binary
        ..headers.contentLength = payload.length
        ..add(payload);
      unawaited(request.response.close());
    });
    origin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    origin.listen((HttpRequest request) {
      wire.add('origin ${request.uri.path}');
      request.response.statusCode = HttpStatus.found;
      request.response.headers.set(
        HttpHeaders.locationHeader,
        _locationFor(request.uri.path, assetPort: asset.port),
      );
      unawaited(request.response.close());
    });
  });

  tearDown(() async {
    await origin.close(force: true);
    await asset.close(force: true);
  });

  Uri originUrl(String path) => Uri.parse('http://127.0.0.1:${origin.port}$path');

  test('a redirect to another host is followed and the bytes land', () async {
    final Uint8List bytes = await withRealSockets(
      () => const HttpClientContentFetcher().fetch(originUrl('/cross-host')),
    );

    expect(bytes.length, payload.length);
    expect(bytes, orderedEquals(payload));
    expect(
      wire,
      <String>['origin /cross-host', 'asset /content.zip'],
      reason: 'the follow has to be a real second request, not a cached body',
    );
  });

  test('a redirect that leaves the secure set is refused before it is followed', () async {
    await withRealSockets(() async {
      await expectLater(
        const HttpClientContentFetcher().fetch(originUrl('/downgrade')),
        throwsA(
          isA<ContentPackException>().having(
            (ContentPackException e) => e.message,
            'message',
            contains('http://example.test'),
          ),
        ),
      );
    });
    expect(wire, <String>['origin /downgrade'], reason: 'the refused hop never went on the wire');
  });

  test('a redirect with no Location is refused rather than retried', () async {
    await withRealSockets(() async {
      await expectLater(
        const HttpClientContentFetcher().fetch(originUrl('/no-location')),
        throwsA(isA<ContentPackException>()),
      );
    });
  });
}
