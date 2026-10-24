# Android collapsing medium/large AppBar — ADR-0042 stage 2 (2026-10-24)

Implementation of accepted decisions 1–6, amendment C and owner amendment M2.
Phase 15 remains incomplete.

## Slices

| Slice | Commit | What |
|---|---|---|
| 1 | `97ee139` | `NativelyScrollView` implements `NestedScrollingChild3` via `NestedScrollingChildHelper`; off by default; flings dispatch pre-fling/fling before non-touch scroll |
| 2 | `a3d9da3` | Android `AppBarEnvelope` (CoordinatorLayout): mounts the bar's collapsing layout with identity kept, Dart-sized body with `ScrollingViewBehavior`, loud body-height mismatch check, `contentScrollView` → nested scrolling |
| 3 | `b71a63b` | Dart: Scaffold emits the envelope on Android for a medium/large AppBar; native-owned bar geometry; body = area minus 64 dp (M2); primary-scroll association; loud rejections |
| 4 | this record | Fold real-touch acceptance; stage-1 title test updated; docs |

## Acceptance on Pixel_9_Pro_Fold (`emulator-5554`)

Real Dart fixture `examples/counter/lib/app_bar_title_acceptance.dart` (starts in
medium), real JNI mutations, injected touch.
`AppBarCollapseAcceptanceTest.collapsesWithTheListLikeNativeAndroid`: passed.

| Step | Bar offset / range (dp) | List scroll (dp) | Dart body = MDC allocation |
|---|---|---|---|
| initial | 0 / 48 | 0 | 2116 px = 2116 px |
| drag up 30 dp | −29.9 / 48 | 0 (bar first) | yes |
| drag up 200 dp | −48 / 48 | 181.7 | yes |
| drag down 100 dp | −48 / 48 (list first) | 80.8 | yes |
| drag down 400 dp | 0 / 48 | 0 | yes |
| fling up | −48 / 48 | 485.7 | yes |
| fling down | 0 / 48 (expanded by remainder) | 0 | yes |
| 4 rapid flicks during deceleration | −48 / 48 | 788.9 | yes |
| medium → large | 0 / 88.2; same Toolbar, still mounted | 0 | yes |
| RTL toggle on, off | Toolbar layout direction follows | — | — |
| push standard, implied up back | same bar, mounted | 0 | yes |

`bodyAgreesWithMdcAcrossRotation`: passed at font scale 1.0 and 2.0 (landscape
797 px = 797 px; portrait 2116 px = 2116 px). Font scale restored to 1.0.

`AppBarTitleAcceptanceTest.titleCallbacksDirectionAndImpliedUp` (stage-1 test,
updated): passed. Leading and action callbacks, RTL and implied up, with MDC's
expanded heights 112.0 / 152.2 dp. Its fixed-slot and "never collapses" assertions
encoded stage 1 and were replaced, as ADR-0042 requires.

## Other validation

- Android host unit tests: 222 passed, including 11 nested-scroll and 5 envelope tests.
- Dart: widgets 940 (6 new envelope tests), natively 110, engine 105, framework 55;
  format and analysis clean.
- iOS 27.0 real-touch large-title tests still pass after the shared Dart change:
  `testNativelyLargeTitleStageOne`, `testNativelyLargeTitleFreshAndSheet`,
  `testNativelyRouteDirectionDoesNotLeakIntoPushedRoute`.

## Gates not yet covered

- IME: the fixture has no text field; envelope shrinking is covered by a Dart
  test only.
- Inset variants (three-button navigation, display cutout) and folded versus
  unfolded posture.
- Dark mode and predictive back with a collapsed bar.
- Live theme change for the expanded title colour (Codex finding 1) is still open.
- Bottom bar, FAB, `extendBodyBehindAppBar` and sheets are rejected, not
  supported.

## Owner review fixes (24 October 2026)

The owner reported, from the Fold, that the bar did not follow light/dark mode,
did not fill behind the status bar, looked like two bars while collapsing, and
lost its title mid-collapse.

- Theme: MDC resolves the bar's colours once. A live brightness change now
  rebuilds the AppBarLayout and collapsing layout under a theme resolved from the
  current configuration; the Toolbar, its items and callbacks keep identity.
- Status bar: the envelope fills the screen. Dart sends `appBarTopInset`; the
  host dispatches it to MDC as a status-bar window inset (hand-applied padding
  scrolled away with the bar: −150 px of a 152 px inset). Dart's body is the
  area minus the inset and 64 dp.
- Collapse look: M3's default `titleCollapseMode=fade` draws its scrim only
  behind the action row and cross-fades two titles, so mid-collapse the bar was
  two-toned with no readable title. The bar now uses MDC's native
  `TITLE_COLLAPSE_MODE_SCALE`: one title moves into the action row and the scrim
  covers the whole bar. This is a deliberate choice of a native MDC mode over
  M3's default style, for owner review.

Fold evidence (`AppBarCollapseAcceptanceTest`, 3 tests, and
`AppBarTitleAcceptanceTest`): all passed. The envelope's screen top is 0; the
toolbar sits at the 152 px status-bar inset both expanded and collapsed; the
light/dark switch rebuilds the bar to Material 3 dark `colorSurface` with the
same Toolbar, and it still collapses; Dart and MDC body heights agree
throughout. Android unit tests: 224 passed.

## Owner review fixes, round 2 (24 October 2026)

- Collapsed title missing after a light/dark switch (also after medium/large):
  each CollapsingToolbarLayout adds a plain anchor View to its Toolbar to place
  the collapsed title. The rebuilt layout's anchor was squeezed to 0 px by the
  previous one. Stale anchors are now removed when the Toolbar moves.
- A theme switch while collapsed re-expanded the bar over a scrolled list. The
  replacement AppBarLayout now keeps MDC's collapse offset.
- Scroll physics (`NativelyScrollView`):
  - platform `EdgeEffect` overscroll (stretch on Android 12+), released by
    reverse movement and absorbing fling velocity at the content ends; ADR-0017
    had this platform-owned behaviour deferred;
  - content moves only past the touch slop, by the excess, as Android's
    scrolling views do;
  - sub-pixel drag remainders carry over instead of being truncated each move;
  - nested scroll is measured against the content ends, so the prepared-window
    hold in `scrollTo` no longer reaches the app bar as unconsumed scroll, or
    ends a fling, mid-list;
  - the velocity tracker is cleared on touch down.

Fold evidence: `AppBarCollapseAcceptanceTest` (4 tests) and
`AppBarTitleAcceptanceTest` passed. Top pull with the bar expanded: stretch 0.166,
bar and list unmoved, relaxes on release. A move within the slop: no movement.
200 half-pixel moves after the slop: 101 px, as travelled. Light → dark →
collapse → light: same offset (−48 dp) and list position (143.6 dp). Android
unit tests: 225 passed. Robolectric's EdgeEffect never reports a pull distance,
so the stretch is verified on the device only.
