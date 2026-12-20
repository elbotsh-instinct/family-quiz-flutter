import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:family_quiz/core/content/content_checker.dart';
import 'package:family_quiz/core/content/content_pack_store.dart';
import 'package:family_quiz/core/theme/app_theme.dart';
import 'package:family_quiz/core/theme/tokens.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:family_quiz/features/update/content_updater.dart';
import 'package:family_quiz/features/update/update_controller.dart';
import 'package:family_quiz/features/update/update_section.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/painted.dart';
import '../support/test_harness.dart';

/// What the merged row looks like when the thing it is reporting on is the
/// question bank rather than the app.
///
///     flutter test --dart-define=SHOT_DIR=/tmp/shots test/visual/content_row_shots_test.dart
const String _shotDir = String.fromEnvironment('SHOT_DIR');

class _Dead implements ContentFetcher {
  const _Dead();

  @override
  Future<Uint8List> fetch(
    Uri url, {
    void Function(int received, int? total)? onProgress,
    int? maxBytes,
  }) async => Uint8List(0);
}

class _NoInstall implements ApkInstaller {
  const _NoInstall();

  @override
  Future<InstallOutcome> install(File apk) async => InstallOutcome.started;
}

/// A content updater frozen on one view, so a state the app reaches only after
/// a real download can be photographed.
class _ShownContent extends ContentUpdater {
  _ShownContent(this._shown)
    : super(
        checker: ContentChecker(
          fetcher: const _Dead(),
          manifestUrl: Uri.parse('https://example.test/content.json'),
          currentVersion: 'v501',
        ),
        store: ContentPackStore(root: Directory.systemTemp, fetcher: const _Dead()),
      );

  final UpdateView? _shown;

  @override
  UpdateView? get view => _shown;
}

UpdateController _appQuiet() => UpdateController(
  current: AppVersion.parse('0.2.4'),
  checker: UpdateChecker(
    fetcher: const _Dead(),
    manifestUrl: Uri.parse('https://example.test/update.json'),
    current: AppVersion.parse('0.2.4'),
    abi: 'arm64-v8a',
  ),
  downloader: UpdateDownloader(
    directory: () async => Directory.systemTemp,
    open: (Uri _) => const Stream<List<int>>.empty(),
  ),
  installer: const _NoInstall(),
  rowStyle: UpdateRowStyle.onlyWhenThereIsNews,
);

void main() {
  setUpAll(() async {
    await loadTestImages();
    await loadTestFonts();
  });

  final Map<String, UpdateView?> cases = <String, UpdateView?>{
    'content-downloading': const UpdateDownloading(
      received: 380000,
      total: 1200000,
      label: 'بننزّل الأسئلة الجديدة',
    ),
    'content-installed': const UpdateInstalled(
      null,
      sentence: 'نزلت أسئلة جديدة (v548) · هتظهر لما تفتح اللعبة تاني',
    ),
    'content-failed': const UpdateFailed(
      'ما قدرناش نفحص الأسئلة الجديدة · بنلعب بالبنك اللي معانا',
      kind: UpdateFailureKind.network,
    ),
  };

  testWidgets('the content line, inside the update card', (WidgetTester tester) async {
    for (final MapEntry<String, UpdateView?> entry in cases.entries) {
      final UpdateController app = _appQuiet();
      final ContentUpdater content = _ShownContent(entry.value);
      final GlobalKey key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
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
                        child: UpdateSection(controller: app, content: content),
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
      await expectPainted(tester, key, reason: '${entry.key} painted an empty card');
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
        File('$_shotDir/${entry.key}.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
      app.dispose();
      content.dispose();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
