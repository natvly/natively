# Phase 6 final contract hardening

Status: implementation prepared; local/native verification required before Phase 6 completion.

This repair closes the remaining post-acceptance contract gaps found during source review.

## Changes

- Production `FfiMeasurementService` now fails loudly for Phase 6-unadmitted request semantics: line height, max lines, explicit wrapping mode, non-default text scale, locale and arbitrary measurement properties.
- `maxHeight` is explicitly a Dart post-measure constraint, not intrinsic text identity. Both native hosts receive/use unconstrained measurement height in Phase 6.
- iOS custom font-family resolution now combines family, weight and italic style in one effective `UIFontDescriptor` path instead of resolving an unweighted custom face first.
- Real UIKit acceptance covers custom family + bold + italic resolution.
- Layout tests cover max-height cache identity semantics.

## Required verification

Run:

```bash
./tool/verify.sh
swift test --package-path native/ios
cd example/counter/android && ./gradlew testDebugUnitTest
```

Then rerun the established real iOS Simulator RunnerTests, Android connected instrumentation and fresh `natively create` generated-app acceptance.

Do not mark the new roadmap criterion complete until those checks pass.
