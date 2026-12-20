# The update state machine

One state, thirteen phases, and a table of the moves allowed between them. The
table lives in `lib/core/update/update_state.dart`; this file is the same table in
words, and `test/core/update/update_state_test.dart` walks it so a phase cannot be
added without deciding where it comes from and where it goes.

## Phases

| Phase | What it means | What the row shows |
| --- | --- | --- |
| `idle` | Nothing has been checked in this session. | The version on the phone, and a check button. |
| `checking` | A check the person asked for is in flight. | «بندوّر على تحديث…» |
| `upToDate` | A check completed and the phone has the newest build. | «أنت على آخر نسخة (0.2.0)» |
| `updateAvailable` | A check completed and there is a newer build. | Versions, size, date, what is new, a download button. |
| `downloading` | Bytes are arriving. | Real progress, real speed, time left, pause and cancel. |
| `paused` | Bytes stopped on purpose; what arrived is kept. | Where it stopped, continue and cancel. |
| `verifying` | The last byte arrived and the file is being proven. | «بنتأكد من الملف…» and no buttons. |
| `readyToInstall` | Proven: size, hash and identity all passed. | «التحديث جاهز للتركيب» and an install button. |
| `awaitingPermission` | Android has not allowed this app to install packages. | What to allow, and «افتح الإعدادات». |
| `installerOpened` | Android's installer screen is up. | «شاشة التركيب اتفتحت». Not "installed". |
| `installed` | A later launch is running the build that was handed over. | «اللعبة بقت على النسخة …». |
| `failed` | Something did not finish, with a class and a way forward. | The reason, one recovery line, retry and/or check. |
| `cancelled` | The person stopped it. The partial is on disk. | «التحميل اتلغى · اللي نزل محفوظ». |

## Allowed moves

```
idle             -> checking, upToDate, updateAvailable, readyToInstall, installed, failed, cancelled
checking         -> upToDate, updateAvailable, failed, cancelled, idle
upToDate         -> checking, updateAvailable, failed, cancelled
updateAvailable  -> downloading, checking, cancelled, failed, idle
downloading      -> paused, verifying, readyToInstall, failed, cancelled
paused           -> downloading, cancelled, failed, readyToInstall
verifying        -> readyToInstall, downloading, failed, cancelled
readyToInstall   -> awaitingPermission, installerOpened, failed, downloading, cancelled, installed, checking
awaitingPermission -> readyToInstall, installerOpened, failed, cancelled, installed
installerOpened  -> installed, readyToInstall, failed, cancelled
installed        -> checking, upToDate, updateAvailable, idle
failed           -> checking, downloading, updateAvailable, upToDate, cancelled, idle
cancelled        -> checking, downloading, updateAvailable, upToDate, idle
```

Staying in the same phase is always allowed: a progress event that changes nothing
is not a transition.

## The rules behind the table

- **`installed` is only reachable from an install that was opened, a ready file,
  or idle.** Idle is there for one case: the launch that reads the record the
  previous session wrote. Nothing else can produce it, because nothing else
  proves an install.
- **A download cannot claim to be up to date.** `downloading`, `paused` and
  `verifying` have no edge to `upToDate`; only a completed check does.
- **A check cannot start inside a download.** `downloading` and `verifying` have
  no edge to `checking`. The controller refuses a check while busy.
- **A failure can be retried, a cancellation resumed, a pause continued.** All
  three lead back to `downloading`, which continues from the bytes on disk.
- **A proven file survives a new check.** `readyToInstall` may go to `checking`:
  the file stays on disk, and if the answer is newer the stale one is cleaned when
  the new download is proven.
- **The launch check skips `checking`.** `idle` goes straight to `upToDate` or
  `updateAvailable`, because a person who pressed nothing should not see a spinner
  flash.

## How the guard behaves

`UpdateController._show` checks every change against the table.

- In a debug build (including every test) an illegal move throws an assertion, so
  a wrong transition is a failing test rather than a row that says two things.
- In a release build it is refused with a `debugPrint` line and the row keeps the
  state it had. A crash over a surprising state is worse than a stale line.

## Request generations

Separate from the phases, and the reason a stale answer cannot win: every check,
download and install takes a number from one counter. Each callback compares its
number with the current one and drops itself if it is older. That is what stops a
slow launch check from overwriting a newer answer, and what makes a step that
arrives after `dispose` change nothing.
