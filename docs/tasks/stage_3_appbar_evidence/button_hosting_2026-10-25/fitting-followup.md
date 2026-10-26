# Focused iOS fitting follow-up — 2026-10-25

## Decision and source

No production hosting implementation was added. The accepted two-mode mapping
remains accepted; complete-bar capacity admission remains **Proposed**, requiring
owner review. This investigation does not establish platform-wide impossibility.
An 80-point cap is neither a result nor a production rule.

Source: branch `phase/15-android-page-transition`, HEAD `c437785`, plus the
pre-existing ADR/index/task/evidence changes and owner example edit. Existing
simulators only: iOS 26.4 iPhone 17 Pro Max and iOS 27.0 iPhone 18 Pro Max.
No phone, Android rerun, inheritance refactor or scrolling change.

## Method and reproducibility

[Disposable package probe](fitting-followup-probe.swift.txt) compares independent
plain `UIButton.Configuration.plain` controls with
`NativelyMeasurementHost.makeConfiguredButton`. Both have Edit/Share labels,
a live 24-point square.and.arrow.up, an 8-point image gap and 14/28-point text.
This is controlled **font scaling**, not a claim of exhaustive Dynamic Type
category coverage. The earlier exploratory run also scaled images; the final
comparison holds images at 24 points to isolate text growth.

It creates a real window/navigation controller with a 260-point bar. Each control
is either the customView itself or pinned inside a wrapper. Fixed widths are
experimental inputs; the natural-size cases have no width cap. Measurements:
window attachment, three window-level hit points per control, bar containment,
non-overlap, actual bounds, intrinsic/compressed fitting size, label/image rects,
label natural size/truncation and ambiguous-layout status. The final run waits
0.35 s before sampling; that wait is evidence collection, not proposed production
synchronization. Detached controls can retain positive local frames.

