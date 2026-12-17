# Phase 2A — the audit, measured

## Read this before you trust a number

Two rules, both learned by getting them wrong:

**A number that never moves with the screen is a question about the instrument
first.** A layout defect is a function of the screen; a constant is a function of
the measurement. The counter has been wrong five times: pills not counted, an
epsilon at 44, the type scale read against spacing, icons counted as type, and a
text field's inner line of text counted as the field's tap target — that last one
reported the same 31 px target at all nine sizes for weeks. When a surface fails
identically at 320 and at 1280, suspect the instrument.

**A frame and a table disagreeing is a question, not an answer.** The pictures
found three things this instrument cannot report: a label ellipsized to «قرارك
النها...» beside two buttons, a confirm bar collapsed to zero height that still
laid its buttons over the first answer plate, and — in the other direction — a
ladder whose amounts read as clipped while measuring 46% of their column, because
Arabic-Indic zeros draw as dots. Measure what the picture shows before changing
what the table measures.


Twelve surfaces rendered at nine sizes, plus the three surfaces that carry the
most type at the five text scales his brief names. 123 captures. Every number
below is read off the render tree or the pixels of a PNG, not from looking at a
screen and forming an opinion.

Run it:

```
flutter test --run-skipped -t audit test/visual/audit_capture_test.dart
```

It writes `build/audit/before/<surface>@<size>[@<scale>].png` and
`build/audit/before/index.json`. `build/` is git-ignored: the pictures are
evidence for the gallery, never fixtures a golden may depend on.

## The sizes

320x568, 360x640, 360x800, 390x844, 412x915, 430x932, 600x960, 960x600,
1280x800. The floor a phone can be, the size the design is drawn against, and
the family tablet both ways up.

## His list against the surfaces that exist

He wrote a list of screens. Several of them are not screens, and pretending
they are would have produced a design system for a navigation the app does not
have. This is the map, with the ones that live inside something else named as
such.

| his list | what exists | captured |
|---|---|---|
| home | `HomeScreen` | yes |
| settings, updates, what's new | one modal bottom sheet on the home screen (`showModalBottomSheet` in `home_screen.dart`), not three screens | no — see "not captured" |
| character pick | `CharacterScreen` | yes |
| character lab | the same `CharacterScreen` with `devTools: true`; a debug-only row, not a separate screen | no |
| quiz setup (teams + categories) | `QuizSetupScreen` | yes |
| board | `QuizBoardScreen` | yes |
| question | `QuizQuestionScreen` | yes |
| answer reveal | the same screen with `answerVisible` | yes (`quiz-reveal`) |
| challenge / steal | the same screen with `challengeStep` | yes (`quiz-challenge`) |
| result | `QuizResultScreen` | yes |
| millionaire start / question / end | `MillionaireStartScreen`, `MillionaireQuestionScreen`, `MillionaireEndScreen` | yes, all three |
| mini-games root menu | `MiniGamesRoot` | yes |
| the eight games | `road`, `tf`, `buzz`, `bid`, `mara`, `chain`, `who`, `bus` — all eight ids exist; `mara` and `chain` share the `turn/` folder | no |
| explain stages (quiz, millionaire) | `QuizExplainStage` inside the question screens | no |
| mini-game explain page | `MiniExplainPage` | no |
| round review, exit dialogs | `RoundReview`, `QuizExitGuard` | no |
| the update row | lives in the home sheet | no |

So twelve of the surfaces on his list are captured and ten are not. The ten are
named rather than quietly dropped: they need per-screen construction code (a
game state, a dialog route, an explain stage mid-flow), and this lane's job was
the foundation the others will be measured against. Adding one is a few lines in
`test/visual/audit_capture_test.dart`; the harness already does the rest.

## Text sizes: how many type sizes one screen speaks in

