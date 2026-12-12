# Phase 15E — bottom body extension evidence

Date: 2026-10-11. Branch: `phase/15-theme-adaptive-design`. Entry/unchanged HEAD:
`6a9b95298f70eb818032736b0f9ce3a8d5d3bd96`.

**COMPLETE for the owner-approved experimental bottom-extension scope.**
The unchanged Android public flow passes after independent API 36 control checks.
The accepted 211 distinct Dart tests, pinned Flutter oracle and complete iOS
public flow are preserved without rerunning. Earlier environmental failures
remain recorded below. Stage 2/Phase 15 and physical-device/all-version coverage
are not complete or claimed.
The [approved task record](../phase_15e_bottom_body_extension_preimplementation.md)
retains the exact scope, complete API inventory and independent fixtures.

## Existing owners and resulting contract

Existing abstractions inspected:

- `Scaffold`, `_ScaffoldSlotsElement`, `_ScaffoldBodyBoundaryElement` and the
  measured-slot node own bar-first composition and retained child configuration.
- `MultiChildLayoutElement.configureChild`, layout attachment and ADR-0035
  `runLayoutConfiguration` complete scoped dependency work before body layout.
- `MediaQuery` transforms/aspect dependencies, Stack/Positioned, SafeArea,
  Padding, Align and automatic ListView/GridView padding already own the required
  geometry and inherited-media operations.
- LayoutOwner, ProductionDirtyQueue, NativelyEngine/materialisation and both
  native registries preserve the existing transaction and compatible identities.

Reason a new abstraction is necessary:

- No new framework/layout/native owner is necessary. One private StatelessWidget
  separates the existing action subtree's media/pocket from body synthesis,
  complying with AGENTS widget-class composition. It creates no native wrapper.

Ownership analysis:

- Dart owns current local structural rectangles, measured overlap admission and
  body/action configuration.
- Natively owns existing reconciliation, scoped dependencies, native projection
  and one canonical mutation commit.
- Native platform owns intrinsic typography, retained real views, input, focus,
  scroll, keyboard, presentation and animation.

Platform requirement being satisfied: body underlap must coexist with real
native bar/action hit order and keyboard-obstructed content, without moving the
anchored bottom slot or recreating compatible objects.
Why existing ownership is insufficient: it is sufficient; only its measured
inputs and private body/action configuration needed extension.

The sole new public member is `bool extendBody = false`. With local H, measured
D and effective `K = resize ? M.viewInsets.bottom : 0`,
`E=max(0,H-max(K,D))` and
`J=extendBody && bottomNavigationBar != null && K<=D`. The bar stays [H-D,H];
J extends the fitting raw body to H, otherwise it ends at E. Top extension is
independent. Body media adds `max(residualPadding.bottom,J ? D : 0)` after the
accepted slot-padding, resize-inset and top-synthesis transforms. Action media
excludes that bottom synthesis; its pocket continues to end at unextended E.
No implicit bar SafeArea, extra layout pass, native wrapper or ABI change.
Finite shortage retains diagnosed overflow and a finite pocket, including the
20 offset when H=100/T=80/D=48. Current constraints, not MediaQuery.size, own H.

## Deterministic and Flutter evidence

**211 distinct affected Dart cases pass**, including **39 new** bottom-extension
cases and 172 existing affected cases. Do not add overlapping intermediate runs:

- [Affected run](checks/affected-tests.log): 210 cases, 209 passing and one new
  test-literal failure. Its virtual-node expectation and stage-time unbounded
  rejection assertion were corrected to the established contracts.
- [Final added cases](checks/final-added-tests.log): the repaired case plus one
  subsequently added pinned-fixture case pass, yielding 209+1+1=211.
- [Initial tests-first failure](checks/tests-first.log), intermediate
  [33-case run](checks/bottom-extension-tests.log),
  [literal correction](checks/null-slot-correction.log) and targeted
  [typed-fixture check](checks/typed-fixture-check.log) are retained, not counted
  again as distinct tests.

