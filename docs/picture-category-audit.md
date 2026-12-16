# صور وكلمة — consistency audit of the merged 74 rows

The bank held 44 rows when this work started. 20 were built in batch 1, 13 in batch 2, and the owner removed 3 broken rows that were already in the bank: 44 - 3 + 20 + 13 = **74** (easy 26, medium 28, hard 20).
92 distinct tiles, 61 used once, 31 used twice or more.
Everything below was decided with the category owner before any row was changed.

## 1. Tiles that carry more than one reading

| tile | readings | rows | verdict |
|---|---|---|---|
| hot_1 | قهوة only | c15-0072 قهوة بلبن (medium) | **fixed.** A coffee cup could not say "سخن" in c15-0018, so that row now uses rb/thermo_0 and hot_1 carries one reading, قهوة, across the whole category. See section 10. |
| lantern_0 | قنديل / فانوس | c15-0045 قنديل البحر (easy), c15-0041 فانوس رمضان (hard) | safe. Same object, two names, and the option lists pin the reading: c15-0045's options all end in البحر, c15-0041's all start with فانوس. |
| horse_1 | حصان / فرس | c15-0006 حصان البحر (easy), c15-0051 فرس النهر (medium) | safe. Same animal, two names; options end in البحر / النهر. |
| plane_0 | طائرة / سفر | c15-0056, c15-0063 / c15-0067 | safe-with-note. Same class as horse_1: the option list fixes the reading. |
| water_0 | مياه / ماء / مية | 0049, 0050, 0048 / 0008 / 0073, 0076 | safe. One word, three spellings. |
| fish_0 | سمك / سمكة | c15-0026 (easy), c15-0071 (medium) | safe. Singular and plural of one word. |
| hand_1 | يد / إيد | c15-0009 (medium), c15-0020 (easy) | safe. Same word. |

The other 61 tiles are used once and carry one reading.

## 2. Tiles reused with a single reading — saturation, no ambiguity

| tile | rows | split | verdict |
|---|---|---|---|
| sea_0 | 9 | easy 3, medium 5, hard 1 | in every tier already, so no new sea row can avoid sharing one. Nothing to fix but stop adding. |
| ball_0 | 6 | easy 4, medium 1, hard 1 | the weakest cluster in the category: four ball rows in easy with near-identical options. |
| water_0 | 6 | easy 1, medium 3, hard 2 | second-most saturated. |
| eye_0 | 5 | easy 1, medium 2, hard 2 | safe, every reading is عين. |
| snow_0 3, sun_1 3, house_0 3, clock_0 3, tooth_0 3, juice_0 3, plane_0 3 | | | safe, one reading each. |

## 3. Two rows in one tier sharing a tile — seen and accepted, not re-tiered

The rule was "no two questions in the same tier sharing an image". It cannot hold for sea_0, water_0 or ball_0, because those tiles are already in every tier. Re-tiering was considered and rejected: for those three there is no free tier left, and moving a row to thin a cluster is tidying rather than fixing. Recorded here so the next person knows it was a decision. Ten of the fourteen groups involve a row added in batch 1 or 2.

Visible, accepted:
- easy ball_0: c15-0019, c15-0020, c15-0027, c15-0053
- medium sea_0: c15-0010, c15-0028, c15-0029, c15-0030, c15-0046
- easy sea_0: c15-0006, c15-0045, c15-0065
- medium water_0: c15-0008, c15-0050, c15-0073

Two rows per tile, safe:
- easy snow_0 (0027/0049), easy sun_1 (0002/0054), medium clock_0 (0009/0047), medium eye_0 (0032/0050), medium lion_1 (0011/0046), hard water_0 (0048/0076), hard eye_0 (0013/0018), hard c_bull (0013/0043), hard c_money (0015/0016), hard tongue_0 (0042/0043).

## 4. Keys and option lists

- 74 ids, 74 unique. 74 answers, 74 unique. No collision anywhere.
- No row has three distractors that are already answers in its own tier, so no row is answerable by elimination. The maximum is two, twice: c15-0001 and c15-0020, which each hold كرة اليد and كرة السلة.
- Mutual pairs — each row's answer sits in the other's option list — exist in seven families: كرة (0001/0019/0020/0048/0056), بحر (0006/0028/0029/0030/0045/0046/0060/0065), عين (0002/0018), ساعة (0009/0052), ملح (0023/0030), عصير (0057/0058), لسان (0042/0043). By design, not exploitable: the shared answer is always one of three distractors and the tiles still discriminate.

## 5. Rows answerable without the tiles, and what was done

