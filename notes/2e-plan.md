# 2E: the plan, in plain names

Five pieces. Each one says what it costs, what it needs from him, and what
"done" looks like. Nothing here starts before 2D's two parked items are closed
or explicitly deferred.

## ١. معرض قبل وبعد (the before/after gallery)

What it is: one page that puts every surface's before next to its after, at the
sizes that matter, so a person can see what changed without reading a diff.

Cost: the instrument already exists (`test/visual/audit_capture_test.dart`, 26
surfaces, nine sizes, one command). The after set is one run. The before set has
to come from the tag the phase started at, which means one checkout of that tag
and the same run there. Then the page: a static HTML with the pairs and the
measured facts beside each pair. Half a day, most of it the page.

Needs from him: nothing to build it. One thing to decide: whether the gallery is
a file he opens or a page that is published on the same site the bank uses.

Done looks like: every surface, both sides, same size, same text scale, with the
numbers that changed printed under each pair.

## ٢. فيديو التنقل (the navigation video)

What it is: a short silent clip walking the app the way a family uses it - home,
pick a character, setup, board, a question with the choices, a steal, the
millionaire, one mini-game - so the flow can be watched instead of clicked.

Cost: the walk driver exists and already produces frames (`test/visual`, the
`capture` tag); turning frames into a clip is ffmpeg, one command. The work is
choosing the path and holding it stable while the screens still move. Two to
three hours once 2D is frozen, because a video shot before the freeze is a video
that has to be shot again.

Needs from him: nothing, unless he wants it narrated - then it is his voice or
none.

Done looks like: one file, under two minutes, no dead time, no debug overlays.

## ٣. تقرير الأداء (the performance report)

What it is: what the game costs on the devices the family actually plays on, per
screen, with the method written down so the numbers can be re-taken.

Cost: the instrument ships in the app (the labelled per-frame meter). What is
missing is a reading from a real phone: he plays, opens the meter, copies one
line. The report then writes itself from that line plus the harness numbers
(rebuild counts, frame budget) already in `test/performance`.

Needs from him: one play session on his phone, and the answer to which phones
and tablet the family uses - the weakest of those is the budget, and without it
the report can only describe his flagship.

Done looks like: a worst frame per screen from his phone, the steady state, the
one named lead if it is still there, and an honest line about what was not
measured.

## ٤. بناء أندرويد (the Android build)

What it is: the release build of the phase, signed, versioned, and installed
once on a phone to prove the whole path rather than the pieces.

Cost: the release lane already builds, signs and publishes; this is one more run
of it on the phase's final commit, plus the install. An hour, most of it
watching.

Needs from him: the install, because it lands on his phone.

Done looks like: version and versionCode read out of the built APK's own
manifest, the signing certificate the same as the one already installed, and one
launch that gets to the board.

## ٥. الكوميت الأخير (the final commit)

What it is: the phase closed in git - the notes, the audit numbers, the gallery
source, the video, the report, all on the branch, with a tag that says what it
is.

Cost: an hour of tidying: the notes read as one document instead of six, every
number in them traceable to a command, and the branch's history legible.

Needs from him: the go-ahead to tag, and nothing else.

Done looks like: a tag on a commit that CI is green on, and a short index at the
top of the notes that says where each of the other four lives.
