# Native sheet options — 19 November 2026

Status: implementation and scoped validation completed; additional release checks recorded below. Production readiness remains blocked on the explicit runtime, physical-interaction and spoken-accessibility gaps.

## Approved contract

The owner approved the modal route ownership boundary through the coordinating
chat on 19 November. `NavigationPresentation.sheet(ios: ..., android: ...)` is
shared by NativeRoute, NavigationPage and imperative NativePageRoute<T>. `.page`
and `.modal` remain constants. Typed completion remains owned by the logical route.
Omitted options leave actual platform defaults untouched, including UIKit's
single large detent. An empty platform options object is equivalent to omission.

Options configure creation, not a live controller. Equal configurations retain
identity. Changing sheet options on the same retained logical route is rejected
before native work; the application must remove it and create a new route.
This deliberately narrower lifecycle prevents replaying initial selection after
a native drag, or replacing an editor to update an unrelated option. Existing
presentation-kind replacement is a separate existing contract.

Existing abstractions inspected:
- NativeRoute, NavigationPage, NativePageRoute and NavigationRouteSpec.
- NavigationTransactions reconciliation, presentation replacement and result owner.
- NativeNavigationPresentation, navigation codecs and native projection validation.
- NativelyPageNavigation sheet creation, NativelySheetFragment and native route roots.
- Existing Android sheet measure offer and UIKit presentation viewport.
Reason a new abstraction is necessary:
- Immutable platform option/detent values express native configuration currently
  absent from the presentation enum. No additional controller, scheduler,
  interaction state machine, layout primitive or result owner is required.

Ownership analysis:
- Dart owns immutable initial configuration and route content.
- Natively owns validation, transport, logical lifetime, readiness and completion.
- Native platform owns selected height, dragging, animation, keyboard adaptation,
  scrim, system insets, accessibility actions and actual dismissal.
Platform requirement being satisfied: configure public native sheet facilities
without continuously replaying initial state over active native interaction.
Why existing ownership is insufficient: the enum cannot express options and the
iOS creation path forces two detents even when none were requested.

## Capability inventory and evidence

Primary references read: Apple HIG Sheets, UISheetPresentationController and the
public iOS 27.1 SDK header; Material 3 overview, specs, guidelines and accessibility;
pinned Material Components Android 1.14.0 BottomSheet documentation and public
BottomSheetBehavior implementation. These are native mappings, not Flutter sheet
rendering or animation compatibility claims.

- iOS 15+: system medium/large detents; initial selection,
  native grabber, scroll-to-expand, compact-height edge attachment and width,
  corner radius and user dismissal policy have public UIKit mappings. Native
  adaptive behavior, including inactive medium in compact height, remains UIKit's.
- iOS 16+: custom fixed/fraction detents. On iOS 15 custom stops collapse to
  one native large stop, including an initial custom selection.
- iOS 17+: page sizing has a native controller property. Explicit iOS 15–16 behavior
  requires the native page/form presentation-style mapping, independently tested;
  omission must not normalize the OS-specific default.
- iOS 27 placement/source anchors and 26.1 detent background effects: separate
  platform capabilities with no existing admitted anchor/material value API;
  not silently approximated by frame offsets or Dart drawing.
- Android API 24+ with pinned MDC 1.14: native collapsed/expanded/half-expanded
  states, fit-to-content, peek/auto, half ratio, expanded offset, maximum dimensions,
  native dragging/nested-scroll policy and native dismissal configuration.
  Half-expanded selection requires fitToContents=false. Transient dragging/settling
  and hidden are not valid initial visible states. Contradictory dismissal settings
  must fail rather than depend on setter order.
- Android optional BottomSheetDragHandleView provides native accessible resizing;
  app-supplied pane title labels the modal. No synthetic Dart handle or gesture.
- Both: omitted geometry follows native defaults. Material's design guideline for
  initial visible height does not override the pinned Views library's actual
  peek-auto behavior. Adaptive width/height remain native; a bottom sheet does
  not automatically become a side sheet on a larger display.
