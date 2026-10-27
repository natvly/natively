# AppBar downward-fling follow-up — 2026-10-26

## Finding and scope

The failed assertion required an arbitrary downward fling to reach child offset
zero. That is not an invariant of native finite-velocity scrolling. A matched
plain-MDC reference and Natively both settle above zero with the slower input
below. The input helper's nominal duration also differs from the delivered event
interval. No production scrolling code was changed to make a fling reach zero.
The exact earlier 197.333 dp endpoint was not reproduced; this follow-up diagnoses
the invalid universal endpoint requirement, not the exact historical event trace.

Environment: base `7f87e52` plus the uncommitted Expressive migration; maintained
`lib/app_bar_title_acceptance.dart` fixture, MDC Views 1.14.0 Expressive theme,
Pixel_9_Pro_Fold (`emulator-5554`), API 37, density 2.4375, debug build through the
pinned Flutter Zero runtime. No physical-device or timing-performance claim.

## Independent comparison

[Disposable reproducible source](ExpressiveFlingProbe.kt) ·
[Matched-input observations](fling-comparison.log).

After a real upward input and observed settlement, the probe records the current
list offset, measured content extent, viewport, and bar collapse range. It then
injects a 250 → 650 dp downward stroke at the envelope's horizontal centre and
records actual MotionEvent relative timestamps. The plain native comparison is a
separately constructed CoordinatorLayout / AppBarLayout / medium
CollapsingToolbarLayout / MaterialToolbar with AndroidX NestedScrollView and a
plain content view. It has the same measured content extent, viewport, initial
child offset, inset and fully collapsed bar. It receives the same coordinates
and recorded event timestamps. This does not use Natively's scroll mapping or
fling implementation to calculate an expected endpoint.

Both roots were 1080 × 2424 px; child viewports 1080 × 2116 px; top inset 152 px;
content extent at the downward input 4039 px; initial child offset 788.9231 dp;
bar offset −52.51282 dp; collapse range 52.51282 dp. The earlier initial estimated
content extent changes as lazy rows are measured, so the reference uses the
extent recorded immediately before the downward input, not that initial estimate.

| Nominal downward input | Actual DOWN → UP event interval | Natively settled child / bar | Independent MDC child / bar |
| --- | ---: | ---: | ---: |
| 80 ms | 159 ms | 0 / 0 dp | 0 / 0 dp |
| 300 ms | 341 ms | 397.1282 / −52.51282 dp | 397.1282 / −52.51282 dp |

The slower input's first 100 ms sample was 397.1282 dp on both; the faster input's
100 ms sample differed (211.28206 vs 202.66667 dp), then both reached zero by the
600 ms sample. This is bounded endpoint/order evidence, not identical physics or
per-frame timing parity. Forty-five observations at 100 ms intervals included
five final unchanged samples. The test observation bound is not production retry,
settlement machinery or a timeout proposal.

MDC's [AppBarLayout behavior](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/AppBarLayout.java)
and Android's [finite-velocity OverScroller contract](https://developer.android.com/reference/android/widget/OverScroller#fling(int,%20int,%20int,%20int,%20int,%20int,%20int,%20int))
do not promise reaching an endpoint for arbitrary input velocity. With the
admitted EXIT_UNTIL_COLLAPSED configuration, downward scroll returns the child
before expanding the bar. The independent comparison establishes that behavior
for these inputs and starting conditions.

Reproduction: build the maintained Dart fixture using the pinned runtime, place
the retained source temporarily beside the other Android instrumentation tests,
assemble/install the test APK, then run:

```sh
adb -s emulator-5554 shell am instrument -w -r \
  -e class com.natively.android.ExpressiveFlingProbe \
  -e downDurationMs 80 \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Repeat with `downDurationMs 300`. Remove the disposable compiled source after
retaining the result. The real fixture must be built into Runner/MainActivity;
launching a different Dart entry point is not an equivalent test.

## Retained test corrections and results

`AppBarCollapseAcceptanceTest` now observes stable child and bar positions rather
than assuming a fixed delay or a zero endpoint. It requires downward input to
return the child, keep both positions in range, and leave the bar collapsed if
child content still remains above the top. The earlier controlled slow drag must
still reach child offset zero and fully expand the bar. Native input ownership,
prepared-window protection and offset-correction production paths are unchanged.

The old title-height expectation treated a resource minimum as the full measured
height. `AppBarTitleAcceptanceTest` instead compares the envelope against an
independently constructed plain MDC title component at the same width, excluding
insets. This fixes the envelope test expectation; it does **not** fix the static
Dart slot, which still requires the proposed intrinsic-measurement capability.

[Fresh five-test selection and trace](appbar-followup.log): **5 passed in
60.872 seconds**. Covered native collapse/return, four overlapping rapid flicks,
large-title RTL and LTR, retained toolbar identity, navigation back/up, live
dark/light bars and once-only status inset, overscroll stretching, and rotated
Dart/native body geometry. The two independent matched-input probe runs also
passed. No exhaustive visual, accessibility or physical-performance acceptance
is implied by these focused results.

Fresh boundary validation: root `dart test test/tool` **34 passed**; CLI
`dart test test/create_test.dart` **6 passed**; analysis of the changed CLI test
reported no issues. The generator test additionally verifies that the generated
iOS plist does not set `UIDesignRequiresCompatibility`, the documented
[legacy-appearance opt-in](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility).
This is configuration evidence only, not a generated iOS launch or accessibility
settings acceptance. No iOS native suite was rerun for these documentation and
Android-test changes. Local full command output is retained in
`/tmp/natively-expressive-followup-{tool,create,analyze}.log`; those local logs
are not repository artifacts.

## Ownership and remaining work

Dart owns structural geometry and widget configuration. Natively owns faithful
translation and the observation tests. Android/MDC owns gesture velocity,
nested-scroll consumption, fling endpoints and bar motion. Existing ownership
is sufficient; no new production abstraction, state, timer or coordination path
is needed. Existing envelope, scroll view, instrumentation input and native
component factories were reused.

Static medium/large intrinsic fitting remains an in-migration requirement pending
approval of the revised ADR-0042 measurement contract. No ABI or lifecycle change
has been implemented. Broader design, accessibility, system-navigation/posture
acceptance and the separate generic Button policy remain open. Unchanged earlier
shape and hosting evidence is reused; this run does not rerun those suites or
claim complete repository/Phase 15 acceptance.
