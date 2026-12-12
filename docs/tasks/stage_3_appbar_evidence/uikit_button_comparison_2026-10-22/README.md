> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# UIKit button sizing and quick-tap comparison — 22 October 2026

## Scope and owner direction

The owner requested a controlled comparison of button sizing and quick-tap
feedback. During the comparison the owner clarified that UIKit is the target;
Natively must not force UIKit controls to imitate SwiftUI. SwiftUI remains a
visual comparison, not the acceptance oracle or a performance benchmark.

Entry point: `examples/counter/lib/icon_button_app_bar_demo.dart`.
Simulator: iPhone 18 Pro Max, iOS 27.0,
`394B2939-328F-412D-9199-74C45E9164E6`.

## Sizing

The existing native-default correction remains in place. Omitted symbol size
uses native sizing (v7, mapping 5, tag 4); an explicit point size uses tag 3.
The former implicit 24-point projection was the sizing defect already corrected
in the working tree before this comparison.

On this runtime the live Natively default and independent UIKit medium glass
button both measure 34⅓ × 34⅓ points. SwiftUI regular is 33 × 33, large 49 × 49,
and small 27 × 27. These are observations, not framework constants.

New independent native coverage checks explicitly requested 25-point symbols
(`square.and.arrow.down` and `plus`, regular and semibold). Every Natively fit
matches the independently configured UIKit control: 43⅔ × 43⅔ points. Expected
values come from UIKit directly, without Natively's resolver or fitting helper.
The focused test passed. Previously passing suites were not repeated.

## Interaction method

A temporary hosted observer adds independent SwiftUI and UIKit controls beside
the actual Dart-created buttons. A separate XCUITest driver injects ordinary
taps, short contacts and held contacts. A screen recording captures presentation,
while a display-link trace records the real UIButton highlighted state. A
reversible public `setConfiguration:` probe checks for configuration replacement
on mounted controls. No private API or proprietary implementation inspection is
used. The observer and driver are disposable evidence, not production code.

The initial sparse contact sheets were misleading: they missed quick-tap
presentation frames. Full recordings sampled at 60 frames per second show
quick-tap feedback on both UIKit and Natively. No mounted configuration writes
were observed during those contacts. Short contacts reached both controls;
there is no evidence of a missing or interrupted quick-tap animation in the
current build. The reference was also checked with a primary action attached.

The final comparison uses dark appearance throughout, the UIKit default symbol
configuration, and a genuine primary action. An earlier experimental small
symbol-scale reference is not the sizing oracle. Brightness-based duration
estimates are diagnostic observations, not a specified animation duration.

## Ownership and disposition

Existing abstractions inspected:
- IconButton content projection and native-default/explicit symbol descriptors.
- NativelyMeasurementHost whole-control fitting and configured-button creation.
- NativelyConfiguredButton state observation and the existing host event wiring.
- Existing hosted AppBar/IconButton observer and independent input driver.

Reason a new abstraction is necessary: none. No production abstraction is added.

Ownership analysis:
- Dart owns developer configuration, constraints and structural positioning.
- Natively owns resource validation, fitting transport and native identity.
- UIKit owns intrinsic control metrics and transient touch feedback.

Platform requirement being satisfied: actual UIKit button sizing and interaction.
Existing ownership is sufficient; no feedback timer, forced highlight, SwiftUI
host, fixed default diameter or replacement animation is introduced.

No public API changed in this follow-up. The existing pinned-baseline audit and
intentional platform rendering deviations remain applicable. Android code is
unchanged. No phase-completion or older-iOS runtime claim is made.

## Final results and retained evidence

Both final hosted observer and driver passed. Ordinary quick-tap brightening
lasted approximately 0.23 seconds on UIKit and 0.25 seconds on Natively in the
recorded sample; short contacts were 0.23 seconds on both, and held responses
approximately 0.62 / 0.63 seconds. These measurements include visible release
feedback and do not measure input latency. SwiftUI's ordinary response in the
same comparison was approximately 0.27 seconds. Timing is not hard-coded or
asserted as a cross-version contract.

- `quick-tap-comparison.mp4`: aligned ordinary tap on independent UIKit and the
  actual Natively Standard icon, at identical image scale and appearance.
- `observer4.log`, `driver4.log`: passing paired tests and native geometry.
- `explicit-sizing2.log`: new independent explicit-size regression, passing.
- `analysis4.txt`: diagnostic recording measurements.
- `RunnerTests-probe.patch`, `ControlTests-probe.patch`: disposable probe source.
- Generate `dart run tool/evidence/recipes.dart button PARAMETERS.json CAPTURE.json`, execute `dart run tool/evidence/capture.dart CAPTURE.json`, then analyze with `dart run tool/evidence/button_video.dart VIDEO OUTPUT.json`: local reproduction and analysis, not CI tooling.

The original recordings and result bundles remain in
`/tmp/natively-button-comparison/`; the final recording is `comparison4.mp4`.
The probe patches require build-for-testing before running the saved script.
Both modified test sources were restored byte-for-byte to their pre-probe
versions, preserving all pre-existing edits. Simulator appearance was restored
to light. The only retained source addition is the independent explicit-size
native regression test; no additional production change was warranted by this
comparison. Public API and Phase 15 status are unchanged.

Flutter API verified: no public API was added or modified in this follow-up;
existing IconButton inventory in `docs/API_FIDELITY.md` remains authoritative.
Flutter baseline: 3.47.2, as pinned in `docs/COMPATIBILITY_BASELINE.md`.
Intentional deviations: existing UIKit-native sizing and glass profile mapping;
no new deviation in this follow-up.
