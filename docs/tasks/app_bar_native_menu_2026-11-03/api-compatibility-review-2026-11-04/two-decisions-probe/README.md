# Independent native fallback / overflow probes

2026-11-04. **Probes, not implemented Natively support.** These answer only the
older-iOS menu arrangement and callback-controlled native overflow handoff
questions in [the consolidated proposal](../two-decisions.md). No production API,
ABI, dependency, app source or Xcode project changed. No other chat was contacted.

## Targets, source and result

- UIKit: existing authorized iPhone 17 Pro Max **iOS 26.4**, simulator
  `21D1D23A-4F67-45D6-8002-4522F9BC3403`. Private bundle
  `com.natively.probe.menuhandoff`; a separate earlier flat probe used
  `com.natively.probe.menucontroller`. Target iOS 16.0 build, Xcode 27.1 / Swift
  6.4 / simulator SDK 27.1. No iOS 16–17.3 runtime installed; none created.
- Android: existing authorized **emulator-5554, API 36**. Private bundle
  `org.natively.assessment.menu.handoff.expressive`. No UiAutomation endpoint,
  uiautomator dump or settings operation. Only normal adb input to this probe;
  another task's registered automation session was not accessed or stopped.
- The previous own Android fixture `dev.natively.menuacceptance` was restored;
  probe process stopped. An initial restore attempt used the wrong activity
  package, returned Activity not found, and changed nothing. Public package
  resolution identified `.MainActivity`; the corrected launch succeeded.
- UIKit tests finished and the probe was already stopped at cleanup. A terminate
  attempt reported nothing running. No other simulator session was operated.
- Sources are archived as `.txt` evidence so they are not production targets.
  Original disposable work/build/results stay under
  `/tmp/natively-menu-two-decisions-20261104/`; no binary/build cache/xcresult is
  added to this repository. `manifest.json` records compact source/evidence hashes.

| Native check | Result / exact evidence |
| --- | --- |
| UIKit visible ordinary callback → edit wrapper → rows → checked action | `testNestedVisible` passed; `uikit/events.log` has callback 1, present/completion, selected checked, dismiss/completion. |
| UIKit real More → ordinary callback → real navigation bar edit menu → native rows | `testOverflowHandoff` passed. Log explicitly has buttonAttached=false, realHostAttached=true, selected profile once and completed native dismissal. |
| UIKit callback declines | `testOverflowDecline` passed. Callback 1/decline=true, no presentation. |
| UIKit selected/disabled/AX | Native XCTest hierarchy reports Show Completed Selected, supplied images and Export Disabled; test asserts Export isEnabled=false. This is native AX-tree inspection, not a VoiceOver session or disabled-row activation attempt. |
| Flat/inline edit alternatives | `images/uikit-flat-large.png` and `uikit-inline-large.png` inspected: native horizontal arrangement lacks visible check/icons. Native preferred size does not repair that. |
| Android parent callback handoff | `android/selection-decline.log` calls=1/id=1 with parentShowing=true and realBarAttached=true, followed by popup content entry. Real Toolbar is the anchor. |
| Android rows / decline | A tap on disabled Unavailable (native logged bounds center 1000,690) produced no action; tap on checked Notifications (1000,546) produced selected id=2 once, then disposal. Second callback id=2 deliberately declined; no popup entry followed it. |
| Android native Back / transition | Fresh process `android/handoff-back.log`: callback/open → native entry → disposal after adb Back. `android/handoff-back.mp4` shows parent/child opening and native exit. |

All three final UIKit touch tests passed: **3 tests, 0 failures**. See
`uikit/passing-tests.log`; build summary in `uikit/build-summary.log`. Test runtime
29.46 seconds; xcodebuild total 344 seconds includes automatic post-test simulator
diagnostics. The test runner started its own `simctl diagnose --timeout=600`
after tests had passed. Only that identified child of this probe's xcodebuild was
terminated after about five minutes to bound diagnostic collection. xcodebuild
then exited 0 with TEST EXECUTE SUCCEEDED and finalized the result bundle. No
application test or another task's automation was terminated. An early attachment
export before finalization failed (Info.plist not yet present); export succeeded
after finalization. This was evidence packaging, not a native menu failure.

## Inspected native appearance and motion

UIKit More parent, actual native wrapper, then native application rows:

