# SegmentedButton implementation and verification

This slice follows [ADR-0073](../../adr/0073-stock-single-selection-segmented-button.md)
and the [complete API audit](segmented-button-decision.md#pinned-flutter-audit).
It uses stock horizontal single selection on iOS and Android. Plain
`ButtonSegment(label: Text('…'))` supplies the platform title and accessible
name. Exactly one listed value is required. A plain title is a nonempty
single line with native typography. A missing, styled, rich or arbitrary
label fails at build time with an actionable diagnostic.

## Existing abstractions inspected

- Native controls retain view identity and use native property observation
  for externally controlled values. The segment element uses this same path
  to restore rejected selections even without an app rebuild.
- Native title projection in `TextButton` and grouped native rows establishes
  the `Text` configuration approach. Each segment title projects to the
  stock control. It has no separate Natively paragraph lifetime.
- Native menu descriptors carry an ordered collection with stable tokens.
  Segmented buttons use the same transport pattern with validation for their
  own ordered titles, enabled states and selected token.
- The existing intrinsic measurement service and cache accept one typed
  preferred-fit request. The new request is necessary because stock segmented
  geometry depends on the native titles and platform metrics.

## Ownership analysis

- Dart owns semantic values of type `T`, the requested selection and the app
  callback.
- Natively maps retained values to tokens, checks inputs, reconciles the
  selected property and applies parent constraints to intrinsic fitting.
- UIKit and MDC own the selected visual treatment, accessibility metadata,
  interaction and layout inside the control.

Native activation can change the view's selected state before Dart accepts
the proposal. The shared observation path updates the diff baseline so the
next commit restores a rejected selection and skips a redundant accepted
write. The group remains mounted across reorder. Native callbacks carry a
stable token, so a reordered index or retired value cannot misroute one.

## Baseline and deviations

Flutter API verified at Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The pinned widget test verifies
controlled acceptance and repeated rejection, selected-tap silence and
individual and full disable. The first slice has native selected appearance,
native preferred dimensions and stock accessibility. Layout requires enough
space for the preferred size. The public API has no parameters for clearing
selection, multiple selection, vertical layout, the Flutter checkmark,
arbitrary content or segment styles. The constructor audit records the
remaining unmapped content and styling properties.

## Verification and reproduction

| Layer | Result |
| --- | --- |
| Flutter oracle and Dart | Pinned oracle passed. Mounted conformance and wire tests passed for exact framing, native fit, controlled acceptance and repeated rejection, stable tokens, invalid labels and constraints. |
| iOS 26.4, iPhone 17e simulator | Two app tests passed using physical touch input through XCTest. The mounted app matched the stock segment size of 69 × 32 pt. Its accessibility tree exposed button titles and correct selected and disabled traits. Stock UIKit cleared the selected index when per-segment disable was applied. The host reapplies the Dart selection through the UIKit setter after the disable update, preserving both traits without a user callback. Two native XCTest cases verified fitting, retained order and exact v34 rejection without partial output. |
| Android API 24 | Two instrumentation tests passed on the managed app. Actual touch and native accessibility activation exercised checked state, acceptance, two rejections without a rebuild, retained group and child identity through reorder, disabled action rejection, RTL and app-selected disabled values. The Android raster matched a separate stock MDC group at all 51,456 pixels before and after reorder. A malformed trailing record left the whole response buffer unchanged. |

Use the [Flutter oracle](segmented_button_oracle_test.dart.txt) in a
disposable Flutter project at the pinned SDK. The mounted Dart tests and
wire tests are `segmented_button_test.dart` and
`segmented_button_measurement_wire_test.dart`. Use the
[disposable runtime app](segmented_button_runtime_probe.dart.txt) in a copy
of the managed-runtime counter scaffold. The iOS
[stock app](segmented_button_ios_reference.swift.txt),
[stock test](segmented_button_ios_stock_test.swift.txt) and
[mounted driver](segmented_button_ios_ui_test.swift.txt) use the existing
[XcodeGen project](switch_ios_driver_project.yml.txt). `SegmentedButtonTests.swift`
exercises UIKit and the typed host ABI. The
[Android instrumentation fixture](segmented_button_android_runtime_test.kt.txt)
uses platform touch and accessibility actions on the mounted app and compares
its raster output against a separate stock group.

Runtime availability uses native capability 1 on both hosts. App code can
query `SegmentedButton.isSupported(context)` before selecting a fallback for
an older host binary. The stock APIs used by the slice are present at iOS 16
and with bundled MDC 1.14.0 on Android API 24. The exercised runtimes are
iOS 26.4 and Android 7.0/API 24. Spoken assistive feedback remains unverified.