| surface | 320x568 | 412x915 | the sizes at 412x915 |
|---|---|---|---|
| home | 8 | 8 | 12, 13, 14.5, 15, 18, 19, 22, 36 |
| character-pick | 5 | 5 | 11.5, 14.5, 15, 16.5, 22 |
| quiz-setup | 10 | 10 | 11.5, 13, 14, 15, 16, 16.5, 18, 19, 23, 26 |
| quiz-board | 12 | 12 | 10.5, 11, 11.5, 12, 14.5, 15, 16, 16.5, 17, 18, 22, 42 |
| quiz-question | 12 | 13 | 10, 11, 11.5, 13, 14, 15, 16, 16.5, 18, 19, 22, 26.8, 32.6 |
| quiz-reveal | 11 | 13 | as above |
| quiz-challenge | 12 | 13 | as above |
| quiz-result | 7 | 7 | 11.5, 14.5, 15, 16.5, 19, 34, 42 |
| millionaire-start | 7 | 7 | 10, 11, 11.5, 13.5, 15, 16, 28 |
| millionaire-question | 8 | 9 | 11.8, 12, 13, 14, 15.5, 16.8, 17, 19, 24 |
| millionaire-end | 8 | 9 | 11, 11.5, 12.5, 14, 15, 16, 19, 30, 40 |
| minigames-root | 7 | 7 | 11.5, 13, 16, 16.5, 19, 20, 22 |

Ten sizes on a setup screen is 2.2's "random values" problem stated as a
number. Note where they come from: the app has a `TextTheme` with eleven named
styles, and a `AppTypeSize` list with fourteen more one-off constants
(`micro 10`, `microPlus 10.5`, `tiny 11`, `tinyPlus 11.5` …). Between them, a
screen that needs a size always finds one, and never the same one twice.

The two fractional sizes at the top of the question screen (26.8, 32.6) are
`TextScaler` output: they are the question text at 412x915, scaled by the
`FittedBox`-free fit code. They are a symptom, not a style.

## Tap targets: what a finger has to hit

| surface | 320x568 | 412x915 | 1280x800 |
|---|---|---|---|
| home | 10 targets, 6 under 44 | 10 / 5 | 10 / 5 |
| character-pick | 6 / 6 | 12 / 11 | 12 / 11 |
| quiz-setup | 15 / 2 | 19 / 6 | 24 / 2 |
| quiz-board | 26 / 7 | 26 / 4 | 26 / 4 |
| quiz-question | 8 / 2 | 9 / 2 | 9 / 2 |
| quiz-reveal | 9 / 3 | 10 / 4 | 10 / 4 |
| quiz-challenge | 8 / 2 | 9 / 2 | 9 / 2 |
| quiz-result | 7 / 2 | 7 / 2 | 7 / 2 |
| millionaire-start | 2 / 1 | 2 / 1 | 2 / 1 |
| millionaire-question | 12 / 6 | 12 / 2 | 12 / 2 |
| millionaire-end | 4 / 2 | 4 / 1 | 4 / 1 |
| minigames-root | 9 / 4 | 15 / 7 | 14 / 6 |

44 px is the number because it is the smallest comfortable target in both
platforms' own guidance. The board's smallest target is 34x32 and the question
screen's is 30x26 at 412x915 — those are the icon buttons in the lifeline bar.

## Text that is not on the screen

Text whose box leaves the viewport, with whether it is inside a scroll view
(where past the edge is content below the fold, which is normal) or not (a cut).

| surface | 320x568 | 412x915 | 1280x800 |
|---|---|---|---|
| home | 7 | 0 | 0 |
| character-pick | 23 | 0 | 0 |
| quiz-setup | 98 | 79 | 57 |
| quiz-board | 9 | 0 | 0 |
| minigames-root | 36 | 24 | 33 |
| everything else | 0 | 0 | 0 |

Every one of these is inside a scroll view, so none of them is a cut: they are
below the fold. On the setup screen at 320x568 that means the screen is roughly
three viewports tall before you reach the start button. That is a design fact
about the setup screen, not a rendering bug, and it is the thing 2C has to
answer.

## Text scale, 100 to 200 percent

| surface | 100% | 115% | 130% | 150% | 200% |
|---|---|---|---|---|---|
| quiz-setup | 79 below fold / 6 small | 79 / 6 | 82 / 6 | 93 / 6 | 101 / 6 |
| quiz-board | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 | 0 / 4 |
| character-pick | 0 / 11 | 0 / 11 | 0 / 0 | 9 / 0 | 11 / 1 |

