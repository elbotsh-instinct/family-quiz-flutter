import 'dart:io';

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

  test('every cue the service names has a file on disk and in the bundle', () async {
    // Two checks, because they catch different mistakes and neither is enough
    // alone. The tests around this one hand in a bundle that says yes to
    // everything, so a cue whose file was never declared in pubspec would look
    // fine and be silent on the phone.
    //
    // The disk half is exact: a cue whose file is not in assets/audio fails
    // here every run. The bundle half is a fresh-build check - flutter test
    // serves a bundle built earlier in the same session, so a file deleted from
    // the tree is still in the cache until the next clean build, and a green
    // run here does not prove the file is still there. That is what the disk
    // half is for.
    final List<String> absent = <String>[];
    for (final MapEntry<SoundCue, String> cue in SoundService.cueAssets.entries) {
      if (!File(cue.value).existsSync()) {
        absent.add('${cue.key.name} -> ${cue.value}');
      }
    }
    expect(absent, isEmpty, reason: 'these cues name a file that is not in the tree: $absent');

    final SoundService real = SoundService(
      bundle: rootBundle,
      newPlayer: () => _FakeCuePlayer(SoundCue.tap, log),
    );
    await real.prepare();
    final List<String> missing = SoundCue.values
        .where((SoundCue cue) => !real.withAudio.contains(cue))
        .map((SoundCue cue) => '${cue.name} -> ${SoundService.cueAssets[cue]}')
        .toList();
    expect(
      missing,
      isEmpty,
      reason: 'these cues are named by the app and their file is not in the bundle: $missing',
    );
    await real.dispose();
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

  test('cold playback and warmup share players and the latest tap wins', () async {
    await Future.wait(<Future<void>>[
      service.prepare(),
      service.play(SoundCue.tap),
      service.play(SoundCue.tap),
    ]);
    expect(players, hasLength(SoundCue.values.length));
    expect(players.first.starts, 1);
    await service.dispose();
    expect(players.every((_FakeCuePlayer player) => !player.hasElement), isTrue);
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
  // Two callers reach prepare() at once: main.dart warms the service at boot
  // and the first screen warms it again in initState. The second one used to be
  // told the work was done while it was still running, so a tap in the first
  // moments played the system click instead of the file.
  test('two prepares at once build one set of players, and both wait for it', () async {
    final List<String> buildLog = <String>[];
    final List<_FakeCuePlayer> built = <_FakeCuePlayer>[];
    final SoundService concurrent = SoundService(
      bundle: _PresentBundle(),
      newPlayer: () {
        final _FakeCuePlayer player = _FakeCuePlayer(
          SoundCue.values[built.length % SoundCue.values.length],
          buildLog,
        );
        built.add(player);
        return player;
      },
    );

    final Future<void> boot = concurrent.prepare();
    // The screen's call, awaited on its own. On the old service this returned
    // straight away because the boot pass had already claimed the work.
    await concurrent.prepare();
    expect(
      built.length,
      SoundCue.values.length,
      reason: 'the second caller waited for the pass it found running: $buildLog',
    );
    await boot;

    expect(built.length, SoundCue.values.length, reason: 'one pass, not two: $buildLog');
    expect(concurrent.withAudio.length, SoundCue.values.length);

    // Both callers were told it was finished, so a play straight after reaches
    // a real player rather than the system sound.
    buildLog.clear();
    await concurrent.play(SoundCue.tap);
    expect(buildLog, contains('tap:resume'));
  });

  // A player that failed to build - the platform refused one, or the pass was
  // interrupted - used to leave that cue on the system click for the whole
  // session. It heals on the next play instead.
  test('a cue that failed to build heals on the next play', () async {
    int calls = 0;
    final List<String> buildLog = <String>[];
    final SoundService healing = SoundService(
      bundle: _PresentBundle(),
      newPlayer: () {
        calls++;
        if (calls == 1) {
          throw StateError('the platform refused the first player');
        }
        return _FakeCuePlayer(SoundCue.tap, buildLog);
      },
    );

    await healing.prepare();
    expect(
      healing.withAudio.length,
      SoundCue.values.length - 1,
      reason: 'the first cue failed to build: $buildLog',
    );

    buildLog.clear();
    await healing.play(SoundCue.tap);
    expect(buildLog.sublist(buildLog.length - 2), <String>[
      'tap:stop',
      'tap:resume',
    ], reason: 'the cue should be built and started on the play that needs it: $buildLog');
    expect(healing.withAudio.length, SoundCue.values.length);
  });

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
