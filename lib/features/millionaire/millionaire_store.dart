import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where a run in progress is kept between launches.
///
/// A family puts the phone down mid-game; the run has to be there when they pick
/// it up. One JSON file in the app's support directory, the same shape
/// `seat_store.dart` uses for a seat: the mode owns the file, the app owns the
/// folder.
///
/// Reading never throws at the caller: a file that will not parse is treated as
/// no saved run, because a corrupt save must cost a family a restart, not a
/// crash on the home screen.
class MillionaireStore {
  MillionaireStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  static const String fileName = 'millionaire-run.json';

  Future<File> _file() async {
    final Directory dir = await _directory();
    return File('${dir.path}/$fileName');
  }

  Future<Map<String, Object?>?> read() async {
    try {
      final File file = await _file();
      if (!file.existsSync()) {
        return null;
      }
      final Object? decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, Object?> ? decoded : null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    } catch (_) {
      // A store that cannot be reached at all - no platform channel in a
      // harness, a support directory that will not resolve - is still no saved
      // run. The mode opens on its start screen and plays; reporting it as the
      // questions being missing named the wrong cause.
      return null;
    }
  }

  Future<void> write(Map<String, Object?> run) async {
    try {
      final File file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(run), flush: true);
    } on FileSystemException {
      // A run that cannot be written is a run that will not survive a restart.
      // It still plays: losing the save is bad, taking the game down mid-question
      // is worse.
    }
  }

  Future<void> clear() async {
    try {
      final File file = await _file();
      if (file.existsSync()) {
        await file.delete();
      }
    } on FileSystemException {
      // Nothing to do: the next write replaces it anyway.
    }
  }
}
