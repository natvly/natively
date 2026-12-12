# Android New Chat sheet corner clipping

In the recorded Chat drag, the exposed top area is the dimmed presenter.
The red rectangular Scaffold extended outside the panel's changing curved
top corners. In an API 36 probe at panel y=125 px, Material reserved 31 px
of status padding inside the panel. With a screenshot of the held drag,
271 red pixels were outside the left side of Material's path. Enabling
Android outline clipping alone left the count unchanged.

## Implementation

The sheet fragment reuses the route's pre-draw observer and the existing
`NativelyViewGroup` path clip. Its private geometry adapter projects the
current MaterialShapeDrawable path from the panel into route-view
coordinates. It uses the drawable's corner interpolation and follows
native offsets and transforms. Stable geometry keeps the existing clip
and does not invalidate the view again. The adapter clears the clip on
view teardown or if the native shape is absent.

Material retains the shape, background, drag, insets, settlement and Back.
Android controls the system bars. The clip affects only drawing inside
the route viewport and keeps Dart frames, reported extent and the stock
drag handle's ownership. No extra container, rendering path, gesture
listener or ABI field is needed.

[Navigation ADR](../adr/0023-native-navigation-and-routing.md#android-sheet-content-follows-the-material-shape)
and [pinned Material shape implementation](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/shape/MaterialShapeDrawable.java)
describe the boundary and the native path source.

## Verification

The actual unmodified red Chat route on Pixel 9 Pro/API 36 measured 2856 px
at full. Both system strips matched the red body. A real held drag at
y=125 px left zero red pixels among 1109 and 1112 sampled points outside
the left and right corners. The dimmed presenter above remained
`#AAA8AD` in light appearance. The point samples leave a margin around
the path's raster edge.

A disposable Chat build switched its Android stop from full to content
and retained the same red Scaffold. It opened at y=1767 px with height
1089 px, including the existing 72 px bottom navigation inset. The body
and bottom strip stayed red as system appearance changed. The status
region retained the dimmed presenter in light and dark. The close button
returned to Chats.

The focused Counter Android test holds a native drag and compares both
corners against an independent region made from the Material drawable.
It verifies visible red inside the sheet and excludes red beyond a
four-pixel guard for the integer region and GPU rasterization. The other
sheet tests exercise fitting, native scrolling, resizing, explicit stops,
stock sizing, appearance and dismissal.

The corner test detected 299 red pixels beyond the left corner on the
previous commit running on API 24. The three configured sheet tests
passed on API 24 and API 36 after the fix. Four of five stock sheet tests
passed on API 36. The fifth timed out waiting for the keyboard after a
system appearance change, which also occurs on the pre-fix baseline.

The test-only probes and APKs are disposable. The user-authored Chat
sources and recording remain in place.
