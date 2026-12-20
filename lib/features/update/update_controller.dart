import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:family_quiz/core/update/apk_identity.dart';
import 'package:family_quiz/core/update/apk_installer.dart';
import 'package:family_quiz/core/update/check_schedule.dart';
import 'package:family_quiz/core/update/download_control.dart';
import 'package:family_quiz/core/update/download_policy.dart';
import 'package:family_quiz/core/update/update_checker.dart';
import 'package:family_quiz/core/update/update_downloader.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/update_state.dart';
import 'package:family_quiz/core/update/update_store.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// What the update section is showing right now.
///
/// This is the one authoritative state of the update system. The checker and the
/// downloader report steps; nothing else in the app decides what the row says.
/// Each view names its [UpdatePhase], and every change goes through the
/// transition table in `update_state.dart`, so a row cannot say two things at
/// once and cannot skip from "downloading" to "installed".
@immutable
sealed class UpdateView {
  const UpdateView();

  String get message;

  UpdatePhase get phase;
}

/// Nothing has been checked yet. It names the version on the phone without
/// claiming anything about the newest one: "you are on the latest" is a verdict,
/// and a verdict needs a check behind it.
class UpdateIdle extends UpdateView {
  const UpdateIdle(this.version);

  final AppVersion version;

  @override
  UpdatePhase get phase => UpdatePhase.idle;

  @override
  String get message => 'بندوّر على تحديث؟ · أنت على $version';
}

class UpdateChecking extends UpdateView {
  const UpdateChecking();

  @override
  UpdatePhase get phase => UpdatePhase.checking;

  @override
  String get message => 'بندوّر على تحديث…';
}

class UpdateCurrent extends UpdateView {
  const UpdateCurrent(this.version);

  final AppVersion version;

  /// The version is always named: "مفيش تحديث" without a number leaves whoever
  /// hears it guessing which build is actually on the phone.
  @override
  UpdatePhase get phase => UpdatePhase.upToDate;

  @override
  String get message => 'أنت على آخر نسخة ($version)';
}

class UpdateOffer extends UpdateView {
  const UpdateOffer(this.available);

  final UpdateAvailable available;

  @override
  UpdatePhase get phase => UpdatePhase.updateAvailable;

  @override
  String get message => available.message;
}

class UpdateDownloading extends UpdateView {
  const UpdateDownloading({
    required this.received,
    required this.total,
    this.verifying = false,
    this.restarted = false,
    this.bytesPerSecond,
    this.eta,
    this.label,
  });

  /// What is being downloaded, when it is not the app. One row draws both, so
  /// the shape is shared and only the noun changes.
  final String? label;

  final int received;
  final int total;
  final bool verifying;

  /// The server would not continue from the bytes already on disk, so this
  /// download starts again from the beginning. Said out loud: a bar that jumps
  /// back to zero with no explanation is exactly what the old broken updater
  /// looked like, and the person pressing the button cannot tell them apart.
  final bool restarted;

  /// Real speed and time left, when the meter has a window to measure.
  final int? bytesPerSecond;
  final Duration? eta;

  double get fraction => total == 0 ? 0 : received / total;

  @override
  UpdatePhase get phase => verifying ? UpdatePhase.verifying : UpdatePhase.downloading;

  @override
  String get message => verifying
      ? 'بنتأكد من الملف…'
      : restarted
      ? 'السيرفر مش راضي يكمّل التحميل، فبنبدأ من الأول · '
            '${(received / (1024 * 1024)).toStringAsFixed(1)} من '
            '${(total / (1024 * 1024)).toStringAsFixed(1)} ميجا'
      : '${label ?? 'بننزّل التحديث'} · ${(received / (1024 * 1024)).toStringAsFixed(1)} من '
            '${(total / (1024 * 1024)).toStringAsFixed(1)} ميجا';
}

/// Paused by the person. Not a failure: the bytes are kept and the button that
/// resumes continues from them.
class UpdatePaused extends UpdateView {
  const UpdatePaused({required this.received, required this.total});

  final int received;
  final int total;

  double get fraction => total == 0 ? 0 : received / total;

