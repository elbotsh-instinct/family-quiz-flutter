import 'dart:convert';
import 'dart:io';

import 'package:family_quiz/features/characters/character_id.dart';
import 'package:family_quiz/features/characters/seat_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the stored shape', () {
    test('a family member is an id and nothing else', () {
      const SeatCharacter seat = SeatCharacter(id: CharacterId.girl);
      expect(jsonEncode(seat.toJson()), '{"id":"girl"}');
    });

    test('the player carries the colour in the id and the name beside it', () {
      const SeatCharacter seat = SeatCharacter(id: CharacterId.playerRust, name: 'سارة');
      expect(jsonEncode(seat.toJson()), '{"id":"player_rust","name":"سارة"}');
    });

    test('every wire survives the round trip unchanged', () {
      for (final CharacterId id in CharacterId.values) {
        final SeatCharacter before = SeatCharacter(id: id, name: id.isPlayerBody ? 'سارة' : null);
        final SeatCharacter after = SeatCharacter.decode(
          jsonDecode(jsonEncode(before.toJson())),
          where: 'seat 0',
        );
        expect(after.id, id, reason: '${id.wire} came back as ${after.id.wire}');
        expect(after.name, before.name);
      }
    });

    test('an unknown id is refused, with its name', () {
      expect(
        () => SeatCharacter.decode(<String, Object?>{'id': 'player_charcoal'}, where: 'seat 3'),
        throwsA(
          isA<SeatCharacterFormatException>().having(
            (SeatCharacterFormatException e) => e.message,
            'message',
            allOf(contains('seat 3'), contains('player_charcoal')),
          ),
        ),
      );
    });

    test('a name on a family member is refused', () {
      expect(
        () =>
            SeatCharacter.decode(<String, Object?>{'id': 'girl', 'name': 'سارة'}, where: 'seat 0'),
        throwsA(isA<SeatCharacterFormatException>()),
      );
    });

    test('a value that is not an object is refused', () {
      expect(
        () => SeatCharacter.decode('girl', where: 'seat 0'),
        throwsA(isA<SeatCharacterFormatException>()),
      );
      expect(
        () => SeatCharacter.decode(<String, Object?>{}, where: 'seat 0'),
        throwsA(isA<SeatCharacterFormatException>()),
      );
    });
  });

  group('the in-memory store', () {
    test('a seat that was never written has no choice', () async {
      final MemorySeatStore store = MemorySeatStore();
      expect(await store.read(0), isNull);
      await store.write(0, const SeatCharacter(id: CharacterId.woman));
      expect((await store.read(0))?.id, CharacterId.woman);
      expect(await store.read(1), isNull, reason: 'seats do not leak into each other');
    });
  });

  group('the file store', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('seats-test');
    });

    tearDown(() async {
      if (temp.existsSync()) {
        await temp.delete(recursive: true);
      }
    });

    FileSeatStore store() => FileSeatStore(directory: () async => temp);

    test('a missing file and a missing key both mean no choice, not a crash', () async {
      final FileSeatStore seats = store();
      expect(await seats.read(0), isNull);
      await seats.write(1, const SeatCharacter(id: CharacterId.girl));
      expect(await seats.read(0), isNull, reason: 'seat 0 was never written');
      expect(await seats.read(1), isNotNull);
    });

    test('both cases survive a new store over the same directory', () async {
      await store().write(0, const SeatCharacter(id: CharacterId.playerSlate, name: 'عبد الرحمن'));
      await store().write(1, const SeatCharacter(id: CharacterId.glasses));

      // A fresh instance, as a hot restart would build.
      final FileSeatStore reopened = store();
      final SeatCharacter? player = await reopened.read(0);
      final SeatCharacter? family = await reopened.read(1);
      expect(player?.id, CharacterId.playerSlate);
      expect(player?.name, 'عبد الرحمن');
      expect(family?.id, CharacterId.glasses);
      expect(family?.name, isNull);

      // The file is the documented shape: a map keyed by seat number.
      final Map<String, Object?> raw = jsonDecode(
        await File('${temp.path}/${FileSeatStore.fileName}').readAsString(),
      ) as Map<String, Object?>;
      expect(raw.keys.toSet(), <String>{'0', '1'});
      expect(jsonEncode(raw['0']), '{"id":"player_slate","name":"عبد الرحمن"}');
      expect(jsonEncode(raw['1']), '{"id":"glasses"}');
    });

    test('writing one seat leaves the others alone', () async {
      final FileSeatStore seats = store();
      await seats.write(0, const SeatCharacter(id: CharacterId.girl));
      await seats.write(1, const SeatCharacter(id: CharacterId.man));
      await seats.write(0, const SeatCharacter(id: CharacterId.playerIvory));
      expect((await seats.read(0))?.id, CharacterId.playerIvory);
      expect((await seats.read(1))?.id, CharacterId.man);
    });

    test('a corrupt file is refused, not silently replaced', () async {
      final File file = File('${temp.path}/${FileSeatStore.fileName}');
      await file.writeAsString('not json');
      expect(store().read(0), throwsA(isA<FormatException>()));
    });

    test('fifty seats saved at once all land', () async {
      final FileSeatStore seats = store();
      // The name field saves on every keystroke, so writes overlap, and every
      // one of them is a read-modify-write of the whole map. Without a queue
      // each write puts back a file that has lost the seats written beside it.
      await Future.wait<void>(<Future<void>>[
        for (int seat = 0; seat < 50; seat++)
          seats.write(seat, SeatCharacter(id: CharacterId.playerRust, name: 'لاعب $seat')),
      ]);

      final Map<String, Object?> raw =
          jsonDecode(await File('${temp.path}/${FileSeatStore.fileName}').readAsString())
              as Map<String, Object?>;
      expect(raw.keys.length, 50, reason: 'a concurrent save took its neighbours with it');
      for (int seat = 0; seat < 50; seat++) {
        expect(raw['$seat'], isNotNull, reason: 'seat $seat was lost');
        expect((await seats.read(seat))?.name, 'لاعب $seat');
      }
    });

    test('a storm of keystrokes on one seat leaves one whole value', () async {
      final FileSeatStore seats = store();
      await seats.write(0, const SeatCharacter(id: CharacterId.playerIvory, name: 'س'));
      await Future.wait<void>(<Future<void>>[
        for (int i = 0; i < 40; i++)
          seats.write(0, SeatCharacter(id: CharacterId.playerIvory, name: 'سارة$i')),
      ]);

      final SeatCharacter? kept = await seats.read(0);
      expect(kept?.name, startsWith('سارة'));
      final Object? raw = jsonDecode(
        await File('${temp.path}/${FileSeatStore.fileName}').readAsString(),
      );
      expect(raw, isA<Map<String, Object?>>(), reason: 'the file arrived in pieces');
    });
  });
}
