import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:family_quiz/core/update/update_manifest.dart';
import 'package:family_quiz/core/update/version.dart';
import 'package:material_ui/material_ui.dart';

/// An install that was handed to Android and has not been proven yet.
///
/// Written before the installer opens, read on the next launch: if the running
/// build is this one, the update worked and the row may say so. Without it the
/// app has no way to tell "the installer screen opened" from "the update
/// happened", and it says the first forever.
@immutable
class PendingInstall {
  const PendingInstall({
    required this.version,
    required this.build,
    required this.sha256,
    required this.requestedAt,
    this.notes,
  });

  final AppVersion version;
  final int build;
  final String sha256;
  final DateTime requestedAt;

  /// What the release said was new, kept so the first launch on the new build
  /// can show it without a network - the phone may install an update and then go
  /// offline for a week.
  final String? notes;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version.toString(),
    'build': build,
    'sha256': sha256,
    'requestedAt': requestedAt.toUtc().toIso8601String(),
    'notes': notes,
  };

  static PendingInstall? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? version = raw['version'];
    final Object? build = raw['build'];
    final Object? sha = raw['sha256'];
    final Object? at = raw['requestedAt'];
    if (version is! String || build is! int || sha is! String || at is! String) {
      return null;
    }
    final AppVersion parsed;
    try {
      parsed = AppVersion.parse(version);
    } on FormatException {
      return null;
    }
    final DateTime? when = DateTime.tryParse(at);
    if (when == null) {
      return null;
    }
    final Object? notes = raw['notes'];
    return PendingInstall(
      version: parsed,
      build: build,
      sha256: sha,
      requestedAt: when.toUtc(),
      notes: notes is String && notes.trim().isNotEmpty ? notes.trim() : null,
    );
  }
}

/// What to show once after an update lands: the version and what it said was new.
@immutable
class WhatsNew {
  const WhatsNew({required this.version, required this.notes});

  final AppVersion version;
  final ReleaseNotes notes;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version.toString(),
    'notes': notes.toJson(),
  };

  static WhatsNew? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? version = raw['version'];
    final ReleaseNotes? notes = ReleaseNotes.parse(raw['notes']);
    if (version is! String || notes == null) {
      return null;
    }
    try {
      return WhatsNew(version: AppVersion.parse(version), notes: notes);
    } on FormatException {
      return null;
    }
  }
}

/// A download that was started and has not been proven yet.
///
/// Written when the first byte is asked for, so a launch after the app was
/// closed (or after a reboot) can offer to continue from what is already on the
/// phone instead of starting a 24 MB download again.
@immutable
class PendingDownload {
  const PendingDownload({
    required this.version,
    required this.build,
    required this.sha256,
    required this.bytes,
    required this.url,
    this.abi,
    required this.startedAt,
  });

  final AppVersion version;
  final int build;
  final String sha256;
  final int bytes;
  final String url;
  final String? abi;
  final DateTime startedAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'version': version.toString(),
    'build': build,
    'sha256': sha256,
    'bytes': bytes,
    'url': url,
    'abi': abi,
    'startedAt': startedAt.toUtc().toIso8601String(),
  };

  static PendingDownload? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? version = raw['version'];
    final Object? build = raw['build'];
    final Object? sha = raw['sha256'];
    final Object? bytes = raw['bytes'];
    final Object? url = raw['url'];
    final Object? at = raw['startedAt'];
    if (version is! String || build is! int || sha is! String || bytes is! int || url is! String) {
      return null;
    }
    final AppVersion parsed;
    try {
      parsed = AppVersion.parse(version);
    } on FormatException {
      return null;
    }
    final DateTime? when = at is String ? DateTime.tryParse(at) : null;
    if (when == null) {
      return null;
    }
    final Object? abi = raw['abi'];
    return PendingDownload(
      version: parsed,
      build: build,
      sha256: sha,
      bytes: bytes,
      url: url,
      abi: abi is String ? abi : null,
      startedAt: when.toUtc(),
    );
  }
}

/// What the update system remembers between launches.
@immutable
class UpdateRecord {
  const UpdateRecord({
    this.lastCheckAt,
    this.lastCheckSucceeded = false,
    this.latestVersion,
    this.latestBuild = 0,
    this.pending,
    this.download,
    this.whatsNew,
  });

  /// When a check last completed, successfully or not. Shown as "last check".
  final DateTime? lastCheckAt;

  /// Whether that check actually produced an answer. A failed check updates the
  /// time but not the claim.
  final bool lastCheckSucceeded;

  /// The newest version the last successful check heard about.
  final AppVersion? latestVersion;
  final int latestBuild;

  /// The install Android was handed and has not been seen to complete.
  final PendingInstall? pending;

  /// A download that is still unfinished, if there is one.
  final PendingDownload? download;

  /// What to show once, after an install that was proven.
  final WhatsNew? whatsNew;

