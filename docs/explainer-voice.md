# The explainer voiceover

Every mini-game opens with an explanation, and «شوف الشرح» plays it again on
request: once from the game's card in the mini-games list, so a family can find
out what a game is before entering it, and once from the ready screen inside the
game. The two modes that have an explanation of their own, كويز العيلة and
مسابقات المليونير, carry «شوف الشرح» on their home card and play it before the
mode is entered.

## The mini-games: a live sequence, not a video

The mini-game explainer is a live sequence, not a video file. `introBeatsFor(id)`
(`lib/features/minigames/intro/intro_beats.dart`) builds three to five
`MiniIntroBeat`s per game, and `MiniIntro`
(`lib/features/minigames/intro/mini_intro.dart`) plays them, one
`AnimationController` per beat. There is no player, no decode and no file to
seek, so the audio cannot fall out of sync with a picture track: **the recording
is the clock**. Each beat takes an equal share of the clip, and the sequence ends
when the voice does.

The only `video_player` use in the app is the quiz launch intro
(`lib/features/quiz/widgets/quiz_launch_player.dart`). Nothing in the mini-games
touches it.

## The modes: a page, because a board is not a picture

A mini-game has furniture to show - a plate, a lane, a clock. A mode has a board,
and the board is the game itself. So `ModeExplainPage`
(`lib/core/widgets/mode_explain_page.dart`) is deliberately modest: the mode's
name, the script's sentences one at a time in the mode's own accent, a progress
rail, tap anywhere to leave, and the recording as the clock. It is not an
animation of the board, and it does not pretend to be.

A mode joins in by answering two getters on `GameMode`
(`lib/core/modes/game_mode.dart`): `explainerClip` (the id the clip is filed
under) and `explainerScript` (the words, which the page also shows). The home
card grows its play button by itself when `explainerClip` is not null.

### The seam for a real motion build

`ModeExplainPage` owns everything that must not drift: which clip belongs to the
mode, that the clip is the clock, that mute means silence, that reduce-motion
means no travel, and that a tap leaves. The body is swappable:

