# FreshLine landscape AppBar scroll edge

The reported recording shows a sharp vertical boundary in the material behind
the centered FreshLine logo as the photo moves beneath it. The native navigation
bar already spans the window. FreshLine's horizontal `SafeArea` wrapped the
`ListView`, placing the scroll viewport 62 points inside each landscape edge.
UIKit's scroll-edge effect followed that viewport.

FreshLine now applies the same horizontal `SafeArea` to the iOS list rows. The
gradient and scroll viewport span the route, and the photo and actions keep
the original 62-point safe insets plus 20 points of authored padding on each
side. The bar still uses its default UIKit material, and native scrolling still
supplies the resting inset and moves content beneath the bar. Android keeps the
outer `SafeArea` with its top enabled.

## Ownership

- The FreshLine page owns the position of its `SafeArea`. Dart's existing
  `SafeArea`, `MediaQuery` and list layout already express both viewport and
  row geometry.
- Natively's existing `Scaffold` and primary-scroll designation offer the
  under-bar viewport and associate the selected native scroll view via
  `setContentScrollView(_:for: .top)`.
- UIKit owns the navigation bar, scroll insets, gesture and offset, and the
  scroll-edge effect. No new framework abstraction, ADR, capability, native
  property or ABI change was needed.

The existing Flutter 3.47.2 / Dart 3.13.2 inventories for
[Scaffold](phase_15e_bottom_body_extension_preimplementation.md#3-pinned-flutter-api-audit-and-semantic-precedent),
[ListView](../API_FIDELITY.md#primary-scroll-correction--2026-10-13) and
[AppBar](stage_2_native_app_bar_api_preimplementation.md#2-pinned-flutter-contract-and-complete-inventory)
still apply. The pinned `SafeArea` source has the same side defaults and
consumes the enabled insets from descendant media. UIKit's under-bar primary
scroll and scroll-edge material are intentional platform behavior under
ADR-0023 and ADR-0042. API admissions and deferrals stay as recorded in those
inventories.

## Comparison on iPhone 18 Pro Max, iOS 27.0

A standalone UIKit app used a default `UINavigationController`, a centered
custom title, a route gradient, the same photo and an automatic-inset vertical
`UIScrollView` associated with the top edge. One mode applied the horizontal
safe area to the scroll frame. The other kept a full-width scroll frame and
used the same insets on its content. The isolated Natively app reproduced
both arrangements through `Scaffold`, `AppBar`, `SafeArea` and `ListView`,
without FreshLine's badge rail, theme or onboarding navigation.

| Landscape case | Bar width | Scroll x / width | Photo x / width |
| --- | ---: | ---: | ---: |
| UIKit, inset viewport | 956 | 62 / 832 | 82 / 792 |
| UIKit, full-width viewport | 956 | 0 / 956 | 82 / 792 |
| Natively, outer SafeArea | 956 | 62 / 832 | 82 / 792 |
| Natively, SafeArea inside list | 956 | 0 / 956 | 82 / 792 |
| FreshLine before | 956 | 62 / 832 | 82 / 792 |
| FreshLine with SafeArea on rows | 956 | 0 / 956 | 82 / 792 |

The photo started at y121 and a real drag moved it to y21 behind the bar,
whose bottom was y78. Both UIKit cases reported automatic content insets of
78 points at the top and 20 at the bottom. FreshLine and the isolated Natively
cases exercised both landscape orientations. FreshLine scrolled to both
sign-in buttons and back to the resting position. Its photo and actions
returned to their original portrait geometry after rotation.

The screenshot comparison used mean RGB over y30–62 at the former viewport
edges. The left sample compared x58–60 with x64–66. The right compared x889–891
with x895–897. The table gives the largest difference between matching mean
channels on a 0–255 scale.

| Comparison | Inset viewport | Full-width viewport |
| --- | ---: | ---: |
| UIKit, same photo in matched landscape | 19.5–21.0 | 1.5–1.6 |
| Isolated Natively, both landscape orientations | 19.5–21.1 | 1.4–1.7 |
| FreshLine, both landscape orientations | 18.4–20.1 | 1.2–1.5 |

The wings outside the inset viewport had zero scroll-induced change. With the
full-width viewport, they changed by about 10 channel levels as the default
UIKit material responded to scrolling. The photo still ends at the row edges,
where the material blends into the surrounding gradient.

The FreshLine page passed scoped static analysis and 22 existing Dart tests
passed for safe areas, scroll padding and AppBar composition. Native evidence
is scoped to this simulator, dark appearance and completed rotations. Android
runtime, physical devices and older iOS releases were outside this run. The
existing FreshLine SDK snapshot and its overlay provenance were reused.

Apple documents the scroll view association and the system's edge treatment
for bars overlapping scroll content.
[UIKit content scroll view](https://developer.apple.com/documentation/uikit/uiviewcontroller/setcontentscrollview%28_%3Afor%3A%29)
and [Apple's UIKit design session](https://developer.apple.com/videos/play/wwdc2025/284/).
