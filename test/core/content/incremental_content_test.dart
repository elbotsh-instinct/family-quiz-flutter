import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/bank/bank_loader.dart';
import 'package:family_quiz/core/bank/bank_models.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/incremental_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real client in a zone of its own: `flutter_test` answers every request
/// with a fake 400, and these cases are about what actually went over a socket.
class _RealSockets extends HttpOverrides {}

Future<T> withRealSockets<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealSockets());

/// A published site: files on disk, served over loopback, with a record of every
/// request and every byte sent.
///
/// The record is the point. A test that asserts "only one category was fetched"
/// from the client's own report is the client marking its own homework; this one
/// counts what the server handed over.
class _Site {
  _Site(this.root);

  final Directory root;
  late HttpServer server;

  /// Path to bytes actually written to the response.
  final Map<String, int> sent = <String, int>{};

  /// Every path asked for, in order, refused ones included.
  final List<String> asked = <String>[];

  /// Paths that answer 500 instead of their file.
  final Set<String> refuse = <String>{};

  int get bytesSent => sent.values.fold<int>(0, (int sum, int n) => sum + n);

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest request) async {
      final String path = request.uri.path.startsWith('/')
          ? request.uri.path.substring(1)
          : request.uri.path;
      asked.add(path);
      if (refuse.contains(path)) {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
        return;
      }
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

/// One category as the publisher would write it.
class _Cat {
  _Cat(this.id, this.name, {required this.questions, this.pictures = const <String, String>{}});

  final String id;
  final String name;

  /// The rows, already in the bank's own shape.
  final List<Map<String, Object?>> questions;

  /// ref to the bytes of the picture, so a fixture can control what a picture
  /// weighs without carrying real image files.
  final Map<String, String> pictures;
}

/// Writes one publish: `content-v2.json`, `q/<id>.json`, `img/<sha>.<ext>`.
Future<void> _publish(Directory root, String version, List<_Cat> cats) async {
  await Directory('${root.path}/q').create(recursive: true);
  await Directory('${root.path}/img').create(recursive: true);
  final List<Map<String, Object?>> index = <Map<String, Object?>>[];
  for (final _Cat cat in cats) {
    final Map<String, Object?> images = <String, Object?>{};
    for (final MapEntry<String, String> picture in cat.pictures.entries) {
      final List<int> bytes = utf8.encode('${picture.value}-$version');
      final String sha = sha256.convert(bytes).toString();
      await File('${root.path}/img/$sha.webp').writeAsBytes(bytes);
      images[picture.key] = <String, Object?>{'sha256': sha, 'ext': 'webp', 'bytes': bytes.length};
    }
    // No version in the category file, exactly as the publisher writes it: the
    // file's identity is its hash, and a version field would change every hash
    // on every publish.
    final Map<String, Object?> payload = <String, Object?>{
      'id': cat.id,
      'name': cat.name,
      'images': images,
      'easy': cat.questions,
      'medium': <Object?>[],
      'hard': <Object?>[],
    };
    final List<int> body = utf8.encode(jsonEncode(payload));
    await File('${root.path}/q/${cat.id}.json').writeAsBytes(body);
    index.add(<String, Object?>{
      'id': cat.id,
      'name': cat.name,
      'version': version,
      'bytes': body.length,
      'sha256': sha256.convert(body).toString(),
      'url': 'q/${cat.id}.json',
    });
  }
  await File('${root.path}/content-v2.json').writeAsString(
    jsonEncode(<String, Object?>{
      'format': 2,
      'version': version,
      'imageBase': 'img',
      'categories': index,
    }),
  );
}

Map<String, Object?> _question(
  String id,
  String text, {
  List<String> pictures = const <String>[],
}) => <String, Object?>{
  'id': id,
  'q': text,
  'ch': <String>['أ', 'ب', 'ج', 'د'],
  'a': 'أ',
  'hint': 'تلميح',
  if (pictures.isNotEmpty) 'imgs': pictures,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory siteRoot;
  late Directory clientRoot;
  late _Site site;

  setUp(() async {
    siteRoot = await Directory.systemTemp.createTemp('content-site');
    clientRoot = await Directory.systemTemp.createTemp('content-client');
    site = _Site(siteRoot);
    await site.start();
  });

  tearDown(() async {
    await site.stop();
    if (siteRoot.existsSync()) {
      siteRoot.deleteSync(recursive: true);
    }
    if (clientRoot.existsSync()) {
      clientRoot.deleteSync(recursive: true);
    }
  });

  IncrementalContentStore store() => IncrementalContentStore(
    root: clientRoot,
    fetcher: const HttpClientContentFetcher(),
    manifestUrl: site.manifestUrl,
  );

  test('a phone with nothing takes the whole publish, and the next publish of '
      'one changed category costs one category', () async {
    await _publish(siteRoot, 'v10', <_Cat>[
      _Cat('c01', 'دين', questions: <Map<String, Object?>>[_question('a1', 'سؤال أول')]),
      _Cat('c02', 'تاريخ', questions: <Map<String, Object?>>[_question('b1', 'سؤال تاني')]),
      _Cat('c03', 'جغرافيا', questions: <Map<String, Object?>>[_question('c1', 'سؤال تالت')]),
    ]);

    final IncrementalRun first = await withRealSockets(store().update);

    expect(first.failures, isEmpty);
    expect(first.fetchedCategories, <String>['c01', 'c02', 'c03']);
    expect(first.version, 'v10');
    expect(site.bytesSent, greaterThan(0));

    final AssembledBank? bank = await store().assembled();
    expect(bank, isNotNull);
    expect(bank!.version, 'v10');
    expect(bank.questions, 3);

    // The publish that would have cost 10.7 MB before: one category edited.
    site.asked.clear();
    site.sent.clear();
    final int before = site.bytesSent;
    await _publish(siteRoot, 'v11', <_Cat>[
      _Cat('c01', 'دين', questions: <Map<String, Object?>>[_question('a1', 'سؤال أول')]),
      _Cat('c02', 'تاريخ', questions: <Map<String, Object?>>[_question('b1', 'سؤال تاني معدّل')]),
      _Cat('c03', 'جغرافيا', questions: <Map<String, Object?>>[_question('c1', 'سؤال تالت')]),
    ]);

    final IncrementalRun second = await withRealSockets(store().update);

    expect(second.fetchedCategories, <String>['c02'], reason: 'only the category whose hash moved');
    expect(second.unchangedCategories, 2);
    expect(second.fetchedImages, 0);
    expect(site.asked, <String>[
      'content-v2.json',
      'q/c02.json',
    ], reason: 'the index and one category, and nothing else asked for at all');
    final int secondBytes = site.bytesSent - before;
    expect(secondBytes, second.bytesFetched);
    expect(secondBytes, lessThan(2048), reason: 'one small category, not the pack');
    expect(second.version, 'v11');

    final AssembledBank? merged = await store().assembled();
    expect(merged!.questions, 3);
    expect(merged.json, contains('سؤال تاني معدّل'));
  });

  test('a category the server refuses keeps the version it had, and the bank '
      'claims the oldest one it holds', () async {
    await _publish(siteRoot, 'v20', <_Cat>[
      _Cat('c01', 'دين', questions: <Map<String, Object?>>[_question('a1', 'قديم أ')]),
      _Cat('c02', 'تاريخ', questions: <Map<String, Object?>>[_question('b1', 'قديم ب')]),
    ]);
    await withRealSockets(store().update);

    await _publish(siteRoot, 'v21', <_Cat>[
      _Cat('c01', 'دين', questions: <Map<String, Object?>>[_question('a1', 'جديد أ')]),
      _Cat('c02', 'تاريخ', questions: <Map<String, Object?>>[_question('b1', 'جديد ب')]),
    ]);
    site.refuse.add('q/c02.json');

    final IncrementalRun run = await withRealSockets(store().update);

    expect(run.fetchedCategories, <String>['c01'], reason: 'the one that could be fetched');
    expect(run.failures.keys, <String>['c02']);
    expect(
      run.version,
      'v20',
      reason: 'c02 is still v20, so the app may not claim v21 for the whole bank',
    );

    final AssembledBank? bank = await store().assembled();
    expect(bank!.version, 'v20');
    expect(bank.json, contains('جديد أ'), reason: 'the category that landed is the new one');
    expect(bank.json, contains('قديم ب'), reason: 'the one that failed keeps what it had');
    expect(bank.json, isNot(contains('جديد ب')));
    expect(BankLoader.parse(bank.json).totalQuestions, 2);
  });

  test('a picture that never arrives costs its own questions, not the round, '
      'and is retried on the next run', () async {
    await _publish(siteRoot, 'v30', <_Cat>[
      _Cat(
        'c01',
        'صور وكلمة',
        questions: <Map<String, Object?>>[
          _question('p1', 'بصورة', pictures: <String>['fl/ae']),
          _question('p2', 'من غير صورة'),
        ],
        pictures: <String, String>{'fl/ae': 'picture'},
      ),
    ]);
    final String picturePath =
        'img/${Directory('${siteRoot.path}/img').listSync().whereType<File>().single.uri.pathSegments.last}';
    site.refuse.add(picturePath);

    final IncrementalRun run = await withRealSockets(store().update);

    expect(run.failures, isEmpty, reason: 'the category itself was fine');
    expect(run.failedImages.keys, <String>['fl/ae']);
    final AssembledBank? bank = await store().assembled();
    expect(bank!.droppedForMissingPictures, 1);
    expect(bank.questions, 1, reason: 'the question that needed the picture is left out');
    final QuestionBank parsed = BankLoader.parse(bank.json);
    expect(parsed.totalQuestions, 1);
    expect(parsed.allQuestions.single.id, 'p2');

    // The picture comes back: the next run retries it without re-fetching the
    // category, and the question returns.
    site.refuse.clear();
    site.asked.clear();
    final IncrementalRun retry = await withRealSockets(store().update);
    expect(retry.fetchedCategories, isEmpty);
    expect(retry.fetchedImages, 1);
    expect(site.asked, <String>['content-v2.json', picturePath]);

    final AssembledBank? whole = await store().assembled();
    expect(whole!.droppedForMissingPictures, 0);
    expect(whole.questions, 2);
  });
}
