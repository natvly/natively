# Independent native probes — not Natively implementation

Two flavors of the same disposable View-based Android app:

- baseline: AppCompat PopupMenu, MDC 1.14.0 Expressive DayNight theme;
- expressive: official Material3 1.5.0-beta02 expressive APIs in ComposeView.

Neither imports Natively, edits protected apps or changes signing. Release APKs
are unsigned; device input uses normal debug-signed probe APKs. No new device or
global emulator setting is created/changed. Capture uses only the two task-owned
packages and the existing approved `emulator-5554`. It never accesses another
UiAutomation session or its endpoint. Stop if another app owns the foreground.
Do not run device capture while another task needs that emulator.

Prerequisites: Gradle 9.3.1, JDK 17, installed Android SDK platform 37, Node 22,
adb, ffmpeg (for contact sheets). The repository already has the required Gradle
distribution and SDK; no wrapper/device download is part of this probe. Set
JAVA_HOME and ANDROID_HOME for the command only. From this directory:

```sh
"$GRADLE" :app:assembleBaselineDebug :app:assembleExpressiveDebug \
  :app:assembleBaselineRelease :app:assembleExpressiveRelease \
  :app:dependencies --configuration expressiveReleaseRuntimeClasspath --console=plain
node capture.mjs
sh render-evidence.sh
```

`GRADLE` is the path to the installed Gradle 9.3.1 executable. `ADB` can override
the capture script's local adb path; `ANDROID_SERIAL` defaults to emulator-5554
and must name an already approved existing device. Build outputs are deliberately
outside the repository at `/tmp/natively-compose-menu-assessment/build`.

Capture sequence: fresh probe process per case; icon opening/Back; avatar opening/
Escape in light, dark and RTL at 2× text; D-pad/Enter selection and reopening;
timed callback replacement/removal/disable while native popup owns focus; explicit
presenter disposal; tint snapshot/clearing; short icon/avatar opening/dismissal
videos. Coordinates come from the probe's logged native View-tree bounds, never
from screenshots. No blanket logcat clearing. Callback assertions are read from
the current task-owned process, not unrelated app logs.

The probe deliberately snapshots labels/state at opening. Its small current-action
guard demonstrates the proposed boundary; it is not ADR-0047's production token,
transport or Element implementation. No native identity/State, real Flutter Zero,
search, progress, automatic overflow, long-list, older-runtime or TalkBack speech
acceptance is claimed. The text avatar is a native button with passive content,
not an implemented Natively avatar subtree.

Theme matching uses a fresh public ContextThemeWrapper around a configuration
context for each process case. Native View and Compose defaults intentionally
have different color/shape tokens. Android framework drawable IDs are identical
between flavors. No generated illustration, copied menu implementation or
hand-drawn row/background/animation is used.

The initial comparison exposed a harness theme error (light View popup retained
the Activity's dark theme). Corrected-theme captures were made after fixing the
context owner; that run was interrupted by a foreign foreground app and stopped.
The evidence run ledger identifies completed input versus corrected visual files.
The additional unchecked/reopen/outside sequence in the script remains unexecuted.
Initial failed launcher/theme captures are not visual acceptance evidence.
The early accessibility hierarchy predates the final harness instrumentation;
its source artifact/component API was the same beta02. Spoken output remains open.
