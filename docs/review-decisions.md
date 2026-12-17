# Four review findings we decided not to act on

A review of this tree listed seventeen findings. Most were verified and fixed, several were already
fixed, and two were wrong. These four are the ones we looked at and decided, with reasons, to leave
as they are. The note exists so the next reviewer does not re-open them from the same evidence.

## Design tokens bypassed in `features/millionaire`

The numbers there are not spacing a style guide could own. They are measured layout constants: the
rail's width, the two content insets (96 narrow, 106 wide), the plate heights the band tests pin, the
medal discs at 46 and 56. Each one is the result of a measurement that a test holds - the narrow-phone
test exists because the column overflowed by 70 px at 320x568 before those numbers were chosen.
Replacing them with `AppSpacing` steps would break the contracts those tests defend in exchange for
nothing a player can see. The mode does own a palette (`MillionairePalette`), which is a deliberate
separation: the show is a different room from the rest of the app.

## `IntrinsicHeight` around the home screen

The home column holds two `Spacer`s, and a `Spacer` inside a scroll view is only legal under an
intrinsic height pass. Removing it means moving the home frame to `SliverFillRemaining` and
re-measuring the layout at every phone size, with the dead-space guard to satisfy again. That is a
piece of work with its own measurements, not a drive-by on a review list, and the cost it removes is
one layout pass on a screen that is entered once per session.

## Comments that carry dates

Some comments name the day a rule was decided, in the owner's own words. Those are provenance, not
history: they say why the rule exists and who set it, which is what stops a later editor from
reverting it as a style preference. What was genuinely wrong was a comment in
`millionaire_end_screen.dart` claiming the sound was silent "until core has audio" long after core had
audio and the screen was playing cues; that one is fixed. The rest stay.

## Two implementations of the same number formatting

`millionaire_money.dart` reimplements what `core/l10n/numbers.dart` already does (`arabicDigits`,
`arabicThousands`, `formatMoney`). It is real duplication and it should go, but it is a refactor with
no behaviour change, so there is no test that can fail before it and pass after it - the honest guard
is the existing suite. It waits until someone is in that file for another reason.

## The lozenge rim, and why seven goldens moved

The review said `_LozengeBevel` takes a `point` and paints the default 18 whatever it is given, and it
was right: the question plate is cut at 22, so its rim crossed its own corners. The fix is one line
(the rim's path is built from the plate's own point) plus `point` in `shouldRepaint`.

Seven golden images changed with it - `full_3x`, `millionaire_question_android`,
`millionaire_silence_android`, `millionaire_reveal_android`, `millionaire_climb_android`,
`millionaire_rail_open_android`, `millionaire_rail_top_android` - and the reason is that the question
plate is the point-22 plate, so every screen that draws it carries the same two tapered ends. The diff
was measured before the images were re-blessed: it is confined to the plate's band (y 673-792 in the
412x915 renders), the plate body, its text, the rail, the host and the medals are pixel-identical, and
the only rows that move are the ones that end at the two points. If a later change moves any of those
seven images by more than that band, it is a different change and it needs its own measurement.