The board is the only surface that raises a real overflow, and only at large
text: `A RenderFlex overflowed by 3.5 pixels on the bottom` at 150%, `6.9
pixels` at 200%. Nothing else overflows at any size or scale. That is worth
stating plainly because it is the opposite of what the first-lane report
implied: the damage at small sizes is not an overflow banner, it is content that
runs off the bottom of a scroll and controls that are too small to hit.

Note that the app clamps text at 160% (`MediaQuery.withClampedTextScaling` in
`app.dart`), so the 200% column is the clamped 160% — the player cannot actually
reach 200%.

## Two mechanisms, settled

### 1. The 320x568 quiz setup "cut title"

**It does not reproduce, and the evidence is the pixels.** The instrument counts
bright pixels touching each edge of the picture. At 320x568 on the setup screen
the top row has **0** bright pixels at every text scale; nothing is drawn off the
top. The render tree agrees: no text box at that size starts above y=0, and no
`RenderFlex` overflow is raised at any of the nine sizes.

What the picture does show, and what the numbers name:

* the start bar is opaque and the category list scrolls **under** it — three
  category tiles intersect the button's rectangle at every size from 320 to 600
  wide. The list reserves `barRoom` at its end, so the last row is still
  reachable by scrolling; this is a look, not a block, and it is the one thing
  in the picture that could be read as "the bar sits on the last row".
* the category strip is a horizontal scroller: one chip sits at x = -27.2, i.e.
  partly past the left edge, which is normal for a scroller and wrong only in
  that nothing at the edge says "there is more this way".
* at 320x568 the screen is three viewports tall (98 text boxes below the fold).

So the previous lane's report was most likely a capture of a scroll offset
carried over from the size before it — exactly the State-reuse bug it then
fixed — and the picture outlived the fix. I could not reproduce it with a fresh
tree at scroll offset 0. The honest conclusion is: **there is no cut title; there
is a very long setup screen and an opaque bar over a scroller**, and the fix for
both belongs to 2C, not to a clip hunt.

### 2. Why every character-pick target is under 44 px, and none are at 130%

**Because the tile is sized by its label, and nothing declares a minimum.** The
targets on that screen are the chips and rows whose height is the label's line
box plus the chip's own vertical padding. At 100% text the label is 15 px at
`height: 1.4` → 21 px, plus 9 px of padding top and bottom → **39 px**, which is
the measured height of every one of the eleven targets. At 130% the same label
is 19.5 px → 27.3 px, plus the same padding → **45.3 px**, over the line. The
arithmetic matches the measurement exactly at both ends, which is why the
control "only becomes reachable at large text": its height is a function of the
font size, and there is no `minHeight` anywhere in the chain to stop it going
below 44.

That is the same coupling 2.5 is about, stated as a mechanism: a control whose
size is its text is a control that disappears when the text is small. The fix is
a floor on the interactive box, not a bigger font — `ConstrainedBox(minHeight:
48)` on the target, or `MaterialTapTargetSize.padded` kept on and not overridden
by a dense `visualDensity`.

## What this instrument cannot see

* Whether a screen is beautiful, or whether its hierarchy reads at a glance. It
  counts; he judges.
* Contrast. Colours are recorded, ratios are not computed.
* Anything about a surface it was not given a construction for — the ten above.
* A layout that is correct at every size and still wrong, because the widget
  was never built the way the app builds it. The frames mirror `app.dart`
  exactly (same theme, locale, RTL, text clamp) for that reason.

## The capture that could not pass in any window

`test/features/millionaire/millionaire_motion_capture_test.dart` writes 148 PNG
frames through `toByteData` and cannot finish inside a suite's window. It sat in
the default run and did not complete, which reads in a log exactly like a
failure and lands on whoever holds the branch when it shows up.

It is a capture, not a gate, so it is tagged `capture` in `dart_test.yaml` and
skipped by default, the way `audit` and `live` are. The rule from the golden
tag applies: a tag may skip work that cannot gate, and may never skip work that
can - `golden` stopped being skipped for exactly that reason.

Run it deliberately:

    flutter test --run-skipped -t capture test/features/millionaire/millionaire_motion_capture_test.dart

