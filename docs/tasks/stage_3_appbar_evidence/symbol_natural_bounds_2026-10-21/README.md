# Standalone SF Symbol natural bounds — 2026-10-21

Owner approved native intrinsic bounds for the standalone symbol leaf. This
extends the experimental icon slice, not Phase 15 completion.

## Reproduce

- `dart test` in `packages/natively_widgets`, `packages/natively_layout`,
  `packages/natively_ffi`, and `packages/natively`.
- `dart test test/tool` from the repository root.
- `dart analyze benchmark packages/natively_layout packages/natively_ffi packages/natively_widgets packages/natively examples/counter/lib/icon_leaf_acceptance.dart`.
- From `native/ios`, run `xcodebuild test -scheme NativelyIos -destination
  'platform=iOS Simulator,id=<device>' -only-testing:NativelyIosTests/AdaptiveIconTests
  -only-testing:NativelyIosTests/NativelyIosTests/testIconLeafDrawsTheConfiguredSymbolInsideItsNaturalBounds`.
- `dart run tool/test_generated_ios.dart --app examples/counter --simulator
  <device> --results <new-directory> --only testStandaloneSymbolNaturalBounds
  --only testIconButtonAppBarPublicInspection --only testIconButtonAppBarDirectionInspection`.

## Results

- Widgets: 832 passing; layout: 292; FFI: 97; composition: 105.
- Tool/selection tests: 30 passing.
- Scoped analysis: no issues. Root analysis also reports unrelated navigation
  example warnings/lints; no claim of a clean repository-wide analysis.
- Focused iOS native tests: 7 passing, no failures. Four symbol names at three
  sizes compare drawn ink against independent UIKit images. Wire measurements
  also cover two weights and malformed, stale, unavailable and bounded requests.
- Prior full native run: 125 passing, one skipped, one failed, one expected
  failure. Its failed button test compared zero padding against native default
  padding; the fixture now uses the same native padding policy and passes.
  Its expected leaf clipping failure is replaced by the passing natural-bounds
  regression. Unaffected passing tests were not repeated.

## Evidence paths on this machine

- `/tmp/natively-symbol-natural-2.xcresult` and `.log`: focused native suite.
- `/tmp/natively-symbol-attachment-2.xcresult` and `.log`: diagnostic confirming
  zero attachment-bounds readback despite correct rendered ink. Probe removed.
- `/tmp/natively-symbol-hosted`: first app run. Natural layout passed, but an
  assertion on attachment readback failed. UIKit also reports zero in the
  independent native test; the final app test checks rendered ink instead.
- `/tmp/natively-symbol-hosted-2`: final app selections (results recorded below).
- `/tmp/natively-symbol-{widgets,layout,ffi,composition}-tests.log`.
- `/tmp/natively-symbol-tool-tests.log`, `/tmp/natively-symbol-scoped-analysis.log`.

The app leaf check uses `square.and.arrow.down` at 16, 24 and 48 points. The
expected frames come from independently configured UIKit images, never from
Natively's encoder or resolver. The native pixel tolerance remains 2.01 points
for antialiasing differences; no square fallback or rescaling is accepted.

## Final hosted outcome

All five checks pass with zero failures or skips on iPhone 18 Pro Max, iOS 27.0:
standalone leaf, AppBar public observer and driver, direction observer and driver.
[Outcomes](hosted-outcomes.json), [observations](hosted-observations.log), and
[native results](native-results.log) are retained here. These are local acceptance
runs through the CI runner, not a hosted GitHub Actions result.

The final generated app target is `lib/icon_button_app_bar_demo.dart`. No tracked
application source was rewritten by the runner. Nothing is staged or committed.
Older-iOS RTL, catalogue expansion and owner acceptance remain open.
