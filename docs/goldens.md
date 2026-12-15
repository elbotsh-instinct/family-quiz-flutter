# Golden images

A golden test renders a screen and compares the pixels against a stored PNG in
`goldens/` beside it. It is the only guard the app has against a layout quietly
moving.

## They are not part of the default run

Every golden test carries the `golden` tag, and `dart_test.yaml` skips that tag
the same way it skips `live`. A guard that fails on every ordinary run teaches
everyone to ignore red, so it runs when someone asks for it:

```bash
flutter test --run-skipped -t golden                      # check the pixels
flutter test --run-skipped -t golden --update-goldens     # accept a change
```

`flutter test` on its own never touches them.

## The baselines are only valid on one environment

These PNGs were generated on:

- Flutter 3.50.3, channel stable (framework revision 493b58a7f9)
- Dart 3.14.3
- the `flutter_test` renderer of that release, with the app's own fonts loaded
  through `loadTestFonts()`

Text rendering, font hinting and the image codecs change between Flutter
releases, so a baseline generated on one version fails on another by a wide
margin with nothing wrong with the screen. When Flutter is upgraded, re-render
them in the same commit as the upgrade and say so in the message. Do not chase a
pixel diff that came from the toolchain.

## What a failing golden writes

`test/**/failures/` holds the diff, the masked image and the master image of a
failed comparison. That whole tree is gitignored: the only images in git are the
ones a test reads on purpose.

## Current state

50 of the 64 golden tests have a baseline that matches this environment. The
other 14 are minigame captures whose tests fail before the comparison:

- an `MissingPluginException` from `audioplayers` fails the test outright, and
- `expectNoEmptyBand` reports a band of empty chrome on the `who` screen.

Those are real failures with real causes, not stale baselines, and their stored
PNGs are left alone until the causes are fixed.

Four `who` baselines are gone on purpose: `who_play_320_android.png` was byte for
byte the same file as `who_summary_320_android.png`, and `who_play_android.png`
the same as `who_summary_android.png`. Two captures of one state protect nothing,
and the tests that own them fail before the comparison anyway. They come back
when the who screen is fixed and re-rendered.
