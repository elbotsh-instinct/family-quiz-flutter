import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// The two switches the whole app has to agree on: is there sound, and does the
/// app move.
///
/// This lives in `core` because more than one lane needs it. Anything that makes
/// a noise reads [muted]; anything that animates reads [reduceMotion]. Neither
/// lane gets its own copy, because two mutes that disagree is how an app ends up
/// silent in one screen and loud in the next.
///
/// [reduceMotion] is the user's own preference and is *or*-ed with the platform
/// setting wherever it is read: the system switch can ask for less motion, and
/// so can the person holding the phone.
@immutable
class AppSettings {
  const AppSettings({this.muted = false, this.reduceMotion = false});

  /// No sound anywhere in the app.
  final bool muted;

  /// The user's own "less movement" switch, on top of the platform one.
  final bool reduceMotion;

  AppSettings copyWith({bool? muted, bool? reduceMotion}) =>
      AppSettings(muted: muted ?? this.muted, reduceMotion: reduceMotion ?? this.reduceMotion);

  Map<String, Object?> toJson() => <String, Object?>{'muted': muted, 'reduceMotion': reduceMotion};

  /// Never throws: a settings file is not worth losing a game over, and a bad
  /// file means "the defaults", which is a state the app already handles.
  static AppSettings decode(Object? raw) {
    if (raw is! Map) {
      return const AppSettings();
    }
    return AppSettings(muted: raw['muted'] == true, reduceMotion: raw['reduceMotion'] == true);
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings && other.muted == muted && other.reduceMotion == reduceMotion;

  @override
  int get hashCode => Object.hash(muted, reduceMotion);
}

/// Where the settings live. One JSON file next to the seat file, same shape of
/// seam so a test can hand in a directory.
abstract interface class SettingsStore {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// The real store: one small JSON file in the app's support directory.
///
/// On the web there is no support directory, so this keeps the settings in
/// memory for the session and says so rather than throwing on every read. When
/// the web build gets a real backing store, this is the one class that changes.
class FileSettingsStore implements SettingsStore {
  FileSettingsStore({Future<Directory> Function()? directory, this.fileName = 'settings.json'})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;
  final String fileName;

  AppSettings _memory = const AppSettings();

  Future<File?> _file() async {
    try {
      final Directory dir = await _directory();
      return File('${dir.path}/$fileName');
    } on Object {
      return null;
    }
  }

  @override
  Future<AppSettings> load() async {
    final File? file = await _file();
    if (file == null || !file.existsSync()) {
      return _memory;
    }
    try {
      _memory = AppSettings.decode(jsonDecode(await file.readAsString()));
    } on Object {
      // A corrupt file is the defaults, not a crash.
    }
    return _memory;
  }

  @override
  Future<void> save(AppSettings settings) async {
    _memory = settings;
    final File? file = await _file();
    if (file == null) {
      return;
    }
    try {
      await file.writeAsString(jsonEncode(settings.toJson()));
    } on Object {
      // Losing the write keeps the session's choice in memory, which is better
      // than losing the choice outright.
    }
  }
}
