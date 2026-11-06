# Large-title AppBar menu correction — 6 November 2026

Status: correction implemented; validation details below. Experimental menu admission and Phase 15 remain unchanged. N1 remains pending and unimplemented.

## Confirmed cause and correction

The supplied Counter reproduction was read without editing it. It uses a large title with MenuAnchor and a filled-tonal leading trigger, alongside ordinary camera/plus actions and search. The independent fixture reproduces the Android failure without search, with separately selectable leading/action menus. Search is not the cause.

ADR-0042 stage 2 already establishes that `NativelyAppBarEnvelope` mounts the AppBar's retained chrome/Toolbar inside MDC's `AppBarLayout`. The `NativelyAppBar` identity container stays detached. The menu path incorrectly checked that container's attachment/visibility. Actual input reached the current Dart callback and `MenuController.open()`, but native admission returned false. The diagnostic trace records **both slots**: `barAttached=false`, `barShown=false`, while `toolbarAttached=true`, `toolbarShown=true`. Compact-title input in the same fixture passed that check and opened the menu.

A second consequence of the same mismatch was the passive Compose host's placement inside that detached identity container. Merely removing the admission check would still leave a detached popup host. The correction:

- Checks the existing retained Toolbar's real attachment/visibility, keeping the search and enabled guards.
- Passes the existing root host to `NativelyAppBarMenu`, reusing the already approved root-hosted body-menu path. The real trigger continues to supply tracked window bounds; native Expressive popup positioning/edge avoidance remains unchanged.
- Disposes that popup when the real Toolbar detaches and when its AppBar owner is cleaned up. The detached identity container cannot supply the actual chrome lifecycle.

A second defect surfaced when actual application input switched the leading icon to live-avatar content. The association owner correctly moved the retained native button into `NativelySubtreeSlot`, but `setLeadingControl` still held the old button representation and unconditionally removed it from its **new** parent. The result was a bare avatar without the native button/background, accessible button node or click callback. The action slot remained intact. Cleanup now removes the old representation only when it is still a direct child of AppBar chrome. Clearing the composition restores the same native button; no avatar decoration or native background is stripped.

No button configuration, native menu drawing, popup position provider, API/descriptor/capability, animation, navigation or search implementation changed. No new abstraction, timer, retry, synthetic activation or replay mechanism was added. UIKit production sources are unchanged.

## Owned change inventory

1. `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`: chrome admission, existing root presentation host, AppBar cleanup.
2. `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt`: accepts the existing host, follows actual Toolbar detachment, and preserves a retained leading button already reparented into its composition slot.
3. `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`: regression under real FragmentActivity attachment and MDC envelope containment.
4. `examples/counter/android/app/src/test/kotlin/com/natively/android/AppBarSubtreeTest.kt`: icon-to-composition/clearing regression with retained native button and callbacks.
5. This task-owned report, fixture sources and compact evidence.

The Counter Dart example, sample application, Xcode files, shared public documentation and all concurrent changes were left untouched. The real checkout was neither staged nor committed. Branch remains `phase/15-theme-adaptive-design`.

## Failing-before / passing-after

The final regression is run against the original native sources at `82a0ae29d23b524fad5ad4983ba8868d89c9226d` and then the two corrected native sources, with the same test. The baseline fails at the explicit-request assertion: expected owner `981`, actual `null` ([failure](evidence/android-fail-before.xml)). The corrected version passes in both leading/actions, using a fresh host for each slot. It verifies:

- Identity container detached, actual Toolbar attached.
- Explicit open admitted and passive Compose host attached to the existing root.
- Compatible semantics update retains the native trigger and Toolbar.
- Disabled trigger/descriptor rejects opening and does not create a popup host.
- Re-enabled trigger opens; removal of the envelope disposes the root popup and clears ownership.

The additional `leadingCompositionRetainsTheReparentedNativeButton` regression fails before the avatar correction: expected parent is the new slot, actual parent is null ([failure](evidence/android-avatar-fail-before.xml)). Afterward it verifies the same button stays inside the slot, repeated association keeps it attached, clearing restores that same button to chrome, the old slot detaches, and one callback fires per native activation. This is a native identity/association test rather than a screenshot expectation.

