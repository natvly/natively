# Independent UIKit title/viewport comparison

The decisive reference is [viewport_title.swift](viewport_title.swift), with
[real-input driver](viewport_title_driver.swift). It constructs UIKit directly,
without importing Natively: modern scene, UINavigationController, UIScrollView,
configured buttons and integrated UISearchController. It changes compact custom
title→second compact custom title→ordinary Workspace, then standard→large. It
uses native defaults, LTR,1× text,440pt iPhone17 Pro Max/iOS26.4, dark appearance
and1052pt scroll content. The driver expands with two real downward swipes,
waits3 seconds, swipes up, waits3 seconds and captures both states.

| Same reference, changed viewport only | Collapsed native result |
| --- | --- |
| `--safe-viewport`: `view.safeAreaLayoutGuide.layoutFrame` | y116,height754,inset0,offset298; title pixels missing |
| Default: `view.bounds`, automatic UIKit insets | y0,height956,inset116,offset182; compact title pixels visible |

The first matches the original Natively fixture's selected scroll geometry and
reproduces its failure. The second matches the accepted under-bar mapping and
corrected fixture. Offsets differ because native viewport/inset allocation differs;
both are settled collapsed states. See the [comparison](../../evidence/title-viewport-review.jpg)
and [review](../../review.md). Both real-input driver tests PASS their AX query;
inspected pixels distinguish their results. UIKit may render cached title content
whose model UILabel ancestors have zero alpha, so those flags remain diagnostics.

Native button content uses AB / Inbox9 titles rather than composed images/badges.
Search's exact bottom representation and app body rows differ. This is an
independent ordinary-title fitting/transition reference, not button, badge or
search pixel parity. Arbitrary compact compositions are not large titles.
No native appearance replay, forced title colors or geometry offsets are used.

## Reproduction without protected-project edits

From this directory, create a disposable native app and driver project:

```sh
mkdir -p /tmp/composition-title-probe/TitleProbe.app
cp viewport_title.swift /tmp/composition-title-probe/main.swift
cp Info.plist /tmp/composition-title-probe/TitleProbe.app/Info.plist
xcrun --sdk iphonesimulator swiftc /tmp/composition-title-probe/main.swift \
  -target arm64-apple-ios26.0-simulator \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  -module-name TitleProbe \
  -o /tmp/composition-title-probe/TitleProbe.app/TitleProbe
xcrun simctl install SIMULATOR_UDID /tmp/composition-title-probe/TitleProbe.app
```

Copy the existing repository `tool/ios_navigation_control` directory to a
**disposable** driver directory, replace only its ControlTests.swift with
viewport_title_driver.swift, then build its Control scheme for that simulator.
Terminate the probe between variants, launch it with/without `--safe-viewport`,
and run only `ControlTests/ControlTests/testNativelyAppBarComposition` using
`xcodebuild test-without-building`. Never run it alongside Natively acceptance on
the same simulator. The driver sets dark appearance and restores light. Geometry
and rendered transition frames go to `/tmp/composition-title-probe/safe-viewport`
or `under-bar`. Export actual simulator screenshots from each xcresult with
`xcrun xcresulttool export attachments`.

Fresh run provenance: `/tmp/composition-reference-viewport-{safe,under}.log` and
matching xcresults; retained geometry is in evidence/ios-uikit-{safe,under}-viewport.json.
The Swift image assembly tool in evidence/ reproduces the compact comparison
from the recorded recipe; no Python dependency is required.

## Earlier baseline and reference evidence

The original [ordinary_title.swift](ordinary_title.swift) timed probe and its
375pt/light reference remain historical evidence. Its initial large-title state,
content extent and appearance differ; it is **not** the decisive equivalent A/B.
The earlier ordinary-title-comparison.jpg therefore establishes chronology only.

For the short committed-source Natively comparison use the **original fixture**
with outer SafeArea, its two assets and the215 SDK sources recorded in
[ios-title-baseline-source-check.json](../../evidence/ios-title-baseline-source-check.json).
Read each source from `aa6ea17` into a disposable generated SDK; do not reset or
change repository sources. Build the fixture through the existing CLI. The
[baseline driver](baseline_title_driver.swift) runs Next title twice, Toggle large
ordinary bar, down twice,3-second expanded wait, up,3-second collapsed wait, with
no count/scale/direction/appearance changes or search activation. Set its bundle
identifier to that generated application. The same original fixture on current
production reproduces it; the before trace is retained as
[geometry](../../evidence/ios-title-before-viewport.json).
The generated SDK was restored afterwards. Neither this baseline nor the
independent reference operates a physical device or alters the developer project.