  @override
  UpdatePhase get phase => UpdatePhase.paused;

  @override
  String get message =>
      'التحميل واقف عند ${(received / (1024 * 1024)).toStringAsFixed(1)} '
      'من ${(total / (1024 * 1024)).toStringAsFixed(1)} ميجا';
}

/// Where the ready state has got to on the phone.
///
/// It is one state with three readings rather than three states, because the
/// file is still there and the button still has to work in all of them: a person
/// who backs out of the installer, or who has to allow installs first, comes
/// back to the same row and needs the same way forward.
/// How the host shows the row. One switch, because the decision between the two
/// is presentation and the engine underneath is identical.
enum UpdateRowStyle {
  /// The row appears when there is something to say: an update, a download in
  /// flight, or a check that failed. Nothing when the app is current.
  onlyWhenThereIsNews,

  /// The row is always there, saying "up to date, last checked 9:12".
  always,
}

enum InstallStep { waiting, started, needsPermission }

class UpdateReady extends UpdateView {
  const UpdateReady(this.version, {required this.file, this.step = InstallStep.waiting});

  final AppVersion version;

  /// The proven file. The install button has nothing to hand over without it.
  final File file;

  final InstallStep step;

  UpdateReady at(InstallStep step) => UpdateReady(version, file: file, step: step);

  @override
  UpdatePhase get phase => switch (step) {
    InstallStep.waiting => UpdatePhase.readyToInstall,
    InstallStep.started => UpdatePhase.installerOpened,
    InstallStep.needsPermission => UpdatePhase.awaitingPermission,
  };

  @override
  String get message => switch (step) {
    InstallStep.waiting => 'التحديث $version جاهز للتركيب',
    InstallStep.started => 'شاشة التركيب اتفتحت · التحديث $version',
    // The only button in this state opens Android's settings, so the sentence
    // says exactly that and nothing about a button that is not there.
    InstallStep.needsPermission =>
      'افتح الإعدادات واسمح لليلة الألعاب إنها تركّب تطبيقات، ولما ترجع هتقدر تثبّت',
  };
}

/// The running build is the one that was handed to the installer.
///
/// Only ever entered after a later launch compared the running version with the
/// record the install left behind. Opening the installer is not proof, and this
/// state exists so that "it worked" is something the app can prove rather than
/// something it assumes.
class UpdateInstalled extends UpdateView {
  const UpdateInstalled(this.version, {this.sentence});

  /// The app build that landed. Null when what landed was not the app; the
  /// sentence then carries what did.
  final AppVersion? version;

  /// Said instead of the default line when the thing that finished was not the
  /// app. One row draws both; the sentence belongs to whatever landed.
  final String? sentence;

  @override
  UpdatePhase get phase => UpdatePhase.installed;

  @override
  String get message => sentence ?? 'اللعبة بقت على النسخة $version · التحديث خلص';
}

/// The installer refused to start. The file is kept so the retry is one tap.
class UpdateInstallFailed extends UpdateView {
  const UpdateInstallFailed(this.message, {required this.file, required this.version});

  @override
  final String message;

  final File file;
  final AppVersion version;

  @override
  UpdatePhase get phase => UpdatePhase.failed;
}

/// Why an update did not finish, in the few classes that send a person to
/// different places. One line for "something went wrong" is a line nobody can
/// act on: no space needs freeing space, a corrupt file needs another download,
/// and a version that does not fit this phone needs nothing at all.
enum UpdateFailureKind {
  /// The network stopped, timed out, or the server answered with an error.
  network,

  /// The file arrived wrong: short, too long, or the wrong hash.
  corrupt,

  /// There is no room on the phone.
  noSpace,

  /// The manifest arrived and could not be trusted.
  manifest,

  /// This release has nothing this phone can install.
  incompatible,

  /// Nothing more specific is known.
  unknown,
}

class UpdateFailed extends UpdateView {
  const UpdateFailed(
    this.message, {
    this.corrupt = false,
    this.noSpace = false,
    this.kind = UpdateFailureKind.unknown,
    this.detail,
  });

  @override
  final String message;

