# ADR-0042 stage-1 evidence — 2026-10-23

Stage-1 integration is verified on the runtimes below. Phase 15 remains in progress.
Android collapse is deferred to separately approved stage 2.

## Independent prerequisite probes

[Android probe](android-probe.log): Pixel_9_Pro_Fold, explicit emulator-5554,
MDC 1.13 medium/large styles in a fixed FrameLayout slot with a separate body
ScrollView. No CoordinatorLayout, AppBarLayout or nested-scroll body owner.
Medium 112 dp, large 152 dp, compact action row 64 dp; both directions and
light/dark rendered, and body scrolling left the bar height fixed. Dimensions
come from [MDC 1.13 tokens](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/appbar/res/values/tokens.xml).

Fresh non-scrolling UIKit routes: [iOS 27.0](ios27-probe.log),
[iOS 26.4](ios26-probe.log). Effective title RTL requires layout-direction traits;
semantic attributes alone were inconclusive. Expanded bar measured 106 points.
Observed title fonts were 33/34 points respectively, but the devices had different
content-size categories, so this is not an OS-only comparison or a production constant.

A bar-only trait override passed that probe but failed the real scrolling app.
Independent scrolling probes ([27.0](ios27-scroll-probe.log),
[26.4](ios26-scroll-probe.log)) established fresh LTR/RTL and dynamic updates with
the navigation-controller trait. UIKit puts expanded titles in content scroll
views on iOS 26+. Production applies direction at that existing controller boundary,
not through title positioning or scroll replay.

## Final integration results

| Target | Evidence | Result |
|---|---|---|
| iOS 27.0, iPhone 18 Pro Max | [native](ios27-native.log) | 142 tests, 1 skip, 0 failures |
| iOS 26.4, iPhone 17 Pro Max | [native](ios26-native.log) | 142 tests, 1 skip, 0 failures |
| iOS 27.0 | [touch](ios27-live.log), [larger text](ios27-large-text.log) | Two touch flows pass; larger-text fresh/sheet flow passes |
| iOS 26.4 | [touch](ios26-live.log), [larger text](ios26-large-text.log) | Two touch flows pass; larger-text fresh/sheet flow passes |
| Fold emulator-5554 | [light](android-light.log), [dark](android-dark.log) | Instrumented static medium/large flow passes in both appearances |
| Dart/Android unit | [validation](validation.log) | widgets 926, natively 109, tool 33, Android host 206; analysis clean |

The real app is `examples/counter/lib/app_bar_title_acceptance.dart`. iOS touch
coverage includes leading/actions, medium-to-large, effective RTL/LTR, scroll
collapse/re-expansion, standard page, cancelled/completed edge pop, retained
callback state, fresh non-scrolling body, prominent close action, and sheet detent expansion/native dismissal. Larger-text checks use
accessibility-extra-large. Native tests independently compare grouped/prominent
item frames to UIKit in standard and large modes, retain item identity, reject
invalid tags, and compare explicit 22-point bold title configurations to UIFont
for both appearances before clearing them.

Fold assertions cover fixed 112/152 dp slots, retained Toolbar/MenuItem identity,
leading/action callbacks, RTL, body scrolling, standard-page transition and implied
up. Return waits for navigation idle, route detachment and unchanged callback counts.
No collapsing or predictive-back acceptance is inferred from this static flow.

## Limits and corrections

- Evidence correction (2026-10-24): the retained larger-text logs identify only
  `testNativelyLargeTitleFreshAndSheet`; they do not independently record a
  hidden-back swipe observation. The earlier hidden-back coverage claim is
  withdrawn rather than inferred from a passing test name.

- A 35-row fixture did not overflow the large viewport; it could not test collapse.
  The final fixture has 80 rows. This was a fixture correction.
- With accessibility text, a drag at a percentage of the navigation bar did not
  expand the sheet. The final test starts at the card's top margin. Production
  detent/dismissal behavior was unchanged.
- iOS 16–25 large-title direction and integration remain unverified. No runtime
  was downloaded. Automatic/inline and arbitrary/competing scroll compositions
  remain outside admission. Android collapsing ownership remains stage 2.
- Logs are named, filtered excerpts; full build logs are not committed evidence.

Disposable probe sources were removed; existing files restored after probes.
Persistent changes are the approved implementation, regression tests, acceptance
fixture and documentation. Unrelated pre-existing changes, including the owner's
`icon_button.dart` edits, are preserved. Simulator content sizes are restored to
27.0 medium / 26.4 large, Android night mode to no; XCTest clones are cleaned.

## Follow-up — route direction leak (2026-10-24)

Review finding: a controller-wide direction set from one route's AppBar could
affect other routes. Real-touch checks on iOS 27.0 found a stronger defect than
the transient swipe flip that was predicted: after the large route was switched
to RTL, the pushed standard route (no `Directionality` of its own) was built RTL.

Cause: `sampleEnvironment(in:)` read the route view's effective layout direction.
That view inherits the direction Natively forces on navigation chrome from the
previous route's AppBar, so host output became the next route's measured
environment, and Dart built the route's `Directionality` from it. The fix reads
the text direction from the host root view, which chrome direction never reaches.
`applyChrome` and the ADR-0042 standard-route rule are unchanged.

| Check | iOS 27.0 | iOS 26.4 |
|---|---|---|
| `testNativelyRouteDirectionDoesNotLeakIntoPushedRoute` (real touch) | Passed; failed with the fix removed | Passed |
| `testNativelyLargeTitleStageOne` (RTL, collapse, native back) | Passed | Passed |
| Native suite (adds `testRouteEnvironmentDirectionIgnoresChromeForcedOnItsContainer`) | 155 tests, 1 skipped, 0 failures | 155 tests, 1 skipped, 0 failures |

Known limitation: in a stack that mixes directions, the shared navigation bar
animates a back transition in the destination's direction, so the outgoing
route's bar briefly mirrors during an interactive pop. A cancelled pop settles
back correctly. Uniform-direction stacks are unaffected. No coordination
mechanism was added for this.

## Follow-up — Android rendering checks (2026-10-24, Pixel_9_Pro_Fold emulator-5554)

Production-path screenshots of `app_bar_title_acceptance.dart` (not a standalone probe):

- **Duplicate title:** none. Medium and large draw "Documents" once, in the
  expanded area; the 64 dp action row shows only the leading and action items.
  MDC draws the expanded title on its canvas, so it is not a separate view in the
  accessibility hierarchy.
- **Largest font scale (2.0):** medium and large titles fit their fixed
  112/152 dp slots without clipping or overlapping the action row. Android's
  non-linear font scaling limits large-text growth. The font scale was restored
  to 1.0. A title long enough to wrap was not tested; the fixture has no such title.
- **Explicit title styling** (disposable probe, deleted): `fontSize: 22`, bold and
  a red colour apply in both medium and large, matching the iOS contract that
  explicit styling covers both appearances. An explicit size therefore makes
  medium and large titles the same size; only the slot height differs.
  Stage-2 caveat: once Android collapses, MDC interpolates the title size, and an
  explicit size span would conflict with that interpolation. Revisit before
  stage 2.
