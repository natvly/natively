# Implementation evidence ledger

Experimental E1–E4 extension, 4 November 2026. **Not complete acceptance.**
The source fixture is [body-and-appbar-menus.dart.txt](../examples/body-and-appbar-menus.dart.txt).
The accepted contract and ownership analysis are in [implementation.md](../implementation.md).

## Fresh checks

| Layer | Result | Scope |
| --- | --- | --- |
| Dart widget tests | 20 pass | MenuAnchor/controller, nested current callbacks/membership, disabled buttons, body/menu3/subtree2, retained content, old-host rejection. |
| FFI tests | 27 pass | Configured measurement23, malformed/partial records, response/version validation, existing configured wire. |
| Layout cache tests | 6 pass | Both preferred dimensions affect identity; finite paired validation. |
| Android native unit tests | 5 pass | Recursive descriptor/selectability/closed validation. |
| UIKit native tests on iOS27 | 31 pass | 8 subtree +18 existing fitting +4 menu +1 host-level body attachment test. |
| Scoped Dart analysis | No issues | Five changed API/measurement source files. |
| Generated project | APK debug and iOS simulator builds pass | Normal CLI source registration/production hosts; no bespoke renderer. |
| iOS26.4 application input | 1 pass | Full five-trigger hierarchy flow, current callbacks, disabled states, live content, local theme/RTL/text scale, outside dismissal and single-subtree removal. |
| iOS27.0 application input | 2 pass + 1 scroll pass + 1 repeated-opening pass | Full flow + isolated owner removal; clipped-anchor refusal; repeated root/child lifecycle and empty-branch disabling. |
| iOS27.0 XCTest accessibility audit | 1 pass | Sufficient element descriptions and traits on idle body controls and two-level native menu; selection then fires once. No VoiceOver-traversal claim. |
| iOS27.0 Escape-key application test | Failed; retained | XCTest Escape did not close root. Independent UIKit controlled and automatic button menus also remain open under the same input. No Natively-specific defect established; keyboard acceptance open. |

Full build products and xcresults remain outside the repository at
`/Users/binemmanuel/.codex/tmp/natively-body-menu-20261104/`.
Compact logs and selected inspected visuals are archived alongside this ledger.
No green unit result is treated as accessibility or visual acceptance.

[Machine-readable checks](checks.json) record the exact run counts and remaining
gates. The20 relevant generated-SDK source files were compared with the checkout.
Seventeen are byte-identical. The three inspected differences are API comments,
formatter wrapping and the normal generated JNI application-package substitution;
none changes menu behavior. Both source snapshots have retained SHA256 lists.

## Actual application input

The XCUITest driver launches `dev.natively.bodymenu` and supplies real native input
through the public Dart fixture and production hosts. It does not invoke selection
callbacks or private native menu APIs directly. Devices are the existing approved
iOS26.4 and27.0 simulators; parallel device testing/cloning is disabled.

The first runs passed nested selection through all five body/AppBar icon/text/avatar
triggers, checked/disabled rows, current callback replacement, disabling all triggers,
theme/RTL/larger text and outside dismissal. Owner removal then failed. Those failed
runs are retained, not relabelled as passes.

Isolation with no menu opening also fails when removing three sibling owners in
one build. Native logging shows `Publication boundary already has an admission`
at `NativeControlRootElement.prepareIncompatibleChildReplacement` and
`Element.updateChildren`, before native menu teardown. This is a confirmed
integration blocker, not a proven menu-dismissal race or invalid application code.
The original fixture is preserved as
[sibling-removal-reproduction.dart.txt](sibling-removal-reproduction.dart.txt).
The final example places the three controls inside one dedicated removable native
Column subtree to test menu teardown independently. This does not establish that
the original simultaneous-sibling-removal defect is fixed. The concurrent
publication mechanism was left untouched.

Passing runs are `input-26-owned-subtree` (one test), `input-27-owned-subtree`
(two tests) and `input-27-hidden` (one body-only scroll test). The earlier
`input-27-body-only` pass is superseded by the same test with the clipped request
assertion added; these are repeat runs, not independent feature counts. The latter
screen has **no AppBar**. All three body triggers select a two-level checked leaf;
scrolling fully conceals the anchor, an explicit controller.open() request refuses
presentation, scrolling back reveals the actual avatar and native opening works.
The driver and complete variant are retained as
[ControlTests.swift.txt](ControlTests.swift.txt) and
[body-only-scroll.dart.txt](body-only-scroll.dart.txt).

`input-27-reopen` adds one passing actual-input test on that body-only fixture:
three opening/selection-or-outside-dismissal cycles, root observation remaining1
through both child levels and returning0 on dismissal, checked state on reopening,
then replacing Options children with[] disables that branch while Profile remains
reachable and fires once. This is repeated settled opening, not a fresh proof of
the interruption timing covered by the earlier flat R1 evidence.

The iOS body slot correction has a separate failing-before reproduction: a
disposable copy reverses only parent preservation/body-mode forwarding. The exact
host test reports `CALayerInvalid` (layer tree cycle), wrong parent/body mode and
failed retained updates. The same unmodified test passes with the correction in
`native-ios-accepted`. Production source was never reverted. See
[regression details](regression.md).

## Acceptance matrix

