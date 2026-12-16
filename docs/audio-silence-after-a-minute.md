# The app did not go silent after a minute

A checklist item said the app's sound stops after about sixty seconds of play: the delivery video
was quiet from 59.32 s to the end, and the captured WAV's peak was zero for its last twenty seconds,
in three separate takes. It read as the audio pipeline dying, which would have meant every sound
shipped in 0.1.14 stopped mattering after a minute.

It was not that. This note exists so the item is not reopened from the same evidence.

## What the frames show

The video is the web build played in Chrome, recorded with the tab's own audio. At 59 s and again at
61 s the screen is the quiz board, unchanged between the two frames, with the line
«الدور على الفريق الأول يختار سؤال» and nobody touching anything. The last audio window in the
recording ends at 58.8 s, the moment the round ended and the board came up. A board nobody touches
fires no cues, so the quiet stretch is the app behaving correctly.

## Why the WAV is flat zero rather than just quiet

The last sound that round would have made is the win. At the time of the recording the win cue
pointed at `assets/audio/win.wav`, which did not exist, so `SoundService` fell back to
`SystemSound.play`. A platform UI sound is not routed through the app's audio stream, so a tab or
WAV capture records it as exactly zero. That is the same reading as a dead pipeline, without one.

0.1.14 removed that cause: the win cue now points at `assets/audio/ml_fx_win_sting.wav`, a real
1.95 s file inside the app.

## What was checked in the code

- There is no clock in the audio path. `lib/core/audio/sound_service.dart` has no `Timer`, and the
  settings controller has none either.
- Nothing in `lib/` calls `SoundService.dispose()`; only the service defines it.
- One player per cue is built in `prepare()`, and every cue is `stop()` then `resume()`. Nothing in
  the service knows how long the app has been open.

So the app cannot silence itself on a timer by its own logic. What it can do, and once did, is build
a player that releases its element when the cue ends, which makes a cue work exactly once. That is
what the guard below holds.

## The guard

`test/core/audio/sound_service_test.dart`, «a long session does not wear the players out»: two
hundred cues in a row, the way five minutes of a real round fires them, each one asserted to reach
its player. Checked by flipping the release mode back to release-on-end and watching it fail on play
zero.

## What would reopen this

A report from an Android phone with cues firing and nothing heard, with the time and what was on
screen. The web capture above cannot settle the Android player either way, because it exercises
HTML audio rather than MediaPlayer.
