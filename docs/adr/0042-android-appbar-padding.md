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

## Accepted amendment · Standard Android title and trailing action spacing

Coordinating review approved `titleSpacing` and `actionsPadding` on `AppBar`
and `AppBarThemeData` on 28 November 2026. Resolve each field independently
from explicit instance, nearest selected component theme, then current native
defaults. `titleSpacing` is a finite nonnegative logical distance used for the
start and end margins of the standard Android Toolbar's native title.
`actionsPadding` accepts finite nonnegative `EdgeInsetsGeometry`, resolved in
the bar's direction around its retained `ActionMenuView`, including overflow.
Explicit zero is an override. Clearing one field restores its own current
native default. Compact row start/end padding remains independent.

The native title margins do not add a fixed gap to a composed title, override
native centering, or replace the Toolbar's existing content insets. The menu
margins participate in native width and intrinsic height fitting. MDC retains
ownership of menu affordances, gravity, minimum target size, and bar assembly.
An expanded Android bar and UIKit retain platform geometry. This amendment
covers the standard Android toolbar and its corresponding fitting record.

AppBar intrinsic capability 7 projects the fields through the same mounted
and detached `NativelyAppBar` setters. Its additive NATM/NATR v29 AppBar record
preserves the v28 fields and adds five f64 logical lengths in title, action
start, top, end, bottom order. Absent lengths use `-1`. The four action lengths
are present or absent together. Old hosts receive existing fields only.
Capability 7 with no new options keeps existing request formats. The
response record shape is unchanged.
