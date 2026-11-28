# Android AppBar title spacing and action padding

AppBar and AppBarThemeData now expose `titleSpacing` and `actionsPadding`
on a standard Android Toolbar. Each field resolves independently from the bar,
the selected component theme, then the current native style. The native title
uses its public horizontal margin setters. The native trailing menu uses the
four margins of its retained layout parameters. Composed titles remain app
content. Native centering, content insets and overflow remain authoritative.

Existing abstractions inspected were `NativelyAppBar`, `Toolbar.LayoutParams`,
the mounted AppBar projection and `StaticAppBarMeasurementRequest`. The four
logical action edges travel as one complete value through both fit and mount.
AppBar intrinsic capability 7 introduces NATM/NATR v29 only for the new fields.
Existing logical outer row padding remains independent and keeps its v28
encoding when used alone. Older native hosts receive no new properties. UIKit
and expanded Android bars retain their native geometry.
[Accepted decision](../adr/0042-android-appbar-padding.md#accepted-amendment--standard-android-title-and-trailing-action-spacing)

## Verification

The public fixture ran on the existing Pixel 9 Pro emulator, Android API 36,
1280 × 2856 px at density 3. Measurements are actual accessible bounds in px.

| State | Title X range | Trailing action X range | First body Y |
| --- | ---: | ---: | ---: |
| Native default | 48–468 | 1004–1268 | 348 |
| Themed `26` and `8/3/15/7` directional padding | 78–498 | 959–1223 | 354 |
| Explicit title `0`, inherited action padding | 48–468 | 959–1223 | 354 |
| Themed title only | 78–498 | 1004–1268 | 348 |
| Both options in RTL | 782–1202 | 57–321 | 354 |
| Both cleared | 48–468 | 1004–1268 | 348 |

Actual taps advanced each phase. The trailing action retained its 144 px
touch height and incremented its counter exactly once after clear. A separate
build paired the same new Dart declaration with the real preceding native
host. The old host retained stock title, action and body bounds in every LTR
phase, mirrored stock placement in RTL, and delivered the trailing action.

All 1,532 widget, 197 FFI, 333 layout and 24 Android focused native tests
passed. Tests include exact v29 framing, preservation of v28 bytes, native
height fitting, mixed/incomplete rejection, retained widget identity and
version 5/6 projection. The isolated Android build excluded the existing
uncompilable debug navigation probe and its dependent instrumentation source.

Flutter 3.47.2 / Dart 3.13.2 revision
`d3b14c876900e553bc736ca19295fc09e3853e8e` supplied the independent geometry
oracle. Flutter's whole middle gap and trailing wrapper are distinct from
Android's native title margins and action-menu fitting. The remaining AppBar
constructor and theme fields retain their classifications in the
[pinned audit](appbar_phase15_readiness.md).