The activity/attachment assertions protect the actual containment invariant, independently of the faulty implementation's previous assumptions. Application input is separate evidence from these Robolectric lifecycle assertions.

## Validation matrix

| Check | Fresh result / scope |
| --- | --- |
| Android regression and native menu/AppBar/search/measurement suites | **170 passed**, 0 failures, 6 suites. Final corrected sources and final regression, offline. |
| Focused Dart menu/envelope/subtree/search/icon-AppBar tests | **273 passed**. Unchanged baseline Dart sources. |
| Fixture Dart format and analysis | Format applied only to task-owned fixture; analysis reports no issues. |
| Baseline Dart test analysis | One existing warning and nine infos; no errors. No Dart framework/test sources were changed. See retained log. |
| iOS 26.4 actual application | **18 direct openings/selections**: both slots, expanded/collapsed/re-expanded icons, callback replacement, live avatars, disabled/re-enabled triggers, compact avatars/icons. Final counter 18, revision 1. |
| iOS 27.0 actual application | Same sequence **18 openings/selections**, final counter 18, revision 1. |
| Android actual application | **18 direct openings/selections**, both slots, expanded/collapsed/re-expanded icons, callback replacement, live avatars, disabled/re-enabled controls and compact preservation. 18 callbacks, 18 current selections, 18 opens/closes in the native/Dart trace. |
| Android input immediately after scrolling | **4/4 openings/selections**, leading/action × icon/avatar, a 100 ms native swipe immediately followed by native tap without an intervening idle/tree wait. Recording inspected for title motion and popup appearance. |
| Android dismissal/reopening | **4/4 fresh reopenings/selections** after Back dismissal, icon/avatar × both slots. Immediate taps during native dismissal do not reach Dart; independent official Compose popup behaves the same way. No production replay/retry added. |
| Android disabled actual input | Both avatar controls expose disabled state; actual taps invoke **zero** callbacks and open no menu. Re-enable then open/select both: **2/2**. Timing run ends at counter 29 (normal 18 + first timing 1 + final timing 10). |
| Whitespace / source scope | Owned production/test diff passes `git diff --check`; index remains empty. |

Final Android results are in [native suite](evidence/android-final-tests.log.txt), [application input](evidence/android-input-summary.txt), [timing input](evidence/android-timing-input-summary.txt), and [current callback/lifecycle trace](evidence/android-current-callback-traces.txt). The earlier `android-tests.log.txt` / `android-test-summary.txt` record the historical 169-test first correction, superseded by the final 170-test run. They remain intact.

The iOS driver uses real XCTest button/scroll input and asserts native menu row existence, selection dismissal and disabled native buttons. Its complete log includes accessibility trees and kept screenshot attachments. It waits for platform idleness, so these sequences establish expanded/collapsed/reopening behavior, **not a tap during an in-flight animation**. They do not replace rapid-overlap evidence.

## Inspected visuals

Native screenshots, not generated mockups. Expanded/collapsed title states and menu attachment to the correct left/right control are visible. iOS 26.4/27.0 were already in dark appearance; Android was in light appearance. No target settings were changed. These are cross-platform regression checks, not a new exhaustive light/dark/RTL/accessibility matrix.

![Android baseline: input did not open the large-title menu](evidence/android-before-expanded.png)
![Android corrected leading menu](evidence/android-after-expanded-leading.png)
![Android expanded action menu](evidence/android-expanded-action.png)
![Android collapsed icon idle state](evidence/android-collapsed-icons-idle.png)
![Android before retained leading-avatar correction: bare leading avatar, intact action](evidence/android-avatars-before.png)
![Android after retained leading-avatar correction: native surfaces preserved in both slots](evidence/android-avatars-after.png)
![Android collapsed leading avatar menu](evidence/android-collapsed-leading-avatar.png)
![Android collapsed action avatar menu](evidence/android-collapsed-action-avatar.png)
![Android collapse and opening frames](evidence/android-collapse-opening-frames.jpg)

