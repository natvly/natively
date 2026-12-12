## Fundamental rule

A parent gives each child a range of allowed widths and heights. The child reports its size within that range, and the parent sets its position. For example, a `Row` positions its children next to one another, while `Center` puts its child in the middle of the available space.

## Why a widget is a different size

A width or height is a request. In this example, the outer `SizedBox` gives its child an exact width of 80. The inner box requests 100, so the visible blue box still ends up 80 units wide.

{{example:layout_constraints.dart}}

Use `Padding` to leave room around a child, and `Center` or `Align` to choose where it sits. To debug a surprising size, first find the parent that sets the maximum or requires an exact size.

## Share space in a row or column

In a `Row`, `Expanded` can give a label the horizontal space left after laying out an icon. In a `Column`, it fills the remaining height. The row or column needs a finite amount of space to share.

## Unbounded flex

A vertical scrolling list offers its content room to grow down the page. Inside a list row, an `Expanded` in a `Column` has no fixed height to fill. Let the column fit its children, or set a specific height on the row before using `Expanded`. The [list example](/widgets/#build-a-scrolling-list) uses `Expanded` horizontally, where a row has a finite width.

## Fit content in a sheet

Keep a short sheet simple. Use a scroll view for a form or list that could exceed the visible panel. On Android, users may need to expand a collapsed sheet to reach more content. Check [sheet sizes and scrolling](/contracts/native-sheets/#make-sheet-content-scrollable) before basing your UI on how tall the sheet looks when it first opens.

## Size a child in a bounded or unbounded parent

Use `ConstrainedBox` to add a minimum or maximum to what the parent allows. Try wrapping a `Text` in `ConstrainedBox(constraints: const BoxConstraints(maxWidth: 120), child: ...)` in the [adaptable profile](/adaptive-layout/). A long label wraps inside that width when its parent permits a narrow child. If the parent already requires 160, its tight constraint still wins.

Use `LimitedBox` when a child has a useful maximum only on an unbounded axis. For example, `LimitedBox(maxWidth: 120, child: SizedBox(width: double.infinity, height: 32))` gives a non-flex child in a `Row` a usable width. In a bounded parent `LimitedBox` leaves that bound in effect. Give decorative children a color or border to compare their geometry.

`Flex(direction: Axis.horizontal)` uses the same main and cross axes as `Row`; `Axis.vertical` uses the axes of `Column`. Change `VerticalDirection.down` to `.up` on a `Column` when children should be placed upward in order. It does not reverse the order of your data. Use `AlignmentDirectional` and `EdgeInsetsDirectional` when placement should follow the reading direction.

## Layout values

| Value | Use it to |
| --- | --- |
| `Size`, `Offset`, `Rect` | Describe width and height, displacement, or both position and extent. They carry geometry and do not lay out widgets by themselves. |
| `AlignmentGeometry` and `EdgeInsetsGeometry` | Accept either physical or directional values. Resolve directional values against `TextDirection` if you need physical coordinates in your own Dart calculation. |
| `StackFit` | Choose how the stack constrains non-positioned children. `loose` relaxes minimum constraints, `expand` fills the stack offer, and `passthrough` keeps it. Positioned children use their own insets and size. |
| `StackParentData` | A layout extension value used by the positioning widgets. Compose application overlays with `Positioned` or `PositionedDirectional`. |