![Native More parent](images/uikit-overflow-parent.png)
![Native edit wrapper from real navigation bar](images/uikit-overflow-handoff.png)
![Native submenu with selected and disabled rows](images/uikit-overflow-rows.png)

The doubled check consists of a deliberately supplied checkmark **image** and
UIKit's selected-state indicator; it is not custom drawing. Final source uses
navigationBar.bounds as target rect and its midX/maxY source point. UIKit selected
the actual fit/placement; no private More geometry or handoff queue.

Android native parent and the official Expressive application menu:

![AppCompat automatic overflow](images/android-overflow-parent.png)
![Official Expressive popup from real toolbar](images/android-expressive-from-overflow.png)

The Android fixture has a dark View activity theme with an explicitly light
Expressive color scheme, inherited from the independent comparison fixture. These
images establish native handoff/rows, not integrated light/dark appearance
acceptance or a recommendation to mismatch themes. No identical-platform visual
promise follows.

[Android native opening/Back recording](android/handoff-back.mp4) (7 seconds).
[UIKit native More-to-edit/submenu recording](uikit/overflow-handoff-before-query-failure.mp4)
is from the preceding run that later failed on an incorrect test query. It shows
native opening/arrangement, **not a passing selection test**. That variant used
full bar targetRect and sourcePoint maxX−24/maxY; the final passing variant uses
midX/maxY. The previous compiled AppDelegate for the recording was not retained
as a standalone source snapshot; this provenance gap is disclosed. The final
source, final screenshots, raw AX and final selection/completion log are retained.
No generated mockups or synthesized animation frames are evidence.

## Failures retained

- `failures/uikit-signature*`: initial probe used UUID as NSCopying and force
  unwrapped a nonoptional identifier. Compiler rejected the fixture. Corrected
  to AnyHashable-compatible UUID and direct identifier access.
- `failures/uikit-initial-query*`: edit wrapper is XCTest MenuItem, not Button;
  initial group order also left target visible, making a label query ambiguous.
  Put the action last to genuinely overflow; use actual native AX element types.
- `failures/uikit-row-query*`: after the MenuItem wrapper, native submenu rows are
  Buttons, not MenuItems. Assertions were corrected to the observed native tree;
  no disabled/selection assertion was removed. Decline already passed.
- `failures/uikit-stale-build-query.log`: an incremental test run still executed
  the old wrapper query. Fresh isolated derived data rebuilt the actual corrected
  source and all three tests passed. Original failed logs remain intact.
- `failures/android-early-capture.png`: screenshot taken before native child
  presentation settled still contains parent overflow; not appearance proof.
- First Android screenrecord could not configure full-resolution AVC and retried
  a smaller size. Retained final recording explicitly requests 720×1280. A
  preliminary sequence reused popup/key focus and selected Profile rather than
  isolating Back; it is not the Back evidence. The final fresh-process log/video
  shows no row selection and native disposal after Back.

No failed Natively production test was discarded or reclassified here; these
failures are independent probe/build/capture fixtures.

## Compact reproduction (build first; existing authorized targets only)

UIKit, using a fresh disposable directory:

```sh
probe_build="$(mktemp -d /tmp/natively-menu-handoff.XXXXXX)"
mkdir -p "$probe_build/Control.xcodeproj/xcshareddata/xcschemes"
cp uikit/AppDelegate.swift.txt "$probe_build/AppDelegate.swift"
cp uikit/ControlTests.swift.txt "$probe_build/ControlTests.swift"
cp uikit/project.pbxproj.txt "$probe_build/Control.xcodeproj/project.pbxproj"
cp uikit/Control.xcscheme.xml "$probe_build/Control.xcodeproj/xcshareddata/xcschemes/Control.xcscheme"
xcodebuild -project "$probe_build/Control.xcodeproj" -scheme Control \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath "$probe_build/derived" -parallel-testing-enabled NO build-for-testing
# Execute only while this explicitly named existing simulator is available:
xcodebuild -project "$probe_build/Control.xcodeproj" -scheme Control \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath "$probe_build/derived" -resultBundlePath "$probe_build/result.xcresult" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -maximum-parallel-testing-workers 1 test-without-building
```

No new/automatic clones. Tests use XCTest touch synthesis as **test input**, not
as the proposed production opener. Production mapping calls only public native
presentation APIs. Extract own Documents/events.log using simctl get_app_container
with the currently installed bundle; container IDs change on reinstall.

