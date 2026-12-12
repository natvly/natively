# Adaptive native LinearProgressIndicator verification

`LinearProgressIndicator(value: …)` uses a native bar on both platforms.
**With a null value, iOS uses a centered activity spinner with its own
fitted height. Android continues to use a linear bar.** The width remains
the bounded layout offer. The surrounding layout immediately uses the
active indicator's fitted height. [ADR-0072](../../adr/0072-adaptive-linear-progress.md)
records the accepted mapping and optional capability 1 / NATM-NATR v33.

Dart owns the value, mode, label and allocation. The native hosts own
rendering, animation and progress accessibility. The iOS leaf keeps one
outer native identity and reuses the existing UIKit activity lifecycle
for unknown progress. It mounts only the active stock control. Android
retains one MDC linear indicator and changes its native drawable mode.
Known values use native value and range metadata. Unknown values clear
the numeric state as part of the mode change.

Existing abstractions inspected include the circular progress lifecycle,
intrinsic measurement cache and typed transport, native node diffing,
and retained hidden branches. The linear mode needs separate native
fitting because the bar and iOS fallback each have distinct native
geometry.

## Pinned API audit

The [constructor audit](linear-progress-decision.md#pinned-api-dispositions)
uses Flutter 3.47.2, Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The implementation admits
`key`, nullable `value` and `semanticsLabel`, and adds
`isSupported(context)`. Finite values clamp to [0,1]. Invalid nonfinite
values and unusable bounds report a framework error. The platform owns
the rendered shape and exposes numeric progress in its native form.
The pinned oracle reports a numeric determinate range and clears it when
the loading-spinner role becomes active.

The iOS indeterminate shape is an approved compatibility difference.
Explicit bar height, background and indicator colors, custom
`semanticsValue`, external animation, corner shape and Material-specific
details remain deferred or outside the approved mapping as classified in
the constructor audit.

## Verification

- The pinned oracle passed numeric rounding/clamping, role changes and
  clearing the numeric value on unknown progress. The Dart projection
  retained one native identity and cached the fits by mode and offered
  width. The independent v33 fixture verified its mode byte, reserved
  bytes and strict result header.
- The iOS 26.4 production app on the existing iPhone 17e matched stock
  4 pt bar layout and the 20 pt spinner, moving the sibling by 16 pt
  between modes. The stock bar's accessibility frame was 24 pt tall.
  The app exposed 40% and then 65% in known mode, cleared the percentage
  in unknown mode, hid the active indicator with the retained branch,
  and returned to the 4 pt fitted bar after resizing from 250 pt to 160 pt.
- The Android API 24 production app used the same native MDC view in both
  modes. Native bar height stayed at 8 px and the width changed from
  500 to 320 px. The native tree presented known 40% and 65% values
  and no numeric range or status in unknown mode. Native animation
  visibility followed hiding and removal of the unknown state.
- Two native Swift host tests passed, including stock dimensions, strict
  v33 request validation and retiring the activity indicator. Spoken
  assistive feedback, older iOS runtimes and physical-device rendering
  performance remain unverified.

## Reproduction

Use the [pinned oracle](linear_progress_oracle_test.dart.txt),
`linear_progress_test.dart`, and `linear_progress_measurement_wire_test.dart`
for the framework and wire tests. The
[managed-runtime probe](linear_progress_runtime_probe.dart.txt) runs in a
disposable copy of the counter scaffold. The iOS
[stock reference](linear_progress_ios_reference.swift.txt) and
[driver](linear_progress_ios_ui_test.swift.txt) use the same XcodeGen
project as the Switch probes. Native UIKit tests are in
`LinearProgressTests.swift`. The Android
[driver](linear_progress_android_runtime_test.kt.txt) uses the actual MDC
view and UI Automation metadata. Reuse existing devices and keep Xcode
test parallelization off.
