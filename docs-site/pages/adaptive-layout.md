Start with the [contact row](/widgets/) to learn how constraints flow through a tree. Then let a full screen adapt to the space its window actually has.

## Adapt to the window

Read `MediaQuery.sizeOf(context)` from a widget inside `NativeApp`. Use the width to make a layout decision. A tablet in split view can have the same available width as a phone, so the profile example uses a 600-unit breakpoint for its content rather than choosing by device model. `ConstrainedBox` limits the content width in an expanded window.

Replace `lib/main.dart` in a generated app with this example. Narrow the window until the sections stack. Widen it past 600 units and the sections take equal shares of a row. The sections are stateless. If a section contains an editor or another stateful control, keep its data above the layout switch so changing its parent from `Row` to `Column` preserves the user's work.

{{example:adaptive_profile.dart}}

## Work with bars and the keyboard

Use `Scaffold` to reserve space for ordinary top and bottom bars. Wrap content that needs to clear a cutout or a system bar in `SafeArea`. Use the `MediaQuery` in the body for the remaining insets after the scaffold has handled its own bars. Avoid adding a second manual inset around a `SafeArea` or a list that already consumes the same padding.

`MediaQuery.paddingOf(context)` reports available safe padding. `viewInsetsOf(context).bottom` describes keyboard obstruction, which is a separate measurement. `Scaffold` normally reduces the body's available height for the keyboard. An overlaid bottom action occupies space above the body and needs matching content padding if it would otherwise cover the last item. Check [the profile form](/forms/#keep-fields-reachable) for a scrollable body that survives the shorter viewport.

## Check reading direction and text size

Use `AlignmentDirectional`, `EdgeInsetsDirectional` and `PositionedDirectional` for positions that should follow reading direction. Use physical left and right when the position is tied to the screen, such as a fixed map legend that stays in the same corner in either language.

Test the layout with longer labels and raised system text size. Natively uses a platform text-scale factor. Exact scaling across text styles can differ across iOS and Android. Let important labels grow or wrap. Use ellipsis for identifying labels only when the full value is available elsewhere.

Next, [make a collection scroll](/scrolling/) or [choose app colors](/theming/).
