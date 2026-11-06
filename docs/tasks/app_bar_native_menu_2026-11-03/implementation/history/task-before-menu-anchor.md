# Historical superseded record

Not the current API. Ordinary-button nativeMenu was rejected and removed. See current ADR-0047 and MenuAnchor examples.

# AppBar application-defined native menus — implementation and acceptance ledger

Status: **owner-approved implementation; experimental, acceptance incomplete**.
See the [implementation report](../README.md) for current results,
reproduction, costs, inspected visuals and remaining gaps.
Date: 2026-11-03. Branch `phase/15-theme-adaptive-design`, inspected HEAD
`180ecfdb1b93c4b8e4f9482cf88cb81a053ea240`. Phase 15 remains open.

This is the task-scoped specification and bounded implementation inventory, not a
new broad composition assessment. The requested slice opens application-defined
native menus from existing AppBar buttons, including composed avatars. Automatic
overflow remains the existing native system; menu triggers must also expose their
essential child actions when that system overflows them.

## Reviewable decision

- [Proposed ADR-0047](../../../../adr/0047-appbar-application-native-menus.md): exact public
  configuration, runtime/native mapping, ownership, membership guards, snapshot
  behavior, additive property/event/capability contract and explicit exclusions.
- [Complete pinned Flutter API audit](../../api-audit.md): all parameters/properties of
  touched button/AppBar APIs and relevant Flutter menu alternatives; admitted,
  deferred and not-admitted classifications remain distinct.
- [Concrete icon and avatar Dart examples](../../proposed-api.md): checked values owned
  by application State, disabled commands and existing passive avatar content.