The white avatar-initials mask contains 460 painted pixels in each 96×96 avatar region in all four checked expanded/collapsed idle/menu-open captures. This bounded pixel check supports the visual inspection that both initials remain present; it is not a general text/shape conformance oracle. See [pixel check](evidence/android-avatar-pixel-check.txt) and its [native reproduction source](sources/check_avatar_pixels.swift.txt).

The contact sheet is an inspected native recording excerpt (raw offset 4–7 seconds, sampled at 8 fps, cropped to the toolbar/menu region). Red timestamps are relative to the excerpt, **not absolute input timestamps**. The title changes during the input/opening interval; the menu appears and remains usable. The 59.927-second raw recording stays outside the repository with its checksum in the manifest. The final four immediate-after-scroll cases have native input times and inspected screenshots as separate evidence; the recording is the earlier successful leading case before its subsequent Back/tap assertion failure.

![UIKit 26.4 collapsed action avatar menu](evidence/ios26-collapsed-avatars-Action-menu.png)
![UIKit 27 expanded action menu](evidence/ios27-expanded-icons-Action-menu.png)

## Provenance and reproducibility

Isolated area: `/Users/binemmanuel/.codex/tmp/natively-menu-large-title-20261106`.

The fixture SDK was exported from HEAD `82a0ae29d23b524fad5ad4983ba8868d89c9226d`, tree `43b75c14b0def1ca89e742a8ffb2ea30845165c4`. It does not incorporate the dirty concurrent SDK, iOS, icon catalogue, analyzer or CLI changes. Only the two owned native correction files are overlaid for the corrected build; both are byte-for-byte equal to their working-tree sources. The two owned test files are overlaid for the final tests. Native tests are copied into the isolated Android project. No dependency or toolchain version changed.

The separate existing `dev.natively.bodymenu` fixture uses four **fixture-only JNI symbol prefix substitutions** (`Java_com_natively_counter_` to `Java_dev_natively_bodymenu_`) for its separate package. Production JNI is untouched. The diagnostic baseline build added one temporary `MenuLargeProbe` log to the isolated native host; the corrected build has no diagnostic production logging.

The Dart fixture was formatted after application builds; this changed whitespace only. Its retained source is the formatted equivalent. Application/native output and test source hashes are recorded in `manifest.json`; APKs, xcresults, build outputs and raw full-resolution run attachments remain outside the repository.

The final Android APK SHA-256 is `1b4ddc9b59e938604c6d866d3be1e3c10a01dd975fd3f45711bb324b88022e03`. The earlier APK `2a62763f…` contains only the first correction and is labelled historical in the manifest. No final validation claim relies on that superseded APK. `LightActivity` forces light appearance inside the fixture's own context only; it does not change emulator settings.

Commands executed in the isolated project (substitute `A` and the installed Flutter Zero `FLUTTER` path):

```sh
A=/Users/binemmanuel/.codex/tmp/natively-menu-large-title-20261106
# Fixture build, unchanged native dependency graph:
cd "$A/application"
"$FLUTTER" build apk --debug --no-pub
"$FLUTTER" build ios --simulator --debug --no-pub

# Final regression and related suites:
cd "$A/application/android"
./gradlew --offline --no-daemon --console=plain :app:testDebugUnitTest \
  --tests com.natively.android.NativelyAndroidHostTest \
  --tests com.natively.android.NativeMenuTest \
  --tests com.natively.android.AppBarSubtreeTest \
  --tests com.natively.android.AppBarSearchTest \
  --tests com.natively.android.AppBarTitleDirectionMeasurementTest \
  --tests com.natively.android.StaticAppBarMeasurementTest

# Final test against baseline native files used the same command restricted to:
# --tests com.natively.android.NativelyAndroidHostTest.largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots

cd "$A/application/natively_sdk/packages/natively_widgets"
"${FLUTTER%/flutter}/dart" test test/app_bar_native_menu_test.dart \
  test/app_bar_envelope_test.dart test/app_bar_subtree_test.dart \
  test/app_bar_search_test.dart test/icon_button_app_bar_test.dart
```

