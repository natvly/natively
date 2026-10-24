# Android collapsing large title — stage-2 feasibility probe (2026-10-24)

Disposable probe; no production change. Pixel_9_Pro_Fold, `emulator-5554`, MDC 1.13.
All touched files were restored byte for byte; the full probe is in
[disposable-probe.patch](disposable-probe.patch) and the results in [probe.log](probe.log).

## Setup

Real MDC components, no Natively emulation:
`CoordinatorLayout` → `AppBarLayout` → `CollapsingToolbarLayout` (Material 3
large style, `SCROLL | EXIT_UNTIL_COLLAPSED`, 152 dp) with a pinned 64 dp
`Toolbar`; the body is the production `NativelyScrollView` with
`AppBarLayout.ScrollingViewBehavior`.

`NativelyScrollView` gained about 60 lines of nested scrolling using AndroidX
`NestedScrollingChildHelper`: touch deltas are offered to the parent before and
after the list consumes them (`TYPE_TOUCH`), and flings run unbounded and report
through `TYPE_NON_TOUCH`, as `NestedScrollView` does. Touch deltas use raw
coordinates because the body moves while the bar collapses.

## Results (real injected touch sequences)

| Step | Bar offset (range 88 dp) | List scroll |
|---|---|---|
| Drag up 60 dp | −61 dp (bar moves first) | 0 |
| Drag up 200 dp more | −88 dp (fully collapsed) | 175 dp |
| Drag down 150 dp | stays collapsed | back to 23 dp (list first) |
| Drag down 300 dp more | 0 (expanded after list reached top) | 0 |
| Fling up from expanded | collapsed | 345 dp |
| Fling down | expanded by the fling's remaining velocity | 0 |
| Four rapid flicks during deceleration | collapsed | 2,526 dp |

This matches Material 3 `exitUntilCollapsed` behaviour.

## Geometry finding that affects the ADR

`ScrollingViewBehavior` keeps the body height constant at parent height minus
the collapsed bar (930.5 of 994.5 dp) and moves the body's top from 152 dp
(expanded) to 64 dp (collapsed). The body is therefore never resized while
collapsing, so Dart sees one stable viewport and needs no relayout per frame.
While expanded, the bottom 88 dp of the body sits below the screen edge, as in
native Android apps.

Ownership implied: Android (CoordinatorLayout/MDC) owns the top chrome height
and the body's vertical position; Dart keeps the body's size and everything
inside it. This is the layout-ownership exception ADR-0042 stage 2 requires
owner approval for. Not covered by this probe: integration with Natively's route
fragments and Scaffold, the prepared-window gate during collapse, RTL, insets,
predictive back, and accessibility scrolling.
