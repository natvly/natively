# Approved Android clipped-sheet correction — 2026-10-09/10

**Approved first Scaffold slice: COMPLETE, experimental.** This evidence closes
only the two Android failures recorded in [Section 13](../../../phase_15b_scaffold_preimplementation.md#13-bounded-android-responsiveness-and-final-sheet-continuation).
The [current contract/result](../../../phase_15b_scaffold_preimplementation.md#14-approved-android-clipped-viewport-correction)
and [owner-approved ADR clarification](../../../../adr/0023-native-navigation-and-routing.md#android-clipped-content-viewport-clarification--owner-approved-2026-10-09)
record scope and ownership. All Stage 2 and Phase 15 are not complete.

## Actual target and keyboard evidence

Shared public Dart entrypoint: `example/counter/lib/scaffold_demo.dart`, rebuilt
through Natively CLI. Target: Pixel 9 Pro/API 36, `emulator-5556`, 1280×2856,
DPR 3; fingerprint
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
The keyboard setting remained `show_ime_with_hard_keyboard=0`.

The owner's recording shows a compact Gboard toolbar, its “Show on-screen
keyboard” menu, and finally the full docked keyboard. The final test captures
the actual full keyboard: [root](public-root-keyboard.png),
[sheet](public-sheet-keyboard.png). Independently sampled IME height is **1008
physical pixels / 336 logical**, with top at **1848**. A compact toolbar alone
would not establish the full-keyboard contract. No native-only mounted fixture
replaced the public application.

[Public build/install](public-demo-build.log),
[first test APK build](instrument-build-first.log),
[final test APK build](instrument-build-final.log),
and [restored public-demo launch](public-demo-restored.log) are retained. After
acceptance the demo was relaunched and the CLI detached, leaving the application
available on the same emulator.

## Confirmed correction and independent geometry

Raw route sampling admitted the off-window sheet tail into the existing Dart
presentation constraints. NativelyRouteFragment now measures actual ancestor
clipping intersected with the containing window, preserves its raw-local origin,
and publishes effective size through the unchanged route NATE v2 packet.
NativelyViewGroup applies that origin through its existing canonical frame path.
NativelyAndroidHost intersects existing system/IME regions with the effective
viewport once and samples dialog-window insets from the dialog's own window.

Settled routes published changed metrics but returned before the existing
pending-work hook. The changed-metrics hook now executes before that return;
unchanged settled metrics remain deduplicated. The isolated failing unit test
proves this missing connection independently of the dialog-source regression.

| Physical y interval | Previous failure | Final native pass |
|---|---|---|
| Raw Material route | 720..3576 | 720..3576; collapsed state 4 |
| Effective content root | Raw height 2856 | 720..2856; height 2136 |
| appBar | 720..888 | 720..888 |
| Body with keyboard | 888..2424 | 888..1704 |
| Bottom bar with keyboard | 2424..2568 | 1704..1848 |
| Body after hide | Stale 888..2424 | 888..2640 |
| Bottom bar after hide | Stale 2424..2568 | 2640..2784; safe region 72 |

Expected frames come from independently measured native visible rectangles and
window/IME regions. The harness also asserts actual content-root placement.
[Geometry log](public-final-geometry.log), [full native log](public-final-native.log).

## Exact execution results

Nine affected unit invocations were performed. Earlier failures remain evidence
of defects or fixture corrections; their assertions are not acceptance passes.

| Invocation/log | Tests | Passed | Failed | Build elapsed | Purpose |
|---|---:|---:|---:|---:|---|
| [Before](unit-before.log) | 2 | 0 | 2 | 10s | Raw viewport and wrong containing-window source |
| [Source fixture](unit-fixture-source.log) | 2 | 1 | 1 | 15s | Dialog source corrected; route still detached |
| [Unattached fixture](unit-unattached-fixture.log) | 2 | 1 | 1 | 8s | Detached global-coordinate fixture |
| [Fixture check](unit-fixture-check.log) | 1 | 0 | 1 | 4s | Confirm source values versus attachment |
| [Attached fixture](unit-attached-fixture.log) | 1 | 0 | 1 | 6s | Default display clipped assumed bounds |
| [Ancestor fixture](unit-attached-ancestor-fixture.log) | 1 | 0 | 1 | 6s | Explicit containing geometry still needed |
| [Flush before](unit-flush-before.log) | 1 | 0 | 1 | 5s | Correct clipping/insets; missing settled hook |
| [Existing fixture gap](unit-after-fixture-gap.log) | 7 | 6 | 1 | 7s | Unmeasured legacy parent failed visibility eligibility |
| [Final selection](unit-final.log) | 7 | 7 | 0 | 6s | Complete affected regression selection |

Aggregate diagnostic executions: **24 tests, 15 passed, 9 failed**. Final
acceptance selection alone: **7 passed, 0 failed, 0 skipped**;
[route XML](unit-final-route.xml) has five tests and
[host XML](unit-final-host.xml) has two. The final selection covers unclipped,
translated/clipped and fully clipped routes, local origin changes (including
unchanged size), keyboard show/hide, deduplication, settled pending work,
eligibility/generation, retained registry identity and root-window isolation.
Fixtures use an attached, explicitly sized native ancestor and independently
reasoned rectangles. No production helper supplies expected geometry.

Only the existing public method
`CounterAcceptanceTest#scaffoldPublicDemoMountedInspection` was selected:

| Current native invocation | Result | Elapsed |
|---|---|---:|
| [Enter/Done focus assertion](public-done-focus-failure.log) | 1 test, 1 failure | 32.907s |
| [Final native Back hide](public-final.log) | **1 test, 0 failures, overall PASS** | 33.597s |

The first execution passed corrected sheet geometry but failed a new focus-after-
hide assertion: Enter submits and legitimately unfocuses the existing default
editor. The second uses native Back to hide without submission and retains the
stronger focus assertion. No assertions were removed, skipped or weakened; the
existing individual 15-second semantic deadline was not increased.
[First native log](public-done-focus-failure-native.log) and
[first full-keyboard capture](public-done-sheet-keyboard.png) are preserved.

Final native evidence retains exact sheet editor/scroll/appBar/bottom objects,
`sheet` text and selection 5/5, and focus through keyboard hide. The focused
editor is fully visible at 1500..1644. Sheet extra range remains zero; the root
portion verifies native manual away/return offsets 504→0→504 and extra range
308→0 on hide. Sheet dismissal restores exact parent objects, `manual` and
`retained` text, selection 8/8 and count 1/dark; genuine Increment yields 2/dark.

## Preserved boundaries and stop

Existing abstractions inspected: NativelySheetFragment/Material behavior,
NativelyRouteFragment measurement/eligibility/pre-draw lifecycle,
NativelyAndroidHost environment/window source, NativelyViewGroup frame layout,
runtime pending work, NavigationPresentationRoot, Scaffold and native editors/
scroll views. Reason a new abstraction is necessary: **none**.

Dart owns structural layout and canonical frames; Natively owns viewport/media
mapping, publication and compatible identity. Android/Material owns sheet state,
position, gestures, animation, dismissal, IME, native editing and scrolling.
Existing ownership was sufficient; the geometry mapping and settled hook
placement were incomplete. Only three production owners changed.

Accepted Stage 1, iOS, Dart, manual scrolling, rotation, generation and unchanged
architecture evidence are reused. This task does not repeat those programmes.
The historical API 37 ANR remains unresolved; the empty
[current ANR event capture](current-anr-events.log) is limited to this API 36
interval and establishes no permanent fix. No physical-device/cross-SDK or
exhaustive interactive sheet-drag acceptance is claimed.

Root NATE v3/192 bytes, route NATE v2/176 bytes, mutation v5, public production
APIs, dependencies and SDK constraints remain unchanged against the starting
snapshot. The complete pinned Flutter 3.47.2/Dart 3.13.2 Scaffold inventory was
rechecked; six approved constructor entries remain experimental. Generic slots,
stateless composition, native/token defaults and above-keyboard bottom placement
retain their recorded intentional deviations.

[Changed-file manifest](changed_files.json) compares against the task's initial
SHA256 snapshot, distinguishes generated build fingerprints, and verifies older
manifests were preserved. No staging, commit, push, reset, discard or deletion.
Stop after this bounded first slice; native chrome, overlays, body extension and
Stage 3 remain outside approval.