  /// The technical reason behind [message], kept for tests and logs. Never
  /// shown: the row says what happened in a family's words, not in a stack's.
  final String? detail;
  final bool corrupt;

  /// The phone is out of room. The row offers the way forward that can work
  /// (freeing space), not a retry that cannot.
  final bool noSpace;

  final UpdateFailureKind kind;

  @override
  UpdatePhase get phase => UpdatePhase.failed;
}

/// The person cancelled. The partial is still on disk, so the download button
/// continues from it instead of starting over.
class UpdateCancelled extends UpdateView {
  const UpdateCancelled({this.received = 0, this.total = 0});

  final int received;
  final int total;

  @override
  UpdatePhase get phase => UpdatePhase.cancelled;

  @override
  String get message => 'التحميل اتلغى · اللي نزل محفوظ';
}

/// Drives the section: check, download, install, and never claim more than it
/// knows.
///
/// The last step is the phone's, not this class's: [install] hands the proven
/// file to Android and reports only what Android said back. Nothing here says
/// "installed" until [confirmPendingInstall] sees a later launch on the new
/// build.
class UpdateController extends ChangeNotifier {
  UpdateController({
    required this.checker,
    required this.downloader,
    required this.installer,
    required this.current,
    this.currentBuild = 0,
    this.store,
    this.verifier,
    this.packageName = 'com.elbotsh.family_quiz',
    this.minCheckInterval = const Duration(minutes: 10),
    this.freeBytes,
    this.schedule = const CheckSchedule(),
    this.rowStyle = UpdateRowStyle.onlyWhenThereIsNews,
    this.network,
    this.policy = const DownloadPolicy(),
  }) {
    _view = UpdateIdle(current);
  }

  final UpdateChecker checker;
  final UpdateDownloader downloader;
  final ApkInstaller installer;
  final AppVersion current;

  /// The running `versionCode`. Zero where there is none to speak of.
  final int currentBuild;

  /// What survives a launch. Null in tests and in a build with no directory.
  final UpdateStore? store;

  /// The APK identity check. Null means "not wired", which the real app never
  /// is: `home_screen.dart` always passes one.
  final ApkVerifier? verifier;

  /// The application id the APK must carry to be this app's update.
  final String packageName;

  /// How long a launch check trusts the previous one. A manifest fetch on every
  /// return from a game is a request nobody asked for.
  final Duration minCheckInterval;

  /// When a check may run: the launch, the resume, the periodic look while the
  /// app stays open, and the retry after a failure. The rule lives in one place
  /// so the screen cannot disagree with it.
  final CheckSchedule schedule;

  /// Whether the row is furniture. [UpdateRowStyle.onlyWhenThereIsNews] hides it
  /// when the app is current, and still shows it when a check failed: an app
  /// that cannot tell you whether it is current has to say so.
  final UpdateRowStyle rowStyle;

  /// Where the app learns what connection the phone is on. Null means it never
  /// starts a download by itself, which is what a test gets unless it says
  /// otherwise, and what a build with no plugin would get.
  final NetworkStatus? network;

  /// The rule for starting a download unasked.
  final DownloadPolicy policy;

  /// Room left on the phone, from the platform. Null means the download runs
  /// without the check, which is what a build with no probe gets.
  final Future<int?> Function(Directory folder)? freeBytes;

  /// How long a pending install is believed. After that the record is dropped:
  /// an install that never happened must not sit in the file for ever.
  static const Duration pendingInstallMaxAge = Duration(days: 7);

  late UpdateView _view;
  UpdateCheck? _lastCheck;
  StreamSubscription<UpdateDownload>? _subscription;
  DownloadControl? _control;
  bool _disposed = false;

  /// Which request the newest answer belongs to. Every check, download and
  /// install takes a number, and a step that comes back with an older number is
  /// dropped: a slow check that lands after a newer one must not overwrite it.
  int _generation = 0;

  DateTime? _lastCheckAt;

  /// The last check that actually answered. Shown beside a failure, because
  /// "could not check" is only useful next to "last time it worked was 9:12".
  DateTime? _lastGoodCheckAt;

