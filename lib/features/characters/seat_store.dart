import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// A stored seat that cannot be read: bad shape, an id we do not have, or a
/// name on a character who cannot have one.
///
/// Loud rather than silent. A seat that quietly turns into the default is a
/// family member's choice disappearing without anyone being told.
class SeatCharacterFormatException implements Exception {
  const SeatCharacterFormatException(this.message);

  final String message;

  @override
  String toString() => 'SeatCharacterFormatException($message)';
}

/// One seat's character, exactly as it is written to disk.
///
/// The shape is the contract with the rest of the app:
///
///   {"id":"girl"}                       a family member, no name
///   {"id":"player_rust","name":"سارة"}  «أنت» with a colour and a name
///
/// The colour lives inside [id] (`player_ivory`, `player_rust`,
/// `player_slate`), so there is no second field to keep in step with it.
@immutable
class SeatCharacter {
  const SeatCharacter({required this.id, this.name});

  final CharacterId id;

  /// The typed name. Only a player body can carry one.
  final String? name;

  Map<String, Object?> toJson() => <String, Object?>{'id': id.wire, if (name != null) 'name': name};

  static SeatCharacter decode(Object? raw, {required String where}) {
    if (raw is! Map) {
      throw SeatCharacterFormatException('$where is not an object');
    }
    final Object? wire = raw['id'];
    if (wire is! String) {
      throw SeatCharacterFormatException('$where has no id');
    }
    final CharacterId? id = CharacterId.fromWire(wire);
    if (id == null) {
      throw SeatCharacterFormatException('$where names an unknown character "$wire"');
    }
    final Object? name = raw['name'];
    if (name == null) {
      return SeatCharacter(id: id);
    }
    if (name is! String) {
      throw SeatCharacterFormatException('$where has a name that is not text');
    }
    if (!id.isPlayerBody) {
      throw SeatCharacterFormatException(
        '$where gives "${id.wire}" a name, but only a player body can have one',
      );
    }
    return SeatCharacter(id: id, name: name);
  }

  @override
  bool operator ==(Object other) => other is SeatCharacter && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => jsonEncode(toJson());
}

/// Where a seat's character is kept. Two implementations: one on disk, one in
/// memory for tests.
abstract interface class SeatStore {
  /// The stored choice, or null when that seat has never been written.
  Future<SeatCharacter?> read(int seat);

  /// Replaces the seat's choice. Null removes it.
  Future<void> write(int seat, SeatCharacter? character);
}

/// One JSON file in the app's support directory, one entry per seat:
///
///   {"0": {"id": "player_rust", "name": "سارة"}, "1": {"id": "girl"}}
///
/// Keys are the seat number as text. The file is `seats.json`, and the whole
/// map is rewritten on every write, so a seat can never be half-written.
class FileSeatStore implements SeatStore {
  FileSeatStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  static const String fileName = 'seats.json';

  final Future<Directory> Function() _directory;

  Future<File> _file() async => File('${(await _directory()).path}/$fileName');

  @override
  Future<SeatCharacter?> read(int seat) async {
    final File file = await _file();
    if (!file.existsSync()) {
      return null;
    }
    final Map<String, Object?> all = _decodeFile(await file.readAsString());
    final Object? entry = all['$seat'];
    if (entry == null) {
      return null;
    }
    return SeatCharacter.decode(entry, where: 'seat $seat in $fileName');
  }

  @override
  Future<void> write(int seat, SeatCharacter? character) async {
    final File file = await _file();
    final Map<String, Object?> all = file.existsSync()
        ? _decodeFile(await file.readAsString())
        : <String, Object?>{};
    if (character == null) {
      all.remove('$seat');
    } else {
      all['$seat'] = character.toJson();
    }
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(all));
  }

  Map<String, Object?> _decodeFile(String text) {
    if (text.trim().isEmpty) {
      return <String, Object?>{};
    }
    final Object? decoded = jsonDecode(text);
    if (decoded is! Map) {
      throw const SeatCharacterFormatException('$fileName is not an object');
    }
    return <String, Object?>{
      for (final MapEntry<Object?, Object?> entry in decoded.entries) '${entry.key}': entry.value,
    };
  }
}

/// In memory, for tests and for a screen that is only being looked at.
class MemorySeatStore implements SeatStore {
  final Map<int, SeatCharacter> seats = <int, SeatCharacter>{};

  @override
  Future<SeatCharacter?> read(int seat) async => seats[seat];

  @override
  Future<void> write(int seat, SeatCharacter? character) async {
    if (character == null) {
      seats.remove(seat);
    } else {
      seats[seat] = character;
    }
  }
}
