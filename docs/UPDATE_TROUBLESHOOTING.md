# Update troubleshooting

Symptom, what it means, what to do. Every line here is a case the code handles; if
a symptom is not on this list, the log line is the thing to read first.

## Reading the log

The update system writes to `debugPrint` with the prefix `update:`. Nothing it logs
contains a URL with a token, a hash, or any personal data - a URL, a file name, an
error class.

| Line | Means |
| --- | --- |
| `update: refused transition A -> B` | The controller was asked to show a state the table does not allow. A defect: report it with both phases. |
| `update: could not read the record (…)` | `state.json` was unreadable and was treated as "no record". The next check rewrites it. |
| `update: could not save the record (…)` | The record could not be written. The update still works; the next launch will not remember this one. |
| `update download failed: …` | The download stream errored. The row shows the Arabic class line; this is the technical cause. |
| `update install refused: …` | Android refused to start the installer, or the identity check refused the file. |
| `update: could not read the package identity (…)` | The package manager could not describe the file. The install is refused rather than guessed. |
| `update: freed N MB of partial downloads` | Stale partials were cleaned after a proven download. |

## Symptoms

**"It says I am on the latest version and I am not."**
The comparison is by `versionCode`. Check `pubspec.yaml`'s `+build` and the
`build` in the published `update.json`: if the manifest's build is not greater than
the installed one, the app is right and the release is wrong. This is the defect
the phase was opened for; a manifest with a newer name and an older build is
refused on purpose.

**"There is a new version and nothing happens when I press download."**
The row only offers a download when the check returned an update for this phone's
ABI. If the manifest lists no `arm64-v8a` and no `universal`, the check fails with
«مفيش نسخة تنفع للموبايل ده». Look at `apks` in `update.json`.

**"The download stops at the same place every time."**
Two different causes, and the row distinguishes them. A corrupt file («الملف نزل
ناقص أو مش مطابق للبصمة») is deleted and fetched again from zero; if it keeps
failing at the same byte, the published APK is wrong - re-release it. A network
failure («التحميل وقف في النص») keeps the partial and the next attempt resumes with
a `Range` header; if the server answers `416`, the partial is thrown away and the
whole file is fetched again in the same attempt.

**"It says there is not enough space and I have space."**
The check is `free space < remaining bytes + 8 MB`. The 8 MB is headroom for the
write buffer. If the number looks wrong, the directory being measured is the app's
own support directory; a phone that reports its cache separately can look full when
it is not.

**"The install button does nothing."**
On Android 8 and later the app needs the "install unknown apps" allowance. The row
says so and the button reads «افتح الإعدادات». After allowing it and coming back,
the same button becomes «ثبّت التحديث» - the app re-reads the permission when it
comes back to the foreground.

**"Android says the app was not installed."**
The usual cause is a signing certificate that differs from the installed copy, or a
`versionCode` that is not greater. The app now refuses both before handing the file
over: «الملف اللي نزل متوقّع بمفتاح تاني» or «الملف اللي نزل أقدم من اللي على
الموبايل». If Android still refuses, the published APK was built with the wrong key
- check the `Check the signing identity` step in the run.

**"It says ready to install forever."**
That is correct until the install happens: opening the installer is not proof.
After the install, the next launch compares the running build with the record and
the row says «اللعبة بقت على النسخة …» once, then clears it. If the record is
missing (it could not be written), the row goes back to naming the version and
checking - nothing is claimed either way.

**"The check never finishes."**
The manifest request has a 25 second deadline, and the download has a 20 second
connect timeout, a 30 second idle timeout and a 10 minute total. A check that
answers nothing becomes «السيرفر بطيء ومردّش في الوقت», not a spinner forever.

**"It checks every time I come back to the home screen."**
It should not: a launch check is skipped if the last one was less than ten minutes
ago. A check the person pressed always runs. If both are happening, the record is
not being saved - look for `update: could not save the record`.

**"The new questions are not there."**
Content is a separate system and it activates on the next launch by design: the
bank is read once at boot. The row says «هتظهر لما تفتح اللعبة تاني». A pack is
also refused while a round is open, and if its `bank.json` cannot be parsed it is
never activated - the previous pack stays.

**"A download restarted from zero."**
The row says so when it happens («السيرفر مش راضي يكمّل التحميل، فبنبدأ من الأول»).
It means the server answered a `Range` request with `200` and the whole file, so
there was nothing to continue from. GitHub's release CDN does honour ranges; a
proxy or a mirror may not.
