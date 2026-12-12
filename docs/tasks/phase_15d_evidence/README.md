# Phase 15D bounded implementation evidence

2026-10-10, `phase/15-theme-adaptive-design`, base
`70b3ee967ba59c25fc1c251e6519349a3478a919`. Scope:
[task record](../phase_15d_body_extension_preimplementation.md),
[accepted ADR-0035 and root-handoff addendum](../../adr/0035-layout-local-descendant-configuration.md).
Root handoff and all eight deterministic families passed before the approved
Scaffold flag was implemented. iOS native acceptance and the complete Android
public-demo flow pass: **COMPLETE experimentally** for the approved top-extension
scope. The failed recovery transition below is historical; the final correction
and result follow it. Earlier 15A–15C evidence remains valid and was not rerun.

## Retained and affected checks

- [Original internal architecture](internal-architecture.log): **71 passed**.
  Its unchanged 45 queue/engine/framework checks are carried; affected layout
  and measured-adapter checks are superseded by the real-handoff run below.
- [Inherited regressions](affected-inherited-regressions.log): **27 passed**,
  unchanged inputs/owners since that run.
- [Real handoff](root-handoff-final.log): **102 passed** — layout 18, measured
  adapter 8, real bootstrap 76. A–H use actual runApp/updateEnvironment, not
  manually granted fixture permission.
- [Public extended-Scaffold lifecycle](public-bootstrap.log): **1 passed** through
  actual bootstrap/reassembly/restart after public implementation.
- [Scaffold regression/conformance](scaffold-dart.log): **72 passed** — 57
  existing affected Scaffold/floating/reveal checks and 15 extension checks.
  [Final extension suite](body-extension-final.log): **17 passed**, superseding
  those 15 after adding independent automatic/explicit ListView padding cases.
  [Affected layout/extension check](affected-final.log): **33 passed** (18 layout
  plus the then-current 15 extension cases), following overflow diagnostic
  preservation. These overlapping runs are not additive totals.
- [Pinned fixture from package cwd](oracle-package-cwd.log): **1 passed**, same
  fixture already covered from repository cwd. Four independent Flutter 3.47.2 /
  Dart 3.13.2 simple no-IME oracle cases were generated; existing 15C oracle
  fixtures were not regenerated.
- [Strict analysis](dart-analysis-final.log): 23 changed Dart files, no issues.
  [Architecture](architecture-final.log): 12 packages, zero violations.
  [Hygiene](hygiene-final.log): six suites, zero violations.
  [Documentation/boundary checks](documentation-final.log): four records, local
  links/anchors and authored whitespace pass; no staged or native/ABI/dependency changes.

## Eight-family results

| ADR family | Passed evidence |
|---|---|
| 1. Current initial/retained measurement | Real startup observes T=115 (59+56) before native apply/mount; current retained measurements after viewport/media changes. |
| 2. Dependency isolation | Retained identical body, padding/whole consumers update; size/DPR/appearance aspects remain isolated; equal media still drains pending scoped work. Adapter and unchanged inherited regressions. |
| 3. Reconciliation/identity/projection | Compatible State and model IDs retained; no create/delete for overlap/height changes; actual native child projection paints bars above body/action. Public toggle cases and adapter. |
| 4. Queue ordering/allowance | Depth/FIFO, deduplication, deeper work, nested compositions, shared ordinary/scoped allowance and recursive flush rejection. Retained queue/engine/framework checks. |
| 5. Escape/termination/records | Ancestor/sibling/pre-existing outside work rejected; limit retains FIFO record; normal retry without publication. |
| 6. Dependency/build failure | Throwing notification completes fan-out; failed direct update remains queued; retry sees current provider and failure never calls materialiser. |
| 7. Layout failure/retry | Failed clean changed-constraint node remains dirty; failed staged root retains latest request/snapshot; retry commits current geometry once. |
| 8. Final boundary/lifecycle | No pending build/layout before materialisation; one commit; real measured bootstrap coalescing, reassembly and reset; further public Scaffold lifecycle case. |

