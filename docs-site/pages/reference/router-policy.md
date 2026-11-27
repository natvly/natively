## Redirect before opening a page

Add a guard to a `NativeRoute` when a screen requires a condition such as sign-in. Return `null` to let the route open. Return a path such as `/sign-in` to redirect. A guard may return its decision asynchronously.

Keep the guard's decision based on app state and the requested path. The destination screen has not opened when the guard runs. Make sure the sign-in page itself can open without the condition that protects the original page.

## Try the signed-out flow

Replace `lib/main.dart` in a generated app with this example. Tap **Open account** while signed out. The guard sends the request to `/sign-in`. The demo sign-in action updates the in-memory condition and calls `goPath` to go to `/account`. Hot restart resets the condition. A real app should validate access again where it reads or writes protected data. A route guard only decides what screen to open.

{{example:guarded_route.dart}}

## Choose how to recheck access

If a guard decision must be rechecked when app state changes, have `Router.refreshListenable` observe a `ChangeNotifier` or `ValueNotifier` that the app owns. Keep the routing object and its policy input alive for the app's lifetime. A guard may return a future. Keep side effects out of the decision and make sure a failure or redirect loop has a reachable fallback. Use the [paths guide](/navigation/#receive-links-from-the-operating-system) to exercise the same route from an external link.

## Inspect route policy failures

Await path operations and handle `RouterPolicyException` when you need to recover from policy failure. Read `reason` for the `RouterPolicyFailureReason` and `location` for the associated URI. An invalid target, unmatched target, redirect cycle and redirect limit are distinct reasons. A failed redirect is not a completed route selection. Keep an application fallback reachable instead of trying the same failing redirect repeatedly.
