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

import '../support/painted.dart';
import '../support/test_harness.dart';

/// The panel where the family actually meets it: inside the home screen, among
/// the three modes, at the size the tablet and the phones use.
const String _shotDir = String.fromEnvironment('SHOT_DIR');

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

  final Map<String, UpdateView> states = <String, UpdateView>{
    'offer': UpdateOffer(offer),
    'downloading': const UpdateDownloading(
      received: 9400000,
      total: 24991045,
      bytesPerSecond: 2400000,
      eta: Duration(seconds: 7),
    ),
    'installed': UpdateInstalled(AppVersion.parse('0.2.1')),
  };

  const String installedVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '0.2.0',
  );

  for (final MapEntry<String, UpdateView> entry in states.entries) {
    if ((entry.key == 'installed') != (installedVersion == '0.2.1')) {
      continue;
    }
    testWidgets('the home screen with the update row in ${entry.key}', (
      WidgetTester tester,
    ) async {
      final _Shown controller = _Shown(entry.value, offer: offer);
      addTearDown(controller.dispose);
      tester.view.physicalSize = const Size(824, 1830);
      // ignore: unused_local_variable
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: key, child: FamilyQuizApp(state: state, updates: controller)),
      );
      await tester.pumpAndSettle();
      // The update row lives in the settings sheet the gear opens, so the
      // picture that shows it in place starts from the real home screen and
      // presses that gear, exactly as a parent would.
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      // The sheet opens at the top; the update row is below the switches and
      // the what's-new card, so scroll the sheet down to it.
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -260));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectPainted(tester, key, reason: '${entry.key} painted an empty sheet');
      if (_shotDir.isEmpty) {
        return;
      }
      final RenderRepaintBoundary boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final ui.Image shot = await boundary.toImage(pixelRatio: 2);
        final ByteData? data = await shot.toByteData(format: ui.ImageByteFormat.png);
        shot.dispose();
        Directory(_shotDir).createSync(recursive: true);
        File('$_shotDir/home-${entry.key}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