The affected run covers the new bottom-extension file, existing Scaffold,
top-extension, floating-action and measured-configuration tests, plus the
bootstrap fixture updated for the callback signature. Expected rectangles and
P/V/I are manually derived or from the external pinned oracle. New cases cover
hidden/small/equal/tall insets, resize false, both flags, bar absence/zero/explicit
SafeArea, optional media, independent overrides/ancestor consumption, shortage,
RTL, smaller local constraints, scroll padding, maintainBottomViewPadding,
retained const consumers, unrelated aspects, State/native keys and one commit.
Unchanged ADR-0035 engine/queue families were reused, not rerun.

Flutter API verified: complete Scaffold constructor/property inventory (28
entries), relevant State/static members and `_BodyBuilder`/`_BodyBoxConstraints`
contract. Existing classifications remain; only the ninth `extendBody` entry
received new owner approval and now completes experimental admission after both
native platforms passed.
Flutter baseline: **Flutter 3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`.

[Oracle generation](checks/flutter-oracle.log) passes: six missing hidden,
both-flag, absent/zero-bar and smaller-viewport captures in
[the new fixture](../../../tool/flutter_scaffold_oracle/fixtures/bottom_body_extension.json).
The test additionally compares five relevant small/equal/tall/resize-false/both
captures from the unchanged accepted
[16-case oracle](../phase_15_scaffold_keyboard_policy_evidence/pinned_flutter/bottom-keyboard-policy.json).
No unchanged oracle was regenerated.

Intentional deviations: generic application-widget bars and native typography;
fixed trailing 16-pixel action placement rather than full Material endFloat;
finite-shortage diagnostics; no implicit motion, Hero, styling or native chrome;
existing interior bar/action focus/scroll occlusion limitations. No new promise
of arbitrary floating/undocked keyboard avoidance.

## iOS public-runtime evidence

Target: iPhone 17 Pro / iOS 26.0,
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`.
Public Dart entry: `example/counter/lib/scaffold_demo.dart`, built through the
Natively CLI/runtime adapter. Managed runtime generation 0.1.0,
Flutter Zero engine `b2ff00e7c9`, runtime Dart 3.14 beta; the pinned upstream
3.47.2 SDK is used only for the conformance oracle.

Paired methods: `RunnerTests.testScaffoldBodyExtensionMountedInspection()` and
`ControlTests.testNativelyScaffoldBodyExtension`. UIKit independently records
actual root/route-local frames, text height, keyboard intersection, focus,
selection, native scroll state and retained objects; external XCUITest performs
real measured taps, drags, editing and sheet presentation/dismissal.

[Initial public build](ios/public-build.log),
[mounted test build](ios/mounted-build.log), [UI test build](ios/ui-build.log)
and [final public](ios/public-build-final.log)/
[mounted builds](ios/mounted-build-final.log) pass.
A [concurrent CLI build failure](ios/public-build-concurrent-failure.log) is
preserved; sequential platform builds avoided the shared asset-copy race.
No tooling production change was made.

The first [mounted](ios/public-mounted.log)/[UI](ios/public-ui.log) pair reached
the full flow but failed added bar-identity checks. The demo had inserted/removed
its explicit SafeArea wrapper. It now keeps that private component's wrapper
stable and toggles edge flags, preserving geometry and native Text identity.
No identity assertion was removed.

The next [mounted flow](ios/public-mounted-final.log) passes: one test, zero
failures, 148.104 seconds. Its [UI pair](ios/public-ui-final.log) fails one input
assertion: six return drags did not uncover Focus visible after final-editor
editing. All 17 geometry checkpoints ran with retained identities true, but
that failed pair is **not** full native acceptance. Exported
[attachments](ios/ui-final-attachments/manifest.json) preserve the recording and
screenshots; inspection showed later drags starting on the control rows.