  UpdateRecord copyWith({
    DateTime? lastCheckAt,
    bool? lastCheckSucceeded,
    AppVersion? latestVersion,
    int? latestBuild,
    PendingInstall? pending,
    bool clearPending = false,
    PendingDownload? download,
    bool clearDownload = false,
    WhatsNew? whatsNew,
    bool clearWhatsNew = false,
  }) => UpdateRecord(
    lastCheckAt: lastCheckAt ?? this.lastCheckAt,
    lastCheckSucceeded: lastCheckSucceeded ?? this.lastCheckSucceeded,
    latestVersion: latestVersion ?? this.latestVersion,
    latestBuild: latestBuild ?? this.latestBuild,
    pending: clearPending ? null : (pending ?? this.pending),
    download: clearDownload ? null : (download ?? this.download),
    whatsNew: clearWhatsNew ? null : (whatsNew ?? this.whatsNew),
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'lastCheckAt': lastCheckAt?.toUtc().toIso8601String(),
    'lastCheckSucceeded': lastCheckSucceeded,
    'latestVersion': latestVersion?.toString(),
    'latestBuild': latestBuild,
    'pending': pending?.toJson(),
    'download': download?.toJson(),
    'whatsNew': whatsNew?.toJson(),
  };

  static UpdateRecord fromJson(Object? raw) {
    if (raw is! Map) {
      return const UpdateRecord();
    }
    final Object? at = raw['lastCheckAt'];
    final Object? version = raw['latestVersion'];
    final Object? build = raw['latestBuild'];
    AppVersion? latest;
    if (version is String) {
      try {
        latest = AppVersion.parse(version);
      } on FormatException {
        latest = null;
      }
    }
    return UpdateRecord(
      lastCheckAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
      lastCheckSucceeded: raw['lastCheckSucceeded'] == true,
      latestVersion: latest,
      latestBuild: build is int && build >= 0 ? build : 0,
      pending: PendingInstall.fromJson(raw['pending']),
      download: PendingDownload.fromJson(raw['download']),
      whatsNew: WhatsNew.fromJson(raw['whatsNew']),
    );
  }
}

/// Where the update system keeps what it must not forget.
///
/// One small JSON file, written through a temporary file and renamed into place,
/// so a phone killed mid-write leaves the previous record rather than half of
/// one. Every read is tolerant: a file that cannot be parsed is treated as "no
/// record", never as an error that stops the update row.
class UpdateStore {
  UpdateStore({required this.file}) : _resolve = null;

  /// The app's own directory comes from a plugin, so it is not known when the
  /// controller is built. This constructor takes the answer as a callback and
  /// asks for it on the first read or write.
  UpdateStore.resolved(Future<File> Function() resolve)
    : file = File(''),
      _resolve = resolve;

  final File file;

  final Future<File> Function()? _resolve;

  File? _resolved;

  /// In-memory only, for tests and for a build with no writable directory.
  UpdateStore.memory()
    : file = File(''),
      _resolve = null;

  Future<File> _path() async {
    final File? known = _resolved;
    if (known != null) {
      return known;
    }
    final Future<File> Function()? resolve = _resolve;
    if (resolve == null) {
      return file;
    }
    try {
      final File answer = await resolve();
      _resolved = answer;
      return answer;
    } on Object catch (error) {
      // No plugin, no directory, no permission: the update system keeps working
      // for this session and remembers nothing. Losing the record costs a launch
      // check; throwing here would take the home screen with it.
      debugPrint('update: no directory for the record ($error)');
      return file;
    }
  }

  Future<UpdateRecord> read() async {
    final File file = await _path();
    if (file.path.isEmpty || !file.existsSync()) {
      return const UpdateRecord();
    }
    try {
      return UpdateRecord.fromJson(jsonDecode(await file.readAsString()));
    } on Object catch (error) {
      debugPrint('update: could not read the record ($error)');
      return const UpdateRecord();
    }
  }

  Future<void> write(UpdateRecord record) async {
    final File file = await _path();
    if (file.path.isEmpty) {
      return;
    }
    try {
      await file.parent.create(recursive: true);
      final File temp = File('${file.path}.tmp');
      await temp.writeAsString(jsonEncode(record.toJson()), flush: true);
      await temp.rename(file.path);
    } on Object catch (error) {
      // Losing the record costs a launch check and one line of history. It must
      // never be the reason an update fails.
      debugPrint('update: could not save the record ($error)');
    }
  }

  /// Records the outcome of a check.
  Future<UpdateRecord> noteCheck(UpdateCheckSummary summary) async {
    final UpdateRecord previous = await read();
    final UpdateRecord next = previous.copyWith(
      lastCheckAt: summary.at ?? clock.now().toUtc(),
      lastCheckSucceeded: summary.succeeded,
      latestVersion: summary.latestVersion,
      latestBuild: summary.latestBuild,
    );
    await write(next);
    return next;
  }
}

/// The parts of a check worth remembering.
@immutable
class UpdateCheckSummary {
  const UpdateCheckSummary({
    required this.succeeded,
    this.latestVersion,
    this.latestBuild = 0,
    this.at,
  });

  final bool succeeded;
  final AppVersion? latestVersion;
  final int latestBuild;
  final DateTime? at;
}
