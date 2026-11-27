# ADR-0042 amendment · Android AppBar horizontal padding

The owner approved independent, nullable logical start and end overrides on
`AndroidAppBarStyle` on 27 November 2026. The fields are `double? startPadding`
and `double? endPadding` in dp. Values are finite and nonnegative. Each null
side keeps the active style's padding in its original native placement.
An explicit side replaces that style's padding and places the replacement on
the outside of the compact content row, so it also includes the rich leading
sibling. An explicit zero clears padding on that side. The toolbar's own
content insets, parent margins, button insets, collapse, overflow and
touch-target sizing remain native. The separate Search row and expanded
title use their existing layout. There is no effect on iOS or Android hosts
with static AppBar measurement capability below 6.

The mounted Android AppBar and its detached native fitting already share
`NativelyAppBar`. Both apply the overrides on the row and re-resolve defaults
from the current ordinary or integrated Search style when it changes. Dart
owns widget configuration and the outer slot. Android owns relative row
placement and child fitting. The admitted Flutter AppBar constructor remains
classified by the existing pinned inventory. These Android fields are
Natively extensions with no claim to Flutter `actionsPadding` or
`titleSpacing` semantics.

Android static AppBar capability 6 adds nullable double mutation properties
`appBarStartPadding` and `appBarEndPadding`. It also adds NATM AppBar request
version 28, which extends the version 21 record with two little-endian f64
values in start/end order. `-1` carries null. Other values must round to valid
Android padding pixels, with space for both sides inside the native signed
measure-spec integer range. The response has the existing record shape with
version 28. Unpadded requests retain the existing wire versions. Old hosts
receive neither property and retain their native spacing.