  /// Automatic checks that failed in a row. Drives the retry gap: a failure is
  /// retried sooner than a success is repeated, and repeated failures back off.
  int _failures = 0;

  /// Whether the newest check failed and nothing has replaced it. This is what
  /// keeps a failure on the row instead of swallowing it.
  bool _lastCheckFailed = false;

  /// What to show once, after an install that was proven.
  WhatsNew? _whatsNew;

  /// The release notes of the update that just landed, until they are dismissed.
  WhatsNew? get whatsNew => _whatsNew;

  /// Dismissed by the person. Written to the record so it is never shown twice,
  /// and it never needs a network: the text came with the install.
  Future<void> dismissWhatsNew() async {
    if (_whatsNew == null) {
      return;
    }
    // The row closes first and the record is written after: a dismissal is a
    // thing the person did, and it must not wait on a disk.
    _whatsNew = null;
    notifyListeners();
    final UpdateStore? saved = store;
    if (saved == null) {
      return;
    }
    final UpdateRecord record = await saved.read();
    await saved.write(record.copyWith(clearWhatsNew: true));
  }

  /// Whether this download had to start again from zero because the server
  /// would not continue it. Held for the whole attempt so the line stays put
  /// instead of flickering back on the next progress event.
  bool _restartedThisDownload = false;

  UpdateView get view => _view;

  UpdatePhase get phase => _view.phase;

  /// When a check last completed, successful or not. Null before the first one.
  DateTime? get lastCheckAt => _lastCheckAt;

  /// The release the row is offering or installing, when there is one.
  UpdateAvailable? get offer => switch (_lastCheck) {
    final UpdateAvailable available => available,
    _ => null,
  };

  bool get canDownload => _view is UpdateOffer;

  /// True while there is a proven file waiting for the phone's installer.
  bool get canInstall => _view is UpdateReady || _view is UpdateInstallFailed;

  bool get busy => _view is UpdateChecking || _view is UpdateDownloading;

  bool get canPause => _view is UpdateDownloading;

  bool get canResume => _view is UpdatePaused;

  bool get canCancel => _view is UpdateDownloading || _view is UpdatePaused;

  bool get canRetry => _view is UpdateFailed || _view is UpdateCancelled;

  void _show(UpdateView view) {
    if (_disposed) {
      return;
    }
    if (!canTransition(_view.phase, view.phase)) {
      // A wrong transition is a defect, not a preference. In a test it stops the
      // run; on a phone it is logged and the row keeps the state it had, because
      // a crash over a surprising state is worse than a stale line.
      assert(false, 'illegal update transition: ${_view.phase} -> ${view.phase}');
      debugPrint('update: refused transition ${_view.phase} -> ${view.phase}');
      return;
    }
    _view = view;
    notifyListeners();
  }

  /// The check's failure class, in the words the panel uses for recovery.
  static UpdateFailureKind _kindOf(UpdateCheckFailure kind) => switch (kind) {
    UpdateCheckFailure.offline ||
    UpdateCheckFailure.timeout ||
    UpdateCheckFailure.server => UpdateFailureKind.network,
    UpdateCheckFailure.notFound => UpdateFailureKind.network,
    UpdateCheckFailure.badManifest => UpdateFailureKind.manifest,
    UpdateCheckFailure.unsupportedDevice => UpdateFailureKind.incompatible,
  };

  Future<void> _noteCheck(UpdateCheck result) async {
    _lastCheckAt = clock.now();
    final UpdateStore? saved = store;
    if (saved == null) {
      return;
    }
    final UpdateCheckSummary summary = switch (result) {
      UpdateUpToDate(:final AppVersion latest, :final int latestBuild) => UpdateCheckSummary(
        succeeded: true,
        latestVersion: latest,
        latestBuild: latestBuild,
      ),
      UpdateAvailable(:final AppVersion latest, :final int build) => UpdateCheckSummary(
        succeeded: true,
        latestVersion: latest,
        latestBuild: build,
      ),
      UpdateCheckFailed() => const UpdateCheckSummary(succeeded: false),
    };
    await saved.noteCheck(summary);
  }