| row | what gave it away | action |
|---|---|---|
| c15-0053 كرة أرضية (easy) | the question said "مجسّم للكرة الأرضية" — the answer verbatim | question rewritten to "اسم مجسّم كروي في حصة الجغرافيا... ما هو؟"; hint now "عليه القارات والمحيطات، وبيتلف حوالين نفسه" |
| c15-0065 كلب البحر (easy) | the hint said "شُكله قريب من الكلب", and all four options end in البحر | hint rewritten to "كائن بحري سمين، بيزعّق بصوت عالي، وبيستريح على الصخر" |
| c15-0077 زيت الحية (hard) | the hint said "محدش شاف حية بيتعصر منها" | hint rewritten to "مش زيت بيتعصر من زرع، وأغلب الناس بتضحك لما تسمع اسمه" |
| c15-0020 كرة اليد (live) | the hint removes two options by name: "مش اللي بتترمى في سلة عالية، ولا اللي بتتلعب بالأرجل" | left alone. Live row, and narrowing hints are the house style; this one narrows to two rather than telling. |

## 6. Defects found and their state

- **c15-0063 طائرة ورقية (hard, batch 1) — fixed.** Tiles were `[leaf, plane]` reading ورق + طائرة, so they spelled ورق طائرة while the answer is طائرة ورقية: the order was inverted, the only row in the category that read right to left. Refs swapped to `[plane, leaf]` with ialt طائرة + ورق. No new art. After the fix the order check still prints rows, but every remaining one is inflection or a synonym (سن/أسنان، مية/مياه، فلوس/مال، مرساة/مرسى، طيارة/سفر، سمكة/صيد، هلال/رمضان), not a reversal.
- **c15-0038 جبل الثلج, c15-0039 جبل النار, c15-0044 قلم رصاص (live) — removed by the owner's decision.** See section 9.
- **c15-0041 فانوس رمضان (live) — safe-with-note.** The crescent tile reads هلال while the answer's word is رمضان: metonymy, and the options all start with فانوس, so the row still works.
- **hot_1 in c15-0018 العين السخنة (live) — fixed.** The row now uses rb/thermo_0, a thermometer, so hot_1 keeps one reading, قهوة. Guarded by replace_hot_tile.py: it refuses if the row is missing or if its image list is not the pair it expects. See section 10.

## 7. Provenance

Produced by re-reading `assets/bank/bank.json` after the five steps ran on a clean copy of the repository: 44 -> 64 -> 77 -> 74, then the tile swap and the rename. `git diff --numstat` against 7825d8f: 752 added, 62 removed. The removals are the three rows, the one image reference and the three spellings that changed, verified structurally — every other category is identical, and inside صور وكلمة the only rows that differ from the original are c15-0018 (image list, answer, one option) and c15-0002 (one option), plus the 33 added and the 3 removed. Image and reading data are the rows' own `imgs` and `ialt` fields; no row text was taken from memory.

## 8. Why the category stops at 74, not 90

A target of ~90 meant ~46 new rows on top of the 44 the bank held. 33 were built and 3 broken rows were removed: 74. The missing 16 do not exist because the picture inventory ran out, not because the work stopped. Every compound that failed, failed for one of these reasons, and this list is the map of where the boundary is.

- **A description, not a word:** جبل ثلج، جبل نار، كرة نار، مفتاح الباب، قفل الباب، بيت الكلب، رأس السمكة، برج المدينة.
- **Two names for one animal, and the other name is already in the bank:** بقرة البحر (= خروف البحر), نجمة البحر (= نجم البحر), شبكة العنكبوت (= بيت العنكبوت), فرس البحر (= حصان البحر), عجل البحر (= كلب البحر).
- **The second tile would already contain the answer:** بيض مقلي (the pan glyph has a fried egg in it), قوس وسهم (the bow glyph carries an arrow), صنارة صيد (the rod glyph carries a fish), رجل آلي (the robot tile is the answer).
- **The tile family is saturated, so a new row repeats a shared image inside one tier:** ساعة حيطة and ساعة منبه (clock_0 already carries three clock rows), عصير قصب (juice_0 carries three), بحر أحمر (a colour tile is off-format for this set), شجرة العائلة (the family glyph is a blue app-icon square and clashes with the flat objects), فيل البحر (rare), مفتاح ربط (weak pun), دم الغزال (real, but too obscure for a family game).
- **A new image plus rescued phrasing:** شوكة سمك، حمار الوحش. Dropped by rule, not by judgment.
- **Already in the bank:** عين الثور، لسان الثور، رأس المال، شجرة الدر، بيت المال، كفر الشيخ، مرسى علم، أبو ظبي.

Nine images were drawn and then not used, because the compound they were drawn for failed: cow_0، egg_0، pan_0، alarm_0، arrow_0، rod_0، wall_0، sugarcane_0، family_0. They are on disk in the icons workspace. If a later pass relaxes the same-tier shared-image rule, ساعة حيطة and عصير قصب are one merge away; they would just look repetitive next to what is already in that tier.

The ceiling with today's art is 74. Anything past it needs new drawings first, and the cheapest four are a bare bow, a fish-free rod, an egg-free pan, and a stone for حجر الأساس.

## 9. The three broken rows: found, repairs reasoned, removed by decision

