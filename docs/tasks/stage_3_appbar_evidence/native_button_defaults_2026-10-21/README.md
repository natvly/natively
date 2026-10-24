# Native button defaults — 21 October 2026

Entry point: `examples/counter/lib/icon_button_app_bar_demo.dart`.
Device: iPhone 18 Pro Max simulator, iOS 27.0.

The previous projection converted an omitted symbol size into 24 points. The
correction preserves omission as measurement v7 / mapping 5 / icon tag 4 and
uses the same UIKit configuration for fitting and rendering. Explicit sizes
remain tag 3. Android's Material path is unchanged.

Independent UIKit fitting checks cover all four constructors: native default
controls fit to 34.333 × 34.333 points with a 19 × 22 point symbol on this runtime.
These are observations, not hard-coded framework dimensions. Standard, tonal
and outlined use glass; filled uses prominent glass. No implicit outline remains.

The paired public observer and real-touch driver both passed. `rest.png` and
`held-filled.png` show the visible native glass expansion and brightening during
contact. `contact-frames.json` records identity and pressed state across the flow,
including all four profiles, cancellation, callback replacement, update during
hold, removal and sheet restoration. No custom press animation was introduced;
the investigation did not establish a separate defect in native touch delivery.

Validation:

- Widgets: 834 passing; layout: 292 passing; FFI: 98 passing, followed by all
  four standalone-symbol wire tests passing after adding v7 coverage.
- Analysis clean for the affected widget, layout and FFI libraries.
- Native independent default fitting: one passing test covering four profiles.
- Native explicit-size parity and standalone v6/v7 wire rejection: two passing.
- Public hosted observer and driver: one passing test each.

The initial direction observer failed because its independent reference still
forced 24 points. Its reference now requests UIKit's native default while
retaining exact symbol image and direction assertions. The rerun passed both
observer and driver, observing arrow.left and arrow.right with zero mismatches.
Temporary build/test logs are under
`/tmp/natively-button-default-hosted2`, `/tmp/natively-button-default-direction3`
and `/tmp/natively-button-v7-wire.xcresult`.

This is UIKit fidelity evidence, not a claim of identical SwiftUI defaults.
Older iOS runtime behavior and owner visual acceptance remain unverified.