## Genuine native evidence

iPhone 17 Pro, iOS 26.0,
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`:
[external UI flow](ios-ui.log) **1 passed**,
[mounted native inspection](ios-mounted.log) **1 passed**, both zero failures.
The existing shared `example/counter/lib/scaffold_demo.dart` runs through managed
runtime/native hosts. Root default/overlap/SafeArea/height update, full keyboard,
real tap/drag, native offset, text/selection, sheet overlap/show/hide/restoration
and editor/scroll/action object retention pass.
[UI attachment manifest](ios/natively-15d-ios-ui-attachments-manifest.json) maps
11 retained screenshots; [native attachment manifest](ios/natively-15d-ios-mounted-attachments-manifest.json) maps actual frame/preference/identity JSON.
Result bundles retained outside repository:
`/tmp/natively-15d-ios-ui-final.xcresult` and
`/tmp/natively-15d-ios-mounted-final.xcresult`.

Historical Android attempts, superseded by the recovery below: target verified
before launch was `emulator-5556`, `Pixel_9_Pro`, API 36.
[Build](android-build.log) and [instrumentation build](android-test-build.log)
succeed. First attempt [timed out before Activity launch](android-launch-timeout.log);
[system logs](android-launch-diagnostic.log) show delayed system-server dispatch.
A second attempt [reported process crash](android-retry-process-diagnostic.log)
without a test-start event while system-server stack dump deadlines were failing.
The same emulator was rebooted/cold-booted without wiping data. The latest
[correctly selected run](android-public-demo.log) again reports process crash
before any test-start event or measured checkpoint.
[Cold-boot startup diagnostics](android-cold-launch-diagnostic.log) record startup
ANRs in Counter and the launcher; earlier cold-boot System UI startup ANR and
software-renderer startup are recorded in the boot logs. These are failed
acceptance attempts, not product acceptance or proof of a root cause.
A final [ordinary Activity launch](android-settled-launch.log) also timed out
(29,086 ms); [its diagnostics](android-settled-launch-diagnostic.log) include a
separate Android phone-process startup ANR. The [launch screenshot](android-launch-screen.png)
is the launcher after the failed instrumentation, not feature evidence.
`android-native-frames.log` contains diagnostic tags only, with no EXTEND_NATIVE
checkpoint. The cold-boot log is a finite snapshot; continuing emulator output
is retained at `/tmp/natively-15d-android-cold-boot-live.log`.
No Android feature pass is claimed until the selected public-demo flow completes. API 37 historical ANR remains separate/unresolved.

## Android recovery control and entered test

Historical recovery evidence; the final owner-approved input correction below
closes this transition failure. Its earlier approval boundary is superseded.

2026-10-10: [host resources](android-recovery-host.log),
[original independent control](android-recovery-existing-control.json),
[clean AVD configuration](android-recovery-clean-config.ini) and
[auto-renderer startup](android-recovery-clean-auto.log) record the bounded
recovery. The original Settings launch timed out (11,878 ms wait), followed by a
UI hierarchy timeout. Its data/snapshots were preserved. One separate clean
Pixel 9 Pro/API 36 AVD was created; no wipe, renderer loop or download.

- AVD `Natively_Phase15D_Pixel9Pro_API36`, `emulator-5558`; emulator 37.2.12.0,
  build 16428233; arm64/HVF, four cores, effective 4096 MiB RAM, 1280×2856,
  density 480.
- Installed image `system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`,
  revision 7; fingerprint
  `google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
  The ordinary API 36 image directory was incomplete and rejected by avdmanager.
- Requested `-gpu auto`; actual software GLES ANGLE/SwiftShader and lavapipe
  Vulkan. Host display-context warnings remain diagnostic: actual screenshots
  and OS interaction work. No conclusive original graphics/resource cause.
