# Android standalone Chat chrome

## Menu anchors

In the supplied recording, the leading Options action opened Read all and
Select all on the trailing side. The API 24 reproduction located the native
Options button at x=0–112 and the popup rows at x=832–1056. The host was using
the whole Toolbar as the anchor. Unlike a trailing action, the Toolbar's
ordinary leading ImageButton has no native menu-item ID.

The Android host now resolves that existing ImageButton from its Toolbar
navigation drawable. Existing hosted and trailing actions keep their own
views. The Compose presenter uses the native anchor's existing visible
window bounds and retains its placement and dismissal policy.
[ADR-0047](../adr/0047-appbar-application-native-menus.md#scoped-android-coordinate-correction-and-acceptance--5-november-2026)

On the existing Pixel 9 Pro Fold, actual taps opened the leading and
trailing menu rows and each row fired its own callback in both directions.
The measured popup bounds followed the tapped native anchor.
With the unchanged ChatHome on Calls, the native Options button center was
x=88 and both actual popup rows occupied x=30–303. Selecting Read all
dismissed the menu and the Calls body remained visible.

| Direction | Action | Anchor center x | Popup x range |
| --- | --- | ---: | ---: |
| LTR | Leading | 88 | 30–371 |
| LTR | Trailing | 1997 | 1711–2046 |
| RTL | Leading | 1987 | 1705–2046 |
| RTL | Trailing | 78 | 30–365 |

![Native toolbar anchors in LTR above and RTL below, with leading on the left and trailing on the right in each evidence row](phase_15_navigation_bar_evidence/android-37-appbar-anchors.jpg)

## Bottom edge

The supplied dark screenshot shows the gesture strip following the
Scaffold body surface below the Material bar. The standalone Dart
NavigationBar had placed its bottom SafeArea outside the measured native
view. Dart now reserves the effective local bottom inset inside the offered
bar length. BottomNavigationView applies it as native bottom padding and
its ordinary background reaches the screen edge. An ancestor that consumes
the inset supplies zero. Dart still owns body and slot geometry, and
Material still owns the destination layout, label policy, and painting.
[Android edge-to-edge guidance](https://developer.android.com/develop/ui/views/layout/edge-to-edge)

On the existing Pixel 9 Pro Fold, Android API 37, the stock Material 1.14.0
reference and the same ChatHome file both laid out destination controls at
y=1918–2074 on the 2152-pixel viewport. The stock bar measured 78 pixels
of native bottom padding, equal to the window navigation inset. Chat and
stock had matching surface samples above and inside that region in both
appearances. At x=100, pixels at y=1950, 2050, 2080, 2110, and 2144 were
`#F3EDF7` in light mode and `#211F26` in dark mode. The body above the bar
had its distinct color on both. The Dart regression verifies the offered
height and the removal of padding on the retained view when the local
inset becomes zero.

![Chat beside the stock Material reference in light and dark appearance](phase_15_navigation_bar_evidence/android-37-edge-continuity.jpg)

## Pinned destination surface

Verified the complete Flutter NavigationDestination constructor and
public properties at Flutter 3.47.2, Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
[Pinned Flutter source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar.dart)

| Flutter field | Natively classification and deviation |
| --- | --- |
| `key` | Admitted as ordinary Widget configuration. Destination positions belong to the retained native bar. |
| `icon` | Admitted for a default-styled `Icon.adaptive` with a bundled Material glyph and an SF Symbol. Arbitrary Flutter Widget subtrees and per-icon size, color, semantics, text direction, text scaling, or weight are outside this mapping. The native bar supplies sizing and appearance. |
| `selectedIcon` | Admitted with the same icon restrictions and the existing native capability requirement. Null reuses the ordinary icon. Native iOS Search keeps its UIKit image. |
| `label` | Admitted as a required nonempty string for the visible native title and its accessibility name. Each platform controls visual label presentation. |
| `tooltip` | Outside the admitted common API. Android Material can use a nonempty native menu-item tooltip or the title fallback. Its public native mapping falls back to the title for an empty string. Flutter uses the empty string to suppress the tooltip, and UIKit has no equivalent per-tab tooltip property. |
| `enabled` | Admitted for standalone NavigationBar, with true as the default. Paired destinations must be enabled. |

Flutter's `labelBehavior` is a bar-level property. This Android build uses
Material's automatic label policy, which in the five-destination check showed
the selected title and kept every destination's accessible name. Natively
currently exposes no label-policy override. Android offers native label
visibility modes, while iOS retains UIKit's placement and label policy.
[Material item behavior](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/navigation/NavigationBarItemView.java)
[UIKit tab item](https://developer.apple.com/documentation/uikit/uitabbaritem)