c15-0038 جبل الثلج, c15-0039 جبل النار and c15-0044 قلم رصاص were found during the build and reported with one line of evidence each. They were not this lane's to change, so nothing was touched.

What was wrong with them: in the two جبل rows the tiles spell a description rather than a word — جبل plus ثلج gives جبل ثلج. In قلم رصاص the second tile read the first word, so the pair said قلم twice instead of قلم plus رصاص.

Two repairs were prepared and the third had two routes. The owner chose removal for all three, so the rows come out rather than being fixed. The reasoning is kept here because it is still the right answer if a question with those pictures ever comes back:

- **The word change.** A compound in this bank has to be a word. For a pair like جبل plus ثلج, the repair is a compound that is real Arabic, not new art — the tiles are fine, the word is not.
- **The palette.** snow_0 carries no white keyline. Measured: first solid pixel 136,202,248 against 255,255,255 on hot_1, eye_0 and ball_0. Any future row that reuses that tile should have it rebuilt in the set's palette first, or it will show at the edge of a grid.
- **The second tile reading the first word.** The repair is a pencil tile that reads رصاص, since the pen tile already says قلم.

Removal is `remove_broken.py`, run after both merges. It deletes by id, guarded by the answer text: if an id is missing while its answer is still in the file, or the id holds a different answer, it refuses and writes nothing.

## 10. The coffee cup replaced by a thermometer

hot_1 is a coffee cup, and in c15-0018 it had to read "سخن", which a coffee cup cannot say. Drawing a second hot cup would have left that weak reading in place and given the category two near-identical cups, so the fix went the other way round: the row got a tile that reads hot, and hot_1 keeps one reading.

- c15-0018 image list: `['rb/eye_0', 'rb/hot_1']` -> `['rb/eye_0', 'rb/thermo_0']`. Nothing else in the row moved; ialt stays عين + سخن, which is what the thermometer says.
- The tile is rb/thermo_0, 512x512 webp, 342px extent, 5px white keyline, same as every other tile in the set. It reads as one thing at thumbnail size and does not resemble the coffee cup.
- hot_1 now appears in exactly one row, c15-0072 قهوة بلبن, where it says قهوة. It carries one reading across the category.
- The step is `replace_hot_tile.py`, run after `remove_broken.py`. It refuses and writes nothing if c15-0018 is missing, if its image list is not the pair the script expects, or if rb/thermo_0 is not in `assets/bank/img/rb/`. Re-running is a no-op.

## 11. The place renamed to its real name: العين السخنة

The town is «العين السخنة», with the article. It appeared in this category in three places, and all three moved together: in this category the answer is always one of the four options, so the answer and its option cannot be renamed apart, and a partial rename would leave one category spelling one town two ways.

- c15-0018: the answer field and the option that carries it.
- c15-0002 عين شمس: the distractor that names the same town.

Both rows now read: c15-0018 answer «العين السخنة», options عين شمس / عين حلوان / عين موسى / العين السخنة; c15-0002 options عين شمس / عين حلوان / عين الصيرة / العين السخنة.

**The mixed option list is deliberate.** With the article the answer is the only option that carries it, because عين شمس، عين حلوان، عين موسى and عين الصيرة are all standard without. That is a small tell: the answer can be spotted by its shape before the pictures are read. It was raised and accepted knowingly, because both alternatives are worse. De-articling a real place name so the list looks even is the game being wrong in order to look neat, and swapping a distractor for a place that happens to take the article would mean choosing a question by its orthography rather than by whether it belongs. A hard-tier row whose answer has to be recognised from its pictures anyway can carry one point of shape.

The step is `rename_sakhna.py`, run last. It refuses and writes nothing unless c15-0018's answer is one of the two spellings and sits among its own options, and c15-0002 carries exactly one of them. Re-running is a no-op.

## 12. How it is applied: one runner, five guarded steps

    python3 apply_pictures.py        # from the repository root

    merge_batch1 -> merge_batch2 -> remove_broken -> replace_hot_tile -> rename_sakhna

Why a runner instead of five commands by hand: steps 3 to 5 guard rows that exist in the original file too, so run on their own against a bank the merges never touched they would succeed and leave 41 rows instead of 74 — a file that looks fine and is wrong. That is the failure the guards were meant to prevent, arriving one level up.

- The runner checks its inputs before it starts. If any of the five scripts or either batch JSON is missing it refuses and runs no step at all.
- Every step from the third on refuses unless all 33 batch rows are in the file, so a step run alone on the wrong file stops instead of acting.
- The runner stops at the first non-zero exit, prints which step stopped it and the row counts at that moment, and requires the file to end at 74 rows.
- The whole thing is idempotent. A second run reports every step as already done and leaves bank.json byte-identical.

Tested: pristine file 44 -> 74, 752 added and 62 removed; runner with batch1_questions.json removed refuses and leaves the file byte-identical; remove_broken.py alone on an unmerged 44-row bank refuses with "33 of 33 batch rows missing"; a second full run leaves the file byte-identical.
