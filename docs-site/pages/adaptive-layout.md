Start with the [contact row](/widgets/) to learn how constraints flow through a tree. Then let a full screen adapt to the space its window actually has.

## Adapt to the window

Read `MediaQuery.sizeOf(context)` from a widget inside `NativeApp`. Use the width to make a layout decision. A tablet in split view can have the same available width as a phone, so the profile example uses a 600-unit breakpoint for its content rather than choosing by device model. `ConstrainedBox` limits the content width in an expanded window.

Replace `lib/main.dart` in a generated app with this example. Narrow the window until the sections stack. Widen it past 600 units and the sections take equal shares of a row. The sections are stateless. If a section contains an editor or another stateful control, keep its data above the layout switch so changing its parent from `Row` to `Column` preserves the user's work.

{{example:adaptive_profile.dart}}

## Work with bars and the keyboard

Use `Scaffold` to reserve space for ordinary top and bottom bars. Wrap content that needs to clear a cutout or a system bar in `SafeArea`. Use the `MediaQuery` in the body for the remaining insets after the scaffold has handled its own bars. Avoid adding a second manual inset around a `SafeArea` or a list that already consumes the same padding.

### Choose the right inset

All three accessors return four edge distances in logical pixels from the closest `MediaQuery`.

| Accessor | What it measures | When to use it |
| --- | --- | --- |
| `MediaQuery.paddingOf(context)` | Remaining safe-area padding at this point in the tree | Manually keep content clear of system bars, a cutout, or the home indicator. `SafeArea` reads this by default. |
| `MediaQuery.viewPaddingOf(context)` | Safe-area padding independent of keyboard occlusion, within the current scope | Keep a safe-area gap stable as the keyboard opens and closes. For the bottom edge, `SafeArea(maintainBottomViewPadding: true, child: ...)` does this for you. |
| `MediaQuery.viewInsetsOf(context)` | Edge regions fully covered by system UI, usually the bottom region covered by a docked keyboard | Measure the obstruction when implementing custom keyboard avoidance. |

At the native window, each edge's `padding` is `max(0, viewPadding - viewInsets)`. If the bottom safe-area gap is 34 and a docked keyboard covers 300 logical pixels from the bottom, `viewPadding.bottom` is 34, `viewInsets.bottom` is 300, and `padding.bottom` is 0. Descendants can see different values once an ancestor consumes an inset.

`Scaffold` normally reduces the body's available height for the keyboard. Apply keyboard clearance once, where your layout owns it. An overlaid bottom action needs matching content padding if it would otherwise cover the last item. See [the profile form](/forms/#keep-fields-reachable) for a scrollable body that adapts to the shorter viewport.

## Check reading direction and text size

Use `AlignmentDirectional`, `EdgeInsetsDirectional` and `PositionedDirectional` for positions that should follow reading direction. Use physical left and right when the position is tied to the screen, such as a fixed map legend that stays in the same corner in either language.

Test the layout with longer labels and raised system text size. Natively uses a platform text-scale factor. Exact scaling across text styles can differ across iOS and Android. Let important labels grow or wrap. Use ellipsis for identifying labels only when the full value is available elsewhere.

Next, [make a collection scroll](/scrolling/) or [choose app colors](/theming/).
