# 2D list

Work that is named, measured and waiting. Each item opens cold: the numbers it
needs are here, so nobody has to reproduce the investigation first.

## The compact ordering row (after tonight's build, not in it)

Four arrow-separated ordering strings are the worst content the card can get,
and the reason is that they are long at both ends: the stem asks the ordering and
each answer is the ordering.

The measured case, `c09-0200` (ترتيب): a 151-character stem and four choices of
87 characters each, each one a chain like
«رجوع السكر لطبيعته ← إفراز الإنسولين ← استشعار البنكرياس للسكر ← ارتفاع السكر بعد الأكل».

What it does today at 412x915 with the pinned band:

* four rows, each wrapping to two lines, 44 px tall, boxes at y=380, 446, 512,
  578 - all whole and readable, which is the fix that shipped;
* the stem steps down three times to 23 px, still needs 155 px where the band
  leaves it 98 px, and so fades at the bottom and scrolls.

Why it cannot be made whole by tuning what is there: dropping the options block
to 14 px type saves about 22 px of the 57 the stem is short; a fourth and fifth
step would land near 17 px, where the question is smaller than its own answer
rows and the hierarchy inverts.

The change that would let the whole class fit with the stem whole: render an
ordering answer as a compact row instead of a two-line sentence - the four steps
in a numbered column, or the chain broken at its arrows - so four rows cost what
one and a half cost now. That is a design decision with a card to draw, not a
type tweak.

## The parked millionaire type pass

`millionaire-start` and `millionaire-end` still carry hand-written sizes below
the 12 px floor: 9, 10, 11, 12.5, 13.5. Parked on his answer about the Astra
question, so it cannot close without him.

## Surfaces still uncaptured

`home-sheet`, `quiz-explain`, `round-review`, `quiz-exit-dialog`, `mini-explain`,
`minigame-road`, `-tf`, `-buzz`, `-bid`, `minigame-mara`, `-chain`, `minigame-who`,
`-bus`, `character-lab`. Each is one entry in the `surfaces` list in
`test/visual/audit_capture_test.dart`; the mini-game ones have a working
construction in `test/features/minigames/*_golden_test.dart` to copy.
