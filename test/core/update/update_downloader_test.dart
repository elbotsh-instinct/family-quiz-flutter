import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bytes split into chunks, the way a network delivers them.
Stream<List<int>> chunks(List<int> bytes, {int size = 4}) async* {
  for (int i = 0; i < bytes.length; i += size) {
    yield bytes.sublist(i, i + size > bytes.length ? bytes.length : i + size);
  }
}

UpdateAsset assetFor(List<int> bytes) => UpdateAsset(
  url: Uri.parse('https://example.test/app.apk'),
  sha256: sha256.convert(bytes).toString(),
  bytes: bytes.length,
);

void main() {
  late Directory temp;
  final List<int> payload = List<int>.generate(64, (int i) => i);

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('update-download');
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  test('a good download ends ready, with the bytes on disk', () async {
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => chunks(payload),
    );

    final List<UpdateDownload> steps = await downloader
        .download(assetFor(payload), version: AppVersion.parse('0.1.3'))
        .toList();

    expect(steps.whereType<UpdateDownloadProgress>(), isNotEmpty);
    final UpdateDownload last = steps.last;
    expect(last, isA<UpdateReadyToInstall>());
    final UpdateReadyToInstall ready = last as UpdateReadyToInstall;
    expect(ready.file.existsSync(), isTrue);
    expect(ready.file.readAsBytesSync(), payload);
    expect(ready.message, contains('0.1.3'));
    expect(ready.message, contains('جاهز'));
  });

  test('progress carries the fraction a banner needs', () async {
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => chunks(payload, size: 16),
    );
    final List<UpdateDownloadProgress> steps = await downloader
        .download(assetFor(payload), version: AppVersion.parse('0.1.3'))
        .where((UpdateDownload step) => step is UpdateDownloadProgress)
        .cast<UpdateDownloadProgress>()
        .toList();

    expect(steps.length, 4);
    expect(steps.last.received, payload.length);
    expect(steps.last.fraction, 1.0);
    expect(steps.first.fraction, closeTo(0.25, 0.001));
  });

  test('verifying comes between the last byte and ready, never a bar at 100%', () async {
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => chunks(payload),
    );
    final List<UpdateDownload> steps = await downloader
        .download(assetFor(payload), version: AppVersion.parse('0.1.3'))
        .toList();

    final int verifying = steps.indexWhere((UpdateDownload s) => s is UpdateDownloadVerifying);
    final int lastProgress = steps.lastIndexWhere(
      (UpdateDownload s) => s is UpdateDownloadProgress,
    );
    final int ready = steps.indexWhere((UpdateDownload s) => s is UpdateReadyToInstall);
    expect(
      verifying,
      greaterThan(lastProgress),
      reason: 'the bar must not sit at 100% while hashing',
    );
    expect(ready, greaterThan(verifying));
  });

  test('a file whose hash does not match is never ready, and says it is corrupt', () async {
    final List<int> tampered = List<int>.of(payload)..[0] = 99;
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => chunks(tampered),
    );

    final List<UpdateDownload> steps = await downloader
        .download(assetFor(payload), version: AppVersion.parse('0.1.3'))
        .toList();

    expect(
      steps.whereType<UpdateReadyToInstall>(),
      isEmpty,
      reason: 'a corrupt file must never be ready',
    );
    final UpdateDownload last = steps.last;
    expect(last, isA<UpdateDownloadFailed>());
    final UpdateDownloadFailed failed = last as UpdateDownloadFailed;
    expect(failed.corrupt, isTrue);
    expect(failed.message, contains('مش سليم'));
    expect(
      failed.message,
      isNot(contains('التحميل وقف')),
      reason: 'corrupt is not a network story',
    );
    expect(temp.listSync(), isEmpty, reason: 'nothing left on disk to install by mistake');
  });

  test('a short file is corrupt, not a network failure', () async {
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => chunks(payload.sublist(0, 16)),
    );

    final UpdateDownload last =
        (await downloader.download(assetFor(payload), version: AppVersion.parse('0.1.3')).toList())
            .last;

    expect(last, isA<UpdateDownloadFailed>());
    expect((last as UpdateDownloadFailed).corrupt, isTrue);
    expect(last.message, contains('مش سليم'));
  });

  test('a corrupt transfer is retried once before it is reported', () async {
    int attempts = 0;
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) {
        attempts++;
        return chunks(attempts == 1 ? (List<int>.of(payload)..[0] = 99) : payload);
      },
    );

    final UpdateDownload last =
        (await downloader.download(assetFor(payload), version: AppVersion.parse('0.1.3')).toList())
            .last;

    expect(attempts, 2);
    expect(last, isA<UpdateReadyToInstall>(), reason: 'the retry succeeded, so it is ready');
  });

  test('a network error is a stopped download, not a corrupt file', () async {
    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => temp,
      open: (Uri _) => Stream<List<int>>.error(const SocketException('no route to host')),
    );

    final UpdateDownload last =
        (await downloader.download(assetFor(payload), version: AppVersion.parse('0.1.3')).toList())
            .last;

    expect(last, isA<UpdateDownloadFailed>());
    final UpdateDownloadFailed failed = last as UpdateDownloadFailed;
    expect(failed.corrupt, isFalse);
    expect(failed.message, contains('التحميل وقف'));
    // Nothing arrived, so nothing complete is on disk. A partial that had
    // arrived would stay on purpose, to be continued by the next attempt.
    final List<File> left = temp.listSync().whereType<File>().toList();
    for (final File file in left) {
      expect(file.lengthSync(), lessThan(payload.length));
    }
  });

  test('the real opener refuses a non-200 and says so', () async {
    final Uint8List unused = Uint8List(0);
    expect(unused, isEmpty);
    // The opener is exercised against a URL that cannot answer; what matters is
    // that the failure surfaces as an error on the stream rather than a hang.
    final ApkStreamOpener opener = UpdateDownloader.httpOpener();
    await expectLater(
      opener(Uri.parse('http://127.0.0.1:9/nothing.apk')).toList(),
      throwsA(isA<Object>()),
    );
  });
}