- `ModeExplainStage` - `Widget Function(BuildContext, ModeExplainFrame)`, a
typedef in `lib/core/widgets/mode_explain_page.dart`.
- `ModeExplainFrame` - what a stage is handed each frame: `title`, `accent`,
  `sentences` (the script split on full stops), `index` (the sentence being
  spoken), `progress` (0 to 1 through the whole explanation), `total` (the
  recording's length, or the silent pace), and `reduceMotion`.
- `modestExplainStage` - the plain stage that ships today.

A motion build for الطاولة or المليونير writes one function of that shape, draws
whatever it likes from the frame, and passes it in:

```dart
showModeExplain(context, clipId: 'quiz', title: mode.title,
    script: mode.explainerScript ?? '', accent: mode.accent.color,
    stage: quizExplainStage);
```

Nothing in the audio path, the pacing, the mute rule or the skip changes. To make
that the default, swap the `stage` argument in `ModeCard`
(`lib/features/home/widgets/mode_card.dart`) - it is the only call site.

## The ten clips

| id | what it explains | clip | voice |
|---|---|---|---|
| `road` | الطريق | `assets/audio/explain_road.wav` | Alnilam |
| `tf` | صح أو غلط | `assets/audio/explain_tf.wav` | Sadaltager |
| `buzz` | سؤال السرعة | `assets/audio/explain_buzz.wav` | Alnilam |
| `bid` | المزايدة | `assets/audio/explain_bid.wav` | Alnilam |
| `mara` | الذكر بالدور | `assets/audio/explain_mara.wav` | Sadaltager |
| `chain` | أطول سلسلة | `assets/audio/explain_chain.wav` | Sadaltager |
| `who` | مين أنا | `assets/audio/explain_who.wav` | Sadaltager |
| `bus` | أتوبيس | `assets/audio/explain_bus.wav` | Alnilam |
| `quiz` | كويز العيلة | `assets/audio/explain_quiz.wav` | Sadaltager |
| `millionaire` | مسابقات المليونير | `assets/audio/explain_millionaire.wav` | Alnilam |

### One recorded line is out of date: the safe stations

The `millionaire` clip is still the recording of a line the game no longer
agrees with. The script said «ثلاث محطات آمنة: الخامس والعاشر والخامس عشر»; the
engine has two safe stations, ٥ and ١٠, and rung ١٥ is the prize, not a place a
loss can fall back to (`kMillionaireSafeRungs` and `millionairePayout` in
`millionaire_rules.dart`, and `_isSafe` in `millionaire_ladder_rail.dart` already
withholds the haven mark from the top rung). The string was corrected on
17 Dec 2026 to «محطتان آمنتان: الخامس والعاشر».

So `assets/audio/explain_millionaire.wav` still speaks the old line, and until it
is regenerated the caption says two stations while the voice names three. That is
a known divergence, not a sync bug: the clip is the clock and the caption follows
the clock's onsets. When the host voice is settled, regenerate this clip from
`MillionaireStrings.explainer` as it now reads - not from a copy of this note.

The corrected line, exactly:

> خمسة عشر سؤالاً من مئة جنيه إلى مليون، وأربع وسائل مساعدة. محطتان آمنتان: الخامس والعاشر. الخطأ ينهي الجولة عند آخر محطة آمنتها، والانسحاب يحفظ مالك.

The scripts live in the strings file that owns each mode's copy:
`MinigamesStrings.voiceScripts` for the eight games, `QuizStrings.explainer` and
`MillionaireStrings.explainer` for the two modes. All of them are Modern Standard
Arabic, and the recordings are made from those exact strings. Editing one is a
re-record, not an edit.

Format: PCM WAV, mono, 24 kHz (44.1 kHz is accepted too). The `assets/audio/`
folder is already declared in `pubspec.yaml`, so a file dropped in is found with
no code change. All ten are synthesised speech from the agent's own speech tool,
so the app still bundles no third-party audio and needs no licence file beside
them, unlike the `ml_fx_*` cues.

## What happens when there is no clip

Nothing breaks, and nothing is blocked:

- **No file.** `AudioNarrator.start` checks the bundle first and returns null, so
  the explanation runs silent at its own pace.
- **Muted.** The clip is never started. `Narration.isMuted` reads the one settings
  controller, the same switch the cues read. The mini-game explainer then runs
  silent; the mode page still reads its words at five seconds a sentence, so a
  muted phone still gets the explanation.
- **Unreadable length.** If the file does not report its own duration within two
  seconds, the player is stopped and the explanation runs silent: a voice over the
  wrong pacing is worse than no voice.
- **Reduce motion.** On the mini-games, with motion off and nothing to hear, the
  explainer ends at once, the way the launch intro ends; with the sound on, the
  same pictures are drawn at their finished state while the voice plays. On the
  mode page the sentences change without travelling, and the progress rail stays
  because it is information.
- **Leaving early.** A tap stops the clip with the explanation, whether the screen
  was skipped, finished, or popped.

## The pass that opens a mini-game is silent

`MiniIntro` takes `narrate`. The screens pass it true only from «شوف الشرح»; the
pass that opens a game is silent. A family starting a game it already knows
should not have to hear the rules read out every time, and that pass is the door
into a round, not a lesson. Turning narration on for it is a one-line change per
screen if that decision ever flips.

## Adding another explanation

1. Mini-game: add its id to `kMiniGames` and its beats to `introBeatsFor`.
   Mode: override `explainerClip` and `explainerScript` on the mode.
2. Add its script to the strings file that owns that copy.
3. Add its clip to `Narration.clips` and record it at that path.

`test/core/audio/narration_test.dart` walks the games and both modes and reads
every WAV header, so a missing clip, an empty one, or an absurd length fails the
suite rather than shipping silent. `test/features/minigames/mini_narration_test.dart`
proves the muted case and that the recording sets the sequence's length.
