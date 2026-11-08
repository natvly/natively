# Title placement and native Back comparisons

Use only the existing approved free iOS 27 simulator. No creation, cloning,
runtime download or physical-device operation is authorized.

The disposable [UIKit source](probes/TitlePlacementProbe.swift) imports no Natively
production implementation. Its source is the current probe, not the exact source
for every historical run. Exact historical snapshots, the earlier executed binary,
logs, observations and hashes are recorded in [the ledger](evidence/PROVENANCE.json).
The native predecessor always remains **Local chat lab**.

The historical standalone app and test harness live under `/tmp`; their continued
availability is a prerequisite, not a checked-in build system. Reuse those external
projects and the source snapshot identified for the comparison; never repurpose
Counter or modify owner signing/Xcode files. The complete historical test command
appears at the start of each driver log. For the retained Control project:

```sh
xcodebuild test -project /tmp/natively-chat-ui/Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:ControlTests/ControlTests/testPublicTitlePlacement \
  -resultBundlePath /tmp/title-placement-reproduction.xcresult
```

Use a fresh result path and the matching archived driver for each comparison:

- `testPublicTitlePlacement`: navigator/browser, composed/plain, larger text,
  RTL, minimal Back, push/pop and interactive completion. The settled capture
  alone does not establish all transition/cancellation acceptance.
- `testBackHistoryArrowHold`: count-title, item-title, image-only and no override.
  Read window-label observations while held: releasing can select/pop immediately.
- `testBackMenuRepresentation`: a title-3 item with an action representation titled
  Local chat lab. The history still displays 3; this is a negative result.

The third driver is preserved in
`evidence/back-menu-representation/ControlTests.swift.txt`; earlier driver/source
provenance is retained separately. The early in-process PNGs are pressed-state
captures before settled menu paint; do not relabel them as settled history images.
Probe execution passes do not establish the independent-count requirement.

The approved `centerTitle` amendment is implemented. Actual Natively runs use
`testIntegratedTitlePlacement` and `testTitleInteractiveCancellation` with the
archived source in evidence/integrated-title and distinct result bundles. Native
Back count/history remains independently unresolved. Hosted-content scale
invalidation is corrected and reproduced by
[MEASUREMENT_INVALIDATION.md](MEASUREMENT_INVALIDATION.md).

The additional public supplementary-count and back-indicator-appearance comparisons
are documented in [BACK_COUNT_ASSESSMENT.md](BACK_COUNT_ASSESSMENT.md). Rebuild only
the disposable external TitleProbe target from the corresponding archived source;
never replace Chat/Counter sources or create a device. Its methods are
`testPassiveBackCount`, `testPassiveCountTargeting`, `testIndicatorBackCount`,
`testIndicatorRetainedTargeting` and `testIndicatorObservedUpdate`. Use the same
explicit destination/parallel-testing options above and a fresh result path.
The last method verifies the configuration callback report; inspect the screenshots
and displayed/configured image observations separately, because the retained image
does not update. The final probe variant sets both item and bar appearances.