Owner approval is recorded in [ADR-0047](adr-before-menu-anchor.md#owner-approved-compose-amendment--2026-11-03).
It includes the official Compose Material3 1.5.0-beta02 implementation for visible
Android triggers, compile SDK 37 and the bounded build/registration changes.
AppCompat automatic overflow and the UIKit mapping remain. Earlier proposal-only
check records are historical evidence, not the current implementation status.

## Existing evidence used, with scope

| Source | What it establishes / what it does not |
| --- | --- |
| Accepted ADR-0037 and ADR-0038; current configured-button/resource implementation | Native button projection, style/resource validation and fitting owners. Does not establish application menu behavior. |
| Accepted ADR-0041/0042/0044; current AppBar/search owners | Native navigation/placement/search boundaries; no new navigation coordination is needed. |
| Accepted ADR-0045 and [avatar report](../../../app_bar_avatar_2026-11-03/README.md) | Retained composed native controls, one-primary-action overflow semantics and current-action guards. Existing UIKit More snapshot evidence is reusable; application-menu snapshot/input tests are new. |
| [Avatar independent native references](../../../app_bar_avatar_2026-11-03/reference/README.md) | Recipes for UIKit/MDC reference apps without Natively imports. Reuse recipes and approved-device identities, not unrelated appearance screenshots as menu acceptance. |
| [Android overflow follow-up](../../../stage_3_appbar_evidence/android_leading_2026-11-02/overflow-followup.md) | Existing Expressive-themed popup owner and brightness rebasing. No replacement zero-style context wrapper or copied Material styles. |
| Accepted ADR-0046/current progress and measurement contracts | Preserve all existing record versions and regressions; menus do not change trigger fitting or add a menu measurement model. |
| [Pinned composition oracle metadata](../../../app_bar_composition_2026-11-03/oracle/metadata.json) | Flutter 3.47.2/Dart 3.13.2 identity. Existing layout/oracle evidence does not prove native menus or unchanged semantics after implementation. |
| Flutter Zero RESULTS `GATE: PASSED WITH ACCEPTED LIMITATIONS` | Production gate available; does not approve this new architecture contract. |

Official design references explicitly read: [Apple menus HIG](https://developer.apple.com/design/human-interface-guidelines/menus),
[Material overview](https://m3.material.io/components/menus/overview),
[guidelines](https://m3.material.io/components/menus/guidelines), and
[accessibility](https://m3.material.io/components/menus/accessibility).
The ADR records their concrete mappings and availability limits alongside public
UIKit and [pinned MDC 1.14.0 documentation](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Menu.md).
In particular, Material marks the newer Expressive Android Views menu variant
unavailable. The approved mapping uses official Compose Expressive menus for visible
Android buttons, keeping AppCompat automatic overflow. See the completed
[bounded Compose assessment](../../../app_bar_native_menu_compose_assessment_2026-11-03/README.md)
and approved amendment for exact availability and dependency findings.

Investigation stopped at the implementation-relevant ownership boundary. No broad
inventory or disposable native probe was repeated. Native APIs plus accepted
snapshot evidence answer the design question; actual application integration and
accessibility behavior still require the execution gates below.

## Implementation inventory after approval

Owning modules: `natively_widgets` owns public configuration, validation and
projection; `natively_native_model`/`natively_ffi` carry data/events; `natively` and
the existing configured measurement context propagate capabilities. Android and
iOS hosts own native menu objects and presentation. Layout does not own menus.

| Existing file/owner | Bounded change |
| --- | --- |
| `packages/natively_widgets/lib/src/text_button.dart`, `icon_button.dart`, `button.dart`; package export | Add nullable nativeMenu to existing constructors/inputs; immutable configuration in a library part `native_menu.dart`; validate AppBar scope, primary action and resources. Keep one configured-control Element and passive subtree. Export only proposed types. |
| Existing `_ConfiguredButtonElement` | Maintain continuous row membership tokens and latest callback lookup; derive effective enabled state; serialize resolved menu descriptor; clear membership on removal/dispose. No independent presentation owner. |
| `packages/natively_widgets/lib/src/native_control.dart` | Add nativeMenuSelect to the current route user-action gate and current-owner dispatch. This file has concurrent changes: inspect its current diff before applying a narrow edit. |
| `packages/natively_native_model/lib/src/event.dart` and generic codecs | Reuse existing event envelope/raw payload and STRING properties. Only update validation/tests where necessary; no new event transport, node type or opcode. |
| `packages/natively_layout/lib/src/intrinsic_measurement.dart` | Add negotiated capability to existing configured-control context equality/propagation only. No layout/measurement algorithm, wire-record or cache ownership change. |
| `packages/natively_ffi/lib/src/transport/bindings.dart`, `ffi_measurement_transport.dart`; `lib/src/wire/measurement_decoder.dart`; `packages/natively/lib/src/ffi_measurement_service.dart` | Optional menu ABI-version lookup and existing host-context propagation; missing/unknown capability rejects requested menus before publication. Existing apps remain compatible. |
| Existing shared mutation/event encoder/decoder and `ffi_event_bridge.dart` | Same descriptor/payload through production FFI and shared Dev codecs. No second interpretation; do not claim an absent Live Dev consumer was run. |
| `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt` | Parse/validate descriptor in batch preparation, native MenuItem/SubMenu row projection, official Compose menu on existing native click, current-action guards and existing teardown. Reuse retained button/actionView and resources. |
| `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt` | Expose/reuse current popup themed context and public dismissal owner as needed. Preserve accepted brightness rebasing and search/leading/overflow behavior. |
| `native/android/src/main/kotlin/com/natively/android/NativelyMeasurementHost.kt` and existing glyph factory | Reuse image resource construction; no menu-row measurement in Natively. Only export capability if this is the established export owner. |
| `native/android/src/main/cpp/natively_android_jni.cpp`, `native/android/include/natively_android.h` | Add optional capability export using existing JNI/host validation owners. ABI-v8 layout unchanged. |
| `native/ios/Sources/NativelyIos/NativelyIosHost.swift` | Strict descriptor/event validation; UIBarButtonItem.menu or existing UIButton.menu/showsMenuAsPrimaryAction; reuse group menuRepresentation for More; immutable native actions with current owner/token guards; release/dismiss through existing teardown. |
| `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`, `native/ios/include/natively_ios.h` | Existing image resource resolver and optional capability-export pattern only. No new fitting path or measurement record. |
| Existing widget, native and transport tests; task-owned reference/fixture directories | Focused additions described below. Any generated application/build products live outside Counter and the sample app. |
| `docs/SUPPORTED_SURFACE.md`, `docs/API_FIDELITY.md`, domain/ABI capability documentation and this task/roadmap | Update public behavior and classifications only after corresponding tests pass; record older-runtime and AX evidence gaps explicitly. |

Exact private helper placement may follow existing file organization. It cannot
introduce a second menu service, native interaction renderer, epoch/queue/replay
mechanism, or wider public surface. Any new architecture requirement returns for
approval. Existing native image/menu descriptor helpers must be searched again
before introducing a helper with overlapping responsibility.

## Required first tests and regression boundary

Write requirement tests before production edits where practical. Expected row
order/state/callback outcomes are manually specified, not generated by the same
projection under test. Flutter source/oracle establishes intended public
semantics; independent native apps establish native behavior. Neither substitutes
for production application input.

| Layer | Focused acceptance |
| --- | --- |
| Widget/configuration | All supported constructor variants and leading/actions; immutable snapshot; labels/unique IDs/small-symbol requirements; reject standalone/ambiguous primary action; callback presence + enabled; null/false/true check state; native defaults and explicit tint/size clearing. |
| Lifecycle/events | Callback replacement without stale closure; row reorder/removal/re-add under same ID; disable/empty/clear; valid stale tokens ignored and malformed payload rejected; route inactivity and disposal; repeated opens; compatible State and native identity retained. |
| ABI/transport/capability | Exact versioned JSON and eight-byte LE selection payload; invalid keys/types/resources/limits fail before batch publication; existing mutation bytes unaffected without menus; old/missing/unknown host capability; same FFI/Dev encoding. Extend configured-button measurement/capability tests without changing NATM records. |
| Native Android | Expressive menu anchor is the actual native control; themed defaults; native rows/icons/checks/enabled state; overflow SubMenu exposes same actions; native current-action guards/dismissal; plain↔submenu wrapper replacement retains hosted control. Resolve actual AppCompat transitive version in build evidence. |
| Native UIKit | System bar-item and configured/composed UIButton paths; UIMenu/UIAction state; More projection; current guards and teardown; no extra gesture layer; preferred size/tint clearing; native interaction and snapshot behavior. |
| Regressions | Existing IconButton/AppBar subtree, text-button projection/state, search, overflow/leading/navigation, progress and static/configured AppBar measurement suites. Run reconciliation invariants if identity logic changes. Broaden only for changes/failures. |

Concrete existing starting tests: `packages/natively_widgets/test/icon_button_app_bar_test.dart`,
`app_bar_subtree_test.dart`, `app_bar_composition_test.dart`,
`text_button_projection_test.dart`, `button_state_test.dart`, `app_bar_search_test.dart`;
`packages/natively_ffi/test/configured_button_measurement_wire_test.dart`,
`passive_app_bar_wire_test.dart`, `wire_encoder_decoder_test.dart`;
`native/ios/Tests/NativelyIosTests/AppBarSubtreeTests.swift`,
`ConfiguredButtonFittingTests.swift`, `NativelyAppBarSearchTests.swift`.
Existing Android host/AppBar unit tests are registered in the application test
source sets; mirror them into the task-owned generated harness rather than edit
the protected sample. New application-input tests belong to the task fixture.

## Actual input and inspected-visual matrix — pending

Use only already approved simulator/emulator instances. Prior evidence names
`emulator-5554`, iOS `21D1D23A-4F67-45D6-8002-4522F9BC3403` and
`394B2939-328F-412D-9199-74C45E9164E6`; confirm current inventory/runtime before
use. Their presence is not proof of availability today. Never create or clone a
device; disable parallel simulator cloning. No physical-device operation.

Build separate UIKit and MDC 1.14.0 native references with matching rows/trigger
types/themes, without Natively imports/factories. Use task-owned generated app
entry points and tests for actual Natively input; preserve all sample sources and
Xcode changes. Capture toolchain/dependency versions, device/runtime IDs, input
sequence, event trace and source/artifact hashes with each run.

For both native reference and Natively application, inspect:

- Icon and composed avatar triggers, plus supported text/generic buttons and
  explicit leading. Native touch activation; no Dart gesture layer.
- Light/dark, RTL, 2× text and narrow AppBars. Verify native edge fitting, scrolling,
  clipping and placement without imposing identical OS geometry.
- Enabled/disabled rows; all-disabled but openable menu; checked/unchecked versus
  noncheckable; explicit icon tint / omitted tint / clearing; UIKit size preference
  / omitted / clearing and Android documented no-op.
- Current callback replacement; remove/re-add; disable/remove while open; empty,
  clear and owner teardown. Separate snapshot decoration from action validity.
  Reopen current content repeatedly; outside/Back/Escape/native selection dismiss.
- Native control identity and stateful avatar identity across compatible updates;
  owner removal invalidates retained actions and dismisses orphan presentation.
- Search concealment/restoration, ordinary navigation, progress and automatic
  overflow alongside application menus; all essential child actions remain usable.
- Appropriate keyboard/D-pad traversal/activation and accessibility traversal,
  accessible labels/role/check/disabled state, dismissal and focus return. Compare
  TalkBack/VoiceOver behavior with the native reference and record differences
  from design guidance. Merely finding an element is not activation evidence.
- Supported older runtimes when an approved device exists. Missing device/runtime
  leaves an explicit acceptance gap; absence never justifies new device creation
  or an unsupported-runtime throw. Native API availability is not execution proof.

Retain compact reproduction scripts/commands, machine-readable event/state
assertions, inspected screenshots and a small relevant motion capture where
dismissal/animation needs it. Avoid redundant broad evidence. No Python helpers.
Run logs distinguish independent reference, application input, unit/conformance,
measurement/transport and borrowed historical evidence.

## Current result and commit-readiness verdict

Implementation, tests and actual Android/UIKit input now exist. The authoritative
current ledger is the [implementation report](../README.md). Native
components retain presentation ownership. Application groups/submenus are not
admitted by this flat slice; existing AppBar grouping and native overflow owners
are retained. The API is experimental and Phase 15 remains open.

The earlier [proposal-only checks](../../evidence/proposal-checks.json) describe the
pre-approval documents at their recorded hashes. They are not implementation
or runtime acceptance evidence. Current failures and limitations are preserved
in the implementation evidence and report.

Current protected work includes the owner's Counter example and sample application,
Xcode project/tests, assets/form page, CLI changes, existing composition evidence
manifests, and concurrent `native_control.dart` work. The branch was not switched;
no staging, commits, pushes, device creation or physical-device action occurred.
Only this task's proposal/audit/example/report and a scoped pending roadmap entry
are in the intended documentation change set.
