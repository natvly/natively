# Standalone UIKit tab bar scroll viewport

The outer Scaffold previously gave the selected IndexedStack body only 761 of 844 points on the measured iPhone 17e. The native tab bar occupied the remaining 83 points. The inner managed AppBar correctly supplied native scroll insets, but its scroll view could draw only inside that restricted body. The gap showed the Scaffold surface under the glass.

The measured Scaffold slot extends a qualifying active primary scroll body through the iOS 26+ floating bottom bar. It can find a scroll through a retained IndexedStack, nested Scaffold and Scrollbar. The existing primary-scroll owner applies the measured clearance once, preserving explicit app padding and native safe-area adjustment. The existing keyboard exclusion and action pocket still apply. Distinct bottom chrome in a nested Scaffold and competing body layouts keep the normal footer allocation. Android, older iOS and explicit generic extension keep their ordinary allocation policies. [ADR-0053](../adr/0053-scaffold-navigation-shell.md#standalone-floating-bar-scroll-viewport)

## Matched iOS 27 evidence

Both Counter arms used the same checkout snapshot of `examples/counter/lib/icon_button.dart`, iPhone 17e simulator, iOS 27.0, Simulator SDK 27.1, dark appearance and drag coordinates. The control build disabled only the new overlap selection in its scratch copy. A separate stock `UITabBarController` with colored table rows used that same runtime, window and drag. The repository example was left untouched.

| Window geometry in points | Counter control | Counter fix | Stock UIKit |
| --- | ---: | ---: | ---: |
| Scroll viewport | y 0–761 | y 0–844 | y 0–844 |
| Standalone bar frame | y 761–844 | y 761–844 | Controller-managed |
| Native adjusted bottom inset | 0 | 34 | — |
| Added scroll content clearance | 0 | 49 | UIKit-owned |
| Physical offset at last rest | 17,699,259 | 17,699,259 | — |
| Last item label at rest | y 584–620 | y 584–620 | — |

The same drag that began beside the pill at approximately x 16, y 793 left the control on Items 1–5. With the fix it advanced to Items 3–7. Profile showed its ordinary non-scrolling body. Returning Home restored Items 3–7. The last Counter row, Item 99999, was hittable in both arms after a test-only native seek to the scroll limit. The first rest offset remained −172⅓ points. The 34 native points and 49 points of content clearance account for the measured 83 points exactly once.

[Counter before](phase_15_navigation_bar_evidence/ios-27-standalone-scroll-before.png) · [Counter after](phase_15_navigation_bar_evidence/ios-27-standalone-scroll-after.png) · [Stock UIKit](phase_15_navigation_bar_evidence/ios-27-stock-tab-scroll.png)

## Standalone bar with detached Search

The first viewport correction excluded every detached Search declaration. In compact UIKit presentation, the ordinary destination is still the app's sibling body. The controller displays an 83-point bar at y 761–844 and reports an unobscured content guide ending at y 761. The intrinsic placeholder measures the same 83 points. The Scaffold can use that measurement for the ordinary body while UIKit owns active Search. A top presentation continues to reserve the measured top obstruction.

The unmodified Search-enabled Counter ran on the same iPhone 17e and iOS 27.0 in light appearance. Before the change its ordinary list ended at y 761. After the change its viewport ends at y 844. The native adjusted bottom inset contributed 34 points and content padding contributed the remaining 49. Item 99999 was visible at the same y 584–620 in both versions after the native endpoint seek. A drag beside the capsule moved Items 1–5 to Items 3–7 only after the correction. Search opened the native keyboard, accepted `Item 49`, and showed the filtered result. Close restored the selected Home and Items 3–7. A subsequent drag moved to Items 5–9. The ordinary footer control also passed the edge drag and endpoint checks.

The framework regression failed at the shortened 144-point compact viewport before the correction. It now verifies a 200-point compact viewport, the existing 130-point body with a 70-point top reservation, and return to compact with the same scroll node and Search controller. The current Counter source also passed the endpoint and return checks after a concurrent edit removed a redundant selected Home image. [Search-enabled Counter before](phase_15_navigation_bar_evidence/ios-27-detached-ordinary-scroll-before.png) · [Search-enabled Counter after](phase_15_navigation_bar_evidence/ios-27-detached-ordinary-scroll-after.png)

## Verification and owners

- Dart tests exercised the nested composition on modeled iOS 26, iOS 25, and Android. They also exercised a generic footer, keyboard exclusion, non-scrolling selection and scroll identity across those updates. Pinned Dart suites passed with 1,450 widget, 333 layout and 162 bootstrap tests.
- On an iPhone 17e running iOS 26.4, the paired Search default, paired Search with scroll-down minimization, and detached Search each opened the keyboard, received `tea`, scrolled the results, and closed back to the origin. A direct branch push and native Back also returned to the paired ordinary list.
- The Scaffold's measured slot owns local body constraints and the resting obstruction. The primary scroll owner carries that obstruction into scroll padding. UIKit owns the actual scroll, native safe area, glass, selection and input. The measured slot rechecks only when laying out a nested body changes whether an eligible scroll exists.
- The internal inherited data carries local overlap and invalidation because the footer and active scroll can belong to different nested Scaffolds. The correction uses the existing public API and native ABI.
- The complete pinned Scaffold, ScrollView and NavigationBar API inventories continue to apply. The baseline is Flutter 3.47.2 and Dart 3.13.2, revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. Automatic overlap for this native iOS presentation is the intentional geometry deviation. [API fidelity](../API_FIDELITY.md)

Standalone minimization remains a separate ownership question. UIKit exposes scroll minimization on `UITabBarController`. The ordinary independent footer uses a `UITabBar`, and the detached Search controller owns its separate results pane. A future feasibility probe needs to establish whether a controller can observe the ordinary app-owned scroll while preserving the retained body, input, safe area and Back. [UIKit minimize policy](https://developer.apple.com/documentation/uikit/uitabbarcontroller/minimizebehavior)