  /// A check the person asked for. It always goes out: the throttle is for
  /// checks nobody asked for.
  Future<void> check() async {
    if (busy) {
      return;
    }
    final int generation = ++_generation;
    _show(const UpdateChecking());
    final UpdateCheck result = await checker.check();
    if (generation != _generation || _disposed) {
      return;
    }
    _lastCheck = result;
    await _noteCheck(result);
    if (generation != _generation || _disposed) {
      return;
    }
    _show(switch (result) {
      UpdateUpToDate() => UpdateCurrent(result.current),
      UpdateAvailable() => UpdateOffer(result),
      UpdateCheckFailed() => UpdateFailed(result.message, kind: _kindOf(result.kind)),
    });
    if (result is UpdateAvailable) {
      await _startIfAllowed();
    }
  }

  /// The launch check: it speaks only when there is something to act on.
  ///
  /// A network that is not there leaves the row exactly as it was. A red line on
  /// launch for a check nobody asked for is noise, and the button is still there
  /// for a check they did ask for. A check that answered within
  /// [minCheckInterval] is not repeated.
  Future<void> checkQuietly({CheckReason reason = CheckReason.launch}) async {
    if (busy || _view is UpdateReady || _view is UpdateInstallFailed || _view is UpdateOffer) {
      return;
    }
    final DateTime now = clock.now();
    if (!schedule.due(reason, now: now, lastCheckAt: _lastCheckAt, failures: _failures)) {
      return;
    }
    final int generation = ++_generation;
    final UpdateCheck result = await checker.check();
    if (generation != _generation || _disposed) {
      return;
    }
    _lastCheck = result;
    await _noteCheck(result);
    if (generation != _generation || _disposed) {
      return;
    }
    switch (result) {
      // A verdict that was actually checked, so it may be stated.
      case UpdateUpToDate():
        _lastCheckFailed = false;
        _failures = 0;
        _lastGoodCheckAt = clock.now();
        _show(UpdateCurrent(result.current));
      case UpdateAvailable():
        _lastCheckFailed = false;
        _failures = 0;
        _lastGoodCheckAt = clock.now();
        _show(UpdateOffer(result));
        await _startIfAllowed();
      // A check that failed is said out loud, whether or not anybody asked for
      // it. This used to be `break`: a phone with no network looked exactly like
      // a phone that was current, which is how a family ends up playing last
      // week's questions while the screen looks fine.
      case UpdateCheckFailed():
        _failures += 1;
        _lastCheckFailed = true;
        _show(UpdateFailed(result.message, kind: _kindOf(result.kind)));
    }
  }

  /// The periodic look while the app stays open. The screen owns the timer; this
  /// owns whether a check is due, so a timer that fires every minute costs
  /// nothing and a timer that fires late still checks.
  Future<void> tick() => checkQuietly(reason: CheckReason.whileOpen);

  /// Whether the row should be on the screen at all.
  ///
  /// With [UpdateRowStyle.onlyWhenThereIsNews] a current app shows nothing, which
  /// is the decision taken for this build. A failed automatic check is not
  /// furniture: it stays until a check succeeds, and it never covers an update
  /// that is already offered.
  bool get rowVisible {
    if (rowStyle == UpdateRowStyle.always) {
      return true;
    }
    return switch (_view) {
      UpdateIdle() || UpdateCurrent() => _lastCheckFailed,
      _ => true,
    };
  }

  /// The last check that answered, or null when none has. Paired with the
  /// failure line so a person reads "could not check" next to "last worked".
  DateTime? get lastGoodCheckAt => _lastGoodCheckAt;

  /// How many automatic checks in a row have failed.
  int get consecutiveFailures => _failures;

  /// Starts the download without being asked, when the policy and the phone
  /// both allow it.
  ///
  /// The connection is read from the platform every time rather than remembered:
  /// a phone that was on Wi-Fi a minute ago may be on a train now, and the
  /// download is the expensive half.
  Future<void> _startIfAllowed() async {
    final NetworkStatus? status = network;
    if (status == null || _view is! UpdateOffer || busy) {
      return;
    }
    final NetworkKind kind = await status.current();
    if (_disposed || _view is! UpdateOffer || busy) {
      return;
    }
    if (!policy.mayStartWithoutAsking(kind)) {
      return;
    }
    await download();
  }