Android sources/config are under `android/`. Reconstruct only a disposable Gradle
project with the archived settings, properties, app build file, manifest/styles/
check drawable and the two Kotlin sources under their matching main/expressive
source sets. Change the task-specific absolute buildDirectory in the copied
app build file to that disposable project's own directory. Remove unused baseline
flavor and baselineCompileOnly entry if only compiling this Expressive probe.
Use installed Gradle 9.3.1, JDK17 and Android SDK37, then
`gradle -p "$probe_build" :app:assembleExpressiveDebug`. No production dependency
or application-signing change. AGP9.1.1/Kotlin+Compose plugin2.4.0, MDC1.14.0,
Compose Material3 1.5.0-beta02; API24 min/API36 target. Existing matched baseline
dependency log resolves AppCompat1.7.0, whose official source excerpt is archived.

Install only this private probe on an available authorized emulator-5554. Native
logged More bounds are x1160/y168/w120/h144 on this instance. Actual sequence:
More tap (1220,240), D-pad Down/Enter, checked and disabled row taps at the logged
bounds above; reopen More, Down twice/Enter for Decline opening. Fresh-process
recording repeats More, Down/Enter, then Back. These are instance-specific native
bounds, not framework hardcoded positions. Never use an occupied automation
endpoint or change emulator settings to reproduce.

## Exact primary references and evidence limits

- Apple [performPrimaryAction](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction()) — iOS17.4+.
- Apple [UIEditMenuInteraction](https://developer.apple.com/documentation/uikit/uieditmenuinteraction),
  [presentEditMenu](https://developer.apple.com/documentation/uikit/uieditmenuinteraction/presenteditmenu(with:)),
  [dismissMenu](https://developer.apple.com/documentation/uikit/uieditmenuinteraction/dismissmenu()),
  [delegate](https://developer.apple.com/documentation/uikit/uieditmenuinteractiondelegate) — iOS16 public imperative/lifecycle path; present dismisses active menus.
- Apple [WWDC22](https://developer.apple.com/videos/play/wwdc2022/10071/) — native edit/context arrangements and submenus.
- Apple [preferredElementSize](https://developer.apple.com/documentation/uikit/uimenu/preferredelementsize) — native preference, not proof flat touch edit menus show check/icon decoration.
- AndroidX [Toolbar](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar),
  [pinned AppCompat1.7.0 sources](https://dl.google.com/dl/android/maven2/androidx/appcompat/appcompat/1.7.0/appcompat-1.7.0-sources.jar),
  [approved Material3 beta02 sources](https://dl.google.com/dl/android/maven2/androidx/compose/material3/material3/1.5.0-beta02/material3-1.5.0-beta02-sources.jar).
- Apple [Menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus) and
  Material [Menus design guidance](https://m3.material.io/components/menus/overview)
  guide content/native interaction; they do not establish implementation availability.

No Natively Dart/FFI/Dev execution, full TalkBack/VoiceOver session, integrated
keyboard/AX activation/return, retained API update, theme/RTL/large-text suite,
release/startup/memory remeasurement or older-runtime execution is claimed by
these probes. UIKit programmatic nested-dismiss, unsolicited configuration guards,
source removal/transition and real Dart callback authority remain production
regressions; the prior controller probe supplies independent flat/primary
programmatic close/interruption/configuration evidence. New API adoption still
requires owner approval and its complete focused acceptance matrix.

## Final assessment checks

[checks.json](checks.json) records branch/HEAD, protected-file hashes, local
documentation links and exact probe/build results. Three extracted proposed
Dart examples parse and pass formatting. The ordinary constructor expression
needs a variable declaration when parsed as a whole Dart file; its first wrapped
fixture required formatting (exit 1), was formatted, and the final three-file
check passed (exit 0). The original wrapped fixture is preserved under
`failures/final-format-fixture.dart.txt`. This is documentation syntax validation,
using installed Dart 3.13.5, not pinned-baseline analyzer/conformance or compilation
against APIs that are not implemented. The reused API audit remains pinned to
Flutter 3.47.2 / Dart 3.13.2 and its recorded framework revision.
No production test suite was rerun for this assessment. All nine protected-file
checkpoint hashes match, including Counter Dart, Xcode, native hosts and existing
menu tests. The artifact manifest hashes this evidence bundle and the current
proposal documents; it does not claim a clean repository or own concurrent edits.
