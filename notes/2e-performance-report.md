# تقرير الأداء (the performance report)

What the game costs, on what, measured how. Every number here can be re-taken
with a command or a tap; the command is written next to it. What could not be
measured is named at the end rather than left out, because a report that only
lists what it has is a report that hides its own edges.

## What is being measured, and what is not

The budget is 16.7 ms a frame at 60 Hz. Two different things are measured
against it and they are not interchangeable:

* **In the app, on a phone**: the labelled per-frame meter records every frame's
  build and raster time with the screen that produced it. That is the only
  source of real frame times.
* **In the harness, on a desktop**: element rebuild counts and the widget-build
  cost per frame. These say what the tree does, not how long a phone takes. A
  rebuild count is comparable across commits on the same machine; it is not a
  millisecond figure and is never quoted as one.

## ١. The clock: a 94% cut in rebuilds

Before: the quiz root rebuilt its whole subtree on every tick of the one-second
clock - 985 elements for five ticks, 197 a second, on a screen where only the
ring and its digits read the seconds.

After: the root rebuilds only when the structure moves, and the ring listens to
the game itself - 56 elements for five ticks, 11 a second. 94% fewer rebuilds.

Re-take: `flutter test test/performance/quiz_rebuild_test.dart`.

## ٢. Per-frame widget work, as the harness sees it

From `test/performance/phase2_budget_test.dart`, one pass each:

| screen | elements rebuilt per frame | build cost p50 / p95 |
|---|---|---|
| quiz question 412x915 | 0.00 | 37 / 56 µs |
| quiz question 360x640 | 0.00 | 37 / 760 µs |
| millionaire 412x915 | 1.00 | 2019 / 3564 µs |
| millionaire 360x640 | 1.00 | 942 / 1983 µs |
| millionaire 412x915, motion off | 1.00 | 916 / 2469 µs |

Read the columns for what they are: the quiz question rebuilds nothing per frame
because its host only rebuilds on structure; the millionaire rebuilds one
element per frame because its host breathes every frame, which is the largest
per-frame item on that screen by a wide margin and a fact to keep rather than a
defect to chase blindly.

Re-take: `flutter test test/performance/phase2_budget_test.dart`.

## ٣. The audit: 1,182 flags, zero defects

The capture instrument walks 249 frames - every surface at nine sizes, plus five
text scales on three of them - and flags any text that runs past the screen edge
or past a fixed box. The count is 1,182, and the count is not the finding:

* 1,154 are `scroll: vertical` - below the fold of a scroll view, reachable.
* 28 are `scroll: horizontal` - the setup screen's deliberate chip peek.
* 0 are `scroll: null` - cut with nothing to scroll to it, the only kind that is
  always a defect. `defect: true` in the index, and it is zero on every surface
  at every size.

Re-take: `flutter test --run-skipped -t audit test/visual/audit_capture_test.dart`,
then read `build/audit/before/index.json`.

## ٤. The frame meter itself

In the app: الإعدادات → long-press the build number → «عدّاد الفريمات». It shows
the worst frame per screen with the frames that screen contributed, the age of
the window, and the count of frames that were built and never rasterized. The
copyable line starts with the version and build, so a reading carries the build
it was taken on.

A frame that was built and never rasterized carries zeros in its raster phases,
so its span is negative and it can never win a max; it is counted on its own
line instead, because that count is the only thing that would ever reveal it.

The test that holds the labelling: `test/core/performance/frame_stats_attribution_test.dart`.
It was proved red by taking the label from the current screen instead of from
the frame's vsync start, which is the mistake it exists to catch.

## ٥. The one phone reading that exists, and why it is not a game reading

His line, verbatim:

`v0.2.1+25 · android CP2A.260605.016.S928BXXS6EZK1 · frames 25 · build 0.7 ms · raster 5.9 ms · worst 27.4 ms`

What it measured: the settings sheet and the meter dialog's own entrance. The
meter of that build kept a three-second window and was reachable only from
settings, so by the time it could be read every gameplay frame had aged out.
The 25 frames are the sheet, and 27.4 ms is one frame of it.

What it does say: a normal frame on that phone is about 6.6 ms of the 16.7
budget, and raster is eight times build - the signature of a narrow rebuild and
a wide repaint. At 5.9 ms raster that asymmetry is not costing a frame, which is
why the RepaintBoundary change was decided against rather than made.

## What is still missing, and what it needs

1. **A game reading from a phone.** The labelled meter is in v0.2.3, so one play
   session answers it: play, open the meter, copy the line. It gives the worst
   frame per screen, which is the number that was never taken.
2. **The phones the family actually uses.** The weakest of them is the budget. A
   reading from his S24 Ultra says what a flagship does; it does not say whether
   the game is smooth on the oldest phone in the family.
3. **A frame-time number for the millionaire's per-frame rebuild.** The harness
   can say it is one element a frame; only a phone can say what that costs.