The local UI helper now starts in the current uncovered viewport's middle and
limits travel using measured target bounds, retaining six attempts, actual input
and every assertion. [Build diagnostics](ios/ui-build-input-correction.log)
retain an immediately repaired diagnostic-print interpolation error;
[corrected UI build](ios/ui-build-input-correction-final.log) passes.
The subsequent [mounted flow](ios/public-mounted-input-corrected.log) failed
five assertions after its 360-second completion deadline; its
[UI pair](ios/public-ui-input-corrected.log) timed out at the first root geometry
checkpoint, then crashed in the test helper while indexing an empty bottom
rectangle. The owner's [crash report](ios/test-runner-crash-report.txt) identifies
ControlTests-Runner/ControlTests.swift, not Counter production code. The
[recorded native observations](ios/interrupted-native-observations.json) and
[presentation screenshot](ios/interrupted-presented-sheet.png) show a sheet
already active while the UI helper was reading root media/geometry. Its title
lookup selected the sheet's controls, leaving the root bottom rectangle empty.
This interrupted run is not acceptance. After preserving the crash report and
logs, only its stalled diagnostic collection was interrupted; no simulator data
was removed or reset.

The same UI method now fails at the first unmet requirement, checks all rectangle
lengths before indexing and requires a fresh root with no sheet already presented.
Every original geometry, input and identity assertion remains. The
[guarded UI build](ios/ui-build-crash-guard.log) passes. The next
[mounted](ios/public-mounted-root-guarded.log)/
[UI](ios/public-ui-root-guarded.log) pair **passes completely**: one mounted test,
zero failures, **117.413 seconds**; one external-input test, zero failures,
**115.398 seconds**. These are two cooperating evidence layers of one public
flow, not two independent acceptance scenarios. The external input started
immediately after the mounted inspection announced readiness. Both commands exit
zero; exact invocations and elapsed wall time are in
[the run record](ios/root-guarded-run.json).

All **17 named checkpoints** passed. Real bar/action taps, final-editor reveal
and editing, native scrolling, full software keyboard, hide, smaller sheet and
dismissal/restoration completed. The measured return to Focus visible required
three native drags; no callback or navigation shortcut was used. All original
assertions remain. The [42 native observations](ios/native-observations.json)
record retained editor, scroll, top/bottom bar, action and parent objects
throughout, with root text `extended`/selection 8 and sheet text `sheet`/selection
5. Settled local geometry below is in logical points; transient presentation or
keyboard notification samples are retained without treating them as settled
checkpoint geometry.

| Checkpoint / local H | Measured body viewport [y, height] | Bottom Text [y, height] / outer D | Action bottom | Actual keyboard overlap |
|---|---|---|---|---|
| Root default / 874 | [118, 736], end 854 | [854, 20] / 20 | 838 | 0 |
| Root raw bottom extension / 874 | [118, 756], end 874 | [854, 20] / 20 | 838 | 0 |
| Root raw both extensions / 874 | [0, 874], end 874 | [854, 20] / 20 | 838 | 0 |
| Root both flags, explicit body SafeArea / 874 | [118, 736], end 854 | [854, 20] / 20 | 838 | 0 |
| Root full keyboard / 874 | [118, 411], end 529 | [854, 20] / 20 | 513 | 345 |
| Root resize=false, explicit bar/body SafeArea / 874 | [118, 702], end 820 | [820, 20] / 54 | 804 | 345 |
| Root taller top, full keyboard / 874 | [142, 387], end 529 | [854, 20] / 20 | 513 | 345 |
| Smaller sheet raw bottom extension / 469.667 | [56, 413.667], end 469.667 | [449.667, 20] / 20 | 433.667 | 0 |
| Sheet both flags, explicit body SafeArea / 469.667 | [56, 393.667], end 449.667 | [449.667, 20] / 20 | 433.667 | 0 |
| Sheet full keyboard / 812 | [56, 411], end 467 | [792, 20] / 20 | 451 | 345 |
| Sheet hide, raw both extensions / 469.667 | [0, 469.667], end 469.667 | [449.667, 20] / 20 | 433.667 | 0 |

The native Text height independently measures 20. The explicit SafeArea bar's
outer D=54 during resize=false adds the retained native safe-bottom 34 once.
The sheet legitimately expands to local H=812 with UIKit's keyboard presentation,
then returns to its measured smaller height; root H is never substituted for it.
The action always uses unextended E, independently of body synthesis.

