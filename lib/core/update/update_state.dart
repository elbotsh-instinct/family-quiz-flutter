/// The states the update row can be in, and the moves allowed between them.
///
/// One list, in one file, so the screen, the controller and the docs cannot
/// disagree about what a legal sequence is. `docs/UPDATE_STATE_MACHINE.md` is
/// generated from this table, and `test/core/update/update_state_test.dart`
/// walks it, so a new state that skips a step fails a test rather than showing
/// up as a row that says two things at once.
///
/// The rule behind the table: a state may only be left for a state that is
/// reachable from what the person actually did, and a terminal answer
/// (`installed`) is only entered after the phone proved it, never when a screen
/// opened.
enum UpdatePhase {
  /// Nothing checked yet in this session. Names the version on the phone and
  /// claims nothing about the newest one.
  idle,

  /// A check is in flight.
  checking,

  /// A check completed and the phone has the newest build.
  upToDate,

  /// A check completed and there is a newer build to install.
  updateAvailable,

  /// Bytes are arriving.
  downloading,

  /// Bytes stopped on purpose, and what arrived is kept.
  paused,

  /// The last byte arrived and the file is being proven.
  verifying,

  /// Proven: the size and hash match the manifest and the APK identity check
  /// passed. Nothing has been installed.
  readyToInstall,

  /// Android needs the "install unknown apps" allowance before anything can
  /// happen, and the settings screen that grants it is the way forward.
  awaitingPermission,

  /// Android's installer screen is up. Whether the install finished is the next
  /// tap, not something this process can see.
  installerOpened,

  /// The running build is the one that was handed to the installer. Only
  /// entered after a later launch proves it.
  installed,

  /// Something did not complete, with a reason and a way forward.
  failed,

  /// The person stopped it. Nothing is claimed about the file except that it is
  /// still there.
  cancelled,
}

/// Every move the row may make, and nothing else.
///
/// `idle` can go straight to `readyToInstall` and `installed`: the first launch
/// after an install reads the record the previous session left, and a phone that
/// came back up on the new build has to be able to say so without pretending a
/// check happened in this session.
const Map<UpdatePhase, Set<UpdatePhase>> kUpdateTransitions = <UpdatePhase, Set<UpdatePhase>>{
  UpdatePhase.idle: <UpdatePhase>{
    UpdatePhase.checking,
    // A launch that finds an unfinished download on disk goes straight to the
    // paused state: the bytes are there, and "continue" is the only honest
    // thing to offer.
    UpdatePhase.paused,
    // A launch check reports its answer without ever showing "checking": the
    // row goes from naming the version to the answer in one step, and a person
    // who never pressed a button should not see a spinner flash.
    UpdatePhase.upToDate,
    UpdatePhase.updateAvailable,
    UpdatePhase.readyToInstall,
    UpdatePhase.installed,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
  },
  UpdatePhase.checking: <UpdatePhase>{
    UpdatePhase.upToDate,
    UpdatePhase.updateAvailable,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
    UpdatePhase.idle,
  },
  UpdatePhase.upToDate: <UpdatePhase>{
    UpdatePhase.checking,
    UpdatePhase.updateAvailable,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
  },
  UpdatePhase.updateAvailable: <UpdatePhase>{
    UpdatePhase.downloading,
    UpdatePhase.checking,
    UpdatePhase.cancelled,
    UpdatePhase.failed,
    UpdatePhase.idle,
  },
  UpdatePhase.downloading: <UpdatePhase>{
    UpdatePhase.paused,
    UpdatePhase.verifying,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
    UpdatePhase.readyToInstall,
  },
  UpdatePhase.paused: <UpdatePhase>{
    UpdatePhase.downloading,
    UpdatePhase.cancelled,
    UpdatePhase.failed,
    UpdatePhase.readyToInstall,
  },
  UpdatePhase.verifying: <UpdatePhase>{
    UpdatePhase.readyToInstall,
    // A file that failed its proof is thrown away and fetched again in the same
    // download, so the row goes back to counting bytes.
    UpdatePhase.downloading,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
  },
  UpdatePhase.readyToInstall: <UpdatePhase>{
    // A person with a proven file may still ask the release what it has. The
    // file stays on disk; if the answer is newer, that download replaces it and
    // the stale one is cleaned when the new one is proven.
    UpdatePhase.checking,
    UpdatePhase.awaitingPermission,
    UpdatePhase.installerOpened,
    UpdatePhase.failed,
    UpdatePhase.downloading,
    UpdatePhase.cancelled,
    UpdatePhase.installed,
  },
  UpdatePhase.awaitingPermission: <UpdatePhase>{
    UpdatePhase.readyToInstall,
    UpdatePhase.installerOpened,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
    UpdatePhase.installed,
  },
  UpdatePhase.installerOpened: <UpdatePhase>{
    UpdatePhase.installed,
    UpdatePhase.readyToInstall,
    UpdatePhase.failed,
    UpdatePhase.cancelled,
  },
  UpdatePhase.installed: <UpdatePhase>{
    UpdatePhase.checking,
    UpdatePhase.upToDate,
    UpdatePhase.updateAvailable,
    UpdatePhase.idle,
  },
  UpdatePhase.failed: <UpdatePhase>{
    UpdatePhase.checking,
    UpdatePhase.downloading,
    UpdatePhase.updateAvailable,
    // A check that answers after a failure has to be able to say "you are
    // current". Without this the row could never leave `failed` on a quiet
    // check - the check runs, the answer is up to date, and the transition is
    // refused - which is a trap the old code hid by never entering `failed` at
    // all on the automatic path.
    UpdatePhase.upToDate,
    UpdatePhase.cancelled,
    UpdatePhase.idle,
  },
  UpdatePhase.cancelled: <UpdatePhase>{
    UpdatePhase.checking,
    UpdatePhase.downloading,
    UpdatePhase.updateAvailable,
    // Same reason as `failed`: a cancelled download followed by a quiet check
    // that answers has to be able to say the phone is current.
    UpdatePhase.upToDate,
    UpdatePhase.idle,
  },
};

/// Whether the row may move from [from] to [to]. Staying put is always allowed:
/// a progress event that changes nothing is not a transition.
bool canTransition(UpdatePhase from, UpdatePhase to) =>
    from == to || (kUpdateTransitions[from]?.contains(to) ?? false);

/// The phases in which a download may be started.
bool isDownloadPhase(UpdatePhase phase) =>
    phase == UpdatePhase.updateAvailable ||
    phase == UpdatePhase.failed ||
    phase == UpdatePhase.cancelled ||
    phase == UpdatePhase.paused;

/// A move the table does not allow. Thrown in debug builds so a wrong
/// transition is a failing test, and logged in release builds so a phone never
/// crashes over a state that is merely surprising.
class UpdateTransitionError implements Exception {
  const UpdateTransitionError(this.from, this.to);

  final UpdatePhase from;
  final UpdatePhase to;

  @override
  String toString() => 'UpdateTransitionError: $from -> $to is not in the table';
}
