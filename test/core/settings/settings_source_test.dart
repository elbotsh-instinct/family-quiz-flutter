import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:family_quiz/app/app_scope.dart';
import 'package:family_quiz/core/bank/bank_images.dart';
import 'package:family_quiz/core/modes/mode_registrations.dart';
import 'package:family_quiz/core/audio/sound_service.dart';
import 'package:family_quiz/core/settings/settings_controller.dart';
import 'package:family_quiz/core/settings/settings_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// One mute, one motion switch, one place they live.
///
/// The sound service used to carry its own `enabled` flag that nothing ever set,
/// so the switch in the settings sheet did not reach it, and `reduceMotion` was
/// read by nobody at all.

class _MemoryStore implements SettingsStore {
  _MemoryStore([this.saved = const AppSettings()]);

  AppSettings saved;
  int writes = 0;

  @override
  Future<AppSettings> load() async => saved;

  @override
  Future<void> save(AppSettings settings) async {
    saved = settings;
    writes += 1;
  }
}

class _PresentBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(Uint8List.fromList(<int>[0]));
}

class _CountingPlayer implements CuePlayer {
  int starts = 0;

  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {}

  @override
  Future<void> setSource(Source source) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> resume() async => starts += 1;

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the mute switch in the settings reaches the sound service', () async {
    final SettingsController settings = SettingsController(store: _MemoryStore());
    final List<_CountingPlayer> players = <_CountingPlayer>[];
    final SoundService service = SoundService(
      bundle: _PresentBundle(),
      newPlayer: () {
        final _CountingPlayer player = _CountingPlayer();
        players.add(player);
        return player;
      },
    )..settings = settings;
    await service.prepare();

    final int index = SoundCue.values.indexOf(SoundCue.tap);
    await service.play(SoundCue.tap);
    expect(players[index].starts, 1, reason: 'not muted yet');

    await settings.setMuted(true);
    await service.play(SoundCue.tap);
    expect(players[index].starts, 1, reason: 'a muted app plays nothing');

    await settings.setMuted(false);
    await service.play(SoundCue.tap);
    expect(players[index].starts, 2, reason: 'unmuting gives the sound back');
  });

  test('a change is saved and the tree is told', () async {
    final _MemoryStore store = _MemoryStore();
    final SettingsController settings = SettingsController(store: store);
    int notices = 0;
    settings.addListener(() => notices += 1);

    await settings.setMuted(true);
    expect(settings.value.muted, isTrue);
    expect(store.saved.muted, isTrue);
    expect(store.writes, 1);

    await settings.setReduceMotion(true);
    expect(store.saved.reduceMotion, isTrue);
    expect(store.saved.muted, isTrue, reason: 'one switch does not undo the other');
    expect(notices, 2);

    await settings.setMuted(true);
    expect(store.writes, 2, reason: 'setting the same value again writes nothing');
  });

  test('what was saved is what the app reads at boot', () async {
    final _MemoryStore store = _MemoryStore(const AppSettings(muted: true, reduceMotion: true));
    final SettingsController settings = SettingsController(store: store);
    await settings.load();
    expect(settings.value.muted, isTrue);
    expect(settings.value.reduceMotion, isTrue);
  });

  test('the app state hands out the one controller', () {
    final SettingsController settings = SettingsController(store: _MemoryStore());
    final AppState state = AppState(
      registry: buildModeRegistry(),
      bank: null,
      images: BankImageResolver(bundledRefs: const <String>{}),
      settings: settings,
    );
    expect(state.settingsController, same(settings));
  });
}
