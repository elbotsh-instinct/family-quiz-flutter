import 'dart:io';
import 'dart:typed_data';

import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real pack, served over loopback, measured byte by byte.
///
/// This is the case that says whether the split actually works on the content
/// that ships: two publishes of `family-quiz-bank`, the second one changing three
/// categories and no pictures, the way 17 December's second publish did. The
/// server counts what it handed over, so the number in the report is a
/// measurement rather than the client's own account of itself.
///
/// Gated on two directories rather than skipped silently: it needs the split of
/// two real publishes on disk, which only the release machine has.
///   CONTENT_SPLIT_V1=/tmp/split CONTENT_SPLIT_V2=/tmp/split2 flutter test ...
class _RealSockets extends HttpOverrides {}

Future<T> withRealSockets<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealSockets());

class _PackSite {
  _PackSite(this.root);

  /// Swapped between publishes, the way a release replaces the published files.
  Directory root;
  late HttpServer server;
  final List<String> asked = <String>[];
  final Map<String, int> sent = <String, int>{};

  int get bytesSent => sent.values.fold<int>(0, (int sum, int n) => sum + n);

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String path = request.uri.path.startsWith('/')
          ? request.uri.path.substring(1)
          : request.uri.path;
      asked.add(path);
      final File file = File('${root.path}/$path');
      if (!file.existsSync()) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      sent[path] = (sent[path] ?? 0) + bytes.length;
      request.response.contentLength = bytes.length;
      request.response.add(bytes);
      await request.response.close();
    });
  }

  Uri get manifestUrl => Uri.parse('http://127.0.0.1:${server.port}/content-v2.json');

  Future<void> stop() => server.close(force: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final String? first = Platform.environment['CONTENT_SPLIT_V1'];
  final String? second = Platform.environment['CONTENT_SPLIT_V2'];

  test(
    'the real pack: the first publish lands whole, the next one lands only the '
    'three categories that changed',
    () async {
      final Directory client = await Directory.systemTemp.createTemp('real-content');
      addTearDown(() {
        if (client.existsSync()) {
          client.deleteSync(recursive: true);
        }
      });
      final _PackSite site = _PackSite(Directory(first!));
      await site.start();
      addTearDown(site.stop);

      IncrementalContentStore store() => IncrementalContentStore(
        root: client,
        fetcher: const HttpClientContentFetcher(),
        manifestUrl: site.manifestUrl,
      );

      // 1. A phone with nothing: everything that is not already on it.
      final IncrementalRun whole = await withRealSockets(store().update);
      final int firstBytes = site.bytesSent;
      // ignore: avoid_print
      print(
        'FIRST_RUN bytes=$firstBytes categories=${whole.fetchedCategories.length} '
        'images=${whole.fetchedImages} version=${whole.version} failures=${whole.failures.length}',
      );
      expect(whole.failures, isEmpty);
      expect(whole.fetchedCategories.length, 21);
      expect(whole.version, 'v547');
      expect(whole.fetchedImages, greaterThan(200), reason: 'every picture, once');

      final AssembledBank? before = await store().assembled();
      expect(before!.questions, 5774);
      expect(before.categories, 21);

      // 2. The next publish: three categories edited, no picture touched.
      site.root = Directory(second!);
      site.asked.clear();
      site.sent.clear();

      final IncrementalRun delta = await withRealSockets(store().update);
      final int secondBytes = site.bytesSent;
      // ignore: avoid_print
      print(
        'SECOND_RUN bytes=$secondBytes fetched=${delta.fetchedCategories} '
        'unchanged=${delta.unchangedCategories} images=${delta.fetchedImages} '
        'version=${delta.version} asked=${site.asked}',
      );

      expect(delta.fetchedCategories, <String>['c18', 'c19', 'c20']);
      expect(delta.unchangedCategories, 18);
      expect(delta.fetchedImages, 0, reason: 'no picture changed in this publish');
      expect(site.asked, <String>[
        'content-v2.json',
        'q/c18.json',
        'q/c19.json',
        'q/c20.json',
      ], reason: 'the index and three category files, nothing else');
      expect(delta.bytesFetched, secondBytes);
      // The three files plus the index. Anything near the pack size means the
      // split did not work, whatever the client believes.
      expect(secondBytes, lessThan(130000));
      expect(
        secondBytes * 50,
        lessThan(firstBytes),
        reason: 'the delta is a small fraction of the whole pack, not most of it',
      );
      expect(delta.version, 'v548');

      final AssembledBank? after = await store().assembled();
      expect(after!.version, 'v548');
      expect(after.questions, 5771, reason: 'three questions were removed in the third category');
      expect(after.droppedForMissingPictures, 0);
    },
    skip: first == null || second == null
        ? 'set CONTENT_SPLIT_V1 and CONTENT_SPLIT_V2 to the split of two real publishes'
        : false,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
