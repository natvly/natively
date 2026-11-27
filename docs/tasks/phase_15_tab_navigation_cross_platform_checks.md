# Tab navigation cross-platform preimplementation checks

**19 November 2026 · Disposable probes · Natively `9760e5d6`**

## iOS deferred Dart selection with real tab bodies

One XCUITest passed on the **already-booted iPhone 17e**, iOS 26.4
(`23E244`), Xcode 27.1 (`27A9275`). The Counter app used the installed
Flutter Zero generation `c61ae743ad8`. The disposable runner embedded the
whole `UITabBarController` in the mounted route and attached real Natively
Chats and Settings panes to their respective tab children. UIKit owned
visibility and the highlight.

The native `shouldSelect` delegate invoked a fixture button's existing
FFI activation handler and returned false. That handler called the real
Dart `onDestinationSelected(int)` fixture function. Dart used ordinary
`setState` to store the pending index and callback count. The disposable
adapter read a committed native marker and assigned UIKit's public
`selectedIndex` only when the committed Dart index changed. The probe used
a timer to sample that marker. It exercises real Dart delivery and native
selection through existing paths, with fixture-button forwarding, marker
polling and one-time pane attachment in place of a production adapter.
[UIKit selection veto](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselect:)),
[UIKit selected child](https://developer.apple.com/documentation/uikit/uitabbarcontroller/selectedviewcontroller).

| Checkpoint | Dart index / UIKit highlight / visible body | Native requests / Dart calls / UIKit didSelect / index writes |
| --- | --- | --- |
| Initial | 0 / 0 / 0 | 0 / 0 / 0 / 0 |
| First Settings tap, declined | 0 / 0 / 0 | 1 / 1 / 0 / 0 |
| Second Settings tap, declined | 0 / 0 / 0 | 2 / 2 / 0 / 0 |
| Later app commit of pending index | 1 / 1 / 1 | 2 / 2 / 0 / 1 |
| Programmatic return to Chats | 0 / 0 / 0 | 2 / 2 / 0 / 2 |

XCUITest checked the actual tab buttons' selected accessibility trait and
which pane was exposed. The same two native pane objects survived the
sequence. Chats returned with its original counter at 1. The test
covered settled behavior and two taps on an unselected item. It did not
measure transient highlight frames or exercise native reselect delivery.

## Android Material bar with Phase 14 navigation

The **already-running Pixel 9 Pro Fold** (`emulator-5556`), Android 17
API 37 (`CP41.260831.007`), ran the disposable Counter fixture with MDC
1.14.0 and the app's `Theme.Material3Expressive.DayNight.NoActionBar`.
After the first instrumentation launch timed out waiting for activity
idle, an in-app probe sampled window geometry, committed route counts,
view identities and the activity's primary fragment. The driver sent
actual touchscreen taps and System Back to display 0.

The scaffold reserved a regular bottom slot for a real
`BottomNavigationView`. The selection listener sent one Dart intent per
switch and returned false. An adapter read the committed Dart index and
checked the corresponding native item while changing the visibility of
the keyed pane wrappers. The outer navigator and the two branch
navigators used the existing Phase 14 fragment implementation. The
successful replay used the uninstrumented framework host.
[Material selection listener](https://developer.android.com/reference/com/google/android/material/navigation/NavigationBarView.OnItemSelectedListener).

| Checkpoint | Result |
| --- | --- |
| Chats list → conversation | Root stayed at depth 1, Chats moved to depth 2, and the Material bar remained visible. The list and conversation counters were each changed to 1. |
| Real MDC Settings tap → Chats tap | The native selected item and Dart index agreed on both switches. Settings committed its first route and its counter was changed to 1. Chats stayed at depth 2 and returned the same native conversation button with counter 1. Both owner fragments retained their identities. |
| App-wide push → Dart root pop | Route depths changed from root/Chats/Settings `1/2/1` to `2/2/1` and back. The cover replaced all 119,000 sampled pixels in the bar area with its background. A tap at the Settings item's coordinates delivered no selection intent. Root pop restored the same Material bar and Chats conversation button, with Chats selected and its counter at 1. The settled before/after captures were byte-identical. |
| Android System Back from Chats | Depths became `1/1/1`. The original Chats list button and counter 1 returned, the pushed route's future settled exactly once, and the bar stayed visible. |
| Settings after Chats Back | The same Settings button and owner fragment returned with counter 1 and depth 1. |

The first approach placed the temporary Settings launch button inside
the subtree it replaced. Settings registered an owner at depth 0, then
its publication failed with `-28: Publication platform unavailable`.
The diagnostic copy located the rejection in the host's publish-time
press/focus check over the outgoing subtree. In the final replay, a
single real Material tap delivered the Dart intent. After Dart committed
the selection and the adapter showed the Settings pane, the adapter
posted a one-time synthetic click on a fixture control outside that
pane. That control invoked the existing Dart handler to mount Settings
and required no additional user action. The marker polling and the
fixture control establish the ordering for this probe.

The existing host designated the Chats owner primary while the real
Settings route was selected. Under the app-wide cover, the
primary fragment was null while both root and Chats were at depth 2.
The probe used the app-wide route's Dart pop button and exercised
System Back from Chats after restoration. System Back from Settings
and from the covering route were outside the replay. The Android host's
`refreshPrimaryNavigationOwner` derives eligibility from committed
route ancestry and publication state. An explicit active-branch and
outer-cover policy is needed to give the correct owner Back authority
across these cases.
[AndroidX fragment navigation ownership](https://developer.android.com/guide/fragments/fragmentmanager#special-considerations).

## Minimal Dart contract for review

For a general-purpose independent Material `NavigationBar`, the minimum
Flutter-shaped proposal stays `destinations`, `selectedIndex` and nullable
`onDestinationSelected(int)`. The generic `Scaffold.bottomNavigationBar`
can still take ordinary widgets, and the app can pair the bar with any
body or a standalone `IndexedStack`.

For controller-owned tab content, use a separate container contract with
an explicit ordered list of keyed destination/body pairs, a committed
`selectedIndex` and an intent callback. The content can contain an ordinary
`Navigator` with its existing public route API. Preserve each visited
branch by key, attach its real native root canonically, and declare whether
a push is tab-local or app-wide by which existing `Navigator` it targets.
The [iOS branch probe](phase_15_ios_per_tab_phase14_navigation_probe.md)
established initialize-on-first-attached-selection as a viable path on
the tested UIKit host. Scope native Back to the active branch or the
covering app navigator as appropriate. No shared appearance or broader
baseline parameter admission follows from these checks.

Dart owns the committed index, destination identity, and the choice of
which navigator an app push targets. A Natively container would own
mapping the keyed Dart bodies to native hosts and assigning which
mounted navigator is eligible for Back. UIKit and AndroidX own native
presentation and Back execution. Reuse the existing `Navigator` route
and lifecycle machinery. The generic scaffold slot and the standalone
`IndexedStack` cannot supply the explicit relationship between an active
destination and a retained native presentation owner.

## Device and repository disposition

An iPhone 17 Pro Max and a Pixel 10 Pro emulator were started before the
existing-running-device-only correction. Both were shut down without
retaining evidence from them. The iPhone 17e and Pixel 9 Pro Fold stayed
booted. The owner's **Branch Tabs Probe** on the iPhone Air was left in
place and was not driven. The disposable apps, screenshots, XCTest
result bundle and probe builds were removed. The probe adds this
evidence report only.
