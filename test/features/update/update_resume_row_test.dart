import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// Coming back to a download must land on the number the person left it at.
///
/// He reported it twice: leave the app for a second during an update, come
/// back, and the update starts again from zero. The bytes were on the phone the
/// whole time and the request that continues them was correct - the row said
/// zero anyway, for as long as the server took to answer, and the first number
/// it showed was 0 rather than what was on disk. On a 44 MB file over mobile
/// data that is indistinguishable from starting over, which is exactly what he
/// said he saw.
///
/// These two tests are the guard: the number is the disk's number before the
/// network is touched, and it is never taken back to zero on the way.
void main() {
  late Directory folder;
  late UpdateAsset asset;
  final List<int> payload = List<int>.generate(8 * 1024 * 1024, (int i) => (i * 31) % 251);
  const int onDisk = 3 * 1024 * 1024;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('update-resume-row');
    final String sha = sha256.convert(payload).toString();
    asset = UpdateAsset(
      url: Uri.parse('https://example.test/app-arm64-v8a-release.apk'),
      sha256: sha,
      bytes: payload.length,
    );
    // The partial a backgrounded download leaves behind: the first 3 MB of the
    // file, written where the downloader looks for it.
    final File partial = File('${folder.path}/family-quiz-${sha.substring(0, 12)}.apk');
    await partial.writeAsBytes(payload.sublist(0, onDisk));
  });

  tearDown(() async {
    if (folder.existsSync()) {
      folder.deleteSync(recursive: true);
    }
  });

  test('the bytes on disk are reported before the server is asked', () async {
    bool asked = false;
    int? reportedAtAskTime;

    Future<ApkRangeResponse> slowServer(Uri url, int from) async {
      asked = true;
      // A real round trip: two hops and a set of headers before the first byte
      // of the body. Long enough for the row to be on screen while it happens.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return const ApkRangeResponse(honoured: true, bytes: Stream<List<int>>.empty());
    }

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: (Uri url) => throw StateError('the whole file must not be asked for'),
      openFrom: slowServer,
      sleep: (Duration _) async {},
    );

    final Completer<void> firstProgress = Completer<void>();
    final StreamSubscription<UpdateDownload> subscription = downloader
        .download(asset, version: AppVersion.parse('0.2.1'))
        .listen((UpdateDownload step) {
          if (step is UpdateDownloadProgress && !firstProgress.isCompleted) {
            reportedAtAskTime = asked ? -1 : step.received;
            firstProgress.complete();
          }
        });
    await firstProgress.future;
    await subscription.cancel();

    expect(
      reportedAtAskTime,
      onDisk,
      reason: 'the row was told ${reportedAtAskTime == -1 ? 'nothing until the server answered' : '$reportedAtAskTime bytes'} '
          'while $onDisk bytes were already on the phone',
    );
  });

  test('a transfer that dies says how much is already on the phone', () async {
    // The phone lost its connection with 3 MB of the file already written. The
    // row has to carry that number: «وقف في النص» with no number, when the
    // bytes are still on the phone, is the same lie as a bar at zero - he only
    // learns he lost nothing after tapping retry.
    Future<ApkRangeResponse> deadConnection(Uri url, int from) async {
      throw const SocketException('connection lost');
    }

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: (Uri url) => throw StateError('the whole file must not be asked for'),
      openFrom: deadConnection,
      sleep: (Duration _) async {},
    );

    final List<UpdateDownload> steps =
        await downloader.download(asset, version: AppVersion.parse('0.2.1')).toList();
    final UpdateDownloadFailed failed = steps.whereType<UpdateDownloadFailed>().single;

    expect(failed.received, onDisk, reason: 'the row has to say how much is already on the phone');
    expect(
      failed.message,
      contains('3.0'),
      reason: 'the line he reads names the bytes he kept, not just that it stopped',
    );
  });

  test('the row starts at the bytes already on disk, not at zero', () async {
    final Completer<ApkRangeResponse> neverAnswers = Completer<ApkRangeResponse>();
    int? askedFrom;

    Future<ApkRangeResponse> hangingServer(Uri url, int from) {
      askedFrom = from;
      return neverAnswers.future;
    }

    final UpdateDownloader downloader = UpdateDownloader(
      directory: () async => folder,
      open: (Uri url) => throw StateError('the whole file must not be asked for'),
      openFrom: hangingServer,
      sleep: (Duration _) async {},
    );
    final UpdateController controller = UpdateController(
      current: AppVersion.parse('0.2.0'),
      currentBuild: 24,
      checker: UpdateChecker(
        fetcher: _Manifest(
          '{"version":"0.2.1","build":25,"apks":{"arm64-v8a":{"url":"${asset.url}",'
          '"sha256":"${asset.sha256}","bytes":${asset.bytes}}}}',
        ),
        manifestUrl: Uri.parse('https://example.test/update.json'),
        current: AppVersion.parse('0.2.0'),
        currentBuild: 24,
        abi: 'arm64-v8a',
        timeout: const Duration(milliseconds: 600),
      ),
      downloader: downloader,
      installer: _Installer(),
    );
    addTearDown(controller.dispose);

    await controller.check();
    expect(controller.view, isA<UpdateOffer>());

    unawaited(controller.download());
    // The row is on screen while the server has not answered yet: this is the
    // moment he is looking at. Waiting for the row to become a download, rather
    // than for a fixed number of event-loop turns, keeps the test honest and
    // stable - the server in this test never answers, so nothing after this
    // point can change the number.
    final Stopwatch waited = Stopwatch()..start();
    while (controller.view is! UpdateDownloading && waited.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    final UpdateView view = controller.view;
    expect(view, isA<UpdateDownloading>());
    expect(askedFrom, onDisk, reason: 'the request continues from the bytes on disk');
    expect(
      (view as UpdateDownloading).received,
      onDisk,
      reason: 'the row said 0 while $onDisk bytes were already on the phone',
    );
  });
}

class _Manifest implements ContentFetcher {
  const _Manifest(this.body);

  final String body;

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List.fromList(utf8.encode(body));
}

class _Installer implements ApkInstaller {
  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}
