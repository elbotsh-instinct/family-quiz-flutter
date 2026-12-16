import 'dart:async';
import 'dart:io';

import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// What the update section is showing right now.
@immutable
sealed class UpdateView {
  const UpdateView();

  String get message;
}

/// Nothing has been checked yet. It names the version on the phone without
/// claiming anything about the newest one: "you are on the latest" is a verdict,
/// and a verdict needs a check behind it.
class UpdateIdle extends UpdateView {
  const UpdateIdle(this.version);

  final AppVersion version;

  @override
  String get message => 'بندوّر على تحديث؟ · أنت على $version';
}

class UpdateChecking extends UpdateView {
  const UpdateChecking();

  @override
  String get message => 'بندوّر على تحديث…';
}

class UpdateCurrent extends UpdateView {
  const UpdateCurrent(this.version);

  final AppVersion version;

  /// The version is always named: "مفيش تحديث" without a number leaves whoever
  /// hears it guessing which build is actually on the phone.
  @override
  String get message => 'أنت على آخر نسخة ($version)';
}

class UpdateOffer extends UpdateView {
  const UpdateOffer(this.available);

  final UpdateAvailable available;

  @override
  String get message => available.message;
}

class UpdateDownloading extends UpdateView {
  const UpdateDownloading({
    required this.received,
    required this.total,
    this.verifying = false,
    this.restarted = false,
  });

  final int received;
  final int total;
  final bool verifying;

  /// The server would not continue from the bytes already on disk, so this
  /// download starts again from the beginning. Said out loud: a bar that jumps
  /// back to zero with no explanation is exactly what the old broken updater
  /// looked like, and the person pressing the button cannot tell them apart.
  final bool restarted;

  double get fraction => total == 0 ? 0 : received / total;

  @override
  String get message => verifying
      ? 'بنتأكد من الملف…'
      : restarted
      ? 'السيرفر مش راضي يكمّل التحميل، فبنبدأ من الأول · '
            '${(received / (1024 * 1024)).toStringAsFixed(1)} من '
            '${(total / (1024 * 1024)).toStringAsFixed(1)} ميجا'
      : 'بننزّل التحديث · ${(received / (1024 * 1024)).toStringAsFixed(1)} من '
            '${(total / (1024 * 1024)).toStringAsFixed(1)} ميجا';
}

/// Where the ready state has got to on the phone.
///
/// It is one state with three readings rather than three states, because the
/// file is still there and the button still has to work in all of them: a person
/// who backs out of the installer, or who has to allow installs first, comes
/// back to the same row and needs the same way forward.
enum InstallStep { waiting, started, needsPermission }

class UpdateReady extends UpdateView {
  const UpdateReady(this.version, {required this.file, this.step = InstallStep.waiting});

  final AppVersion version;

  /// The proven file. The install button has nothing to hand over without it.
  final File file;

  final InstallStep step;

  UpdateReady at(InstallStep step) => UpdateReady(version, file: file, step: step);

  @override
  String get message => switch (step) {
    InstallStep.waiting => 'التحديث $version جاهز للتركيب',
    InstallStep.started => 'شاشة التركيب اتفتحت · التحديث $version',
    InstallStep.needsPermission => 'لازم تسمح لليلة الألعاب إنها تركّب تطبيقات، وبعدها اضغط ثبّت',
  };
}

/// The installer refused to start. The file is kept so the retry is one tap.
class UpdateInstallFailed extends UpdateView {
  const UpdateInstallFailed(this.message, {required this.file, required this.version});

  @override
  final String message;

  final File file;
  final AppVersion version;
}

class UpdateFailed extends UpdateView {
  const UpdateFailed(this.message, {this.corrupt = false});

  @override
  final String message;
  final bool corrupt;
}

