# Android Notifications title fade

The FreshLine recording shows a large Notifications title switching to the
compact label while the payout row is still moving. In the unchanged app,
the large and compact labels stayed at full contrast during a held drag.
The stock Material 3 Expressive app faded both labels around the same
handoff. This reproduced with the same display, app bar and list setup on
the Pixel 9 Pro emulator, Android 16 / API 36, at 1280 × 2856 px and 3 px/dp.

## Source and ownership

The Android host was putting the resolved label color into an Android
`ForegroundColorSpan`. Material sets a base text color and then
calculates its current opacity from the native collapse fraction. The
span replaces the resulting ARGB when the layout draws. An opaque span
therefore hides the native fade even though the component still changes
the title position and size at its normal threshold.
[Material opacity calculation](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/internal/CollapsingTextHelper.java).
[Android foreground span](https://developer.android.com/reference/android/text/style/ForegroundColorSpan#updateDrawState(android.text.TextPaint)).

Dart still resolves the label and its style precedence. The existing
Android AppBar owner applies the whole-label color to Material's
expanded and collapsed paint, while typography stays in text spans.
Clearing an override uses the current AppBar title fallback or the native
collapsing subtitle style. MDC owns the fade, threshold, layout and
scrolling. The mutation shape is unchanged.
[ADR-0054 paint mapping](../adr/0054-android-collapsing-appbar-paint.md).

## Rendered comparison

The uninstrumented FreshLine build entered Notifications from the real
workspace. The stock app used MDC 1.14.0, a pinned MaterialToolbar, a
single-row AndroidX NestedScrollView and the same scroll flags. A
test-only stock run gave its MaterialToolbar the app's 15 dp start and end
padding. This removed the authored 45 px horizontal difference from
the compact-title comparison. The row wraps on two lines in FreshLine
and one line in the stock fixture on this viewport. Its top edge is the
position marker in both.

The driver sent the same screen coordinates for DOWN, successive MOVEs,
a first hold, further movement, a second hold and UP. A full collapse and
reverse swipe followed. All 114 events had the same type and coordinates
in each run. Relative to the original app, the stock and fixed input
timestamps differed by at most 14 and 6 ms respectively, with a 3 ms
95th-percentile difference in both comparisons. Video analysis matched frames by the measured
payout-row displacement and compared 95th-percentile title ink contrast
against the surrounding surface. The screen recorder uses variable frame
intervals, so the analysis is a geometry and paint comparison.

| Payout-row displacement from expanded | Stock light | Before light | Fixed light |
| --- | ---: | ---: | ---: |
| 50 px | 104 | 226 | 104 |
| 82 px | 29 | 226 | 27 |
| 94 px | 0 | 225 | 0 |
| 98 px | 10 | 225 | 10 |
| 154 px | 146 | 225 | 147 |

Across the 13 intermediate offsets shared by those captures, the median
difference from stock fell from 187 to 1 on the 0–255 luma scale. The
expanded and compact title heights were 84 and 52 px. All three reached a
186 px full displacement and returned to the starting row. The final
FreshLine build also faded correctly through the live switch to dark.
Its native Up action returned to Overview.

The wire test sends explicit title and subtitle colors and checks that
the actual collapsing labels retain size spans without paint spans. It
fails on the original host. The focused paint test checks translucent
foregrounds, equal-character updates, clearing, both title sizes, live
theme reconstruction and retained toolbar identity.

Six focused framework tests and four corresponding vendored-host tests
passed. The older whole-toolbar pixel harness reported the same 3,838
pixel difference in its first unstyled case on the original and patched
API 36 builds. The frame comparison above uses the actual affected route
and a separately assembled stock app.
