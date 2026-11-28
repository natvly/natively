# FreshLine Android compact AppBar surface

The onboarding route reproduced the gap using `AppBar(title: Logo())` and
`extendBodyBehindAppBar: true`. Its Android component theme supplies opaque
`#111c18` in dark and `#f7f8f7` in light. The comparison used the existing
Pixel 9 Pro AVD on Android 16/API 36 at 3 px/dp, with the camera cutout and
the same edge-to-edge Activity window. The independent XML reference used
MDC 1.14.0 Expressive `AppBarLayout` and its themed `MaterialToolbar`.

| Portrait 1280 × 2856 px | Outer bounds px | Inner toolbar bounds px | End margin |
| --- | --- | --- | --- |
| FreshLine before | (0,156)–(1280,348) | (0,156)–(1268,348) | 12 px / 4 dp |
| Stock MDC | (0,0)–(1280,348) | (0,156)–(1268,348) | 12 px / 4 dp |
| FreshLine after | (0,0)–(1280,348) | (0,156)–(1268,348) | 12 px / 4 dp |

Previously, Scaffold's outer SafeArea put the AppBar below the 156 px
(52 dp) status/cutout inset. The inner Toolbar painted within its own
ends, exposing the body through the native 4 dp margin. The stock outer
AppBarLayout covers both areas. The native row is 192 px (64 dp) high
in all three measurements.

The patched route matched the stock reference set to FreshLine's explicit
colors. In each mode, samples at x=4, 426 and 1277, y=53, 145, 162, 200 and
310 matched exactly. At x=4 and x=1277, the body color resumed below the
bar. At the 1080 × 1152 px portrait offer the same onboarding artwork
overflowed. A real touch swipe produced an identical 114 px (38 dp)
translation before and after the patch, confirmed by 736 matched art
samples per translation. The status and end samples stayed in the
toolbar color after the patch. The open route retained its Activity,
process and scroll position during dark → light → dark.

A separate app entry in the same window used the public compact AppBar
over blue. The omitted and cleared color both matched stock defaults
(`#141218` dark, `#fef7ff` light). Half-alpha red gave `#80007f` over
the status area, inner row and edge alike. Fully transparent gave the
body's `#0000ff` at all three. The stock source is
[MDC AppBarLayout](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/AppBarLayout.java)
and [toolbar styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/res/values/styles.xml).

Dart regression cases check the safe fitting width, full outer geometry,
explicit row height, body position, retained Search transitions and
earlier hosts. Native tests check physical side insets, logical end
margin in both directions, single alpha composition, clearing, malformed
payloads and the existing static fitting and Search paint. The FFI test
checks that the independent capability leaves measurement packets intact.

The fix reuses Scaffold's SafeArea contract, the AppBar envelope's scope
location, the static fitting node and the retained native AppBar. A
package-internal inherited value conveys the owned insets to that direct
AppBar. Dart owns the slot and offer. Android owns the painted surface,
native row, directions, interaction and system icon foreground.
See [ADR-0063](../adr/0063-appbar-component-theme.md#android-compact-scaffold-surface).
