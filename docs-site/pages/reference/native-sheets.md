## Start with native defaults

Pass `const NavigationPresentation.sheet()` to a route to show a temporary panel over the current screen. Open the sheet from a normal page. iOS opens at the large stop by default. Android uses the app's Material theme and its default opening size.

## Open a sheet and return a result

Push a `NativePageRoute<T>` to show a sheet directly. For a sheet reached by path, use the same `presentation` on a `NativeRoute<T>` and call `Navigator.pushPath<T>`. In this example, tapping **Choose 42** returns the number to the screen that opened the sheet. Dismissing the sheet with Back or a gesture returns `null`.

The example requests a partially open sheet on iOS and a fully open sheet with a drag handle on Android.

{{example:modal_sheet.dart}}

## iOS options and versions

Use `IOSSheetOptions.detents` to set the heights at which the sheet can stop. Start with `IOSSheetDetent.medium` and `IOSSheetDetent.large`. To request a partially open sheet, include `medium` and make it the `initialDetent`. UIKit may skip the medium stop in a compact-height window.

On iOS 16 and later, you can also request a height or a fraction of the available space. On iOS 15, a list with custom stops opens as one large sheet. Use the system stops if the same sizing behavior matters on iOS 15.

## Android options

Use `AndroidSheetOptions.initialState` to open the sheet collapsed, expanded, or half expanded. To use `halfExpanded`, set `fitToContents: false`. For a collapsed sheet, `peekHeight` controls how much is visible before the user expands it. Set `showDragHandle: true` to provide a visible handle and use `accessibilityPaneTitle` to name the panel for assistive technology.

## Make sheet content scrollable

Place long content in a list or scroll view so it remains reachable on a small display. Try the sheet with the keyboard visible and with large text. A collapsed Android panel may show only the top of your content until it is expanded. Keep important actions reachable by scrolling or expanding the panel.

## Change options

Set options before opening the sheet. To show it with different options, close it and open a new route. To keep the platform's regular defaults, leave its options unset. Use `dismissible: false` to block user dismissal when appropriate, and provide an explicit action that closes the sheet through the navigator.

## Choose a different presentation

For an interface that should stay visible while the user interacts with the page, put it in the page itself. For a sequence of screens that need their own Back navigation, use page routes. The sheet API covers one modal panel over an existing page.