- Both: native keyboard avoidance, edge-to-edge/system insets, focus confinement,
  outside input blocking and dismissal remain the existing modal owners.
  Content uses the existing measured route environment, not device-size guesses.
- Nonmodal/undimmed interaction and standard persistent sheets are not admitted
  by this modal Navigator contract: they require different presenter activity/input
  ownership. Arbitrary Android detents, custom animation and synchronous Dart
  custom-detent callbacks are not admitted; no approved native mapping exists.
- Live selected-detent callbacks/controllers and changing options on a retained
  route are deferred to a separately reviewed sheet update lifecycle, not supplied
  by replaying initial values.

## API fidelity

Flutter API verified: NativeRoute, NavigationPage, NativePageRoute,
NavigationPresentation and platform sheet values are Natively APIs; no declarations
with those names exist in the pinned Flutter framework. Their existing fields are
retained; NativePageRoute adds presentation. Navigator.push/pop signatures and
RouteSettings are unchanged. Existing Route compatibility classifications remain
in the navigation fidelity audit; no requestFocus/Overlay/animation compatibility
is added by this task.
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: actual UIKit/Material modal sheets; no Flutter
ModalBottomSheetRoute, showModalBottomSheet or DraggableScrollableSheet contract.

## Validation

See the compact exports in [evidence](native_sheet_options_2026-11-19/evidence/)
and the developer-facing [native sheet guide](../NATIVE_SHEETS.md).

- 106 scoped Dart tests passed; targeted analysis found no issues.
- Android build and 86 selected native unit tests passed, including API 24 and
  API 34 Robolectric mapping tests, density validation and immutable payloads.
- Five UIKit option tests passed on iOS 26.4, including stock omission, every
  preference, custom resolution and the explicit iOS 15 fallback policy.
- Routed and imperative default/configured sheets, typed 42/null completion,
  retained editor text/selection and ordinary-page navigation passed on iPhone
  17 Pro and iPad Pro 11 M5 (iOS 26.4).
- Real iPhone UI interaction passed: software keyboard, retained input/rebuild,
  compact-height rotation, native grabber expansion and swipe dismissal.
- Android Fold API 37 public route/default/configured/retention/result flow
  passed. The final expanded run also passed native accessible handle resizing,
  outside-tap policy, IME visibility, Back hiding the keyboard while retaining
  the sheet, Back dismissal and exactly-once null completion.
- The complete developer-guide example compiled to a Dart kernel.
- The coordinating owner verified the real chat app builds with an iOS 15
  deployment target; this is compile evidence, not an iOS 15 runtime test.

## Evidence limits and cleanup

No iOS 15/16 runtime or physical device was available. The iOS 15 policy is
branch-tested on iOS 26.4 and compile-checked, not claimed as older-OS runtime
acceptance. API 24 evidence is Robolectric, not an emulator run. Native
accessibility roles/actions are scoped evidence; spoken VoiceOver and TalkBack
remain unverified. No new simulator/emulator was created. The explicitly
approved existing iPad was booted for testing and returned to shutdown.

Raw test results and disposable gesture-driver build products are removed after
compact evidence export. No commit or push is included.

## Primary design sources

