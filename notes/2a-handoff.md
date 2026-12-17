# 2A handoff

Branch `phase2/2a-foundation`, cut from `ed851a03` (the green CI commit). Three
commits on top of it:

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
               "fontSize": 13.0, "inScrollable": true}],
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
and 200 % text; every "clipped" box is below the fold in a scroll view, not a
cut; the 320x568 cut title does not reproduce.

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
