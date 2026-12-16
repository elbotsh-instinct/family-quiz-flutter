# Golden images

A golden test renders a screen and compares the pixels against a stored PNG in
`goldens/` beside it. It is the only guard the app has against a layout quietly
moving.

## They are part of the default run

Every golden test carries the `golden` tag. That tag used to be skipped in
`dart_test.yaml`, which meant `flutter test` drew no golden at all and printed
green: a guard suite that reported on screens it never drew. It is not skipped
any more, and `./tool/verify.sh` is the command that proves the tree.

```bash
./tool/verify.sh                                            # analyze + every chunk, goldens included
flutter test --tags golden                                  # only the pixels
flutter test --tags golden --update-goldens                 # accept a change
```

The suite is 669 cases, 76 of them goldens. The figure 1,088 that was quoted
around the 0.1.19 release was wrong twice over: it counted each file's hidden
`loading` entry as a test, and it added a golden run on top of a default run in
which the goldens had been skipped. The command prints the honest number, and it
fails when the golden count is zero.

A partial run is never a pass: `./tool/verify.sh --only <chunk>` prints PARTIAL
and exits non-zero, so a single chunk cannot be quoted as proof of the tree.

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
