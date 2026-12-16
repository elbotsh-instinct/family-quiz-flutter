import 'package:audioplayers/audioplayers.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A player the test can watch, standing in for the audio plugin.
///
/// It copies the one behaviour that made the app go silent: with the package
/// default of [ReleaseMode.release] the player drops its audio element when the
/// cue ends, so the next resume() has nothing to start.
class _FakeCuePlayer implements CuePlayer {
  _FakeCuePlayer(this.cue, this.log);

  final SoundCue cue;
  final List<String> log;
  ReleaseMode mode = ReleaseMode.release;
  bool hasElement = false;
  int starts = 0;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {
    mode = releaseMode;
    log.add('${cue.name}:releaseMode:${releaseMode.name}');
  }

  @override
  Future<void> setSource(Source source) async {
    hasElement = true;
    log.add('${cue.name}:source');
  }

  @override
  Future<void> stop() async {
    log.add('${cue.name}:stop');
    if (mode == ReleaseMode.release) {
      hasElement = false;
    }
  }

  @override
  Future<void> resume() async {
    log.add('${cue.name}:resume');
    if (!hasElement) {
      throw StateError('${cue.name}: no element to start');
    }
    starts++;
  }

  @override
  Future<void> dispose() async {
    hasElement = false;
  }

  /// The end of a cue, the way the platform reports it.
  void end() {
    if (mode == ReleaseMode.release) {
      hasElement = false;
    }
  }
}

class _PresentBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(Uint8List.fromList(<int>[0]));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> log;
  late List<_FakeCuePlayer> players;
  late SoundService service;

  setUp(() {
    log = <String>[];
    players = <_FakeCuePlayer>[];
    service = SoundService(
      bundle: _PresentBundle(),
      newPlayer: () {
        final _FakeCuePlayer player = _FakeCuePlayer(
          SoundCue.values[players.length % SoundCue.values.length],
          log,
        );
        players.add(player);
        return player;
      },
    );
  });

  test('one player per cue, and none of them releases itself on the end', () async {
    await service.prepare();

    expect(players.length, SoundCue.values.length);
    expect(service.withAudio.length, SoundCue.values.length);
    expect(
      players.every((_FakeCuePlayer player) => player.mode == ReleaseMode.stop),
      isTrue,
      reason: 'a player that releases on the end cannot start again: $log',
    );
  });

  test('every cue starts again after its own cue has ended', () async {
    await service.prepare();

    for (final SoundCue cue in SoundCue.values) {
      final _FakeCuePlayer player = players[SoundCue.values.indexOf(cue)];
      for (int round = 0; round < 3; round++) {
        await service.play(cue);
        expect(player.starts, round + 1, reason: '${cue.name} went silent on round $round: $log');
        player.end();
      }
    }
  });

  test('play rewinds and starts, and never waits on a seek', () async {
    await service.prepare();
    log.clear();

    await service.play(SoundCue.stamp);

    final List<String> calls = log.where((String l) => l.startsWith('stamp:')).toList();
    expect(calls, <String>['stamp:stop', 'stamp:resume']);
  });

  test('a player that throws is a quiet cue, not a crash', () async {
    await service.prepare();
    final _FakeCuePlayer player = players[SoundCue.tap.index];
    player.hasElement = false;

    await expectLater(service.play(SoundCue.tap), completes);
  });

  // The report was that the app goes silent after about a minute of play. There
  // is no clock anywhere in this service: nothing here knows how long the app
  // has been open, so the only way it could go quiet is by wearing its players
  // out. Two hundred cues in a row, the way five minutes of a real round fires
  // them, and every one has to reach its player.
  test('a long session does not wear the players out', () async {
    await service.prepare();
    final Map<SoundCue, int> expected = <SoundCue, int>{};

    for (int play = 0; play < 200; play++) {
      final SoundCue cue = SoundCue.values[play % SoundCue.values.length];
      await service.play(cue);
      final _FakeCuePlayer player = players[SoundCue.values.indexOf(cue)];
      player.end();
      expected[cue] = (expected[cue] ?? 0) + 1;
      expect(
        player.starts,
        expected[cue],
        reason: 'cue ${cue.name} stopped starting on play $play: $log',
      );
    }
  });
}
