## Redirect before opening a page

Set `Router.guard` for policy shared across the Router's destinations. Add `NativeRoute.guard` for a condition local to a route and its children. Both use `RouteGuard` and can decide asynchronously.

For each matched destination, the Router guard runs first with the full location, decoded path parameters, and query values. Returning `null` lets the route guards run from parent to leaf. Returning a path such as `/sign-in` skips the remaining guards for that destination. The new destination goes through the same checks, so allow access to sign-in when the session is signed out.

Router startup, configured app links, and navigation by path or name all use these checks. A separately configured Router applies its own policy. Direct pushes of `NativePageRoute` and native Back or dismissal use the existing stack without resolving a location.

## Try the signed-out flow

Replace `lib/main.dart` in a generated app with this example. Tap **Open account** while signed out and the Router guard sends the request to `/sign-in`. Tap **Sign in for this demo** and the session notification retries the original account request. Tap **Sign out** from Account to redirect back to sign-in. Hot restart resets the session. A real app should validate access again where it reads or writes protected data.

{{example:guarded_route.dart}}

## Choose how to recheck access

Use `Router.refreshListenable` with a `ChangeNotifier` or `ValueNotifier` that the app owns. A notification retries an eligible redirected request or checks the current location. To request the same check explicitly, call `Navigator.of(context).reevaluateRoutes()`. Keep side effects out of the guard and let it return the decision. Use the paths guide to exercise the same route from an external link. [Receive links from the operating system](/navigation/#receive-links-from-the-operating-system)

## Inspect route policy failures

Await path operations and handle `RouterPolicyException` when you need to recover from policy failure. Read `reason` for the `RouterPolicyFailureReason` and `location` for the associated URI. An invalid target, unmatched target, redirect cycle and redirect limit are distinct reasons. A failed redirect is not a completed route selection. Keep an application fallback reachable instead of trying the same failing redirect repeatedly.
