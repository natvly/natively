Add a native search entry to an `AppBar` and filter a small note list as the user types. This pattern keeps search presentation and keyboard behavior in the platform control while your app builds the results.

## Search titles and select a result

Keep an `AppBarSearchController` in page state. Set `AppBar.search` to an `AppBarSearch` with either `resultsBuilder` for query-driven composition or `results` for a widget that manages its own query subscription. The example uses `resultsBuilder`, returns a message for no matches, and closes the active search after a result is selected.

Replace `lib/main.dart` with the sample. Open Search, enter **train**, select **Train times**, then open Search and try a query that matches nothing.

{{example:search_notes.dart}}

## Choose how search opens

Start with the adaptive entry and automatic placement. Android can use a separate search row, and UIKit chooses the presentation for the current OS. `AppBarSearchPlacement.appBar` can integrate the entry into Android's toolbar. UIKit can still use a separate row for an explicit field. Test that your app title and entry remain visible at narrow widths. For an app-owned trigger with `entry: AppBarSearchEntry.none`, check `controller.isAttached` before requesting `open()`.

A standalone `SearchBar` is outside the application import. Use an ordinary `TextField` for an in-page search field. Use [NavigationDestination.search](/contracts/navigation-bar/#use-navigationdestinationsearch) for a native tab launcher with an app-owned fallback.

## Decide how long results live

By default the results subtree unmounts when native dismissal is complete. Use `retainResultsOnClose` when reopening needs to preserve its state. Keeping results mounted also keeps your own resources active, so handle search requests and subscriptions in the appropriate state lifecycle. Dispose the controller when the owning page is removed. An attached controller cannot be shared between search owners.

Filter small in-memory lists in the builder. For a remote search, manage asynchronous work outside the builder and discard results for out-of-date queries. The app bar owns native search. For an ordinary field in a form or page body, [use a `TextField`](/forms/).

Next, [combine screens with tabs](/tabs/) or [test the close and reopen sequence](/test-your-app/#run-the-native-interactions).