Copy the retained source to
`native/ios/Tests/NativelyIosTests/HostedFittingFollowupTests.swift`, then in
`native/ios` run (restore/remove it afterwards):

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=<udid>' -only-testing:NativelyIosTests/HostedFittingFollowupTests/testThresholdAndTextScaling
```

Use 21D1D23A-4F67-45D6-8002-4522F9BC3403 for 26.4 and
394B2939-328F-412D-9199-74C45E9164E6 for 27.0. Each final run records 56
configurations / 112 controls: 24 independent width-boundary cases and 32
natural-size cases (plain/native, direct/wrapper, Add/no Add, LTR/RTL, font 14/28).
The test is an **observational probe**; XCTest success means it completed, not
that all controls fitted. [Full final measurements](fitting-followup.tsv).

The preliminary 26.4 run sampled 100 independent width combinations plus 64
natural/constrained scaling cases after only 0.015 s. Its direct controls did
not honor requested 44/80/120-point bounds, instead taking intrinsic widths
91.667/104. [Representative early observations](early-direct-observation.json)
are retained as exploratory data, not settled acceptance. To reproduce those,
use testIndependentWidths with the earlier 0.015 s observation wait. The final
source defaults to 0.35 s. Do not treat an early positive attachment as a
stable outcome.

## Threshold: remove Add and vary each side

In the final independent-wrapper fixture, leading widths 44, 60, 80 and 100 were
each tested with trailing widths one point below, at and one point above the
observed boundary. All figures below describe this exact fixture only.

| Runtime | System Add | Largest tested combined width with both attached and 3/3 hits each | Next tested width | Result |
| --- | --- | ---: | ---: | --- |
| 26.4 | absent | 200 | 201 | Share detached, 0/3 hits |
| 26.4 | present | 144 | 145 | Share detached, 0/3 hits |
| 27.0 | absent | 201 (end of targeted range) | not searched | both attached |
| 27.0 | present | 145 (end of targeted range) | not searched | both attached |

Removing Add isolates competition: it moves the observed 26.4 boundary by 56
points, but does not eliminate the capacity failure. These are not documented
UIKit constants and must not become an allocation formula. Some deliberately
small width inputs truncate labels, even while all hit points succeed.

## Natural fitting: allocation versus usable content

Natural sizes from each independently constructed plain control are
91.667 × 42.667 / 104 × 42.667 at 14-point text, and
113.667 × 47.667 / 136.667 × 47.667 at 28-point text. The configured Natively
factory produces 67.667 × 41.333 / 80.667 × 41.333 and
89.667 × 41.333 / 112.667 × 41.333 respectively. Different native configurations
have different defaults; this does not assert pixel equivalence between them.

For both direct and wrapper hosting, both directions:

| Construction | Text | Add | 26.4 trailing attached | 27.0 trailing attached |
| --- | ---: | --- | --- | --- |
| plain UIKit | 14 | no | yes | yes |
| plain UIKit | 14 | yes | no | no |
| plain UIKit | 28 | no / yes | no / no | no / no |
| Natively factory | 14 | no | yes | yes |
| Natively factory | 14 | yes | no | yes |
| Natively factory | 28 | no | no | yes |
| Natively factory | 28 | yes | no | no |

No control rectangles overlap in the final 112 configurations. That alone is
not success: 26.4 has 80/112 attached controls; 27.0 has 96/112. The detached
controls have zero window hits. RTL changes placement, not these outcomes.

Natural-size Natively-factory labels are not truncated and their label/image
rectangles fit allocated bounds when attached. Plain UIKit's image-view rect
can extend slightly above the button; a view rectangle is **not glyph ink**
because SF Symbol alignment insets differ. No pixel containment claim follows
from the probe field named `inkBoxesContained`; that field checks subview boxes
only. Larger plain leading controls were allocated 44-point height despite a
47.667-point natural height. Fixed small widths also truncate labels. Therefore
positive frame dimensions do not prove requested constraints or content fit.

## Independent app and real input

[Control fixture/test patch](fitting-control-probe.patch) contains no Natively
factory. It hosts the same plain controls in a child UINavigationController
within the actual simulator app window. Apply it only as a disposable patch,
then run from `tool/ios_navigation_control`:

```sh
xcodebuild test -project Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=<udid>' -only-testing:ControlTests/ControlTests/testHostedFittingRealInput
```

The final test uses a 440-point child bar, direct and wrapper hosting at 14-point
text without Add, and wrapper hosting at 28-point text with Add, each LTR/RTL.
It checks accessibility button existence/hittability and non-overlap, taps Edit,
Share and (where present) Add, and verifies the exact independent callback counts.

| Runtime | Final app configurations | Expected callbacks received | XCTest |
| --- | ---: | ---: | --- |
| 26.4 | 6 | 14/14 | 1 test, 0 failures, 43.624 s |
| 27.0 | 6 | 14/14 | 1 test, 0 failures, 57.181 s |

This is real XCUITest input through public accessibility, not local sendActions.
It does not test VoiceOver service behavior or production Natively hosting.
Representative unedited captures: [26.4 larger text LTR](wide-scaled-26.4.png),
[RTL](wide-scaled-rtl-26.4.png). Both glyphs and labels are visibly present.
UIKit suppresses the title in this crowded case; the test makes no title-width
reservation promise.

The **earlier narrow app attempt failed**, not discarded from evidence:
260-point, natural-size plain direct hosting, no Add, LTR; Share was not hittable
(1 test, 1 failure, 6.978 s). A later settled capture of that launch configuration
shows [UIKit ellipsis in place of Share](narrow-settled-26.4.png). To repeat,
use the retained test with just one mode, launch arguments
`["-hosting-fitting-probe", "-direct"]`, and keep its same hittability assertion.
This app hierarchy differs from the package's small root window. The discrepancy
limits inference across containers: the successful package sample cannot certify
settled app hosting. UIKit's observed ellipsis is not admitted Natively overflow.

## Public contract and proposed decision

Apple documents that a [custom-view item](https://developer.apple.com/documentation/uikit/uibarbuttonitem/init(customview:))
uses the supplied view, which owns control interaction. Native fitting
[computes a size from constraints](https://developer.apple.com/documentation/uikit/uiview/systemlayoutsizefitting(_:withhorizontalfittingpriority:verticalfittingpriority:));
it does not resize a view or report the remaining navigation-bar lane. Intrinsic
size, required per-view constraints, item width and compression resistance are
not evidence of a complete-bar capacity guarantee. Public system-item
accessibilityFrame was zero in the package fixture, so it is not a defensible
system-width budget. No private hierarchy or algorithm was inspected.

The investigation has not found a verified public fitting-only solution satisfying
all requirements. Recommend the **strict native-capacity admission proposal** in
[ADR-0038](../../../adr/0038-adaptive-native-icons.md#focused-fitting-follow-up-and-proposed-capacity-policy--2026-10-25),
not Natively splitting aggregate width. That policy and a faithful pre-publication
measurement method require owner approval/verification before implementation.
The native observation does not prove all public native solutions impossible.

Existing abstractions inspected: mounted button content/configuration, native
configured-button factory/fitter, UIBarButtonItem customView and UINavigationItem,
existing bar projection/validation and control event path. New production
abstraction: none. A proposed whole-bar admission check addresses composition
capacity that per-button fitting cannot establish; it must not become a layout
allocator or new navigation coordinator.

Ownership analysis: Dart owns composition, explicit constraints and identity;
Natively translates complete configurations and validates admission; UIKit owns
item placement, native sizing behavior, drawing, accessibility and interaction.
The additional proposed responsibility is whole-bar capacity validation, not
assigning horizontal lanes. Existing ownership is insufficient to promise that
each requested fitted control remains attached and usable in the complete bar.

## Retained results and limits

- [26.4 final observational test](ios264-settled.excerpt.log): 1 completed,
  23.741 s; failed-fit cells retained in the TSV.
- [27.0 final observational test](ios27-settled.excerpt.log): 1 completed,
  21.668 s; failed-fit cells retained in the TSV.
- [26.4 wide real input](input264-wide.excerpt.log),
  [27.0 wide real input](input27-wide.excerpt.log),
  [26.4 narrow failure](input264.excerpt.log).
- No constructor matrix rerun, Android rerun or full production suite is claimed.
  Full hosting, styles/composed labels, update identity, navigation-leading
  transitions, sheets/large titles, accessibility services and all environment
  changes remain implementation/acceptance work.
- The 0.35-second package observation is not a proof of indefinite stability.
  A usable native capacity-preflight method must reproduce real hosting,
  including the narrow-app discrepancy, before production admission.
- Raw xcresults/build logs/full exploratory logs are local-only in Xcode
  DerivedData and `/tmp/natively-hosting-followup`; not included in Git and may
  expire. Retained source, matrix, excerpts and three PNGs are in this folder.


## Post-probe restoration and checks

- `dart test test/tool`: **34 passed**, after restoring disposable sources.
- `git diff --check`: clean. Index empty; nothing staged.
- Both existing Control files match their pre-probe SHA-256 digests:
  AppDelegate.swift `e30e482f69e1c99b7b98f17076cdc8854458a5bef223a29253978c590c8f295c`;
  ControlTests.swift `2341dad36210b2b4e1651223e23b80dc4d4776abaa234c91a43153c12b81c556`.
- Disposable package probe absent. Owner example SHA-1 remains
  `a345ac4e9e3f3dc548f158f2535f1a761f33de00`. No production source diff.
- No XCTestDevices clones or simulator devices created; XCTestDevices directory
  absent after runs. Only pre-existing ADR/index/task/example/evidence changes,
  plus this follow-up's ADR/task/evidence additions, remain in git status.
- Original accepted mapping/API audit is reused: pinned Flutter 3.47.2,
  revision `d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart 3.13.2.
  This follow-up adds no Flutter-like API or support claim. Native placement and
  strict proposed capacity failure are not claims of Flutter pixel equivalence.
