import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fetcher implements ContentFetcher {
  _Fetcher(this.body, {this.failure, this.bytes});

  final String body;
  final Exception? failure;
  final Uint8List? bytes;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async {
    final Exception? fail = failure;
    if (fail != null) {
      throw fail;
    }
    return bytes ?? Uint8List.fromList(utf8.encode(body));
  }
}

Uint8List pack({String version = 'v452'}) {
  final Archive archive = Archive();
  final List<int> bank = utf8.encode(
    jsonEncode(<String, Object?>{
      'version': version,
      'cats': <Object?>[
        <String, Object?>{
          'name': 'دين',
          'easy': <Object?>[
            <String, Object?>{
              'q': 'س',
              'ch': <String>['أ', 'ب'],
              'a': 'أ',
              'id': 'c01-0001',
            },
          ],
          'medium': <Object?>[],
          'hard': <Object?>[],
        },
      ],
    }),
  );
  archive.addFile(ArchiveFile('bank.json', bank.length, bank));
  final List<int> image = <int>[1, 2, 3];
  archive.addFile(ArchiveFile('img/fl/ae.webp', image.length, image));
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}

String manifestJson(Uint8List bytes, {String version = 'v452'}) => jsonEncode(<String, Object?>{
  'version': version,
  'archive': <String, Object?>{
    'url': 'https://example.test/content-$version.zip',
    'sha256': sha256.convert(bytes).toString(),
    'bytes': bytes.length,
  },
});

ContentChecker checker(String body, {String current = 'v451', Exception? failure}) =>
    ContentChecker(
      fetcher: _Fetcher(body, failure: failure),
      manifestUrl: Uri.parse('https://example.test/content.json'),
      currentVersion: current,
    );

void main() {
  group('version numbers', () {
    test('are compared by their trailing number, not as text', () {
      expect(bankVersionNumber('v451'), 451);
      expect(bankVersionNumber('v99'), 99);
      expect(bankVersionNumber('v99')! < bankVersionNumber('v451')!, isTrue);
      expect(bankVersionNumber('bank-v452'), 452);
      expect(bankVersionNumber('vNext'), isNull);
    });
  });

  group('the check', () {
    test('a newer published pack is available', () async {
      final Uint8List bytes = pack();
      final ContentCheck check = await checker(manifestJson(bytes)).check();
      expect(check, isA<ContentAvailable>());
      expect((check as ContentAvailable).manifest.version, 'v452');
    });

    test('the same version is up to date, and so is an older one', () async {
      final Uint8List bytes = pack();
      expect(await checker(manifestJson(bytes, version: 'v451')).check(), isA<ContentUpToDate>());
      expect(await checker(manifestJson(bytes, version: 'v450')).check(), isA<ContentUpToDate>());
    });

    test('a v99 pack is older than v451, which text comparison gets wrong', () async {
      final Uint8List bytes = pack();
      final ContentCheck check = await checker(manifestJson(bytes, version: 'v99')).check();
      expect(check, isA<ContentUpToDate>());
    });

    test('an unreachable manifest is a failure, not "up to date"', () async {
      final ContentCheck check = await checker(
        '',
        failure: const ContentPackException('الشبكة قطعت'),
      ).check();
      expect(check, isA<ContentCheckFailed>());
    });

    test('a bank version with no number is refused rather than guessed', () async {
      final ContentCheck check = await checker(manifestJson(pack()), current: 'vNext').check();
      expect(check, isA<ContentCheckFailed>());
    });
  });

  group('the updater', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('content-updater');
    });

    tearDown(() async {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    });

    ContentUpdater updater(
      String body, {
      String current = 'v451',
      Exception? failure,
      Uint8List? bytes,
    }) {
      return ContentUpdater(
        checker: ContentChecker(
          fetcher: _Fetcher(body, failure: failure),
          manifestUrl: Uri.parse('https://example.test/content.json'),
          currentVersion: current,
        ),
        store: ContentPackStore(
          root: Directory('${temp.path}/content'),
          fetcher: _Fetcher('', bytes: bytes),
        ),
      );
    }

    test('installs a newer pack and says it arrives next launch', () async {
      final Uint8List bytes = pack();
      final ContentUpdater subject = updater(manifestJson(bytes), bytes: bytes);
      addTearDown(subject.dispose);

      await subject.run();

      expect(subject.view, isA<ContentInstalled>());
      expect(subject.view.message, contains('هتظهر لما تفتح اللعبة تاني'));
      expect(File('${temp.path}/content/v452/bank.json').existsSync(), isTrue);
    });

    test('a failed launch-time check says nothing at all', () async {
      final ContentUpdater subject = updater(
        '',
        failure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(subject.dispose);

      await subject.run();

      expect(subject.view.visible, isFalse, reason: 'a check nobody asked for stays quiet');
      expect(subject.view.message, isEmpty);
    });

    test('a failed manual check does speak', () async {
      final ContentUpdater subject = updater(
        '',
        failure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(subject.dispose);

      await subject.run(announce: true);

      expect(subject.view.visible, isTrue);
      expect(subject.view.message, contains('مش نزل'));
    });

    test('a corrupt pack leaves nothing installed and stays quiet on launch', () async {
      final Uint8List good = pack();
      // Same length, one byte different: only the hash can catch this, which is
      // exactly the failure a byte-count check would wave through.
      final Uint8List tampered = Uint8List.fromList(good)..[good.length ~/ 2] ^= 0xFF;
      final ContentUpdater subject = updater(manifestJson(good), bytes: tampered);
      addTearDown(subject.dispose);

      await subject.run();

      expect(subject.view.visible, isFalse);
      expect(Directory('${temp.path}/content/v452').existsSync(), isFalse);
    });
  });
}
