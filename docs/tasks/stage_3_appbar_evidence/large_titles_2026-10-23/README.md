# Native large-title design probes — 2026-10-23

Design evidence for [Proposed ADR-0042](../../../adr/0042-native-appbar-large-titles.md).
No production implementation or feature acceptance is claimed. Existing standard
AppBar behavior is not changed. Values below are observations, not layout constants.

## Method and devices

- iOS 27.0: iPhone 18 Pro Max, `394B2939-328F-412D-9199-74C45E9164E6`.
- iOS 26.4: iPhone 17 Pro Max, `21D1D23A-4F67-45D6-8002-4522F9BC3403`.
- Android API 37: Pixel_9_Pro_Fold, explicit `adb -s emulator-5554` throughout.

The disposable Dart fixture used real NativeApp.router routes: scrolling large
home/detail, non-scrolling standard page with SafeArea, and a scrolling sheet.
All pages had Add prominent alone and Edit/Share grouped. A temporary native seam
set prefersLargeTitles before first layout and explicit navigation-item modes;
no production layout, inset or navigation algorithm was changed. RunnerTests
observed the actual navigation controller, primary scroll view and environment.
ControlTests drove real-touch scroll and an edge back swipe. Bar images came from
hosted window drawHierarchy, not layer.render. Temporary native custom-leading
and semantic-direction changes tested coexistence only, not new public APIs.

The Android instrumentation inflated MDC 1.13.0's documented CoordinatorLayout /
AppBarLayout / CollapsingToolbarLayout / MaterialToolbar hierarchy as a disposable
Activity overlay. Its body was the real NativelyScrollView with tall test content.
Real pointer drags tested scroll dispatch; setExpanded(false, false) was a separate
native control case. Root View.draw captures worked on Android. This overlay was
not integrated into Dart's route chrome or structural layout.

## iOS results

Full observations and final test outcomes: [27.0](ios27-observations.log),
[26.4](ios26-observations.log). Both final observer and touch-driver tests passed
on each runtime. These are observational probes, not the full native suites.

| Case | iOS 27.0 | iOS 26.4 | Interpretation |
|---|---|---|---|
| Real-touch collapse | bar 54 pt; safe top/viewPadding 116 | same | Existing primary-scroll association drives UIKit |
| Real-touch re-expand | bar 106 pt; safe top/viewPadding 168 | same | No Natively inset adjustment or offset replay needed |
| Full route body/scroll frame | 440 × 956 throughout | same | Native insets change; route structural frame does not |
| `.always`, initially large | 106 → 54 on scroll | same | Large title and collapse observed |
| `.never` | 54 throughout | same | Explicit standard route mode |
| `.automatic`, root / after standard predecessor | root expanded 106; detail 54 | same | Context-dependent; do not expose inherited route intent |
| `.inline`, dynamic root / detail sequence | root 54; detail 106 → 54 | same | Not a synonym for small title; fresh-route/overflow coverage remains open |
| Standard non-scroll then late `.always` | 54 / 54; safe/viewPadding 116 | same | Late mode change does not establish fresh non-scroll expansion |
| Large → standard → large, then pop | 106 / 54 / 106; restored 54 then 106 | same | Native route-owned bar transition |
| Real-touch edge pop, standard → large home | returned to home, 106 | same | Completed native gesture; cancellation not covered |
| Sheet expanded / collapsed | 106 / 54; safe/viewPadding 126 / 74 | same | Per-sheet navigation containment supports large chrome |
| Custom leading + groups/prominent | visible together | same | Rendering coexistence, not callback/identity acceptance |
| RTL semantic-attribute attempt | capture still LTR placement | same | Inconclusive; no RTL pass claimed |

For mode sweeps, stage names ending `reexpanded` describe a requested programmatic
scroll-back, not a verified expansion: those samples often remained 54 pt. The
separate real-touch re-expansion did reach 106 pt. Do not interpret the programmatic
sequence as either a product defect or proof of user-driven re-expansion.

