# Disposable official native components probe

No Natively imports. Archived sources are exactly the executed probe, including
the stale original comment and unused intent tag noted in ../evidence/README.md.
Public literal child focusable=true is decisive. Baseline flavor is included for
reproducibility, but no validated baseline keyboard comparison is claimed.

Build in a disposable directory; do not add these dependencies to production:

```sh
./prepare.sh
# The script prints the retained disposable path. Within it:
/Users/binemmanuel/.gradle/wrapper/dists/gradle-9.3.1-all/9ot9r568e8zfvvd4mn8rbu1j0/gradle-9.3.1/bin/gradle \
  --offline --no-daemon :app:assembleExpressiveDebug :app:assembleBaselineDebug
```

Use JDK17, installed Android SDK37. Source build has AGP9.1.1, Compose compiler
plugin2.4.0, Material3 beta02, minSdk24/target36. Build log archived. No release-size
or performance measurement was needed: no new dependency is proposed. Existing
actual/probe cost evidence is not relabelled as a body/submenu measurement.

Install/run **only** on an existing explicitly authorized, available emulator:

```sh
adb -s emulator-5554 install -r app/build/outputs/apk/expressive/debug/app-expressive-debug.apk
adb -s emulator-5554 shell am start -n \
  org.natively.assessment.menunesting.expressive/org.natively.assessment.menu.ProbeActivity
```

Wait for the actual button/ANCHOR log, not just activity-start acknowledgement.
For the captured1280x2856 target the button is x24..1256,y157..301; center640,229.
Tap it, D-pad Down twice, Enter opens Options; Down/Enter selects Notifications.
Separate run: open Options, Back once leaves parent, Enter re-enters, select leaf.
Pointer Options is around200,520. Outside1000,900 closes the top child; a further
outside closes root. Coordinates are **probe-specific**, not Natively geometry.
Inspect logs/screens/windows to distinguish root/child and current activity.

To reproduce the official sample's original nonfocusable contrast, change only
`PopupProperties(focusable = true)` to false in the disposable source, rebuild and
reinstall this probe app. Do not alter settings, existing automation or production.
Use adb input and public dumpsys; no UiAutomation session needed or replaced.

The probe includes one submenu level and no custom key/back/focus handlers.
Dark theme followed the device's existing setting; it was not changed. Future
TalkBack/deep/narrow/RTL and production lifecycle tests remain in the acceptance
matrix. Do not treat this probe as the production expansion-state architecture.