After: `test/features/millionaire` completes in about a minute, 132 passed and
1 skipped, where it used to outlast a two-minute window.

## What the pictures find that the instrument cannot

Three defects in one night were visible in a rendered frame and invisible to
every number this instrument reports:

* «قرارك النها...» — a label ellipsized to nothing useful beside two buttons.
  An ellipsis is not a size, a floor, an overlap or an edge.
* A confirm bar collapsed to zero height that still laid two 28 px controls over
  the first answer plate. The overlap counter found this one; the pictures
  explained it.
* The ladder's amounts read as clipped in a frame while measuring 46% of their
  column. That one was a misreading of Arabic-Indic zeros, which draw as dots —
  the instrument was right and the eye was wrong, and the only way to tell the
  two cases apart is to measure the thing the picture is about.

The rule that follows: a frame and a table disagreeing is a question, not an
answer. Measure what the picture shows before changing what the table measures.

## The instrument's own blind spot, found and fixed

`_isTapTarget` counted a text field's inner editable — a Semantics node with an
onTap that is the line of text, not the control. On the millionaire start screen
that reported the name field as a 31 px target on every one of the nine sizes,
which read as a defect in the field rather than in the instrument. A field's own
box is 48 px with its border; the line inside it is 31. Nodes inside a TextField
or EditableText are skipped now.

## Setup's scroll, and the question it raises

Measured at three widths before the tile height changed from 78 to 66:

| width | content | scroll | extra screens |
|-------|---------|--------|---------------|
| 320x568 | 1,724 px | 1,256 px | 2.21 |
| 360x640 | 1,694 px | 1,154 px | 1.80 |
| 412x915 | 1,725 px | 910 px | 0.99 |

Tiles at 66 take 84 px off every width (1,172 / 1,070 / 826 of scroll). That is
about seven percent of the 320 phone's scroll, and it is density housekeeping
rather than a defect closing: the screen cannot fit a 320 phone and is not meant
to. Say it that way in any report, because a patch that claims more than it does
is how the instrument failures started.

**The design question, with the numbers and no proposal attached.** At 320 the
blocks sit at: header 0–142, category grid 142–852, difficulty 852–1229, teams
1229–1724. The teams block is the last 495 px of a 1,724 px screen, below the
whole grid and the difficulty card — so the first screenful holds the header and
two thirds of the categories, and the family meets the team names last. Whether
the first screenful holds what a family needs first is the owner's call. This
note records the measurement, not a recommendation.

## Dead code found while measuring

`lib/features/quiz/widgets/quiz_category_grid.dart` defines `QuizCategoryGrid`
and nothing references it, in `lib/` or in `test/`. It was the source of a wrong
number in one report (a 62 px tile, when the screen actually draws 78), which is
the second reason it should go. Not deleted here because deleting a widget is
its own change with its own patch.

## The dead-code sweep, and how it was verified

Swept by symbol across `lib/` and `test/`: 466 declarations, and for each one,
whether it is named anywhere outside its own file and whether it is used more
than its declaration inside it. 129 are named only in their own file, but almost
all of those are live - a `_State` class is created by its widget's
`createState()`, a private painter is used by the widget above it.

Three came out as genuinely dead:

* `QuizCategoryGrid` — removed in its own patch. The file stayed, because
  `QuizCategoryTile` in it is what the setup screen draws.
* `ModeEmblem` — removed with its file: nothing imports `mode_emblem.dart`, in
  `lib/` or in `test/`.
* `MillionaireStageNotes` — found dead and NOT removed, because it is a
  development-only overlay behind `bool.fromEnvironment('MILLIONAIRE_STAGE_NOTES')`
  and it has no caller. Removing it is a judgement about a debugging hook, not a
  sweep, so it is a question rather than a change.

The verification is the point, and it is the same one the category grid taught:
grep for the symbol, then delete it and run. Deleting the whole file took
nineteen test files down with it the first time because a second live class lived
in it; `dart analyze lib test` after the deletion is what proves the difference
between "nothing references this name" and "nothing needs this file".

Not swept: `lib/features/update` (another lane's), and `lib/features/minigames`
(another lane's). `StorageProbe` is dead by this measure and belongs to the
update lane; it is named here so it is not lost.
