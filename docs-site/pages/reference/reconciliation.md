## Keep state with the right item

Give a list item a `ValueKey` based on its data ID when the item can move. For example, use `ValueKey(task.id)` when building each task row. A key based on the row number would follow the position when items are reordered.

## Update a mounted widget

Store changing values in `State` and call `setState` when they change. Keep the same widget type and key when you want compatible state to survive a rebuild. Release controllers and listeners you create when the state is disposed.

After an asynchronous call, check `mounted` before updating state. See this pattern in the [sheet example](/contracts/native-sheets/#open-a-sheet-and-return-a-result).
