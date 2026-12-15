# Mini-game effects

18 short non-speech sounds: no voice, no narration, no music. Total 314 KB.
Mono, 24 kHz, 16-bit PCM. Flat in assets/audio/ with the ml_fx_ prefix, so pubspec.yaml needs no new line.

| cue | game | fires when | length | made from |
|---|---|---|---|---|
| paddle_slap | صح أو غلط | the palm slapping the desk as a player locks a choice | 0.19 s | recorded CC0 |
| hammer_knock | المزايدة | the hammer coming down on every bid | 0.24 s | recorded CC0 + synthesised body |
| stamp_press | أتوبيس | the stamp pressing onto the sheet | 0.25 s | recorded CC0 + synthesised body |
| paper_turn | مين أنا | the card turning as it is handed to the next player | 0.26 s | recorded CC0, reshaped |
| tile_click | أطول سلسلة | a tile laid into the chain | 0.13 s | recorded CC0, pitched |
| stone_click | الذكر بالدور | a turn passed, like a stone set down | 0.15 s | synthesised |
| tick | سؤال السرعة، الذكر بالدور، مين أنا | one tick per second, and each of the last ten | 0.09 s | recorded CC0 |
| ring_right | صح أو غلط | a right answer | 0.85 s | recorded CC0 |
| thud_wrong | صح أو غلط | a wrong answer | 0.37 s | synthesised |
| button_press | سؤال السرعة | the buzz button under a thumb | 0.08 s | synthesised |
| step_cell | الطريق | one step onto a cell | 0.19 s | recorded CC0 |
| card_turn | صح أو غلط | the plate flipping over | 0.37 s | recorded CC0 |
| pen_paper | أتوبيس | a pen crossing the sheet | 0.48 s | recorded CC0 |
| light_click | سؤال السرعة | a lighter click than the button press | 0.07 s | synthesised |
| buzzer_wrong | أطول سلسلة | the buzzer for a wrong word | 0.47 s | synthesised |
| win_sting | كل الألعاب | winning any game, and finishing the quiz: the room erupts | 1.95 s | recorded CC0 |
| horn_wrong | الطريق | a wrong answer: a short comic vehicle horn | 0.41 s | synthesised |
| wooden_stop | المزايدة | «أوقف»: a hand coming down on the desk | 0.15 s | recorded CC0 + synthesised body |

## One family

Every cue goes through the same small room, the same fade shape and the same peak
policy (-7 to -12 dBFS). The palette is wood, paper, stone, a bell and a room. Any
cue added later has to go through the same room and the same peak policy or it will
not sit with these.

Every file has a LICENCE-*.txt beside it: the source page, the author, the licence
and exactly what was changed, or a plain statement that it is synthesised.

## Still missing

- أطول سلسلة: the slot slide
- مين أنا: the cheer when the word gets through - needs a real crowd cheer, a licensed recording, not synthesis
- أتوبيس: paper slide (the CC0 source I found was too quiet to use), and a palm flat on the table

## Levels

Three cues (step_cell, card_turn, pen_paper) come from quieter sources and carry
less body at the same peak. If one of them disappears under the game, raise that
one cue in code, not the whole set.