For the retained Android driver, install the built APK into the already approved target, launch only this fixture, then run:

```sh
adb -s emulator-5554 install -r "$A/application/build/app/outputs/flutter-apk/app-debug.apk"
adb -s emulator-5554 shell am force-stop dev.natively.bodymenu
adb -s emulator-5554 shell am start -n dev.natively.bodymenu/.LightActivity
cd "$A"
ruby android_acceptance.rb
# The above ends with compact icons; timing script defaults to switching back to large.
ruby android_timing.rb
```

The recorded final timing invocation resumed an already-large, enabled icon state after the independent reference check. `sources/android_timing.executed.rb.txt` retains that executed script. The reproduction script adds only an initial compact-to-large setup step and a `--resume-large` option to skip it; that option did not exist during the recorded invocation. The first timing attempt, its input and failure, and the reference comparison remain retained separately. The foreground guard checks the fixture package before input. Public ADB input/UIAutomator tools were used; the pre-existing automation session and device settings were untouched.

XCTest project: `$A/driver/Control.xcodeproj`, scheme `Control`; `build-for-testing` followed by `test-without-building`, `-parallel-testing-enabled NO`, existing target UUIDs `21D1D23A-4F67-45D6-8002-4522F9BC3403` (26.4) and `394B2939-328F-412D-9199-74C45E9164E6` (27.0). No devices/clones were created. The driver launches only `dev.natively.bodymenu`.

Existing evidence reused: ADR-0042's envelope ownership; ADR-0047's approved presenter, fitting/background/contrast, R1/R2, styling/submenus and callback-validation contracts; the five completed eligible cross-page overlap sequences and accepted Android keyboard comparisons in [eligible-overlap-keyboard.md](../remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md). None of those overlap sequences was repeated. Native menu algorithms and UIKit mappings are unchanged.

## Native timing comparison and retained identity

An immediate Back/tap check originally expected reopening and failed. The trace shows **no Dart callback** for that tap, so it never became a controller request. Independent `StylingReferenceActivity` uses official Material3 `1.5.0-beta02` `DropdownMenuPopup`, native Compose trigger and native dismissal, without Natively's presenter. In the same emulator/input conditions, Back at `12:13:27.619Z` followed by tap at `12:13:27.650Z` also did not reopen. A separate explicit gesture after dismissal opened it. This establishes a native popup input interval, not a Natively-specific rejection. It is a matched dismissal/input comparison, **not** a matched AppBar appearance reference. See [reference input](evidence/android-reference-timing.txt), [dismissed tree](evidence/android-reference-back-tap.xml), [fresh opening](evidence/android-reference-fresh-open.xml), and [independent source](sources/StylingReferenceActivity.kt.txt).

The final timing run deliberately records those immediate blocked taps, then tests separate new gestures after observing dismissal. All four new gestures open correctly, each current selection fires once; 14 received trigger callbacks/open/close observations and 10 selections (four Back dismissals plus ten selections). Disabled-tap interval `12:15:17.823Z–12:15:22.152Z` contains zero callbacks. No timer, retry or synthetic activation is added to production.

Within the same large-title structure, avatar State mount IDs remain stable through collapse/re-expansion and disabling/re-enabling; callback replacement was exercised before avatars mounted, so this run does not establish avatar State retention through callback replacement; native compatible-update identity is independently asserted in tests. Switching between compact/large changes Scaffold's envelope structure and remounts avatar State in this fixture. This report does **not** claim State retention across that structural branch change.

## Preserved failures and exclusions

Raw failures remain in the isolated area. They are not converted to passes:

- Initial fixture compile failed because `VoidCallback` is not exported; the fixture uses `void Function()`.
- Separate-package fixture JNI prefix mismatch was corrected only in the fixture.
- Initial test fixture omitted required native event registration; corrected before the valid baseline failure.
- A test that reassigned one menu item's role between leading/actions failed fixture assumptions; replaced by separate independent fresh-host slot cases. This is not evidence of supported role replacement.
- Earlier overlapping baseline Gradle commands produced an unusable combined log; excluded. `final-test-before.xml` is the clean final test against baseline.
- Initial corrected application tap occurred before startup completed; excluded.
- Ruby driver's helper named `tap` shadowed `Kernel#tap`, breaking XML parsing; renamed `tap_control`. No product source changed for this driver failure.
- Next Android run was interrupted by Counter replacing the fixture. That capture is excluded from product results; input stopped and availability was requested here, without contacting another chat.
- The resumed application matrix exposed the leading icon-to-avatar reparenting defect. Its failure and pre-correction images are retained; the final 18-selection matrix was rerun after correcting the responsible existing owner.
- The first avatar regression copy targeted a wrong fixture-relative directory, producing “no matching tests”; one APK build similarly used old sources. Both are excluded and preserved outside the repo. The final source equality check/build/170-test run used the exact corrected sources.
- The first immediate Back/tap expectation failed as described above; its successful scroll/open evidence remains valid, while its immediate-reopen expectation is classified against the independent native reference, not converted into a pass.
- After all final core runs, an additional fresh switching/submenu script stopped at its first foreground check: the emulator showed Launcher, then read-only lifecycle inspection showed another Counter package update/start. **No input was issued by this script.** It is excluded, not a switching/submenu pass. The fixture process was still alive; the unrelated emulator UWB-service crash entries do not establish an application crash. Existing native/menu regressions and earlier accepted application evidence cover unchanged switching/submenu logic; a fresh large-title-specific switching/submenu input run was unverified at that point. The completed continuation below supersedes only that outstanding acceptance status; this interrupted attempt remains excluded.
- First Dart suite export lacked an imported documentation fixture. The exact HEAD file was exported and all 273 tests then passed. No source/dependency workaround was used.

## Ownership / compatibility

Existing abstractions inspected:
- `NativelyAppBarEnvelope` / `mountCollapsing`: native chrome containment and collapse.
- `NativelyAndroidHost.menuOwnerIsAvailable`, `openNativeMenu`, cleanup: association, admission and current callback authority.
- `NativelyAppBar`: retained Toolbar, leading representation and menu lifecycle owner.
- `NativelySubtreeSlot`: existing live-content host around the retained native button.
- `NativelyAppBarMenu`: existing root-hosted Compose presentation, tracked real anchor bounds and native popup.
- Existing body-menu root hosting and UIKit direct menu paths.

Reason a new abstraction is necessary: **none**.

Ownership analysis:
- Dart owns: immutable menu intent, callbacks, enabled/checked/style declarations and explicit controller requests.
- Natively owns: retained association, validation, the passive host's attachment/disposal and authoritative callback delivery.
- Native platform owns: Toolbar containment/collapse and actual trigger layout; menu drawing, placement, edge avoidance, focus, accessibility, animation, selection and dismissal.
- Platform requirement being satisfied: a visible attached native trigger must be admitted, with its passive popup host attached to the same existing window/lifecycle tree.
- Why existing ownership was insufficient: admission and passive hosting followed a detached identity container rather than ADR-0042's actual chrome. Leading cleanup also incorrectly treated a button already moved into a subtree host as its old direct child. Existing ownership was corrected rather than adding synchronization.

Flutter API verified: existing complete MenuAnchor/MenuController/button audit reused; no public Dart API or semantics changed.
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: all existing declared native-menu deviations unchanged. No new API/fallback contract is introduced.

## Android switching/submenu continuation — fresh 6 November input

**Verdict: the previously outstanding Android large-title switching and submenu checks pass.** This continuation made no production or framework-test changes. The reviewed attached-Toolbar admission, attached-root popup hosting and leading-avatar reparenting correction remains byte-for-byte unchanged. The previously interrupted run remains excluded; it is not counted below.