- Host 32 GiB RAM, 68 GiB free disk and 35% memory-pressure free percentage
  immediately before acceptance; guest RAM status normal. Exact
  [preflight resources and renderer](android-recovery-preflight-resources.json).
- [Boot/Settings/ADB control](android-recovery-clean-auto-control.json): boot
  complete, Settings wait 1,733 ms, no ANR. Real unrelated
  [Settings screenshot](android-recovery-clean-auto-settings.png),
  [Network & internet response](android-recovery-clean-settings-response.xml),
  [launcher](android-recovery-clean-home.xml) and
  [service/control results](android-recovery-clean-responsive-control.json).

The [application build](android-recovery-build.log),
[test APK build](android-recovery-test-build.log) and
[installation](android-recovery-install.json) succeed, targeting the actual shared
`lib/scaffold_demo.dart`. The unchanged
`CounterAcceptanceTest#scaffoldBodyExtensionPublicDemo` actually starts with
AndroidJUnitRunner. [First run](android-recovery-public-demo.log): **1 test,
1 failure**, 26.639 s. [Bounded repeat](android-recovery-repeat-public-demo.log):
**1 test, 1 failure**, 24.857 s. Both fail `Smaller sheet public content` at
CounterAcceptanceTest.kt:162. Shell exit zero is not a test pass.

[First native measurements](android-recovery-native.log) and
[structured result](android-recovery-result.json), followed by
[repeat measurements](android-recovery-repeat-native.log) and
[repeat result](android-recovery-repeat-result.json), record seven root
checkpoints in each failed test. Default/overlap/SafeArea, genuine appBar touch,
full IME **1008 pixels**, native edit `extended`/selection 8, bar-height update,
genuine drag, hide propagation and compatible editor/scroll/action identities
pass before the transition. The [full keyboard capture](android-recovery-root-keyboard.png)
is genuine platform evidence. These checkpoints are not seven separate tests.

The [root-restored capture](android-recovery-repeat-root-restored.png) and
[attempted sheet tap](android-recovery-repeat-after-open.png) show the remaining
input problem: the body is still scrolled, Open sheet is covered by the appBar,
and Bar taps increases to 2. The existing helper assumes accessibility scrolling,
but the [actual hierarchy](android-recovery-manual-root.xml) contains no node
advertising `scrollable=true`; source inspection finds no matching action owner.
This supports an occluded-target diagnosis rather than a failed navigation push.
The concurrent `android-recovery-repeat-after-open.xml` is empty because its
independent UI hierarchy capture failed while instrumentation owned accessibility;
it is diagnostic only. The screenshots and runtime measurements are retained.

[Post-failure controls](android-recovery-post-control.json),
[Settings response](android-recovery-after-flow-settings.log),
[last-ANR result](android-recovery-after-flow-anr.log) and
[post-repeat controls](android-recovery-post-repeat-control.json) show responsive
Android services and no ANR since boot. The
[failed-flow system log](android-recovery-failed-flow-system.log) contains no
identified new Dart/layout exception.

A [separate narrow manual diagnostic](android-recovery-manual-open.json) opens
the actual sheet by tapping the uncovered button from its measured hierarchy
bounds; [sheet hierarchy](android-recovery-manual-after-open.xml) and
[screenshot](android-recovery-manual-after-open.png) confirm presentation.
[Its system log](android-recovery-manual-system.log) is retained diagnostic output.
This is **not acceptance** of the sheet extension/full-keyboard/route-local
geometry/restoration portion, which the selected test never reaches.

Stop after the identical failures. No assertions or test implementation changed.
Owner approval is needed for a narrow real-input correction that scrolls to an
uncovered Open sheet hit point and keeps every existing acceptance assertion;
the current task expressly requires the existing test implementation. No
production/native-host change is justified to compensate for this test input.
[Recovery documentation checks](documentation-recovery.log) record affected
links, whitespace, manifest hashes and unchanged implementation/evidence inputs.

## Android input correction and final acceptance

