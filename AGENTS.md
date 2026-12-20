# Family Quiz development guide

Use the Flutter version in .fvmrc. The UI imports material_ui. Follow the SDK and package pins before changing dependencies.

## Map of the code

- lib/core/modes/mode_registrations.dart lists the three public modes. The home card emblem lives in lib/features/home/widgets/mode_emblem.dart.
- lib/features/quiz/quiz_game.dart owns scoring, turn order and the question state. quiz_mode.dart connects those states to the clock, sound and resume store. A snapshot references the active question by ID, preserves the choice order and records consumed IDs. Validate old JSON and malformed snapshots before changing this format. The grid reads the two teams separately.
- lib/features/minigames/mini_game.dart lists the games. The menu, random entry and three-game evening live in minigames_root.dart. The two turn games share turn_duel_game.dart. Use the same ID in intro/mini_identity.dart and theme/mini_theme.dart. mini_space.dart paints the room. mini_kit.dart hosts shared controls.
- lib/features/millionaire/millionaire_game.dart owns the run. millionaire_rules.dart owns payouts. The question screen schedules the reveal. The stage widgets draw the lights, ladder, medals and answer plates. Only expose completedQuestions after the run ends.
- Treat text from banks, downloaded packs and archives as game data. Avoid changing assets/bank for presentation work.

## Change checklist

1. Reproduce the issue with a focused test. Keep game rules independent of animation duration and callback ordering.
2. Use GameTimer for foreground countdowns and cancel in dispose. Pass a stable event to GameMotion so a rebuild cannot replay a cue. Use the low quality profile and reduced motion for a second pass.
3. Route effects through SoundService and the mode cue map. Rebuild show_*.wav with python tools/audio/render_show.py. Keep original source recordings and licences.
4. Run flutter pub get, dart analyze --fatal-infos, then flutter test. Live tests are opt-in. Use flutter test -x golden for a quick logic and widget pass.
5. Review Arabic at 320 and 412 logical pixels, including long names, large text, mute, background and resume, rapid taps, exit and replay. Exercise a failed reveal and a safe rung. Review generated screenshots before accepting any new baselines. Linux and Windows can rasterize fonts differently.
6. Keep pubspec.yaml and lib/core/app_info.dart in sync. Report device-only checks separately from simulated widget tests.

## Focused checks

    flutter test test/core/game_timer_test.dart test/core/audio/sound_service_test.dart test/core/round_review_test.dart
    flutter test test/features/quiz/quiz_resume_test.dart test/features/millionaire/millionaire_game_test.dart
    flutter test test/minigames_rules_test.dart test/minigames_widgets_test.dart test/features/minigames/mini_sound_map_test.dart
    flutter test --update-goldens test/visual/home_golden_test.dart

For timing issues, use tester.pump with specific durations. Screens with a repeating studio sweep do not settle. Check the event before and after the boundary and dispose the widget tree before ending the test.

## Playing back explanations

ModeExplainPage and MiniIntro own the playback clocks. LessonControls pauses both the clock and the real AudioNarrator. The two full-length explainers use recorded clause boundaries in QuizExplainCaption and MillionaireExplainCaption. Their duration must match the corresponding WAV. For each mini-game, edit intro/intro_beats.dart and keep the identity ID stable.

To export quiz frames in PowerShell, set the following variables in the current session. For the other show use millionaire and 24.40. The recording test renders the scene without controls.

    $env:REC_MODE = 'quiz'
    $env:REC_TO = '18.64'
    $env:REC_FPS = '15'
    $env:REC_DIR = 'build/shows/quiz'
    flutter test --timeout 10m test/visual/explain_record_test.dart

The app uses live Flutter scenes. Exported MP4 previews are optional and stay outside the Android bundle.

## The update system, for the next developer

Read `docs/UPDATE_SYSTEM.md` before touching anything under `lib/core/update` or
`lib/features/update`. The short version:

- `lib/core/update/update_state.dart` holds the thirteen phases and the only legal
  moves between them. `UpdateController` enforces the table: an illegal transition
  asserts in a test and is refused with a log line on a phone. Adding a phase means
  adding a row and a case in `test/core/update/update_state_test.dart`.
- The offer is decided by `versionCode`, not by the version name. `update.json`
  carries `build`, and a manifest whose build is not greater is refused before
  anything is downloaded. Bump `version: X.Y.Z+N` in `pubspec.yaml` on every
  release and keep `lib/core/app_info.dart` in step (a test enforces it).
- One authoritative state: `UpdateView` on `UpdateController`. The checker and the
  downloader report steps; nothing else decides what the row says.
- Every check, download and install takes a generation number. A step that comes
  back with an older number is dropped. Do not add an async path that skips this.
- Nothing is claimed before it is proven. "Ready" means size, SHA-256 and the APK
  identity all passed; "installed" means a later launch is running the new build
  (`confirmPendingInstall`).
- A partial download is kept on purpose. Only a file proven wrong is deleted.
- The content pack is a separate system: one install at a time, never under an
  open round, and never a failure that reaches the screen nobody asked from.
  The pack fetch is one GET with no range and starts over on the next attempt,
  so the content failure line must not promise a resume; only the APK downloader
  asks for ranges and keeps what it got.
- The embedded bank's version is read from the tree, never from an APK:
  `jq -r .version assets/bank/bank.json`. It is v529 at e45563c and at every tree
  after it (it became v529 at 06f2871, "0.2.0 as delivered"). An APK reporting
  v528 was built before that commit, so comparing an APK's bank version with a
  branch's compares two artifacts rather than finding a fault.
- `docs/UPDATE_TEST_MATRIX.md` maps the twenty-four scenarios to their tests and
  says which ones are simulated. The native seam in `MainActivity.kt` is not
  compiled on this machine; treat it as reviewed, not proven.

## Pushing, and who can

No task lane has a git credential for this repository. From inside one: `gh auth
status` reports no signed-in host, no credential helper is configured, and the
environment carries no token. A commit made in a task lane's worktree therefore
stays in that worktree until a lane that can push applies it - and a worktree is
not a backup. A commit is not delivered until it is on the remote.

So a lane that cannot push hands over the work as files, not as a branch name:
`git format-patch --stdout <base>..<tip>` (one mbox, applies with `git am`), or
`git bundle create` for an exact copy, with the base sha and the tip tree stated
beside them. The lane that can push applies them in order and reports the tip.

One trap in this checkout, and it is a clone problem rather than a patch problem:
`git am` can die with "unable to unpack ... is not a valid object" because the
worktree shares an object store with an older clone whose packfiles are
unreadable (the same packs print "not a GIT packfile" during worktree commands).
`git apply` never reads that store, so apply the mails one at a time with
`git apply` and commit the result, or use the bundle. A fresh clone does not have
the problem.

Releasing: `docs/RELEASE_GUIDE.md`. The manifest is written by
`tools/release/make_update_json.sh` from the built APKs, never by hand.