/// Drives the section: check, download, install, and never claim more than it
/// knows.
///
/// The last step is the phone's, not this class's: [install] hands the proven
/// file to Android and reports only what Android said back. Nothing here says
/// "installed", because nothing here can see that happen.
class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.checker,
    required this.downloader,
    required this.installer,
    required this.current,
  }) {
    _view = UpdateIdle(current);
  }

  final UpdateChecker checker;
  final UpdateDownloader downloader;
  final ApkInstaller installer;
  final AppVersion current;

  late UpdateView _view;
  UpdateCheck? _lastCheck;
  StreamSubscription<UpdateDownload>? _subscription;
  bool _disposed = false;

  /// Whether this download had to start again from zero because the server
  /// would not continue it. Held for the whole attempt so the line stays put
  /// instead of flickering back on the next progress event.
  bool _restartedThisDownload = false;

  UpdateView get view => _view;

  bool get canDownload => _view is UpdateOffer;

  /// True while there is a proven file waiting for the phone's installer.
  bool get canInstall => _view is UpdateReady || _view is UpdateInstallFailed;

  bool get busy => _view is UpdateChecking || _view is UpdateDownloading;

  void _show(UpdateView view) {
    if (_disposed) {
      return;
    }
    _view = view;
    notifyListeners();
  }

  Future<void> check() async {
    if (busy) {
      return;
    }
    _show(const UpdateChecking());
    final UpdateCheck result = await checker.check();
    _lastCheck = result;
    _show(switch (result) {
      UpdateUpToDate() => UpdateCurrent(result.current),
      UpdateAvailable() => UpdateOffer(result),
      UpdateCheckFailed() => UpdateFailed(result.message),
    });
  }

  /// The launch check: it speaks only when there is something to act on.
  ///
  /// A network that is not there leaves the row exactly as it was. A red line on
  /// launch for a check nobody asked for is noise, and the button is still there
  /// for a check they did ask for.
  Future<void> checkQuietly() async {
    if (busy || _view is UpdateReady || _view is UpdateInstallFailed || _view is UpdateOffer) {
      return;
    }
    final UpdateCheck result = await checker.check();
    _lastCheck = result;
    switch (result) {
      // A verdict that was actually checked, so it may be stated.
      case UpdateUpToDate():
        _show(UpdateCurrent(result.current));
      case UpdateAvailable():
        _show(UpdateOffer(result));
      // A check nobody asked for that failed says nothing at all.
      case UpdateCheckFailed():
        break;
    }
  }

  Future<void> download() async {
    final UpdateCheck? last = _lastCheck;
    if (last is! UpdateAvailable || busy) {
      return;
    }
    final UpdateAsset asset = last.asset;
    final int total = asset.bytes;
    _restartedThisDownload = false;
    _show(UpdateDownloading(received: 0, total: total));
    await _subscription?.cancel();
    final Completer<void> done = Completer<void>();
    _subscription = downloader
        .download(asset, version: last.latest)
        .listen(
          (UpdateDownload step) {
            switch (step) {
              case UpdateDownloadProgress(:final int received, :final bool restarted):
                _show(
                  UpdateDownloading(received: received, total: total, restarted: restarted),
                );
                if (restarted) {
                  _restartedThisDownload = true;
                }
              case UpdateDownloadVerifying():
                _show(
                  UpdateDownloading(
                    received: total,
                    total: total,
                    verifying: true,
                    restarted: _restartedThisDownload,
                  ),
                );
              case UpdateReadyToInstall(:final AppVersion version):
                _show(UpdateReady(version, file: step.file));
                // The proven file is the only partial worth keeping: anything
                // else in the folder belongs to a version the manifest no
                // longer offers and can never be resumed.
                unawaited(
                  downloader.cleanStale(asset).then((int freed) {
                    if (freed > 0) {
                      debugPrint('update: removed ${(freed / (1024 * 1024)).toStringAsFixed(1)} MB of stale partials');
                    }
                  }),
                );
              case UpdateDownloadFailed():
                _show(UpdateFailed(step.message, corrupt: step.corrupt));
            }
          },
          // The technical cause is for the log, not for the player: a
          // SocketException or a TimeoutException in English on a screen that
          // is otherwise entirely Arabic reads as the app breaking.
          onError: (Object error) {
            debugPrint('update download failed: $error');
            _show(const UpdateFailed(
              'التحميل وقف. جرّب تاني، ولو وقف تاني استنى شوية وارجع.',
            ));
          },
          onDone: () {
            if (!done.isCompleted) {
              done.complete();
            }
          },
        );
    await done.future;
  }

  /// Hands the proven file to Android's installer.
  ///
  /// The outcome is whatever Android answered, and only that: [InstallStep.started]
  /// means the installer screen is up, [InstallStep.needsPermission] means this
  /// app has not been allowed to install packages and the settings screen that
  /// fixes it was opened instead.
  Future<void> install() async {
    final UpdateView view = _view;
    final (File, AppVersion)? target = switch (view) {
      UpdateReady(:final File file, :final AppVersion version) => (file, version),
      UpdateInstallFailed(:final File file, :final AppVersion version) => (file, version),
      _ => null,
    };
    if (target == null) {
      return;
    }
    final (File file, AppVersion version) = target;
    try {
      final InstallOutcome outcome = await installer.install(file);
      _show(
        UpdateReady(version, file: file).at(switch (outcome) {
          InstallOutcome.started => InstallStep.started,
          InstallOutcome.needsPermission => InstallStep.needsPermission,
        }),
      );
    } on Object catch (error) {
      debugPrint('update install refused: $error');
      _show(UpdateInstallFailed(
        'التركيب مش راضي يبدأ. جرّب تفتح التطبيق تاني.',
        file: file,
        version: version,
      ));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
