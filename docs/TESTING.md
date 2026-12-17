# Testing this project

Two kinds of run, and the difference matters because one of them writes files.

## The daily run

    flutter pub get
    dart analyze --fatal-infos
    flutter test

That runs every test in `test/`, including the visual ones. The visual tests
render the real widget tree at real sizes and assert that nothing throws, that
the layout fits and that every state draws — the same coverage the exported
pictures come from. What they do **not** do without a define is write anything:
the export is gated on `SHOT_DIR` / `FRAME_DIR`, so a plain run never touches
the disk and can never fail because a folder does not exist.

## The media run (optional, produces the artefacts)

Only when someone needs the pictures or the video:

    flutter test test/visual/update_panel_shots_test.dart  --dart-define=SHOT_DIR=/tmp/shots
    flutter test test/visual/update_in_home_shots_test.dart --dart-define=SHOT_DIR=/tmp/shots
    flutter test test/visual/update_cycle_frames_test.dart  --dart-define=FRAME_DIR=/tmp/frames
    flutter test test/visual/update_cycle_frames_test.dart  --dart-define=FRAME_DIR=/tmp/frames \
        --dart-define=SEGMENT=after --dart-define=APP_VERSION=0.2.1
    ffmpeg -framerate 15 -i /tmp/frames/frame-%04d.png -c:v libx264 -pix_fmt yuv420p out.mp4

CI does this in the `media` job, writes into `$RUNNER_TEMP`, and uploads the
result as an artifact. It is a separate job so a media run cannot make the daily
verification red, and the daily job still runs the same assertions without it.
Nothing is skipped and nothing is deleted to make either job pass.

## What the media job needs, and what it does not

The three visual tests need **no display and no system font**. They render in the
headless test engine, and every font they draw with comes from the app's own
bundle through `rootBundle` (`loadTestFonts` in `test/support/test_harness.dart`),
which is why a runner with no X server and no installed Arabic fonts can render
Arabic correctly. If a font asset ever went missing, `_probe_test.dart` fails on
its ink measurement rather than quietly drawing boxes.

The only extra the job needs is **ffmpeg**, and only for the stitch. A stock
`ubuntu-latest` runner does not ship it — the first run of the media job failed
with exit 127 on that step — so the job installs it explicitly and prints
`ffmpeg -version` before stitching, so a future image that drops it fails on the
install step with the tool's name in the log.

## Platforms

| Platform | What works | What does not |
| --- | --- | --- |
| Linux (CI) | everything, including the release script tests | — |
| macOS | everything, including the release script tests | — |
| Windows | the app, the update system, the visual tests | the release script tests, which drive `tools/release/make_update_json.sh` through `bash` |

`test/release/make_update_json_test.dart` is tagged `@TestOn('!windows')`. That
is a platform tag with a reason, not a silent pass: the release pipeline is a
bash script and runs on Linux in CI, so the test runs where the thing it tests
runs. Windows has no supported path to the release pipeline at all, and that is
the honest statement rather than a green tick.

Everything else is platform independent: the temporary folders a test uses are
created under `Directory.systemTemp`, deletes tolerate a write that is still in
flight (which is what Windows reports as a busy directory), and nothing writes to
a fixed path such as `/tmp/shots` unless a define asks for it.

## The rendering probe

`test/visual/_probe_test.dart` draws three lines of the app's own type — two
Arabic, one Latin — and asserts that ink landed on the screen, in a sane amount,
and that the picture was written to a temporary folder. It exists because a font
that fails to load renders as an empty block or a wall of boxes, and both of
those are invisible in a passing widget test that only checks that `Text` exists.