- [Apple HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
- [UIKit sheet presentation](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller)
- [Material 3 bottom sheets](https://m3.material.io/components/bottom-sheets/overview)
- [Pinned MDC 1.14 bottom-sheet guidance](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomSheet.md)
- [Pinned native accessible handle](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDragHandleView.java)

The native handle's next accessibility action depends on its previous stable
state. Tests follow that native state cycle rather than imposing a Dart-selected
next detent. Material 3 design guidance does not redefine the Views library's
stock initial peek behavior. UIKit medium detents can become inactive in compact
height; the rotation probe explicitly requested native edge attachment.

## Additional release checks — 19 November 2026

The owner authorized an additional release pass, then withdrew physical-phone
availability during that pass. The following supersedes the earlier API 24 and
physical-device evidence limits; other exclusions remain unchanged.

### Actual Android API 24 execution: passed

Booted the existing NativelyAvatarApi24 AVD on a separate port, without creating
or cloning a device. Built the actual application/runtime with an isolated
application ID through a disposable Gradle initialization script. The declared
minimum is API 24, and the actual app launched there. The complete public
interaction test passed in 8.468 seconds: routed/imperative default/configured
sheets, native property values, accessible handle state cycle, outside-tap policy,
IME visibility and Back hiding it, retained editor/text/selection, typed 42,
native null dismissal exactly once and ordinary page flow.

The test's IME observation previously called API 30-only WindowInsets.Type.
It now uses existing AndroidX WindowInsetsCompat on both API 24 and newer Android.
This is a test compatibility correction, not a production fallback or changed
sheet behavior. The successful API 24 run retains regression coverage.

Evidence: [API 24 full-flow output](native_sheet_options_2026-11-19/evidence/android-api24-interactions.txt).
Both isolated packages and the temporary hierarchy file were removed; the AVD
was shut down, restoring its initial state. No accessibility setting changed.

### iOS 15/16: no available execution target

Only Xcode.app and iOS simulator runtimes 26.4, 27.0 and 27.1 were installed.
The connected physical phone ran iOS 27.2.1; remembered unavailable phones had
18.7.11 and 26.6. No existing iOS 15/16 target or alternative installed toolchain
was available. The actual built Release Flutter.framework declares
MinimumOSVersion 15.0. This, the successful iOS 15 compilation and the fallback
branch test are not evidence of actual runtime launch on iOS 15/16. No device
was created and no older runtime/toolchain was downloaded.

### Physical iPhone: install/launch only; interaction checks incomplete

The isolated signed Release fixture built, installed and launched on iPhone
14 Pro Max, iOS 27.2.1. Hosted Release XCTest exited code 0 before completing its
first test; the subsequent zero-test restart is not a pass. The separate actual
UI-gesture runner failed to initialize because device authentication was canceled
by the user. It executed no sheet gestures. Neither attempt establishes physical
interaction acceptance or a sheet production defect.

The owner then withdrew phone access. No further physical-device commands were
sent, including uninstall, settings changes or cleanup. No VoiceOver or other
phone settings were changed. Host-side jobs had ended; no retry remains queued.
The isolated packages remain on the phone intentionally:
`com.natively.sheet.releasechecks`, `com.natively.sheet.releasechecks.Runner`,
and `com.natively.sheet.physicalgesture.xctrunner`. Removal requires renewed
physical-device authorization. Compact [physical check results](native_sheet_options_2026-11-19/evidence/physical-release-checks.txt)
and [hosted-test failure summary](native_sheet_options_2026-11-19/evidence/physical-hosted-test-summary.json)
are retained. All local physical-test build products, raw xcresults and exported
diagnostics were removed.

### Spoken screen readers: not accepted

API 24 had no TalkBack or TTS package. The Fold had TalkBack
17.0.0.889642762 and Google TTS. With TalkBack enabled, its service was bound,
a native focus highlight appeared and the TTS engine logged synthesis requests.
However, the emulator's documented audio-stream endpoint produced no PCM samples,
and injected keyboard/gesture navigation did not establish reliable focus
progression. This is inconclusive tooling/observation evidence, not a spoken
output pass and not proof of a framework focus defect. No synthesized replacement
audio was used. Original Fold settings were restored and verified:
enabled_accessibility_services=null, accessibility_enabled=0,
touch_exploration_enabled=0. The isolated app and temporary audio/screenshot
artifacts were removed. The Fold was released for other work.

VoiceOver audible output and physical focus flow were not tested before phone
access was withdrawn. No physical Android was connected. Remaining release
blockers are an actual iOS 15/16 execution target, completed physical interaction
checks and actual audible VoiceOver/TalkBack plus focus traversal evidence.
Native hierarchy/action tests do not substitute for them. See the discoverable
[release-check matrix](../NATIVE_SHEETS.md#release-check-support-matrix-19-november-2026).