| Fresh check | Observed result |
| --- | --- |
| Expanded, collapsed and re-expanded; leading/action; icons/live avatars | **36 exact selections**, 18 per content type; 6 per title state. Each state exercises both switching directions, child selection, Back from child to parent, root dismissal, reopening and primary selection. |
| Immediately after scrolling | **4/4** actual swipe→tap openings, both slots × icon/avatar, without an intervening idle/tree wait. These begin from re-expanded chrome and enter collapse with a 100 ms swipe; they do not claim complete coverage of every animation phase. |
| Trigger / controller / native presentation | **60 received trigger callbacks, 60 controller requests, 60 native open observations and 60 closes**, corroborated by actual popup trees, selections and recordings. Counts are 30 of each per content type; not every opening selects an action. |
| Disabled menu rows | **12 native taps**, 0 selections, menu remains open. The disabled semantics belong to the native row; its nested TextView alone is not an enabled-state oracle. |
| Rapid opposite-trigger input | **12 Back→immediate opposite taps consumed before Dart**, then 12 distinct fresh gestures open/select the opposite menu. Both directions pass in all three title states for both content types. |
| Independent native comparison | Both Back→immediate opposite sequences are consumed by official Compose popup input. Separate fresh gestures open. Submenu Back returns to the parent; another Back dismisses. Native behavior, not a Natively-specific rejection. |
| Retained updates / stale authority | Additional mixed debugger-update/native-input checks pass for both slots and content types: 12 current selections total; 8 stale disabled/removed snapshot selections rejected; 4 disabled-trigger taps do not open. Teardown dismisses and old trigger locations have no authority. |
| Retained identity / avatar State | Actual native button identities stay equal through callback replacement, row changes and disabling/re-enabling; true removal/restoration creates new controls. Two live-avatar State IDs remain mounted through the main collapse/switch matrix and callback replacement. Independent native regression also protects reparenting identity. |
| Focused checks | **55 Dart menu tests + 12 native tests pass**, offline native execution. Disposable fixture format/analysis and debugger-client analysis pass. Owned source whitespace check passes; index empty. |

### Actual input and native comparison

[Icon input](evidence/switching/icons-input.log.txt), [avatar input](evidence/switching/avatars-input.log.txt) and their [icon](evidence/switching/icons-trace-current.txt)/[avatar](evidence/switching/avatars-trace-current.txt) callback/lifecycle traces distinguish input submission, callback receipt, explicit controller request, native opening and selection. UIAutomator assertions require actual native rows, child rows and dismissal; application counters verify exactly one selection per accepted action. The submenu callback has no individual label log, so its 12 deliveries are established by the per-sequence counter deltas and actual child input, rather than attributed to a nonexistent log message.

The main icon run is `12:51:24Z–12:55:30Z`; avatars `12:55:49Z–12:59:55Z`, UTC. Avatar callbacks were replaced **after avatars mounted**; final counter is 36, revision 1. Mounted avatar State IDs `551415425` and `817129026` have no subsequent mount during this matrix. This strengthens the earlier limited callback-replacement evidence without claiming State retention across the fixture's compact/large structural branch change.

The fresh independent [reference input](evidence/switching/native-reference-input.log.txt), [native log](evidence/switching/native-reference.log.txt) and [source](sources/switching/SwitchingReferenceActivity.kt.txt) use official Material3 `1.5.0-beta02` `DropdownMenuPopup`, native Compose triggers and native Back handling, without Natively's presenter. Back at `13:00:52.897Z` followed by the opposite tap at `13:00:52.929Z` produces no opening; a separate gesture at `13:00:55.097Z` opens. Reverse direction repeats at `13:01:03.684Z`/`13:01:03.721Z`. These are matched component/dismissal/input conditions, **not a matched AppBar appearance reference**. No production retry, delay, queue or synthetic activation was added. Recorded tree inspections separate fresh gestures from taps consumed during dismissal.

### Inspected compact recordings

Native footage retains original timing, cropped to the top 640×650 region containing chrome and menus. [Edit offsets](evidence/switching/recording-edits.json) map each excerpt to the retained full recording. The clips were inspected as sequential recording frames, including placement, child entry/return, opposite-trigger opening and dismissal; they are not generated visuals or inferred from counters alone.