The [final attachment manifest](ios/ui-root-guarded-attachments/manifest.json)
contains the 17 checkpoint screenshots. Independently viewed
[root full keyboard](ios/ui-root-guarded-attachments/38960F65-C83D-47FE-9ACE-B28872C26333.png)
and [sheet full keyboard](ios/ui-root-guarded-attachments/E2FC7091-28D0-4665-B3AD-7AEE20174D83.png)
show the complete docked software keyboard, focused edited text and actual
presentation bounds. The earlier interrupted test-runner crash is resolved;
its failure evidence remains preserved rather than counted as a pass.

## Earlier Android environmental blocker

Target before recovery: `emulator-5560`,
`Natively_KeyboardPolicy_Pixel9Pro_API36_Control`, API 36;
`system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`, revision 7;
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
Emulator 37.2.12/build 16428233, arm64/HVF, four cores, 4096 MiB, `-gpu auto`;
accepted prior actual backend ANGLE/Vulkan SwiftShader. No renderer/image/SDK
change was attempted. [Process configuration](android/health-emulator-process.txt)
and fresh [resource/boot/control checks](android/health-recheck.json) record
59 GiB disk available, 32 GiB host memory, memory_pressure 53% free and boot=1.
A successful Settings launch request did **not** prove responsiveness.

Earliest independent failure: unrelated Settings UI inspection timed out;
[screencap also timed out](android/health-control-final.json).
[System diagnostics](android/health-system-diagnostics.txt) independently report
**ANR in com.android.settings at 10:04:56.458**, input dispatch timed out waiting
5142 ms for FocusEvent(hasFocus=true). This precedes Counter instrumentation.
One [non-destructive reboot attempt](android/health-reboot.json) timed out;
[post-attempt checks](android/health-after-reboot.json) then failed and the device
became offline. All 18 bounded settlement checks in
[the wait record](android/health-reboot-settlement.json) report device offline.
No additional recovery loop, wipe, deletion, snapshot/AVD or data change.
The zero-byte health-settings-after-reboot.png is retained as a failed command
artifact, excluded from image/acceptance evidence. It proves no UI state.

[Public build](android/public-build-final.log) and
[instrumentation APK build](android/test-build.log) pass. **That earlier attempt
did not install Counter or enter instrumentation; it is not acceptance.** The existing overall
`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo` retains old assertions
and adds bottom-extension/raw-hide/bar-identity checks, measured uncovered
control taps and real overlay input. It is the unchanged flow used in the passing
completion attempt below.
Historical API 37 ANR and shrinking-sheet diagnostics remain separate.

## Android recovery and complete public-runtime acceptance

