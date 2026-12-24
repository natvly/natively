Use the [layout guide](/widgets/#choose-a-layout) to decide whether content can fit on screen. A reading list is a good place to add lazy rows, a native scroll indicator and a way back to the top.

## Choose a scroll view

| Content | Use | Decide before building |
| --- | --- | --- |
| A short form or mixed column | `SingleChildScrollView` | Build the content in one subtree. Let children size themselves along the scrolling axis. |
| Many rows | `ListView.builder` | Supply a finite item count. Use a fixed `itemExtent` only if all rows can use it at your supported text sizes. |
| Many tiles | `GridView.builder` | Give the grid a finite width and pick a delegate for fixed column count or maximum tile width. |

A regular vertical list or grid needs a finite viewport height. Inside a screen's `Column`, give it the remaining bounded height with `Expanded`. Inside another vertical scroller, prefer one scrollable for the whole screen. Shrink-wrapping a list can require measuring every row when its height is unbounded.

## Use a scroll controller to return to top

Create the `ScrollController` in `State`, attach it to one scrollable, and dispose it with the page. The example gives `Scrollbar` the same controller and uses `hasClients` before asking the list to return to the top. Its explicit list padding sets the horizontal inset, and `SafeArea` keeps the list clear of the surrounding bars. The platform draws its own scroll indicator.

Replace `lib/main.dart` with the sample. Scroll down and tap **Top**. Drag again while the list moves. A user gesture can interrupt the animation, so use its completion as a sign that the animation ended and read `offset` separately if you need the final position.

{{example:reading_list.dart}}

## Keep scrolling predictable during changes

Use stable item IDs for keys when rows can reorder. If you use `ListView.builder`, return each retained key's current index from `findChildIndexCallback` so the view can find that row after a move. See [Widget state and keys](/contracts/reconciliation/).

Add `keepsEndVisible: true` to a `ListView` or `GridView` when it should open at the end and stay there while the user is already at the end, such as in a message thread. Leave a user who has scrolled back where they are. A nonzero controller `initialScrollOffset` overrides the initial end position. Use `reverse` only when you also want to reverse the direction in which the list lays out items.

## Choose keyboard and safe-area behavior

On iOS, set `contentInsetAdjustmentBehavior: .never` to leave content insets unchanged while retaining primary scrolling. UIKit also supports `.automatic`, `.always` and `.scrollableAxes`. Omit the option to restore the route default. Android keeps its existing behavior.

When keyboard dismissal is set to `interactive`, UIKit supports reversible drag dismissal. Android dismisses when the drag starts. Choose `manual` to leave dismissal to explicit actions. On iOS, a compatible primary scroll view directly under the native route or scaffold can receive automatic bar insets. An explicit controller, shrink-wrapping, or an intervening layout wrapper can change eligibility. Check the [scrolling and keyboard reference](/contracts/supported-surface/#scrolling-and-keyboard) and verify your screen on its target host.

Next, [put a form in a scrolling body](/forms/) or [keep a list mounted across tabs](/tabs/).

## Choose a grid or child delegate

Use `GridView.builder` with `SliverGridDelegateWithFixedCrossAxisCount` when the number of columns is fixed. The [layout example](/widgets/#choose-a-layout) shows six items and three columns. Use `SliverGridDelegateWithMaxCrossAxisExtent` when tile widths should stay below a limit and the number of columns can change. `GridView.count` and `GridView.extent` offer the same choices for an explicit list of children.

Use `ListView.separated` to interleave dividers with lazy rows. Identify the data row with its own key and return its current data index if a row can move. Use `ListView.custom` or `GridView.custom` when you need to supply a `SliverChildDelegate` yourself. `SliverChildBuilderDelegate` builds widgets on demand, while `SliverChildListDelegate` starts with widgets you supply. Give lazy views a finite child count. The grid's child delegate supplies widgets, and its `SliverGridDelegate` supplies tile geometry.

Choose a supported curve such as `Curves.easeOut` for `ScrollController.animateTo`. `Curve` and `Cubic` also represent Dart timing values, but an arbitrary custom curve is not accepted by native scroll animation. Use `position` or `offset` only while the controller has a client.

## Anchor a message thread and reorder variable-height rows

Run this message history on iOS or Android. It opens near the last message. Tap **Append** while at the end to follow the new message. Scroll back a few rows and tap **Append** again. The view should stay where you were reading. Scroll to the end, flag the last row, then tap **Swap last two**. The flag should follow the message ID while those rows are retained.

The app supplies a finite `SliverChildBuilderDelegate.childCount` to `ListView.custom`. `findChildIndexCallback` maps each `ValueKey<int>` to its current index. Return null for a removed ID. Some rows have extra text, so the list measures their natural heights. Move durable state into your data model if a flag must survive a row leaving the retained range. The same index callback can be supplied directly to `ListView.builder`.

`ScrollView.keepsEndVisible` follows the end only while already there. An active drag, fling or explicit scroll command takes precedence. `ScrollController.initialScrollOffset` wins on first layout when nonzero. `reverse` changes layout direction and is independent of this option.

{{example:message_history.dart}}
