# Native integration fixture refresh — 8 November 2026

The earlier broad native run exposed three fixtures with assumptions superseded
by the approved keyboard observation and native toolbar content mappings. Those
fixtures are corrected; no production behavior or public contract changed here.

- `testResetClearsAllHostState` now distinguishes the mounted content from the
  passive keyboard observer. It verifies exactly one of each, checks that the
  observer accepts neither interaction nor accessibility, and still requires
  reset to remove everything.
- `testSearchEnvironmentRefreshesKeyboardWithoutResultsRelayout` verifies that a
  keyboard notification's future end frame does not move the results. It then
  supplies a current frame through the existing geometry observer, independently
  expects a 200-point inset without results relayout, and checks unchanged-frame
  deduplication, hiding and retirement. This deterministic fixture is not evidence
  of actual keyboard animation; application recordings remain separate.
- `testSubtreeAssociationsRejectMalformedFinalGraphsBeforeEffects` verifies
  `UIButton.currentImage`, rather than only `configuration.image`. The existing
  iOS 26+ content-only toolbar mapping intentionally uses `setImage` without a
  standalone configuration. The test still requires retained button/root identity
  and exact native reservation updates through 32→40→32. No expected geometry was
  relaxed and the earlier malformed-graph checks remain intact.

## Results and remaining failures

The three focused tests pass. The fresh broader class run executes **105 tests,
one skipped, three assertions failing across two tests**:

- `testHostHotPathsDoNotReadDiagnosticRegistryProjection`: two assertions identify
  registry projection reads in circular-progress and image traversal.
- `testOnPressedUnregisterAndResetLifetime`: its legacy UIButton assertion expects
  a touchUpInside target; the current configured-button path registers
  primaryActionTriggered. This continuation does not change that separate event
  mapping or declare its full compatibility established.

Those remaining source paths were not modified. A subsequent isolated baseline
extracts `native/ios` from unchanged HEAD
`080379bd916f31e81e3ea229cf93705b84dcc28c` outside the working tree. Both exact
tests fail there too: the circular-progress registry assertion and the button
event assertion (two tests, two assertions, 0.603 seconds). The additional image
registry assertion in the current run belongs to concurrent image work absent
from that HEAD; it is not established as pre-existing. The baseline test process
finished, but Xcode then timed out collecting diagnostics after 600 seconds, so
this is failure evidence, not a clean test invocation. See the separate
[baseline ledger](evidence/unchanged-head-baseline/PROVENANCE.json).
Repository-wide readiness remains withheld. The historical run (13 assertions across five tests) is preserved, not
rewritten as passing. These tests supplement the independently executed Back
indicator regression and actual application recordings; they do not replace them.

## Reproduction and provenance

From native/ios, using only the existing approved simulator:

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:NativelyIosTests/NativelyIosTests/testResetClearsAllHostState -only-testing:NativelyIosTests/NativelyIosTests/testSearchEnvironmentRefreshesKeyboardWithoutResultsRelayout -only-testing:NativelyIosTests/NativelyIosTests/testSubtreeAssociationsRejectMalformedFinalGraphsBeforeEffects

xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:NativelyIosTests/NativelyIosTests
```

[Evidence ledger](evidence/integration-fixture-refresh/PROVENANCE.json) records
fresh logs, shared test-source snapshot, result-bundle paths and the historical
failure hash. Other shared-file changes are not claimed as part of this refresh.
The prior simulator foreground was restored after execution.