- [Icons: expanded/collapsed/re-expanded, submenu and switching](evidence/switching/icons-compact.mp4) — approximately 64 seconds, 280 KB.
- [Live avatars: same cases](evidence/switching/avatars-compact.mp4) — approximately 64 seconds, 289 KB.
- [Independent native dismissal/submenu comparison](evidence/switching/native-reference-compact.mp4) — approximately 32 seconds, 103 KB.

Leading submenus extend rightward and action submenus use native leftward edge avoidance; the inspected footage shows no detached popup, missing avatar content or new background defect. Raw recordings and trees remain outside the repository, with checksums in the continuation manifest. These light/LTR emulator captures do not expand the earlier appearance/accessibility acceptance scope.

### Snapshot authority and identity: mixed test stimuli

The separate disposable fixture adds a Dart VM service extension that performs ordinary `setState` updates and a read-only native receiver logging the actual retained Button identities. **Updates while a popup is open are debugger-controlled test stimuli; trigger and row selections are real ADB pointer input through the production hosts.** This is not presented as an all-pointer application flow. No framework transport or production presentation code was instrumented or changed.

[Icon authority input](evidence/switching/authority-icons-input.log.txt) and [avatar authority input](evidence/switching/authority-avatars-input.log.txt) demonstrate that an already-visible native snapshot invokes the replacement current callback once, while tapping the same snapshot after disabling/removing its declaration invokes none. Disabling the whole trigger dismisses the menu and preserves ordinary disabled input behavior; re-enabling retains native identity and permits a fresh opening. Removing both owners dismisses; old locations do not open. Restoring removed owners creates fresh native identities and current selections work. The extension never requests presentation, changes route eligibility, native animation duration or host state directly.

### Reproduction and source identity

Both main matrices use the original reviewed APK, SHA-256 `1b4ddc9b59e938604c6d866d3be1e3c10a01dd975fd3f45711bb324b88022e03`, now preserved at `$S/reviewed-original.apk`. The original build output path was overwritten by the later disposable authority/reference build; the manifest now points to the preserved identical binary and records the former path. Authority/reference APK SHA-256: `cdc4db929e860d60ff11fe2e548a9bcab894e3d470423eb7b1493a33ccaac72e`. Its only additional sources are the task-owned declarations/update extension, read-only observer and independent reference Activity. Framework snapshot and native correction files are identical in both builds.

```sh
A=/Users/binemmanuel/.codex/tmp/natively-menu-large-title-20261106
S="$A/switching-acceptance-20261106"
FLUTTER=/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter
DART="${FLUTTER%/flutter}/cache/dart-sdk/bin/dart"
# Existing approved emulator only; guard scripts stop if the fixture loses foreground.
adb -s emulator-5554 install -r "$S/reviewed-original.apk"
adb -s emulator-5554 shell am force-stop dev.natively.bodymenu
adb -s emulator-5554 shell am start -W -n dev.natively.bodymenu/.LightActivity
cd "$S"
ruby run.rb icons > icons-input.log 2>&1
ruby run.rb avatars > avatars-input.log 2>&1

# Authority/reference build (sources retained under sources/switching):
cd "$A/application"
"$FLUTTER" build apk --debug --no-pub
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk
cd "$S"
# Reset only this fixture before EACH content run; perform an initial UI tree dump.
adb -s emulator-5554 shell am force-stop dev.natively.bodymenu
adb -s emulator-5554 shell am start -W -n dev.natively.bodymenu/.LightActivity
adb -s emulator-5554 shell uiautomator dump /sdcard/menu-authority-start.xml
ruby prepare_rpc.rb
ruby authority.rb "$(cat rpc-url.txt)" icons > authority-icons-input.log 2>&1
# Repeat reset/dump/prepare_rpc, then use 'avatars' for the second run.
# Remove only the local forwarding port created by each prepare_rpc invocation afterward.

adb -s emulator-5554 shell am start -W -n dev.natively.bodymenu/.SwitchingReferenceActivity
ruby reference.rb > native-reference-input.log 2>&1

cd "$A/application/android"
./gradlew --offline --no-daemon --console=plain :app:testDebugUnitTest \
  --tests com.natively.android.NativeMenuTest \
  --tests com.natively.android.NativelyAndroidHostTest.largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots \
  --tests com.natively.android.AppBarSubtreeTest.leadingCompositionRetainsTheReparentedNativeButton
cd "$A/application/natively_sdk/packages/natively_widgets"
"$DART" test test/app_bar_native_menu_test.dart
```

