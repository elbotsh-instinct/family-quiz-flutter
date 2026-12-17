# Phase 1.5 delivery: what is proven, and what is not

The five buckets the phase asks for, by name. A bucket only holds what it can
prove on this machine: no Android device, no emulator with KVM, no Android SDK,
and a JVM at 11 where AGP 8 needs 17.

## 1. Implemented

In the tree, reviewed line by line, and exercised by the tests in bucket 2.

| Area | Where | What changed |
| --- | --- | --- |
| Build number is the authority | `lib/core/update/update_manifest.dart`, `update_checker.dart` | The manifest carries `build`; the comparison is `(version, build)` with the build deciding, and a name-only manifest is a documented fallback that still refuses an older build. |
| One state machine | `lib/core/update/update_state.dart` | Thirteen phases and an explicit transition table; an invalid transition is refused, never silent. |
| Download that survives | `lib/core/update/update_downloader.dart` | Range resume, 416 recovery, pause/cancel, speed and ETA, free-space check before the first byte, hash and identity gate before anything is called ready. |
| Pending work across launches | `lib/core/update/update_store.dart` | A `PendingDownload` and a `PendingInstall` record, resume on launch, expiry and supersede rules. |
| Disk space, really wired | `lib/core/update/storage_probe.dart`, `MainActivity.kt` (`freeBytes` via `StatFs`) | Not a test seam: the platform probe calls the channel, and a refusal means "do not block" instead of a false no-space. |
| Controller | `lib/features/update/update_controller.dart` | Generations, throttled progress, install proof, quiet check on launch. |
| The row itself | `lib/features/update/update_section.dart` | Per-state icons, 8px bar with a percentage, speed and time left, facts kept in every failure, the copy matched to the one button each state actually has. |
| What's New | `lib/features/update/whats_new.dart`, `update_manifest.dart` | Notes travel in the pending-install record, appear once after a launch proves the new build, work offline, and dismiss immediately then persist. |
| Release path | `tools/release/make_update_json.sh`, `.github/workflows/release.yml` | The manifest is generated from the built APK's own identity, and a dry run publishes nothing. |
| Build and test only | `.github/workflows/build-test.yml` | New: debug build plus the full suite, no keystore, no secret, no tag. |

## 2. Tested by simulation

Real files, real loopback sockets, a real widget tree. Nothing here ran on a
phone.

- The twenty-four scenarios in `docs/UPDATE_TEST_MATRIX.md`, each with the test
  that would fail if the answer stopped being true.
- The ten stability questions B1 to B10, answered with a test per question in
  `test/features/update/update_resume_and_record_test.dart`,
  `update_defects_repro_test.dart` and `update_scenarios_test.dart`.
- The downloader against a real socket, including a resume that the server sees
  as `Range: bytes=5000-` (`test/features/update/update_real_socket_test.dart`).
- Fifty panel pictures at five sizes (`test/visual/update_panel_shots_test.dart`)
  and three inside the real settings sheet
  (`test/visual/update_in_home_shots_test.dart`).
- The cycle video, rendered frame by frame from the same tree
  (`test/visual/update_cycle_frames_test.dart`), labelled simulated on every
  frame.

Green today on this machine: 196 (core, release, theme) + 143 (update, home,
characters) + 81 (app, minigame rules and widgets) + 7 (update shots) = 427
tests, `dart analyze --fatal-infos` clean.

Not re-run today: the quiz, millionaire and minigames golden suites. They are
slow enough that a single command here is capped before they finish, and the
diff does not touch a file under `lib/features/quiz`, `lib/features/millionaire`
or `lib/features/minigames` (`git diff --name-only a3b20f6..HEAD`). They were
green at the last full run of the suite (812 tests) earlier in this phase.

## 3. Actually built on Android

**Nothing.** No build ran on this machine: there is no Android SDK, no emulator
with KVM, and the JVM is 11 where AGP 8 needs 17. No workflow run was dispatched
either, because this environment has no GitHub credentials.

What is ready for the machine that has a toolchain:

1. Connect GitHub, or open the repo yourself.
2. Actions -> build-test -> Run workflow (or open a pull request; the workflow
   also runs there). No input, no secret.
3. Expect: `flutter pub get`, `dart analyze --fatal-infos`, `flutter test`
   (427+ tests), `flutter build apk --debug`, then the APK and the test report
   as artifacts named `build-test-<sha>`.

Nothing in that workflow touches the release path, the keystore, a tag or a
repository setting.

## 4. Tested on a device

**Nothing.** No device was connected at any point. Every statement about the
installer, the permission screen, the return from it and the signature check is a
review of `MainActivity.kt` plus a Dart test with a fake installer, not a run.

## 5. Not verified

| Item | Why it could not be verified here | What would verify it |
| --- | --- | --- |
| The Android build compiles | No SDK, JVM 11 | Run `build-test` on a machine with the toolchain |
| The system installer opens | No device | Press install on a phone |
| The permission screen and the return from it | No device | Refuse, get sent to settings, allow, come back, press install |
| The signing-certificate comparison | Kotlin not compiled here | Build, install, hand it a differently-signed APK, watch it refuse |
| Real speed and time left on mobile data | Loopback has no latency | One download on the family's phone |
| A real process kill mid-download | Simulated with a cut transfer and a partial file | Kill the app from recents mid-download, reopen |
| The panel on the actual tablet | Rendered at 412x915 from the widget tree | Look at it on the S10 Lite |
| The update actually reaching a phone | Publishing is out of scope for this phase | A real release, after his review |

## How to run everything here

    dart analyze --fatal-infos
    flutter test
    flutter test test/visual/update_panel_shots_test.dart --dart-define=SHOT_DIR=/tmp/shots
    flutter test test/visual/update_in_home_shots_test.dart --dart-define=SHOT_DIR=/tmp/shots
    flutter test test/visual/update_cycle_frames_test.dart --dart-define=FRAME_DIR=/tmp/frames
    flutter test test/visual/update_cycle_frames_test.dart --dart-define=FRAME_DIR=/tmp/frames \
      --dart-define=SEGMENT=after --dart-define=APP_VERSION=0.2.1
    ffmpeg -framerate 15 -i /tmp/frames/frame-%04d.png -c:v libx264 -pix_fmt yuv420p out.mp4
