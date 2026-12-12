## Add a path for a screen

Supply `NativeApp.router` with a `Router` and give each `NativeRoute` a path and builder. To accept a variable part, declare a path such as `/notes/:id` and read `state.pathParameters['id']` in the builder.

The [routing example](/navigation/#open-a-route-by-location) shows a complete app with a list entry and a note page.

## Choose what Back should do

Use `Navigator.pushPath` to open a screen over the current one. Use `Navigator.goPath` when the visible stack should represent the destination path. External links also need app and platform configuration, as described in [Navigation](/navigation/#receive-links-from-the-operating-system).

`pushNamed`, `goNamed`, and `replaceNamed` use a named `NativeRoute` and decoded values. The corresponding path methods take a location. Use `replacePath` or `replaceNamed` when replacing the current top route is the intended Back behavior. Declare a concrete parent route when `goPath` should build a stack from a nested path.

## Implement a routing driver

Most apps can use `Router`. To integrate an independent routing system, implement `RouterDriver`. Return an initial `defaultLocation`, translate a name with `locationForName`, and implement `resolve(RouterIntent, RouterSnapshot)` to return an immutable `RouterConfiguration`. The intent kind tells the driver whether the app requested a push, replacement, path change, or other routing operation. Configuration uses `NavigationPage` values to describe desired routes. The `RouterEntry` values in a snapshot represent committed routes. Use `didCommit` to observe what actually opened. The driver resolves decisions without presenting UI or mutating the Navigator during `resolve`.

### Observe committed pages with a RouterDriver

Wrap the built-in `Router` to add diagnostics or bridge an existing driver while it continues to own path matching. Pass the wrapper to `NativeApp.router` once. Tap **Open note 42**, then go Back. Watch the debug terminal for committed revisions after the native transitions settle. Failed or superseded resolution does not become a committed snapshot.

When implementing an independent driver, keep `RouterIntent.location` and `RouterIntent.kind` separate from the committed `RouterSnapshot.entries`. Construct a nonempty, immutable `RouterConfiguration.hierarchy` with stable `NavigationPage.key`s and a final page at the resolved location. Only the terminal page may request overlay presentation. Use the snapshot to resolve a new intent and report observations in `didCommit`. Native iOS and Android navigation still own execution and transition timing.

{{example:observed_router.dart}}

To exercise a fake driver with mounted navigation and no simulator, run the checked-out SDK's `dart test packages/natively_widgets/test/router_mounted_test.dart`. Its alternate driver records committed locations, supplies controlled resolutions and lets tests settle host events independently. Use the fake for intended navigation policy. Exercise actual UIKit and Android Back with the app.
