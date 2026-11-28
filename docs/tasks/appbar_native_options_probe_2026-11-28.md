# AppBar native option probes

The public API changes verified in this pass are
[Android compact spacing](android_appbar_compact_spacing_2026-11-28.md)
and [native toolbar item defaults](appbar_action_defaults_2026-11-28.md).
The following probes record evidence for the remaining ownership
decisions. They used disposable source and test builds.

## Native status icon contrast

An ordinary Natively navigation stack ran on iPhone 17e Simulator,
iOS 26.4. With the generated root unchanged, the scene reported style
`0` even though the first route declared light icons (`1`). Adding a
root delegation to the existing visible navigation controller made `1`
appear. After pushing the dark route, the leaf reported `3` and the
default navigation controller and scene retained `1`. Having the same
navigation controller explicitly delegate to its top route made the
scene follow the active route throughout the test:

| Phase | Scene style |
| --- | ---: |
| Root default | 0 |
| First page light | 1 |
| Push dark page | 3 |
| Clear on retained dark page | 0 |
| Back to first page | 1 |

The test waited for native push settlement before delivering the clear
action. The transition and the retained clear used the existing view
and controller lifetimes. A production route preference requires the
application's root to delegate explicitly. UIKit documents this chain
and the native appearance invalidation method in
[TN3105](https://developer.apple.com/documentation/technotes/tn3105-customizing-uistatusbar-syle).

On Pixel 9 Pro API 36, a stock setter check changed the attached
window's status bit `0 → 8 → 0`. Other appearance bits and window
bounds matched. A second probe established that the generated
Activity's existing writer must also compose the live page preference.
An independent writer would conflict with its night-mode callback.

The public API fixture on that emulator kept the same Activity, root
route and pushed route through the following events. The lower bar bit
followed the ordinary day/night policy throughout.

| Phase | Both system bar appearance bits |
| --- | ---: |
| Light icons on the first page, daytime | 16 |
| Push the page with dark icons | 24 |
| Android changes to night | 8 |
| Clear the retained page preference | 0 |
| Back to the first page | 0 |
| Android changes to day | 16 |

The same Dart fixture on the previous generated Activity reported
capability zero. Its native system bar bits stayed at 24 in day mode
and zero at night across the same pushes, clear and Back. Existing
Material sheet contrast belongs to its own dialog window. The test
covered the ordinary Activity window and did not verify modal or tab
cover behavior. [Android edge-to-edge guide](https://developer.android.com/develop/ui/views/layout/edge-to-edge).

## Android native lift

In stock MDC 1.14.0 on API 36, a real scroll moved the selected nested
viewport by 823 px and elevated the fixed header from 0 to 42 px. A
retained change to the target reduced the elevation to 21 px. A reverse
gesture returned both scroll and elevation to zero. The fixed header
stayed 192 px tall.

The existing Natively collapsing envelope also accepted the primary
ListView as the actual MDC lift target. A real drag changed the content
offset `0 → 441` px and the header bottom `534 → 348` px. Elevation
followed `0 → 42` px. Changing the native target lowered it to 21 px
and kept the viewport and header frames. Reverse restored zero offset
and elevation. Clearing restored the original native state-list
animator. This probe manipulated only public MDC setters after the
normal compiled Natively app mounted.

The implemented public configuration on API 36 kept the same AppBar,
animator owner and scroll view while applying the theme value. At a fixed
content offset of 441 px and 348 px header bottom, elevation was stock
9 px, then 42 px from the theme, 21 px from the bar, zero from the bar,
and 9 px after clearing. Clearing restored the prior animator by
identity. Removing the primary scroll retained that animator, and
returning the target reinstated the authored policy. An actual native
paint-tier-2 build with the new Dart fixture kept 9 px and the same
stock animator throughout the scrolled updates. Its capability export
was verified from the built native binary.

MDC owns the active lift state and its animation. Stock MDC provides
one lifted target and a stock resting state. Dart scroll notification
filtering and independent resting and lifted overrides on the same
component would need different contracts.

## Remaining compatibility boundaries

- UIKit retained standard to large title mode did not remeasure its
  resting bar after the public item setting and layout calls. The
  bar and adjusted top inset remained 101 pt. A cold large page was
  153 pt. Changing the native scroll position into overscroll reached
  153 pt, and returning to rest yielded 101 pt. The demonstrated
  behavior gives no basis for writing an offset or replacing a
  retained navigation item to force a title size.
- The pinned Flutter AppBar's `flexibleSpace` covered the toolbar
  and bottom together. A stock MDC collapsing row measured 170 px
  and its sibling pinned footer measured 30 px. The parallax
  background was confined to the 170 px row. A mounted API 36
  control drove a 318 px collapse and returned to its original
  position with real touch. The retained footer's height stayed
  144 px and it accepted one action in each position. The parallax
  background stayed 510 px high and did not cover the footer. A bounded
  Android footer could use the existing envelope under a new measured
  slot contract. A Flutter-wide interactive flexible background
  requires further composition evidence. UIKit exposes specific
  navigation item accessories in place of a general two-slot widget host.
- The Flutter preferred-size oracle resolved theme height 72 from a
  default preferred height 56. An explicit height of 68 plus a 20 pt
  bottom produced 88. A Natively AppBar cannot report a faithful
  context-free size while UIKit owns geometry and Android fitting
  depends on the available native row and theme. Preferred-size
  compatibility needs a separate parent that consumes a documented
  size declaration.

Flutter source and the widget oracle used Flutter 3.47.2 / Dart 3.13.2,
revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. See the complete
[constructor audit](appbar_phase15_readiness.md).
