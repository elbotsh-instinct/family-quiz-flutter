# Renders and the fake clock: why a screenshot can show an empty character

A render harness that pumps a widget under `testWidgets` runs on a fake clock.
Real async work does not finish on a fake clock: an image decode that is waiting
on the asset bundle stays waiting, and `pumpAndSettle` cannot settle it because
nothing is animating. This is the shape of a bug that has now cost two rounds of
review, so it is written down once here.

## The symptom

A screen renders with a character's **box laid out and nothing painted in it**.
The layout is right, the sizes are right, and the picture looks like the app
never mounted the figure.

## Why it happens

`HostFigure` loads its own atlas (`lib/features/characters/widgets/host_figure.dart`):
it checks `CharacterAtlasCache` in `initState`, and if the atlas is not there it
starts a decode and paints a placeholder box until the decode completes.

Under the fake clock that decode never completes, so the **first screen in a test
file that draws the host is the one that comes out empty**. Every later screen in
the same file finds the atlas already in the singleton cache and looks correct.
One run, one file, two different answers for the same widget.

The Millionaire host was invisible in its goldens for the same reason.

## The rule

Decode every atlas a file's screens will draw **before** the first
`testWidgets`, in `setUpAll`, where the clock is real:

```dart
setUpAll(() async {
  await loadTestFonts();
  await CharacterAtlasCache.instance.preload(<CharacterId>[CharacterId.host]);
});
```

`CharacterAtlasCache.preload` is the only supported entry point; it skips ids in
`CharacterId.pendingAtlas` and awaits one decode per id.

If a single test needs a decode that starts inside the test body, wrap it in
`tester.runAsync(...)`, which runs on the real clock.

## How to tell a harness problem from a real one

- Check whether the **same widget** draws on a later screen in the same file. If
  it does, the first screen's empty box is the harness.
- Assert on pixels or on the figure's own rect, not on "the screen rendered".
- When the atlas genuinely cannot be read, the figure now shows `MissingAtlasTile`
  naming the character (`test/features/characters/host_figure_test.dart`). A
  blank box is never the correct answer to a missing atlas.

## Where a render test may write

Inside the package, never at an absolute path outside it. `reaction_frames_test`
wrote its PNGs to `/downloads/reaction-frames` and passed for a week on the box
where that directory exists; the first CI run it reached failed, because the
runner has no `/downloads` and an unprivileged user cannot create one at `/`.
The guard had an invisible dependency on the machine it was written on.

The rule: a test that produces a file writes it under `build/` (gitignored,
writable everywhere, and it is what `flutter build` uses anyway), or into
`Directory.systemTemp`. If you need the artefact afterwards, copy it out from
there. A path that starts with `/` in a test is a path that only one machine
can honour.