The [host/environment inventory](android/completion-attempt/host-environment.log)
records 32 GiB RAM, 59 GiB free storage and initial memory_pressure 63% free;
no running emulator or unrelated active heavy build at entry. Emulator
37.2.12/build 16428233 is arm64 with working HVF. Official
[troubleshooting](https://developer.android.com/studio/run/emulator-troubleshooting)
and [graphics/acceleration guidance](https://developer.android.com/studio/run/emulator-acceleration)
support checking controls/resources first and starting with automatic graphics.
No graphics root cause is inferred from an ANR alone.

One existing `Natively_KeyboardPolicy_Pixel9Pro_API36_Control` booted but its
[system log](android/completion-attempt/existing-system-logcat.log) reported
**System UI startup ANR at 10:52:51.869**, ErrorId
`329cd222-4285-46e5-b12c-b13149779b8d`, before Counter. A Settings launch request
succeeded but the control UI remained covered by the ANR dialog. This was not
a healthy environment. Its process was stopped normally with `emu kill`;
the AVD, data and snapshots were preserved. No wipe or repeated boot loop.

Exactly one clean control was created: **Pixel 9 Pro**,
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, serial **emulator-5562**.
The first creation command found regular-image metadata without installed image
files and created no AVD; the same name was then created using the actually
installed compatible image. [Creation/configuration](android/completion-attempt/clean-avd-config.txt)
and [image properties](android/completion-attempt/clean-system-image.properties)
record API **36**, extension 17, revision **7**, Google Play **16 KiB arm64-v8a**,
`system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`.
Fingerprint:
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
[Launch](android/completion-attempt/launch-clean.json): four cores, 4096 MiB,
`-gpu auto -no-snapshot-load -no-snapshot-save`, HVF. The actual
[renderer](android/completion-attempt/emulator-clean-auto.log) is ANGLE/Vulkan
SwiftShader; neither renderer alternatives nor SDK/dependency changes were needed.

[Bounded boot checks](android/completion-attempt/clean-boot-settlement.json)
confirm boot=1. [Real control interactions](android/completion-attempt/clean-genuine-control-run.json)
confirm a measured native tap opens Settings' Network & internet page, HOME
returns to the launcher and a viewport-derived swipe opens its app list.
UI trees record the actual responding pages. [Pretest health](android/completion-attempt/pretest-anr.log)
has no ANR since boot; host memory_pressure was 51% free during control setup.
Counter was installed only after these checks. Full docked software IME was
enabled on the clean AVD; no production keyboard behaviour was changed.

The current public `lib/scaffold_demo.dart` APK and instrumentation APK
[build successfully](android/completion-attempt/current-build-run.json), then
[install successfully](android/completion-attempt/install-services-run.json).
[APK hashes](android/completion-attempt/apk-hashes.json) identify both artifacts.
`instrumentation-collect.log` is service/discovery-only evidence, **not** the
acceptance pass. The subsequent unchanged test actually enters and completes
`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo` via
`androidx.test.runner.AndroidJUnitRunner`:
**1 test, 0 failures, 28.289 seconds; command exit 0**.
See [instrumentation result](android/completion-attempt/public-acceptance.log),
[exact command/times](android/completion-attempt/public-acceptance-run.json)
(09:57:28.254992–09:57:57.289559 UTC) and
[TestRunner/native observations](android/completion-attempt/native-observations.json).
Assertions and all source files are byte-identical to task entry.

All **17** named geometry checkpoints pass, plus genuine bar/action touch,
bounded uncovered-control scrolling, final-editor focus/reveal/edit, native drag,
software-keyboard hide, actual smaller sheet, dismissal and retained parent
restoration. Open sheet does not increase the appBar tap count. Native registry
identity assertions retain editor, scroll, scroll parent, action and bars through
their compatible transitions; parent text `extended`/selection 8 returns after
sheet text `sheet`/selection 5. Logging `retained=true` supplements those actual
assertions rather than replacing them.

Independent native bounds below are physical root-space pixels (density 3).
Root viewport [0,0][1280,2856]. Sheet raw [0,720][1280,3576] is clipped to
**[0,720][1280,2856]**, local H=2136 rather than root H=2856.

| Checkpoint | Body viewport y-range | Bottom Text y-range / outer D | Action bottom | Local IME obstruction |
|---|---|---|---|---|
| Root default, extendBody=false | [324,2799] | [2799,2856] / 57 | 2751 | 0 |
| Root raw bottom extension | [324,2856] | [2799,2856] / 57 | 2751 | 0 |
| Root raw both extensions | [0,2856] | [2799,2856] / 57 | 2751 | 0 |
| Root both flags, explicit body SafeArea | [324,2799] | [2799,2856] / 57 | 2751 | 0 |
| Root full keyboard | [324,1848] | [2799,2856] / 57 | 1800 | 1008 |
| Root resize=false, explicit bar/body SafeArea | [324,2727] | [2727,2784] / 129 | 2679 | 1008 |
| Root taller top, full keyboard | [396,1848] | [2799,2856] / 57 | 1800 | 1008 |
| Sheet raw bottom extension | [888,2856] | [2799,2856] / 57 | 2751 | 0 |
| Sheet both flags, explicit body SafeArea | [888,2799] | [2799,2856] / 57 | 2751 | 0 |
| Sheet full keyboard | [888,1848] | [2799,2856] / 57 | 1800 | 1008 |
| Sheet hide, raw both extensions | [720,2856] | [2799,2856] / 57 | 2751 | 0 |

An independently measured native Text confirms D=57 for the bare bar. Explicit
bar SafeArea with resize=false adds persistent bottom 72 once, producing D=129.
When resizing, K=1008>D suppresses bottom extension; the bar remains at local H
under the keyboard and action ends at unextended content bottom minus 48.
Both raw extensions restore after hide; explicit body SafeArea avoids measured
top/bottom occupied regions once. Small/equal insets and automatic scroll-padding
permutations remain proved by the accepted deterministic fixtures, not a device
cross-product.

The [six captured screenshots](android/completion-attempt/screenshots/manifest.json)
include independently viewed [root full keyboard](android/completion-attempt/screenshots/bottom-extension-root-keyboard.png)
and [sheet full keyboard](android/completion-attempt/screenshots/bottom-extension-sheet-keyboard.png).
Both show the full docked software keyboard, edited focused field, actual
bar/action geometry and presentation. Screenshots corroborate measured assertions.

Post-run screenshot transfer initially stalled. One
[target-only ADB reconnect](android/completion-attempt/posttest-reconnect.json)
restored transfer; all six files were retrieved without rerunning the test.
The [later system log](android/completion-attempt/posttest-reconnected-logcat.log)
records an unrelated **Google Photos startup ANR at 11:01:55.735**, after the
10:57:28–10:57:57 acceptance interval; no ANR appears during that complete flow.
The later dumpsys summary says no ANR, so the explicit log remains the evidence.
This establishes responsiveness for the required control/test interval, not
permanent system-wide stability. Root cause remains unassigned. Final host state:
57 GiB disk available and memory_pressure 58% free. Original AVDs/data remain intact.
The two shrinking-sheet Flex diagnostics at dismissal (17.7 and 66 logical
pixels) remain separate known nonfatal evidence; no settled checkpoint or
identity assertion fails. No API 37 or dismissal-overflow investigation occurred.

## Hygiene, preservation and stopping boundary

Earlier implementation checks (preserved):
[Analysis](checks/analyze-final.log): no issues.
[Formatter](checks/format-check.log): eight Dart files, zero changes.
[Architecture](checks/architecture.log): 12 packages, zero violations.
[Hygiene](checks/hygiene.log): six suites, zero violations. Human scanning and
widget-class composition reviewed. No native hosts, ABI, engine/queue/runtime,
dependencies, SDK floors, navigation or animation owners changed.

Earlier [documentation/link/whitespace and preservation checks](checks/final-documentation-preservation.json)
pass: 14 authored files reviewed, 19 protected files byte-preserved, all 147
accepted keyboard-policy HEAD hashes verified, 95 local links/four heading links
resolved and all 28 pinned constructor/property entries classified. The
[changed-file manifest](changed_files.json) records each authored/evidence file's
bytes and SHA-256. Raw intermediate failures are retained; generated app/build
metadata stays outside the manifest.
Accepted keyboard-policy evidence and pending ADR-0036 investigation stay intact.
Root NATE v3 remains 192 bytes, route NATE v2 176 bytes, mutation ABI v5 unchanged.

Final [Android-completion checks](checks/android-completion-checks.json):
[formatting](checks/android-completion-format.log), eight files/zero changes;
[analysis](checks/android-completion-analysis.log), no issues;
[architecture](checks/android-completion-architecture.log), 12 packages/zero violations;
[hygiene](checks/android-completion-hygiene.log), six suites/zero violations.
The final [documentation/link/whitespace and preservation checks](checks/android-completion-documentation-preservation.json)
review 17 authored files and supersede only the earlier blocked completion
status. Every earlier raw test/oracle/iOS file and protected motion-investigation
file remains byte-preserved.
[SHA256SUMS](SHA256SUMS) verifies the final authored/evidence files and manifest;
the manifest and checksum ledger exclude their own recursive hashes as recorded.

Experimental [API fidelity](../../API_FIDELITY.md#phase-15e-approved-bottom-body-extension-complete--2026-10-11)
and [supported surface](../../SUPPORTED_SURFACE.md#phase-15e-approved-bottom-body-extension)
are complete only for this approved slice. Stage 2/Phase 15 remain open.
No new public or architectural approval is needed for the existing-owner mapping.
ADR-0036 remains Proposed/BLOCKED. No new production/test/native-host change,
staging, commit, push, Stage 3, native chrome, overlays or animation implementation
occurred during this Android completion task. Stop here.
