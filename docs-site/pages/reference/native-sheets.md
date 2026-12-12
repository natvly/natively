## Start with native defaults

Pass `const NavigationPresentation.sheet()` to a route to show a temporary panel over the current screen. Open the sheet from a normal page. iOS opens at the large stop by default. Android uses the app's Material theme and its default opening size.

## Open a sheet and return a result

Push a `NativePageRoute<T>` to show a sheet directly. For a sheet reached by path, use the same `presentation` on a `NativeRoute<T>` and call `Navigator.pushPath<T>`. In this example, tapping **Choose 42** returns the number to the screen that opened the sheet. Dismissing the sheet with Back or a gesture returns `null`.

The example opens at content height and adds native drag handles. On older
hosts it opens using native defaults.

{{example:modal_sheet.dart}}

## iOS options and versions

Configure UIKit with `IOSSheetOptions.detents` and `initialDetent`. A
short iOS picker can open at its content height and expand to large.

```dart
final iosPicker = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: const [.content, .large],
    initialDetent: .content,
    prefersGrabberVisible: true,
  ),
);
```

Android uses its defaults for that presentation. UIKit also offers
`.medium` on iOS 15 and later. It can become inactive in compact height.
Content, fixed and fractional detents use custom UIKit detents on iOS 16
and later. On iOS 15 those detents resolve to large. Use
`Navigator.supportsIOSSheetContentDetentOf(context)` when the app needs
to detect content-fitting support.

## Android options

Configure Material with `AndroidSheetOptions.stops` and `initialStop`.
This Android sheet opens halfway and can expand. iOS uses its defaults.

```dart
final half = AndroidSheetStop.fraction(0.5);
final androidHalf = NavigationPresentation.sheet(
  android: AndroidSheetOptions(
    stops: [half, AndroidSheetStop.full],
    initialStop: half,
  ),
);
```

For a content-sized Android picker, use `stops: const [.content, .full]`
and `initialStop: .content` in the Android options. On Android, Material
supports up to three positions, including fixed and fractional heights.
For example, use `[AndroidSheetStop.height(120), half, AndroidSheetStop.full]`.
Full is last and coincident positions share a resting height. Check
`Navigator.supportsAndroidSheetStopsOf(context)` when supporting older hosts.

With the list omitted, the existing Android options still apply. For
example, use `initialState: .halfExpanded` with `fitToContents: false`.
Use `peekHeight` to set the collapsed height on that path. `showDragHandle`,
`dismissible` and `accessibilityPaneTitle` work with either path.

## Configure each platform

Supply both options when the app should customize both platforms. A full
editor can use an expanding Scaffold, a multiline TextField and a Save
action that returns through `Navigator.pop`.

```dart
final editor = NavigationPresentation.sheet(
  ios: IOSSheetOptions(detents: const [.large], dismissible: false),
  android: AndroidSheetOptions(stops: const [.full], dismissible: false),
);
```

For content sizing, use a shrink-wrapped child. A sole Android content stop
or a sole iOS content detent on iOS 16 and later lets an outer Scaffold fit
its AppBar and a short body. A fitted iOS body without an automatic content
scroll starts below the AppBar by default. With content and full together,
a Scaffold can use the available height and share the full position. Fixed
and fractional stops size the viewport independently of the child. Native
insets and compact windows affect the visible bounds.

If you tried the unreleased shared list, move the Android list and opening
choice into `AndroidSheetOptions` and use `AndroidSheetStop`. Put the iOS
list and selection in `IOSSheetOptions.detents` and `initialDetent`, and
use `.large` for full height. Omit Android stops to use its existing
geometry options.

## Make sheet content scrollable

Place long content in a list or scroll view so it remains reachable on a small display. Try the sheet with the keyboard visible and with large text. A collapsed Android panel may show only the top of your content until it is expanded. Keep important actions reachable by scrolling or expanding the panel.

## Change options

Set options before opening the sheet. To show it with different options, close it and open a new route. To keep the platform's regular defaults, leave its options unset. Use `dismissible: false` to block user dismissal when appropriate, and provide an explicit action that closes the sheet through the navigator.

## Choose a different presentation

For an interface that should stay visible while the user interacts with the page, put it in the page itself. For a sequence of screens that need their own Back navigation, use page routes. The sheet API covers one modal panel over an existing page.