| Requirement | Evidence/status |
| --- | --- |
| Body icon/text/avatar and AppBar direct opening; deep check/disabled state | Fresh actual iOS26.4/27.0 input; Android root only before host crash. |
| Latest callback and one invocation per selected leaf | Fresh iOS counts1–5, replacement generation1/count6; widget stale-token/ancestor tests. Updates *while open* have unit coverage, not complete actual-input acceptance. |
| Live content/native identity and fitting | Fresh widget/native tests and actual avatar badge update; retained State through real reload remains open. |
| Root/child lifecycle, closeChildren | Dart/native tests; actual nested navigation keeps root observation1; selection/outside dismissal returns0; three settled opening cycles pass. Programmatic close/interrupted rapid reopen on body hierarchy remains partly unverified. Earlier flat R1 evidence reused only for its original scope. |
| Owner removal | Native host test and actual single-subtree removal pass on26.4/27.0. Simultaneous sibling removal remains a publication integration defect. |
| Light/dark, RTL/larger text | Fresh actual iOS local-control/menu theme images and RTL/text-scale1.8 input. Native OS-light environment, narrow/edge matrix and matched independent body-reference visuals incomplete. |
| Scroll/clipping and route removal | Fresh iOS27 body-only scroll/concealed-request/reveal/reopen input passes. Scrolling while open, partially clipped placement and route retirement still require actual input. |
| Keyboard/D-pad, TalkBack, VoiceOver, focus restoration | Fresh iOS XCTest sufficient-description/trait audit passes on body controls and native deep menu. Escape dismissal failed equally in application and independent UIKit reference; see keyboard note below. Prior independent Android probe verifies its own Enter/Back only. Full assistive traversal/focus restoration remain open; audit/enumeration is not VoiceOver acceptance. |
| Android actual deep selection/Back/RTL | Blocked by emulator qemu crash; no restart or automation/settings interruption. |
| iOS16–17.3 actual fallback | Hard gate blocked: no installed authorized runtime. No substitute or extra activation admitted. |
| Generated builds | Fresh APK/iOS builds pass. |
| Hot reload/restart | Existing mechanisms reused; new body/hierarchy real reload/restart acceptance open. |
| AppBar search/automatic overflow coexistence | Existing approved mapping/tests retained; fresh full combined body/hierarchy interaction matrix open. |
| Release size/startup/memory | No new extension measurement. Existing831146-byte probe /770420-byte earlier integration figures retain original scope. |

## Failed evidence and environment limits

- `input-27-safe`, `input-26-safe`, `input-27-observed`, `input-27-isolation`:
  real input failure at simultaneous sibling removal; original assertions preserved.
- Earlier driver placed fixture controls under the navigation bar; SafeArea fixed
  the fixture. That run is not full acceptance.
- Initial native body test omitted its shared measurement root/padding fields;
  corrected fixture then31pass. Initial observed Dart build used an unexported
  VoidCallback alias; corrected to `void Function()` and rebuild passed.
- An iOS26.4 native test startup stalled; its sampled evidence is retained.
  Modern actual-input runs subsequently execute on that device.
- `input-27-key`: root did not close after XCTest Escape; later child steps cascade
  from that failed precondition. The same input leaves both callback-controlled and
  automatic ordinary UIKit button menus open in `input-27-native-key`. This is a
  reference observation, not a passing Natively keyboard test. No custom key handler
  or setting change was introduced. [Exact comparison](keyboard-and-audit.md).
- emulator5554: qemu SIGSEGV/EXC_BAD_ACCESS at18:43:06; adb has no target.
  The corrected chevron is build-tested but its corrected runtime image is missing.
  Pre-fix Android root image must not be described as final visual acceptance.

## Inspected visuals and motion

[Visual index](visuals/README.md) identifies the exact native captures and their
limits. The iOS26.4/27.0 avatar root/deep, body-only clipped/revealed and owner-removed
frames were inspected. The native transition excerpt includes opening, child
navigation, selection and dismissal. It is actual application capture, not a mockup
or a matched independent-reference motion comparison.

The fixture's NativeApp.themeMode changes application palette/local control and
menu appearance; it does not override the simulator's OS-global style. The
captures use the existing dark native environment. Light local menu/control
configuration on that environment must not be labelled a full light-environment
acceptance run. See SUPPORTED_SURFACE's existing NativeApp theme contract. No
simulator appearance or accessibility settings were changed by these checks.

## Reproduction

Use pinned Flutter3.47.2/Dart3.13.2. From the repository/package directories, run:

```sh
cd packages/natively_widgets
dart test test/app_bar_native_menu_test.dart
cd ../natively_ffi
dart test test/body_subtree_measurement_v23_test.dart test/configured_button_measurement_wire_test.dart
cd ../natively_layout
dart test test/configured_button_measurement_cache_test.dart
```

Create a disposable normal project with the repository CLI, use its copied SDK and
replace only that project's `lib/main.dart` with the retained fixture. Run normal
`natively build apk --debug` and `natively build ios --simulator`. The driver source
is retained as `ControlTests.swift.txt`; use an isolated copy of the existing
`tool/ios_navigation_control` XCUITest project and the task bundle identifier.
Build/test using `-parallel-testing-enabled NO` and an explicit *existing authorized*
destination. Do not let tooling create or clone devices. Test invocation:

```sh
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control \
  -destination id=394B2939-328F-412D-9199-74C45E9164E6 \
  -parallel-testing-enabled NO -derivedDataPath ios-driver \
  -only-testing:ControlTests/ControlTests/testBodyHierarchy \
  -resultBundlePath input-27.xcresult
```

Independent official component evidence remains labelled **probe** in
[the assessment evidence](../evidence/README.md) and
[native probe reproduction](../native-probe/README.md). It is not implemented
Natively runtime acceptance. Pinned Flutter oracle2pass is semantic evidence only.
