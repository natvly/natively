# AppBar icon verification, 2026-11-29

## iOS

The FreshLine Notifications button was a plain `IconButton` with explicit
`IOSBarItemStyle.standalone`, a shared background, foreground and border, and
an SF bell at 21 pt. The border selected a configured `UIButton`, which the
host placed in `UIBarButtonItem.customView`. The screenshot showed the
button's inner stroke and UIKit's outer glass. A stock custom-view control
reproduced the two surfaces. The stock system counterpart used the same
image and tint in a plain `UIBarButtonItem` with `sharesBackground = false`.
See [UIKit navigation bar customization](https://developer.apple.com/documentation/uikit/customizing-your-app-s-navigation-bar).

| Dark appearance, iOS 26.4, 3× | Painted outer bounds | Painted bell | Accessibility frame |
| --- | --- | --- | --- |
| FreshLine before | 169 × 132 px | 58 × 63 px | 48⅓ × 36 pt |
| FreshLine after | 132 × 132 px | 58 × 63 px | 36 × 36 pt |
| Stock standalone, 21 pt medium scale | 132 × 132 px | 58 × 63 px | 36 × 36 pt |

The before image also had an inner stroke spanning 143 × 106 px. The
after and stock images showed only UIKit's outer surface. Painted bounds
are screenshot extents measured against the toolbar background. The
accessibility frame is reported separately. XCUITest verified hittability
and activation. The exact current FreshLine `IconButton.outlined` with
`fixedSize: Size(48, 48)` also matched the stock paint and accessibility
frame in an uninstrumented dark-mode build. The original declaration was
compared before and after in light and dark mode.

A runtime fixture checked the wrapped leading and unwrapped trailing
buttons, both with `customView == nil`, beside an existing system action.
The same native items survived glyph and style changes and disable/re-enable.
Physical taps covered both slots, the neighbor and a body button. A real
`TextButton.icon` AppBar menu opened, dispatched its action and closed
once. Dart tests cover descriptor identity, grouping, the diagnostics,
the older-host tint projection, and Android and body behavior. Native
verification here covers iOS 26.4.

Dart resolves the current glyph and callback. The existing AppBar slot and
descriptor select a system item, including through non-layout wrappers.
UIKit supplies the surface, dimensions and transient feedback. The
[ADR](../adr/0038-adaptive-native-icons.md) records the unavailable callback
and content paths. The [menu guide](../NATIVE_MENUS.md) shows the admitted
text-bearing trigger for a callback-controlled AppBar menu.

## Android

The exact current FreshLine outlined bell declaration ran in a retained
trailing slot beside a second 48 dp icon action on an API 37 Pixel 9 Pro Fold
emulator in compact posture and dark mode at 3 px/dp. The comparison used a
separately assembled MaterialToolbar with the same width, neighboring
action size, MDC 1.14.0 Expressive outlined style, colors, glyph and
centering. The toolbar parents differed in vertical placement.
See [MDC button styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/button/res/values/styles.xml).

| Requested fixed size | Laid-out button and hit rect, both toolbars | Painted outline, both | Action menu width, both |
| --- | --- | --- | --- |
| Omitted | 144 × 144 px (48 × 48 dp) | 120 × 120 px (40 × 40 dp) | 288 px (96 dp) |
| 48 dp | 144 × 144 px (48 × 48 dp) | 120 × 120 px (40 × 40 dp) | 288 px (96 dp) |
| 56 dp | 168 × 168 px (56 × 56 dp) | 144 × 144 px (48 × 48 dp) | 312 px (104 dp) |
| Cleared | 144 × 144 px (48 × 48 dp) | 120 × 120 px (40 × 40 dp) | 288 px (96 dp) |

The same native view persisted through all four states. The outlined
style kept a 4 dp inset on each edge. The configured icon was 21 dp
(63 px) and its painted glyph measured 41 × 50 px in every state. Real
pointer taps just inside both horizontal hit edges invoked the action.
A tap immediately outside its left edge did not. At 56 dp, the menu
widened by 8 dp and the neighboring action's horizontal position stayed
fixed. Clearing restored the original geometry. This path required no
Android framework change.
