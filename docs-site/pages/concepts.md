## Compose widgets and update state

Widgets describe what to display. Natively keeps an element for each mounted widget, so it can reuse that part of the screen and preserve its `State` across compatible updates. Give rows a `ValueKey` based on their data ID if they can move, so state follows the item when the list is reordered. In the [counter](/getting-started/#write-a-counter), the widget describes the screen and its state stores the count.

Make state changes inside `setState` so the widget rebuilds with the new value. Release controllers and listeners you create when the matching state is disposed.

## Understand who owns the UI

Your Dart widgets determine where content goes. For example, a parent gives its text a maximum width, and the text can wrap within that width. UIKit and Android draw the controls and handle interactions such as scrolling, text selection and Back gestures. See [Layout and constraints](/contracts/layout/) for sizing examples.

Use controllers to issue explicit application commands. For example, observe a scroll offset for display, but only call `jumpTo` when the application actually intends to move the viewport. Continually writing the last observed offset during a drag interferes with the native interaction.

## Read the environment

`runApp` makes window measurements and text direction available to your app. Use `MediaQuery.sizeOf(context)` for the window size and `MediaQuery.viewInsetsOf(context)` to check how much space the keyboard obscures. Use `SafeArea` for content that needs to clear system bars or a display cutout. Check whether the surrounding `Scaffold` or scroll view already adds that spacing.

## Reload, restart and observe errors

Use hot reload to try Dart edits while preserving compatible widget state. Use hot restart when you want to reset the app and its native views. The framework logs errors it catches, and `setFrameworkErrorObserver` lets your app receive them as well. `runApp` can throw during startup checks. When it returns, the first screen still needs to mount.

See [Widget state and keys](/contracts/reconciliation/) and [Reload and app errors](/contracts/runtime-lifecycle/#framework-error-reporting) for details.

## Share a setting across widgets

`ValueNotifier` is a `ChangeNotifier` that notifies listeners when a new `value` differs from the old value. Read it through `ValueListenable<T>` when a consumer only needs the value and the `Listenable` contract. If State owns the notifier, attach the listener once, then remove it and dispose the notifier with the page. Use a new value when updating a collection. Mutating a list in place does not assign a new value.

An `InheritedWidget` supplies a value to descendants through a `BuildContext`. Read it with `dependOnInheritedWidgetOfExactType` from a descendant's `build`. Return true from `updateShouldNotify` when the exposed setting changes. The reading-density example combines that dependency with local row state. Mark **maps** read, tap **Swap articles**, then change density. The spacing changes across rows and the read state stays with **maps** because the row has a `ValueKey` made from its stable ID.

{{example:shared_settings.dart}}

See [Widget state and keys](/contracts/reconciliation/#keep-state-with-the-right-item) for choosing where the key goes. `InheritedModel` goes further by letting descendants depend on individual aspects of one inherited value. The example uses one setting and one notification decision.

## Subscribe to one InheritedModel aspect

When one scope supplies independent values, use `InheritedModel.inheritFrom` with an aspect if a descendant only needs one value. `updateShouldNotify` first says whether anything changed. `updateShouldNotifyDependent` checks which changed values each descendant asked for. Reading without an aspect subscribes to the whole model.

Run this example and toggle density and detail visibility separately. Each label subscribes only to its own aspect, so changing density does not send a detail notification. Keep the model above the participating widgets rather than assigning every setting its own global variable.

{{example:settings_aspects.dart}}
