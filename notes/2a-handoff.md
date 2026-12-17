# 2A handoff

Branch `phase2/2a-foundation`, cut from `ed851a03` (the green CI commit). It is
fifty commits long now, through 2B, 2C and most of 2D; the table below is what
2A itself added, and the section after it is where the branch actually stands.

## One seam left alone, and why

`lib/core/update/storage_probe.dart` holds an abstract `StorageProbe` and its one
implementation, `PlatformStorageProbe`. The abstract name appears nowhere outside
that file, so the dead-code sweep flagged it — and deleting it compiles, with a
single warning: `@override` on a method that no longer overrides anything. It
compiles only because the contract goes with it.

So it is not dead code. It is a declared seam with exactly one implementer and no
variable of its type: `PlatformStorageProbe` is constructed directly at its call
sites rather than through the interface. That is a question for whoever next works
in that file — should the call sites take a `StorageProbe` so a fake can stand in,
or should the abstract class go and the file be one class — and it is not a
defect, and it was not a sweep. Left as it is.

## The instruments have been wrong. Here is every time.

Read this before trusting a number, because each of these described something
other than what it claimed, and each was found by comparing it with the thing it
was supposed to be measuring.

| what the number said | what was actually true |
|---|---|
| the audit found 0 tap targets under 44 on the pill row | the pills were never collected: the walk only looked at widgets it recognised as targets |
| a 43.8 px target was under the floor | it was a 44 px target seen through rounding; there is a half-pixel epsilon now |
| type sizes were measured against the spacing scale | the type scale is a different ladder; every "off-ladder" size in the first pass was measured against the wrong list |
| an icon glyph counted as a text size | Material icon glyphs are Text with a font size; they are excluded now |
| the millionaire name field had a 31 px target at all nine sizes | it was the Semantics node of the line of TEXT inside a 48 px field — the fifth instrument error, and the one that produced the rule: a number that never moves with the screen is a question about the instrument first |
| the setup screen's last filter chip was clipped | it is a deliberate peek off a sideways row, faded on purpose; `clipped` now says which of three kinds it means |
| `QuizCategoryGrid` was dead | the widget was; the FILE was not, and deleting it took nineteen test files down |

