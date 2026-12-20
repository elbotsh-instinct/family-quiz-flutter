import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/content/content_version.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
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
  group('version format', () {
    test('a letter suffix sorts after the bare number and before the next one', () {
      ContentVersion v(String raw) => ContentVersion.tryParse(raw)!;
      expect(v('v451').number, 451);
      expect(v('v99').compareTo(v('v451')), lessThan(0));
      expect(v('v441').compareTo(v('v441c')), lessThan(0));
      expect(v('v441a').compareTo(v('v441c')), lessThan(0));
      expect(v('v441c').compareTo(v('v442')), lessThan(0));
      expect(v('v441c').compareTo(v('v441c')), 0);
      expect(ContentVersion.tryParse('vNext'), isNull);
      expect(ContentVersion.tryParse('../v441'), isNull);
      expect(ContentVersion.tryParse('v441C'), isNull);
    });
  });

  group('the check', () {
    test('a bank whose version carries a letter can still find a newer pack', () async {
      final Uint8List bytes = pack();
      final ContentCheck check = await checker(manifestJson(bytes), current: 'v441c').check();
      expect(check, isA<ContentAvailable>());
    });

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

      expect(subject.view, isA<UpdateInstalled>());
      expect(subject.view, isNotNull);
      expect(subject.view!.message, contains('هتظهر لما تفتح اللعبة تاني'));
      expect(File('${temp.path}/content/v452/bank.json').existsSync(), isTrue);
    });

    // This used to assert the opposite: a launch-time failure left the view
    // quiet, so nothing on any screen said the check had failed. The row it
    // would have said it on lives in the settings sheet and nowhere else, so
    // saying nothing only ever hid the failure from the person looking at an
    // old bank version.
    test('a failed launch-time check is recorded for the settings row', () async {
      final ContentUpdater subject = updater(
        '',
        failure: const ContentPackException('الشبكة قطعت'),
      );
      addTearDown(subject.dispose);

      await subject.run();

      expect(subject.view, isA<UpdateFailed>());
      expect(subject.view!.message, contains('ما قدرناش نفحص'));
    });

    test('a corrupt pack leaves nothing installed and says so in settings', () async {
      final Uint8List good = pack();
      // Same length, one byte different: only the hash can catch this, which is
      // exactly the failure a byte-count check would wave through.
      final Uint8List tampered = Uint8List.fromList(good)..[good.length ~/ 2] ^= 0xFF;
      final ContentUpdater subject = updater(manifestJson(good), bytes: tampered);
      addTearDown(subject.dispose);

      await subject.run();

      // Nothing is installed and the pack is not activated, but the failure is
      // recorded: a corrupt pack that says nothing is a bank that never moves.
      expect(subject.view, isA<UpdateFailed>());
      expect(Directory('${temp.path}/content/v452').existsSync(), isFalse);
    });
  });
}