The command block documents sequence prerequisites; it is not a command to run against an occupied target. Retained [driver](sources/switching/run.rb.txt), [authority driver](sources/switching/authority.rb.txt), [Dart debugger client](sources/switching/rpc.dart.txt), [fixture source](sources/switching/authority-main.dart.txt), [native observer](sources/switching/authority-MainActivity.kt.txt) and [manifest](sources/switching/authority-AndroidManifest.xml.txt) make the test stimuli explicit. Build/dependency settings are the existing isolated fixture's unchanged configuration. Fresh [native](evidence/switching/native-tests.log.txt) and [Dart](evidence/switching/dart-menu-tests.log.txt) test logs supplement the unchanged earlier 170-native/273-Dart runs; those broader results are reused, not freshly rerun.

The export remains HEAD `82a0ae29d23b524fad5ad4983ba8868d89c9226d`, tree `43b75c14b0def1ca89e742a8ffb2ea30845165c4`, plus the exact two reviewed Android production files and two regression overlays. Concurrent dirty Dart/iOS/catalogue/CLI work is excluded. All 59 pre-continuation manifest entries matched their hashes before this report update. No production source changed during this continuation. No public API admission/audit was reopened; accepted MenuAnchor/MenuController semantics and prior complete pinned Flutter audit remain unchanged.

Fresh fixture/driver failures remain labelled in `evidence/switching/excluded-*`: Ruby syntax/name collision, an assertion checking the TextView instead of disabled native row, owned recorder still finishing, one fixture-only missing observer field, and PackageUpdateActivity restoring the fixture over the first reference launch. The reference attempt stopped before input; the native source correction is not implicated. The missing-field build's full log was overwritten before retention; its retained summary explicitly identifies that provenance limit. The debugger client's initial graceful close incurred client shutdown overhead and its unused local warning was corrected; final analysis has no issues. None is counted as product acceptance. Raw failed captures remain outside the repository.

No cross-page overlap sequence was repeated. Earlier five eligible overlaps, accepted keyboard comparisons, unchanged UIKit results and other unaffected coverage are reused only for their original scope. Remaining keyboard/physical-accessibility/runtime limits, N1 pending and Phase 15 open remain as stated below.

## Remaining acceptance limits

Fresh hardware-keyboard/physical accessibility and older-runtime execution are not established by these simulator checks. Existing scoped availability contract remains unchanged; no iOS 16–17.3 acceptance is claimed. Earlier user-assisted VoiceOver evidence remains valid for its recorded scope, not fresh acceptance of this correction. N1 remains pending, the feature experimental, and Phase 15 open.

## Correction verdict

The confirmed Android large-title admission/hosting defect and leading live-avatar update defect are corrected, with clean failing-before/passing-after regressions. The complete corrected Android application matrix and additional scroll/disabled/reopening input checks pass. Both slots open the actual native popup with large titles expanded, collapsed and re-expanded. UIKit's unchanged production path passes the full 18-selection matrix on each approved iOS 26.4/27.0 simulator. Compact-title behavior remains intact.

This is a **scoped correction with the recorded acceptance limits**, not full menu/Phase 15 acceptance. Fresh in-flight UIKit input, hardware keyboard/physical accessibility and older-runtime execution are not claimed. The previously outstanding Android switching/submenu continuation now passes, including both title slots/states, native dismissal classification and stale-action authority. Existing fitting/tonal/background/contrast, R1/R2, styling, automatic overflow and search implementations are unchanged; focused search/measurement regressions pass, and unchanged native/application evidence is reused with the provenance above. N1 remains pending and unimplemented.

No staging, commits or pushes were performed. Protected and concurrent files remain outside the owned inventory. No production Dart, UIKit, dependency, descriptor or public API change was needed.