Two more that were not the instrument but the same shape, and are worth having
beside them: a 62 px tile quoted for a screen that draws 78 (the number came from
the dead widget's file, not from the screen), and a message body written in one
place and sent from another, which arrived empty and read as delivered.

The rule that came out of all of it, in the audit file and here: a frame and a
table disagreeing is a question, not an answer — and the answer is whichever one
you can look at.

## State at 2D, read this first

* **The audit is clean where it matters.** No surface, at any of the nine sizes,
  has a tap target under 44 px, a hit-area overlap, or a text cut by a fixed box.
  What is left is content below the fold of a scroll view and one deliberate
  peek (setup's filter row). Numbers in `notes/2a-audit.md`.
* **`clipped` has three kinds now**, and only one is a defect: `scroll: null`
  (cut by a fixed box — always wrong), `scroll: vertical` (below the fold) and
  `scroll: horizontal` (a peek off a sideways row). Before the split the counter
  reported the setup screen's deliberate fade as broken.
* **The type floor is 12** and it holds on every surface this branch owns. What
  is left below it is millionaire-start and millionaire-end's own hand-written
  sizes (9, 10, 11, 12.5, 13.5) and the question screen's fractional scaled
  sizes: that is the parked millionaire type pass, waiting on the Astra question.
* **The host's breath samples, it does not rebuild.** 15 rebuilds in 60 frames,
  down from 60, with a band test (6% to 25% of the frame must change over half a
  second) so a frozen host fails and a thrashing one fails too.
* **The frame meter is in the app**, behind a long-press on the build number in
  الإعدادات: worst frame, average over the last few seconds, one copyable line.
  It has never been read on a device; that is what the next play session is for.
* **A capture is not a gate.** `capture` is a tag in `dart_test.yaml` for the
  motion capture, which writes 148 PNGs and cannot finish in a suite's window.
  `golden` is deliberately NOT tagged out: a tag may skip work that cannot gate
  and never work that can.

Three commits on top of `ed851a03` were 2A's own:

| commit | what |
|---|---|
| 1 | `test(audit)`: the capture instrument, its surface list, the `audit` tag in `dart_test.yaml` |
| 2 | `docs(2a)`: `notes/2a-audit.md`, the audit map and the two settled mechanisms |
| 3 | `theme`: the Phase 2 grid — spacing, radius and type ladders in `tokens.dart`, held by `test/theme/scale_test.dart` |

Nothing touches `lib/features/update`, `test/features/update`, the update
controller, the APK identity, the question bank or the game rules.

## Running the audit

```
flutter test --run-skipped -t audit test/visual/audit_capture_test.dart
```

26 seconds for 123 captures on one core. Output: `build/audit/before/*.png` and
`build/audit/before/index.json`. `build/` is git-ignored; the PNGs are never
committed and never a golden baseline.

## Captured, twelve surfaces

`home`, `character-pick`, `quiz-setup`, `quiz-board`, `quiz-question`,
`quiz-reveal`, `quiz-challenge`, `quiz-result`, `millionaire-start`,
`millionaire-question`, `millionaire-end`, `minigames-root` — each at nine sizes
(320x568, 360x640, 360x800, 390x844, 412x915, 430x932, 600x960, 960x600,
1280x800), plus `quiz-setup`, `quiz-board` and `character-pick` at text scales
100/115/130/150/200 %.

## Still to capture, in the order I would do them

1. `home-sheet` — the settings/updates/what's-new modal. Pump `FamilyQuizApp`,
   tap the settings button in `HomeHeader`, pump fixed frames.
2. `quiz-explain` — `QuizExplainStage` mid-flow: build a `QuizGame`, open a
   question, call `startChallenge()` then advance to the explain stage.
3. `round-review` — `RoundReview` with a played game.
4. `quiz-exit-dialog` — `QuizExitGuard` shown over a board.
5. `mini-explain` — `MiniExplainPage` for one game id.
6. `minigame-road`, `-tf`, `-buzz`, `-bid` — each `*Screen` takes its own game
   object; `test/features/minigames/*_golden_test.dart` has a working
   construction for every one and is the place to copy from.
7. `minigame-mara`, `-chain` — both live in `turn/` as `TurnDuelScreen`.
8. `minigame-who`, `-bus` — same pattern as 6.
9. `character-lab` — `CharacterScreen(devTools: true)`.

Each is one entry in the `surfaces` list in `test/visual/audit_capture_test.dart`.

## The shape of an index entry

```json
{
  "id": "quiz-setup", "title": "Quiz setup",
  "size": "320x568", "width": 320, "height": 568, "textScale": 1.0,
  "png": "build/audit/before/quiz-setup@320x568.png",
  "textSizes": [11.5, 13, 14, 15, 16, 16.5, 18, 19, 23, 26],
  "textColours": ["#FFACBAC8", "#FFFFF3DB"],
  "radii": [10, 12, 16],
  "textCount": 139,
  "clipped": [{"text": "نجوم وكواكب", "rect": {"x": -27.23, "y": 324.28, "w": 76.23, "h": 36},
               "fontSize": 13.0, "inScrollable": true, "scroll": "horizontal"}],
  "tapTargetCount": 15, "tapTargetsUnder44": 2,
  "smallestTapTargets": [{"w": 49, "h": 28, "x": 20, "y": 65.5, "kind": "GestureDetector"}],
  "overlaps": [{"a": {...}, "b": {...}, "area": 440.07}],
  "imageShare": 0.0,
  "failures": [],
  "edgeInk": {"top": 0, "bottom": 0, "left": 0, "right": 0}
}
```

`edgeInk` is bright pixels touching each boundary of the PNG — the only way to
catch a title whose box is on screen but whose glyphs are cut.

## Measured facts

All of them are in `notes/2a-audit.md` with tables. The ones not to re-derive:
ten text sizes on quiz setup, twelve on the board, thirteen on the question;
tap targets under 44 px (character pick 11 of 12, board 4 of 26, home 5 of 10);
the board is the only surface that overflows a `RenderFlex`, and only at 150 %
and 200 % text. The "every clipped box is below the fold" line is now known to be
wrong in two ways: some of them were peeks off a sideways row, and the field did
not say which. `scroll` says which. The 320x568 cut title does not reproduce.

## Harness behaviour that is not obvious from the code

* Pumping the same widget type twice keeps its `State`. A `Scrollable` then
  carries one size's scroll offset into the next capture, which is exactly how
  the "cut title" picture was made. `captureSurface` is always followed by
  `pumpWidget(const SizedBox.shrink())`.
* `toImage` must run inside `runAsync`, or the image codec never completes.
* `pumpAndSettle` is illegal on any screen with a host on it; fixed pumps only.
* Asset-backed screens need `settleImages` before the capture.
* Text scale goes through `tester.platformDispatcher.textScaleFactorTestValue`,
  and the app clamps it at 1.6, so 200 % is really 160 %.
* The cast atlas needs `CharacterAtlasCache.instance.preload` in `setUpAll`.
* The instrument clips each tap-target rect to its nearest scrollable before
  comparing rectangles; without that, a tile scrolled past the edge looks like
  it is sitting under the button below the list.
