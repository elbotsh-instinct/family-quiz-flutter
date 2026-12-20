import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/app/app.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/check_schedule.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_state.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_harness.dart';

/// The update cycle as a frame sequence, rendered from the real widget tree.
///
/// This is a simulation and says so on every frame: the states are driven by
/// hand, so what the pictures show is the panel's own motion and layout, not a
/// phone downloading over a network. A real download on a device would add
/// network jitter, which is the one thing this cannot show.
const String _frameDir = String.fromEnvironment('FRAME_DIR');
const int _fps = 15;

/// The cycle crosses two app launches: everything up to the installer is the
/// old build, and the success state is only reachable from the new one, whose
/// own version pill must read the new version. So the frames are rendered in
/// two passes and the second one is compiled as the new version.
const String _segment = String.fromEnvironment('SEGMENT', defaultValue: 'before');

class _Shown extends UpdateController {
  _Shown(this._shown, {this._offer})
    : super(
        checker: UpdateChecker(
          fetcher: const _Dead(),
          manifestUrl: Uri.parse('https://example.test/update.json'),
          current: AppVersion.parse('0.2.0'),
          currentBuild: 24,
        ),
        downloader: UpdateDownloader(
          directory: () async => Directory.systemTemp,
          open: (Uri _) => const Stream<List<int>>.empty(),
        ),
        installer: const _Installer(),
        current: AppVersion.parse('0.2.0'),
        currentBuild: 24,
      );

  UpdateView _shown;
  final UpdateAvailable? _offer;

  void show(UpdateView next) {
    _shown = next;
    notifyListeners();
  }

  @override
  UpdateView get view => _shown;

  @override
  UpdatePhase get phase => _shown.phase;

  @override
  UpdateAvailable? get offer => _offer;

  @override
  DateTime? get lastCheckAt => DateTime(2026, 12, 17, 1, 40);

  @override
  Future<void> checkQuietly({CheckReason reason = CheckReason.launch}) async {}
}

class _Dead implements ContentFetcher {
  const _Dead();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List(0);
}

class _Installer implements ApkInstaller {
  const _Installer();

  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}

void main() {
  late AppState state;

  setUpAll(() async {
    state = await prepareTestApp();
  });

  final UpdateAvailable offer = UpdateAvailable(
    current: AppVersion.parse('0.2.0'),
    latest: AppVersion.parse('0.2.1'),
    build: 25,
    asset: UpdateAsset(
      url: Uri.parse('https://example.test/app-arm64-v8a-release.apk'),
      sha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      bytes: 24991045,
    ),
    abi: 'arm64-v8a',
    publishedAt: DateTime(2026, 12, 16, 21, 5),
    notes: const ReleaseNotes(
      highlights: <String>['شاشة تحديثات جديدة'],
      fixes: <String>['إصلاح التحميل اللي كان بيقف في النص'],
    ),
  );

  testWidgets('the update cycle, frame by frame', (WidgetTester tester) async {
    final _Shown controller = _Shown(const UpdateChecking(), offer: offer);
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final File apk = File('${Directory.systemTemp.path}/cycle-0.2.1.apk')
      ..writeAsBytesSync(Uint8List(1024));
    addTearDown(() {
      if (apk.existsSync()) {
        apk.deleteSync();
      }
    });

    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Stack(
          alignment: Alignment.topLeft,
          children: <Widget>[
            FamilyQuizApp(state: state, updates: controller),
            // On every frame, in the app's own type, so no frame can be mistaken
            // for a recording of a real phone.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 6,
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    'محاكاة · simulated, not a phone',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      color: Color(0x88F3E7D3),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // Into the sheet, where the row lives, and scrolled to it.
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    const int total = 24991045;
    final List<UpdateView> timeline = <UpdateView>[
      for (int i = 0; i < 6; i++) const UpdateChecking(),
      for (int i = 0; i < 6; i++) UpdateOffer(offer),
      for (int i = 0; i < 30; i++)
        UpdateDownloading(
          received: (total * (i + 1) / 30).round(),
          total: total,
          bytesPerSecond: 2400000,
          eta: Duration(seconds: ((30 - i) * 0.23).round() + 1),
        ),
      for (int i = 0; i < 5; i++)
        const UpdateDownloading(received: total, total: total, verifying: true),
      for (int i = 0; i < 6; i++) UpdateReady(AppVersion.parse('0.2.1'), file: apk),
      // The installer step holds longer than a cross-fade needs, so the change
      // of message and button is seen settled and not only mid-fade.
      for (int i = 0; i < 7; i++)
        UpdateReady(AppVersion.parse('0.2.1'), file: apk, step: InstallStep.started),
      for (int i = 0; i < 9; i++) UpdateInstalled(AppVersion.parse('0.2.1')),
    ];
    // The installed frames start here; the first pass stops before them.
    final int installedFrom = timeline.length - 9;
    final int first = _segment == 'after' ? installedFrom : 0;
    final int last = _segment == 'after' ? timeline.length : installedFrom;

    // Only touch the disk when a directory was asked for: on a plain
    // `flutter test` there is no FRAME_DIR, and creating '' throws.
    if (_frameDir.isNotEmpty) {
      Directory(_frameDir).createSync(recursive: true);
    }
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    // Settle on the first state of this pass before capturing, so the first
    // frame is that state rather than a cross-fade from the one before it.
    controller.show(timeline[first]);
    // Let the sheet finish sliding and the card finish resizing before the
    // first frame: an opening frame caught mid-transition reads as a broken
    // layout, and the first second is the one people look at.
    for (int settle = 0; settle < 10; settle++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    for (int i = first; i < last; i++) {
      controller.show(timeline[i]);
      await tester.pump(const Duration(milliseconds: 1000 ~/ _fps));
      if (_frameDir.isEmpty) {
        continue;
      }
      await tester.runAsync(() async {
        final ui.Image shot = await boundary.toImage(pixelRatio: 1);
        final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
        shot.dispose();
        File('$_frameDir/frame-${i.toString().padLeft(4, '0')}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    expect(tester.takeException(), isNull);
    expect(timeline.length, greaterThan(60));
  });
}