  /// What the phone is on right now, for a row that has to explain why it is
  /// waiting. Null when the app has no way to ask.
  Future<NetworkKind?> currentNetwork() async {
    final NetworkStatus? status = network;
    if (status == null) {
      return null;
    }
    return status.current();
  }

  /// Starts, or continues, the download of the offered release.
  Future<void> download() async {
    final UpdateCheck? last = _lastCheck;
    if (last is! UpdateAvailable || busy) {
      return;
    }
    final UpdateAsset asset = last.asset;
    final int total = asset.bytes;
    final int generation = ++_generation;
    final DownloadControl control = DownloadControl();
    _control = control;
    _restartedThisDownload = false;
    // The row opens at the bytes already on the phone, not at zero. It is a
    // file length, not a network call, so the number is true before anything is
    // sent - and a download that continues is never shown as one starting over.
    final int onDisk = await downloader.partialBytes(asset);
    if (generation != _generation || _disposed) {
      return;
    }
    _show(UpdateDownloading(received: onDisk, total: total));
    unawaited(_rememberDownload(last));
    await _subscription?.cancel();
    final Completer<void> done = Completer<void>();
    _subscription = downloader
        .download(asset, version: last.latest, control: control, freeBytes: freeBytes)
        .listen(
          (UpdateDownload step) {
            if (generation != _generation || _disposed) {
              return;
            }
            switch (step) {
              case UpdateDownloadProgress(
                :final int received,
                :final bool restarted,
                :final int? bytesPerSecond,
                :final Duration? eta,
              ):
                _show(
                  UpdateDownloading(
                    received: received,
                    total: total,
                    restarted: restarted,
                    bytesPerSecond: bytesPerSecond,
                    eta: eta,
                  ),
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
              case UpdateDownloadPaused(:final int received):
                _show(UpdatePaused(received: received, total: total));
              case UpdateDownloadCancelled(:final int received):
                _show(UpdateCancelled(received: received, total: total));
              case UpdateReadyToInstall(:final AppVersion version):
                _show(UpdateReady(version, file: step.file));
                // The proven file is the only partial worth keeping: anything
                // else in the folder belongs to a version the manifest no
                // longer offers and can never be resumed.
                unawaited(
                  downloader.cleanStale(asset).then((int freed) {
                    if (freed > 0) {
                      debugPrint(
                        'update: removed ${(freed / (1024 * 1024)).toStringAsFixed(1)} MB of stale partials',
                      );
                    }
                  }),
                );
              case UpdateDownloadFailed(:final bool noSpace, :final bool corrupt):
                // The reason is the technical cause (an HTTP status, a byte
                // count, an exception); the row shows the Arabic class line.
                debugPrint('update: download failed (${step.reason})');
                _show(
                  UpdateFailed(
                    step.message,
                    corrupt: corrupt,
                    noSpace: noSpace,
                    kind: noSpace
                        ? UpdateFailureKind.noSpace
                        : corrupt
                        ? UpdateFailureKind.corrupt
                        : UpdateFailureKind.network,
                  ),
                );
            }
          },
          // The technical cause is for the log, not for the player: a
          // SocketException or a TimeoutException in English on a screen that
          // is otherwise entirely Arabic reads as the app breaking.
          onError: (Object error) {
            if (generation != _generation || _disposed) {
              return;
            }
            debugPrint('update download failed: $error');
            _show(
              const UpdateFailed(
                'التحميل وقف. جرّب تاني، ولو وقف تاني استنى شوية وارجع.',
                kind: UpdateFailureKind.network,
              ),
            );
          },
          onDone: () {
            if (!done.isCompleted) {
              done.complete();
            }
          },
        );
    await done.future;
    if (identical(_control, control)) {
      _control = null;
    }
    // A proven file is no longer a pending download. Awaited rather than fired
    // and forgotten: the record and the row have to agree by the time the
    // download future completes.
    if (_view is UpdateReady) {
      await _forgetDownload();
    }
  }

  /// Stops reading and keeps what arrived. The socket is closed by the
  /// downloader when the loop notices, which is the next chunk.
  void pause() {
    if (_view is! UpdateDownloading) {
      return;
    }
    _control?.pause();
  }

  /// Continues from the bytes on disk. A fresh download of the same asset asks
  /// the server for the rest with a Range header, so nothing already paid for is
  /// fetched twice.
  Future<void> resume() async {
    if (_view is! UpdatePaused) {
      return;
    }
    _control?.resume();
    // The paused stream is still open; resuming it continues the same transfer.
    if (_control == null) {
      await download();
    }
  }

  /// The person changed their mind. The partial stays for the next start.
  void cancel() {
    if (_view is! UpdateDownloading && _view is! UpdatePaused) {
      return;
    }
    _control?.cancel();
  }

  /// Tries the download again after a failure, without a network round trip for
  /// the manifest: the offer is already known and the partial is on disk.
  Future<void> retry() async {
    if (_view is! UpdateFailed && _view is! UpdateCancelled) {
      return;
    }
    final UpdateCheck? last = _lastCheck;
    if (last is UpdateAvailable) {
      _show(UpdateOffer(last));
    }
    await download();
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
    final int generation = ++_generation;
    final String? refusal = await _identityProblem(file);
    if (generation != _generation || _disposed) {
      return;
    }
    if (refusal != null) {
      _show(UpdateInstallFailed(refusal, file: file, version: version));
      return;
    }
    try {
      final InstallOutcome outcome = await installer.install(file);
      if (generation != _generation || _disposed) {
        return;
      }
      await _rememberPendingInstall(version);
      _show(
        UpdateReady(version, file: file).at(switch (outcome) {
          InstallOutcome.started => InstallStep.started,
          InstallOutcome.needsPermission => InstallStep.needsPermission,
        }),
      );
    } on Object catch (error) {
      debugPrint('update install refused: $error');
      _show(
        UpdateInstallFailed(
          'التركيب مش راضي يبدأ. جرّب تفتح التطبيق تاني.',
          file: file,
          version: version,
        ),
      );
    }
  }

  /// Why this file must not be installed, or null when it may be.
  ///
  /// The hash proves the file is the one the manifest described; it says nothing
  /// about who built it. Android refuses a package whose signature differs from
  /// the installed one, but only after the whole flow, with a generic message.
  /// Asking the package manager first turns that into one line the person can
  /// read, and keeps a replaced release asset from reaching the installer at all.
  Future<String?> _identityProblem(File file) async {
    final ApkVerifier? check = verifier;
    if (check == null) {
      return null;
    }
    final ApkIdentity? identity = await check.inspect(file);
    if (identity == null) {
      return 'الملف اللي نزل مش تطبيق أندرويد سليم';
    }
    if (identity.packageName != packageName) {
      return 'الملف اللي نزل مش نسخة من ليلة الألعاب';
    }
    if (currentBuild > 0 && identity.versionCode < currentBuild) {
      return 'الملف اللي نزل أقدم من اللي على الموبايل';
    }
    final String? own = identity.ownSignatureSha256;
    if (own != null && identity.signatureSha256 != own) {
      return 'الملف اللي نزل متوقّع بمفتاح تاني، مش هنركّبه';
    }
    return null;
  }

  Future<void> _rememberDownload(UpdateAvailable offer) async {
    final UpdateStore? saved = store;
    if (saved == null) {
      return;
    }
    final UpdateRecord previous = await saved.read();
    await saved.write(
      previous.copyWith(
        download: PendingDownload(
          version: offer.latest,
          build: offer.build,
          sha256: offer.asset.sha256,
          bytes: offer.asset.bytes,
          url: offer.asset.url.toString(),
          abi: offer.abi,
          startedAt: clock.now().toUtc(),
        ),
      ),
    );
  }

  Future<void> _forgetDownload() async {
    final UpdateStore? saved = store;
    if (saved == null) {
      return;
    }
    final UpdateRecord previous = await saved.read();
    if (previous.download == null) {
      return;
    }
    await saved.write(previous.copyWith(clearDownload: true));
  }

  Future<void> _rememberPendingInstall(AppVersion version) async {
    final UpdateStore? saved = store;
    final UpdateAvailable? available = offer;
    if (saved == null || available == null) {
      return;
    }
    final UpdateRecord previous = await saved.read();
    await saved.write(
      previous.copyWith(
        pending: PendingInstall(
          version: version,
          build: available.build,
          sha256: available.asset.sha256,
          requestedAt: clock.now().toUtc(),
          notes: available.notes?.toJsonString(),
        ),
      ),
    );
  }

  /// Called once per launch, before anything else touches the row.
  ///
  /// Three things are settled here, in this order:
  ///
  /// 1. An install that was handed to Android last session and is now the
  ///    running build: the update worked, and the row says so once.
  /// 2. A record that can never come true - the running build is newer than the
  ///    one that was handed over (he installed something else), or it is older
  ///    than [pendingInstallMaxAge] - is dropped, and nothing is claimed.
  /// 3. A download that was cut off by the app closing or a reboot: the bytes
  ///    are on disk under the asset's own hash, so the row offers to continue
  ///    from them instead of downloading the file again.
  Future<void> confirmPendingInstall() async {
    final UpdateStore? saved = store;
    if (saved == null) {
      return;
    }
    UpdateRecord record = await saved.read();
    _lastCheckAt = record.lastCheckAt;
    _whatsNew = record.whatsNew;

    final PendingInstall? pending = record.pending;
    if (pending != null) {
      final bool running = pending.version == current;
      final bool superseded =
          pending.version.compareTo(current) < 0 || pending.build < currentBuild;
      final bool stale = clock.now().toUtc().difference(pending.requestedAt) > pendingInstallMaxAge;
      if (running) {
        final ReleaseNotes? notes = ReleaseNotes.fromJsonString(pending.notes);
        record = record.copyWith(
          clearPending: true,
          whatsNew: notes == null ? null : WhatsNew(version: pending.version, notes: notes),
        );
        await saved.write(record);
        _whatsNew = notes == null ? null : WhatsNew(version: pending.version, notes: notes);
        _show(UpdateInstalled(pending.version));
        return;
      }
      if (superseded || stale) {
        record = record.copyWith(clearPending: true);
        await saved.write(record);
      }
    }

    final PendingDownload? download = record.download;
    if (download == null) {
      return;
    }
    if (download.version.compareTo(current) <= 0 || download.build <= currentBuild) {
      await saved.write(record.copyWith(clearDownload: true));
      return;
    }
    final UpdateAsset asset = UpdateAsset(
      url: Uri.parse(download.url),
      sha256: download.sha256,
      bytes: download.bytes,
    );
    final int have = await downloader.partialBytes(asset);
    if (have <= 0 || have >= download.bytes) {
      if (have <= 0) {
        await saved.write(record.copyWith(clearDownload: true));
      }
      return;
    }
    _lastCheck = UpdateAvailable(
      current: current,
      latest: download.version,
      build: download.build,
      asset: asset,
      abi: download.abi,
    );
    _show(UpdatePaused(received: have, total: download.bytes));
  }

  /// Called when the app comes back to the foreground.
  ///
  /// The one case that needs it: the person was sent to Android's settings to
  /// allow installs. Coming back is the moment to re-check, so the row says
  /// "press install" instead of still asking for a permission that is now
  /// granted.
  Future<void> onResumed() async {
    // Coming back to the app is the moment to look again: a phone that was in a
    // pocket for an hour has no idea what was published meanwhile, and waiting
    // for the next process start is the defect this replaces.
    unawaited(checkQuietly(reason: CheckReason.resumed));
    final UpdateView view = _view;
    if (view is! UpdateReady || view.step != InstallStep.needsPermission) {
      return;
    }
    final ApkVerifier? check = verifier;
    if (check == null) {
      return;
    }
    if (await check.canInstall()) {
      if (_disposed) {
        return;
      }
      _show(view.at(InstallStep.waiting));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation += 1;
    _control?.cancel();
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