Selected hosted captures (one pair per runtime plus sheet/direction evidence):
- [27 collapsed](ios27-collapsed.png), [27 re-expanded](ios27-expanded.png),
  [27 sheet](ios27-sheet.png), [27 RTL attempt](ios27-rtl-attempt.png).
- [26.4 collapsed](ios26-collapsed.png), [26.4 re-expanded](ios26-expanded.png),
  [26.4 sheet](ios26-sheet.png), [26.4 RTL attempt](ios26-rtl-attempt.png).

The temporary non-scroll page started standard, then changed to always. A fresh
always-mode non-scroll route, inline overflow, real gesture cancellation, sheet
resizing/dismissal gestures and effective RTL configuration still need acceptance.
No conclusion is extended to iOS 16–25.

## Android results

[Matrix observations](android-matrix.log): medium/large × light/dark × LTR/RTL,
eight configurations, one instrumentation test passed (21.922 s).

| Measurement | Medium | Large |
|---|---|---|
| Expanded height | 273 px / 112 dp | 371 px / approximately 152 dp |
| Collapsed toolbar | 156 px / 64 dp | 156 px / 64 dp |
| Collapse range | 117 px / 48 dp | 215 px / approximately 88 dp |
| Expanded title text size | 58.5 px / 24 sp | 68.25 px / 28 sp |
| Body top expanded → collapsed | 273 → 156 px | 371 → 156 px |
| Measured body height | 2268 px, unchanged | 2268 px, unchanged |

Density was 2.4375. Every real body drag changed scrollY (855–1046 px) but bar offset
stayed zero: the actual NativelyScrollView was not a nested-scrolling child.
Native forced collapse moved the bar/body correctly. This distinguishes missing
nested-scroll dispatch from a broken MDC style. No nested-scroll implementation
was added for the probe.

Leading and action callbacks each fired once per configuration through native
performClick; this is not a Dart implied-up navigation conformance test.
Native title/action layout rendered in both directions and themes:
[large light LTR expanded](android-light-large-ltr-expanded.png),
[collapsed](android-light-large-ltr-collapsed.png),
[medium dark RTL expanded](android-dark-medium-rtl-expanded.png),
[collapsed](android-dark-medium-rtl-collapsed.png).

[Back probe](android-back.log): a real edge gesture over the overlay, expanded then
collapsed, changed the underlying Natively page stack from two committed routes to
one, idle, in both cases (one test, 5.07 s). The existing leading-acceptance fixture
supplied the route lifecycle. This is overlay coexistence evidence only: it does
not establish a route-integrated collapsing bar's predictive transition or cancel
behavior. Earlier attempts using only retained-view presence were discarded;
the retained root view alone cannot prove a committed pop.

The stable body measurement plus moving top illustrates why retaining Dart's
56-point toolbar slot would double-count chrome. It does not settle IME, bottom
content, sheet or route metric integration. ADR-0042 leaves that ownership change
and its integration gates subject to owner approval.

## Exploratory failures and limits

Earlier iOS probe iterations selected retained, non-top route views/buttons; one
force-unwrapped a detached controller and crashed the probe. Final selection
requires the owning navigation controller's top route and excludes a presenting
underlying page. Earlier driver/observer termination ordering and programmatic
scroll-only runs are not acceptance evidence. Final runs recorded the complete
matrix and restored all instrumentation. The final RTL screenshots still did not
show mirrored placement; this remains a limitation, not a hidden pass.

Android UiAutomation screenshots were unavailable because another connection was
registered. No unrelated process was stopped; native View.draw supplied captures.
Raw build logs and intermediate captures are kept out of the repository. Named
log allowlisting includes only final observations and restoration evidence.

## Restoration

See [restoration.log](restoration.log). All pre-existing production/test files
used for instrumentation were restored byte for byte. Disposable Dart, Kotlin and
XML fixtures were deleted. Only ADR-0042, its index entry and this evidence folder
remain as task changes. No staging, commit, push or phase-completion change.
