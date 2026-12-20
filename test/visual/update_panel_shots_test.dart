import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/content/content_pack_store.dart' show ContentFetcher;
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_state.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/update_section.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/painted.dart';
import '../support/test_harness.dart';

/// One picture per state of the update panel, at the phone size the family
/// actually plays on.
///
/// Run with a directory to keep them:
///
///     flutter test --dart-define=SHOT_DIR=/tmp/shots test/visual/update_panel_shots_test.dart
///
/// Without SHOT_DIR the test still renders every state - a state that throws
/// while laying out is a defect whether or not anyone is looking at the PNG - and
/// writes nothing.
const String _shotDir = String.fromEnvironment('SHOT_DIR');

/// A controller that shows a chosen state, so a picture can be taken of a state
/// the app only reaches after a download that takes a minute.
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

  final UpdateView _shown;
  final UpdateAvailable? _offer;

  @override
  UpdateView get view => _shown;

  @override
  UpdatePhase get phase => _shown.phase;

  @override
  UpdateAvailable? get offer => _offer;

  @override
  bool get busy => _shown is UpdateChecking || _shown is UpdateDownloading;

  @override
  DateTime? get lastCheckAt => DateTime(2026, 12, 17, 1, 40);

  // The row's own visibility rule belongs to the controller, and a picture of a
  // state is a picture of a state that is on screen. Without this the variant A
  // rule reads the base's quiet field, answers "nothing to say" for every state
  // photographed here, and every shot comes out empty - which is what happened
  // between the variant A commit and this line.
  @override
  bool get rowVisible => true;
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
  // In setUpAll, not in the test body: loading fonts notifies the system-fonts
  // listener, which schedules a frame, and a frame scheduled inside a test body
  // is still pending when that test ends.
  setUpAll(loadTestFonts);

  final File apk = File('/tmp/family-quiz-abc123.apk');
  const String sha = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  final UpdateAvailable offer = UpdateAvailable(
    current: AppVersion.parse('0.2.0'),
    latest: AppVersion.parse('0.2.1'),
    build: 25,
    asset: UpdateAsset(
      url: Uri.parse('https://example.test/app-arm64-v8a-release.apk'),
      sha256: sha,
      bytes: 24991045,
    ),
    abi: 'arm64-v8a',
    publishedAt: DateTime(2026, 12, 16, 21, 5),
    notes: const ReleaseNotes(
      highlights: <String>['شاشة تحديثات جديدة'],
      fixes: <String>['إصلاح التحميل اللي كان بيقف في النص'],
    ),
  );

  final Map<String, UpdateView> states = <String, UpdateView>{
    'up-to-date': UpdateCurrent(AppVersion.parse('0.2.0')),
    'update-available': UpdateOffer(offer),
    'downloading': const UpdateDownloading(
      received: 9400000,
      total: 24991045,
      bytesPerSecond: 2400000,
      eta: Duration(seconds: 7),
    ),
    'paused': const UpdatePaused(received: 9400000, total: 24991045),
    'verifying': const UpdateDownloading(received: 24991045, total: 24991045, verifying: true),
    'ready': UpdateReady(AppVersion.parse('0.2.1'), file: apk),
    'needs-permission': UpdateReady(
      AppVersion.parse('0.2.1'),
      file: apk,
      step: InstallStep.needsPermission,
    ),
    'failed': const UpdateFailed(
      'التحميل وقف في النص، جرّب تاني',
      kind: UpdateFailureKind.network,
    ),
    'installed': UpdateInstalled(AppVersion.parse('0.2.1')),
    'failed-no-space': const UpdateFailed(
      'محتاجين مساحة إضافية عشان نكمّل التحديث',
      kind: UpdateFailureKind.noSpace,
      noSpace: true,
    ),
  };

  /// The four phone sizes the family actually uses, and a text scale on top of
  /// the smallest one: Arabic at 320 wide with large text is where a panel like
  /// this overflows.
  const Map<String, (Size, double)> sizes = <String, (Size, double)>{
    '320x568': (Size(320, 568), 1.0),
    '320x568-text130': (Size(320, 568), 1.3),
    '360x800': (Size(360, 800), 1.0),
    '412x915': (Size(412, 915), 1.0),
    '800x1280': (Size(800, 1280), 1.0),
  };

  for (final MapEntry<String, (Size, double)> size in sizes.entries) {
  testWidgets('every update state renders at ${size.key}', (WidgetTester tester) async {
    tester.view.physicalSize = size.value.$1;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = size.value.$2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final MapEntry<String, UpdateView> entry in states.entries) {
      final GlobalKey key = GlobalKey();
      final _Shown controller = _Shown(entry.value, offer: offer);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          // A Material ancestor, because text without one is drawn with the
          // debug underlines and the picture would show the framework's warning
          // instead of the panel.
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(
              key: key,
              child: Scaffold(
                backgroundColor: AppColors.ink,
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.hairline),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: UpdateSection(controller: controller),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '${entry.key} threw while laying out');
      // The state has to be on the screen, not merely laid out: this is the
      // assertion that was missing while every shot in this file was blank.
      await expectPainted(tester, key, reason: '${size.key}-${entry.key} painted an empty card');

      if (_shotDir.isEmpty) {
        continue;
      }
      final RenderRepaintBoundary boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image shot = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
        shot.dispose();
        Directory(_shotDir).createSync(recursive: true);
        File('$_shotDir/${size.key}-${entry.key}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    // Take the tree down and let the scheduler settle, so a frame callback this
    // test registered cannot fire inside the next test in the same process.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  }
}
