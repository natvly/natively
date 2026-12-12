## Choose a navigation entry point

Use `NativeApp(home: ...)` for an imperative stack and create a fresh `NativePageRoute<T>` for each `Navigator.push<T>`. The future resolves with the result of a corresponding `Navigator.pop` or with null on native Back without a result.

Use `NativeApp.router` when screens have paths such as `/notes/42`. Create the router once so it can match paths to screens. The navigator tracks which screens are open and returns results when they close.

## Open a route by location

Declare a root page and a path with a parameter. Use `pushPath` when Back should return to the current screen. Use `goPath` when the stack should represent the destination path. In the example, the route builder reads `42` from `state.pathParameters['id']`. Try this complete `lib/main.dart` in a generated app.

{{example:routes.dart}}

A guard can allow a page to open or send the user to another location first. See [route guards](/contracts/router-policy/) for sign-in redirects and [route parameters](/contracts/router/) for reading values out of a path.

## Add tabs or a modal

Follow [Navigation tabs](/tabs/) to build a standalone bar and see when a routed shell earns its place. For screens that require a policy check before they open, try the [signed-out route example](/contracts/router-policy/#try-the-signed-out-flow).

- Use `NavigationBar` with `Scaffold.bottomNavigationBar` for tabs whose body your app controls. Use `IndexedStack` to keep tab content mounted, or `NavigationShell` when each tab needs its own navigation stack. [Read the navigation bar guide](/contracts/navigation-bar/).
- Return `AlertDialog` directly from `showDialog` for a stock alert with native actions and typed results. [Read the native dialog guide](/contracts/native-dialogs/).
- Use `NavigationPresentation.sheet()` for a native modal sheet with platform defaults. Supply `IOSSheetOptions` or `AndroidSheetOptions` only when you need their native behaviors. Options are applied at presentation time. [Read the native sheet guide](/contracts/native-sheets/).

If a tab uses a large Android `AppBar`, check [when it can collapse](/contracts/supported-surface/#navigation-and-sheets).

## Receive links from the operating system

Set up and test the corresponding path inside the app first. Then put `natively_links.json` beside `pubspec.yaml` and replace `example.com` with a host you control.

```json
{
  "version": 1,
  "https": [{"origin": "https://example.com", "pathPrefix": "/app"}]
}
```

With the routes example above, `https://example.com/app/notes/42` opens `/notes/42`. Natively removes the configured `/app` prefix and keeps the query parameters. An origin contains only the HTTPS scheme and host. Use separate, nonoverlapping entries for other origins or prefixes.

On rebuild, the CLI configures iOS Associated Domains and Android App Link intent filters. Your domain still needs an `apple-app-site-association` file for the iOS app identity and a `.well-known/assetlinks.json` file for the Android package and signing certificate. Rebuild after changing link configuration. Open a link with the app closed, open it again while the app is running, and verify what Back does from the destination. Production-domain Universal Links on physical iOS devices remain unverified in the framework evidence.

## Push a page and return a result

Use an imperative `NativePageRoute<T>` for a page that does not need a linkable location. `RouteSettings.name` is useful metadata for diagnostics. It does not define a path in `Router`. Create a new route for each push. `Navigator.push<T>` returns the result from `Navigator.pop<T>` or null when the user goes Back without choosing.

Run this example. Tap **Choose label**, then **Favorite**. The previous page displays the new label. Open the picker again, use native Back, and check that **Favorite** stays selected. `Navigator.canPop(context)` tells you if the current stack has a committed route below it. Use `Navigator.of(context)` to get the nearest `NavigatorState` for instance operations and opt in to the root only when the outer app should own the operation.

{{example:page_result.dart}}

## Choose AppBar title and actions

Use `AppBarTitleSize.standard` when you want a compact title. Supply `toolbarHeight` only for that size. `medium` and `large` use UIKit's large-title presentation and distinct expanded sizes on Android. Place the bar and a supported primary scroll view directly in a `Scaffold` when the title should collapse. Android's collapsing composition excludes conflicting bottom bars, behind-bar extension, sheet hosting and floating actions. Use a standard bar when you need those slots together.

Run the Library example and scroll its list to see the native title collapse when the host and composition support it. `IOSAppBarStyle.largeTitleDisplayMode` requests UIKit's expanded title. `AndroidAppBarStyle.collapsingSize` confirms the same shared title size and `AndroidAppBarTitleAlignment` selects the native placement. A shared `centerTitle` applies to compact placement, with the Android-specific `titleAlignment` taking precedence. Keep essential subtitle information in the body when targeting iOS earlier than 26.

{{example:large_appbar.dart}}

Use `leading` for an explicit control, or let `automaticallyImplyLeading` provide native Back when available. `IOSAppBarStyle.leadingSupplementsBackButton` keeps the system back control beside your leading content. `backButtonTitle` affects the next route's back title. `backIndicatorText` affects the decoration on the current route. Both are UIKit options. Use keyed `IOSBarActionGroup` entries for trailing action groups on a matching iOS 26+ host. Use `IOSBarItemStyle` only for an admitted AppBar-hosted button. See [button appearance](/actions/#configure-button-size-and-appearance) and [AppBar search](/search/).

## Adjust Android AppBar padding

Set `AppBar.android` to `AndroidAppBarStyle(startPadding: 12, endPadding: 18)`
to adjust the horizontal edges of the compact row in dp. Start and end follow
reading direction. Each omitted side keeps the current Material style. Zero
clears padding for that side while the native margin, content insets and button
insets still apply. The setting has no effect on iOS or older native hosts.

## Verify production Universal Links and App Links

Start with the [app link configuration](#receive-links-from-the-operating-system). For `https://example.com/app/notes/42`, associate the public HTTPS host with the signing identity of the build you actually distribute. The URL stays useful as a web link for people who have no associated app installed.

| Platform | Publish on the HTTPS host | Match in the signed app |
| --- | --- | --- |
| iOS Universal Links | `/.well-known/apple-app-site-association`, served as JSON with no redirect. | Match the app's application identifier in the association's `appIDs`. It normally combines the team identifier and bundle identifier. Check the actual signed entitlement. The app also needs `applinks:example.com` in Associated Domains. |
| Android App Links | `/.well-known/assetlinks.json`, served as JSON with no redirect. | Match the installed `applicationId` and SHA-256 signing certificate fingerprint. If Play signs the installed package, use its app signing certificate. |

Example Apple association. Substitute your signed application identifier and use the same prefix as `natively_links.json`. [Apple Associated Domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains)

```json
{
  "applinks": {
    "details": [{
      "appIDs": ["TEAM_ID.com.example.notes"],
      "components": [{"/": "/app/*"}]
    }]
  }
}
```

Example Digital Asset Links association. Substitute the package name and signing fingerprint for the installed production variant. [Android App Links verification](https://developer.android.com/training/app-links/verify-applinks)

```json
[{
  "relation": ["delegate_permission/common.handle_all_urls"],
  "target": {
    "namespace": "android_app",
    "package_name": "com.example.notes",
    "sha256_cert_fingerprints": ["REPLACE_WITH_SHA256_CERTIFICATE_FINGERPRINT"]
  }
}]
```

Rebuild and install the matching signed artifact. On Android 12+, use `adb shell pm verify-app-links --re-verify com.example.notes`, then check that `adb shell pm get-app-links com.example.notes` reports the host as verified. On a physical iOS device, tap the link in Messages or Notes with the app closed, then again while it is running. Confirm that both loads show **Note 42**, query values arrive, and Back behaves as intended. Test a path outside the prefix and a device without the app to confirm web navigation still works. Native release and domain verification require a real signed app and a domain you control.
