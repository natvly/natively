# Android Chat AppBar edge spacing

Pixel 9 Pro, Android 16/API 36, portrait LTR, 1280 × 2856 px at 3 px/dp,
dark appearance. Compare the collapsed **Chats** bar over the same full-width
192 px compact row. Gaps are from the full AppBar edges to the painted tonal
circles. Touch extents came from Android view bounds and are half-open pixel
intervals. Each of the three action targets measured 144 × 144 px (48 × 48 dp).

| Collapsed bar | Ellipsis circle start gap | Plus circle end gap | Options / Search / Plus target x ranges |
| --- | ---: | ---: | --- |
| Chat before | 12 px / 4 dp | 12 px / 4 dp | 0–144 / 992–1136 / 1136–1280 |
| Stock styled Material toolbar | 12 px / 4 dp | 24 px / 8 dp | 0–144 / 980–1124 / 1124–1268 |
| Chat after | 12 px / 4 dp | 24 px / 8 dp | 0–144 / 980–1124 / 1124–1268 |

The independent Android app used MDC 1.14.0's Expressive DayNight theme,
system palette, styled XML MaterialToolbar and collapsing container. It used
a filled-tonal MaterialButton as a native leading sibling, an ordinary Search
menu item and a filled-tonal MaterialButton action layout for plus. Chat
declares no Android connected group. Its iOS prominence declaration does
not apply to Android. MDC's optional circular navigation icon is a separate
ImageButton representation. Its target measured 168 × 168 px (56 × 56 dp).
The rich leading sibling keeps the configured button and menu anchor under
[ADR-0041](../adr/0041-appbar-leading-and-native-up-navigation.md#accepted-amendment--retained-native-leading-sibling-2026-11-02).

The filled circles are 120 px (40 dp) across and inset 12 px (4 dp) inside
their targets. The [pinned Expressive Toolbar style](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/res/values/styles.xml)
adds a 4 dp **parent** margin at the logical end. Omitting the explicit style
in the stock layout reproduced Chat's old geometry. Programmatic construction
resolved Toolbar padding and content insets but omitted the parent layout margin
in the ordinary assembly. The owning Android AppBar now applies that style's
margin to the retained Toolbar's row parameters. The existing integrated search
style supplies its own zero end margin, and clearing it restores the ordinary
margin. Android still allocates touch targets, menu items and RTL placement.

The regression failed before and passed after. It covers both layout
directions, installing and clearing integrated search and theme refresh. The
other 11 AppBar Search tests passed. Across 48 AppBar tests, the one subtitle
theme assertion also failed against the pre-change host with the same values.
The stock RTL layout mirrored both gaps. On the corrected Chat build, tapping
the three targets opened the Options menu, focused Search and opened the sign-in
sheet respectively.

The previous working Chat APK reproduced the baseline. A fresh build of the
current dirty example encountered a separate NavigationBar measurement error
with its local custom You icon. The repeatable before/after builds used a
plain You icon in their temporary copies. Both left Chat's AppBar
declarations and the repository example intact.