Explicit owner approval on 2026-10-10 permits only the test's return-to-controls
touch correction. The existing local input path now uses current native viewport,
target and overlay bounds, at most six touch drags, an uncovered hit-point check
and a retained appBar count assertion. No original assertion was removed or
weakened; no other test or production code was changed during this correction.

- [Test APK build](android-input-correction-build.log): successful; corrected
  instrumentation APK installed. The existing actual `lib/scaffold_demo.dart`
  application APK is reused. [Current control and APK hashes](android-input-correction-control.json)
  record boot complete, the same recovered AVD/fingerprint, full-keyboard setting
  and runner identity; no emulator configuration changes.
- [Selected public-demo run](android-input-correction-public-demo.log): genuine
  method entry, **OK (1 test), zero failures, 15.38 s**. Exact command, elapsed
  capture time, eleven native checkpoints and screenshots are in the
  [result](android-input-correction-result.json).
- [Native geometry and touch input](android-input-correction-native.log): all
  seven root checkpoints retained; Open sheet initially behind the appBar at
  `[0,234][1280,348]`. One measured downward drag changes native scrollY 780→0;
  `[0,1014][1280,1128]` provides uncovered point `(640,1071)` inside viewport
  `[0,396][1280,2640]`. Sheet opens and parent Bar taps stays 1.
- Smaller route `[0,720][1280,2856]`: explicit-safe extended body
  `[0,888][1280,2640]`; full IME 1008 gives body bottom 1704 and bottom slot
  `[0,1704][1280,1848]`; hide/restoration restores body bottom 2640. Native
  editing (`sheet`, selection 5/5), full keyboard/hide, dismissal, retained parent
  editor/scroll/action objects and `extended`/8/8 restoration all pass.
- Genuine [root keyboard](android-input-correction-root-keyboard.png),
  [smaller sheet](android-input-correction-sheet-extended.png),
  [full sheet keyboard](android-input-correction-sheet-keyboard.png) and
  [sheet restoration](android-input-correction-sheet-restored.png) screenshots.
- [System log](android-input-correction-system.log) retains nonfatal Flex
  overflow diagnostics during native sheet dismissal's shrinking viewport;
  [last-ANR report](android-input-correction-lastanr.log) says none since boot.
  The selected flow passes without a production workaround. No broader
  responsiveness, physical-device or all-version claim is made.
- [Final API inventory](android-input-correction-api-audit.log) rechecks the
  pinned 28-entry constructor and relevant public members; only approved top
  extension changes admission. [Documentation/hygiene checks](documentation-input-correction.log)
  cover affected links/anchors, whitespace, scope and manifest hashes. Prior
  production/native inputs and deterministic/iOS evidence remain unchanged;
  those completed programmes were not rerun.

## Corrections during development

The new rebuild-limit assertion initially exposed a lost queue record
(`scheduledCount` zero instead of one); the approved correction checks the shared
allowance before removing the next live record. Other initial failures were test
fixture errors: native projection flattening expectations, callback setup timing,
and a test leaf already dirty but not queued. A bootstrap diagnostic initially
failed to compile because its layout-node override had the wrong return type.
Final logs above follow those corrections; failed attempts are not passing counts
or evidence for a production defect unless specifically identified here.

## Remaining boundary

The approved Phase 15D top-extension scope is complete experimentally, with
independent iOS and Android public-runtime acceptance and retained deterministic
evidence. The test-input approval is fulfilled; no further architectural/public
decision is required for this completed slice. Experimental supported surface
and API-fidelity completion are updated after the pass.
Native chrome, bottom extension, general overlays and Stage 3 remain deferred.
Root NATE v3/192 bytes, route NATE v2/176 bytes and mutation v5 remain unchanged.
No staging, commit, push, dependency upgrade, native-host or ABI modification.
[Changed-file manifest](changed_files.json) records reviewed authored scope and
retained evidence, excluding generated build metadata.
