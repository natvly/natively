# iOS bottom navigation controller containment probe

**19 November 2026 · Preimplementation evidence · Natively `9760e5d6`**

A whole `UITabBarController` embedded inside a mounted route’s bottom slot
can provide an app-controlled selector on the tested compact iPhone.
The controller owns three empty tab pages within its own footer-sized
view. The app’s ordinary `Scaffold.body` stays in the existing route view
hierarchy. This makes the mapping a candidate for a scoped ADR amendment.
The probe exercised real Natively route navigation and a cancelled
interactive Back. Production integration remains pending.

## Mapping tested

Built the Counter runner with the installed Flutter Zero generation
`c61ae743ad8` and ran on an existing iPhone Air simulator, iOS 26.4
(`23E244`), Xcode 27.1 (`27A9275`), compact portrait. The app entrypoint used
the ordinary `NativeApp`, `Scaffold`, `IndexedStack` and `Navigator` through
the existing Dart engine, FFI and UIKit host.

- Dart supplied a 100 pt disabled marker in the generic
  `Scaffold.bottomNavigationBar` slot. A disposable Swift harness resolved its
  actual mounted `NativelyRouteViewController` and inserted the **whole
  controller view** at the marker’s frame as a sibling of the marker.
  UIKit supplied the tab items, layout, visual selection and accessibility.
  The test did not move the bar out of its owner or move the Dart body.
- The delegate's `shouldSelect` emitted one request and returned false. The
  harness delivered the request through a fixture button’s existing FFI
  activation path. Dart recorded the request and optionally committed its
  index. When the Dart marker changed, the harness assigned the controller’s
  public `selectedIndex`. The test-only timer synchronized markers, geometry
  and observations. It does not establish a production event or commit path.
- The parent controller followed UIKit’s public containment sequence. The
  child received `addChild`, placement of its root view, then `didMove`.
  Removal used `willMove(toParent: nil)`, removal of the root view, then
  `removeFromParent()`. The probe read `tabBar.selectedItem` for evidence.
  Apple documents configuring the controller through its view controllers
  and warns against manipulating its managed tab bar. [UIKit container
  guide](https://developer.apple.com/documentation/uikit/creating-a-custom-container-view-controller),
  [UITabBarController](https://developer.apple.com/documentation/uikit/uitabbarcontroller),
  [selection veto](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselect:)),
  [managed tab bar](https://developer.apple.com/documentation/uikit/uitabbarcontroller/tabbar).

## Observations

Both XCUITest cases passed on the final run. The settled screenshots showed
the floating native selection highlight on Alpha after the decline and on
Beta after the accepted tap. The screenshots and result bundles were
disposable. The table retains their observations and the independent
selection, identity and transition checks.

| Case | Settled outcome |
| --- | --- |
| IndexedStack, decline Beta from Alpha | Native selected item and accessibility selection stayed Alpha. The Alpha body kept its counter and native view reference. Beta stayed absent from the active tree. Exactly one intent reached Dart. |
| IndexedStack, reselect Alpha | One additional intent. Native selection, body and controller references stayed in place. |
| IndexedStack, accept Beta, then set Gamma from the app | Beta tap added one intent. Native highlight and IndexedStack body changed to Beta after the app commit. Setting Gamma from the app changed both without a new tap intent or `didSelect`. Returning to Alpha recovered its counter. All three pane views kept their references through the IndexedStack sequence. |
| Ordinary independent body | The ordinary counter stayed at 1 and retained its same native view through one declined Beta tap, one accepted Beta tap and a programmatic Gamma selection. Native selection was Alpha, Beta and Gamma respectively. The two user taps added one intent each. App-rooted body behavior required no IndexedStack. |
| Real Phase 14 push, cancelled Back and pop | The app pushed its Detail route through public `Navigator.push`. The existing UIKit navigation owner reached depth 2. Detail had its own contained footer and committed Gamma; Home retained Beta. An injected real screen-edge drag produced one interactive UIKit transition with `isCancelled == true` and zero committed interactive transitions. Detail stayed at depth 2 with the same route controller, footer controller, body views, Gamma selection and counter. An ordinary public pop returned to the same Home controller, footer and Beta body views, with its counter intact and one completed push future. |
| Containment and geometry | The test observed `tabController.parent === route` and the controller root view in the route's actual slot parent. In the tested viewport the Dart slot spanned window y=812–912 pt and UIKit's tab bar y=829–912 pt. Three native destinations were accessible and hittable. |

Native selection was verified by the controller's selected item and the selected
trait of actual queried UIKit tab buttons. Native view identity was checked
using object identity tokens from the real host registry, with pane counters as
independent evidence of app state. UIKit cancellation evidence came from the
existing navigation controller's transition coordinator completion. The harness
did not replace its delegate, send a simulated navigation outcome, or change
the Phase 14 stack.

## Reproduce

1. Copy the Counter example into scratch and resolve its existing package
   and native source paths to the checkout. Build the debug simulator target
   with a fixture Dart entrypoint using the pinned Flutter Zero generation.
   Start with a standard managed AppBar, a 100 pt bottom-slot marker and
   separate body controls below the managed chrome. Use keyed Alpha/Beta/Gamma
   counters in `IndexedStack`, a mode that replaces them with one ordinary
   counter, and a public push/pop of a second instance of the route.
2. In the disposable runner, find the slot view within the actual top route
   from `NativelyIosHost.pageNavigators`. Construct a `UITabBarController`
   with three empty `UIViewController` children and named, tagged
   `UITabBarItem`s. Install the child under the route as above. From
   `shouldSelect`, deliver the tag once and return false. Project the
   separately committed Dart index to `selectedIndex` after delegate return.
   Count `shouldSelect` and `didSelect` separately. Inspect slot and bar
   frames in window coordinates and capture route, footer and pane identities.
3. With XCUITest on the explicit existing target, tap Beta before allowing
   a switch, reselect Alpha, then allow and tap Beta. Set Gamma using an app
   button. Return to Alpha and compare its counter and object identity.
   Repeat decline, accept and programmatic selection with the ordinary
   counter. Push Detail while Home has Beta selected. On Detail set Gamma
   and increment its counter. Drag from normalized `(0.003, 0.55)` to
   `(0.22, 0.55)` slowly, holding the end for 0.35 s before release.
   Wait for `transitionCoordinator` completion with `isCancelled`, then
   pop normally and compare Home’s original references, counter and result count.
   Run the UI suite with `-parallel-testing-enabled NO` and the existing
   simulator’s explicit identifier to avoid device cloning.

## Ownership decision needed

App Dart code owns the committed index and body. Natively would translate
route-local item intents and apply the committed selection through the existing
projection lifecycle. UIKit owns the embedded controller, placeholder tab
pages, selection rendering, native gesture recognition and enclosing
navigation transitions. The preliminary probe found no need to reparent Dart
content, add a per-tab Navigator or change Back settlement.

[ADR-0023](../adr/0023-native-navigation-and-routing.md) assigns native route
ownership to the current UIKit route controller. Its
[`NativelyPageNavigation`](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift)
already resolves containing controllers, owns route stack changes and binds
managed chrome to the owner. [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart)
owns bottom-slot geometry today. A focused amendment would specify one
footer child controller per opted-in route, the attach/detach owner and
timing relative to route publication/release, and a single app-controlled
selection event and property path. Those decisions need implementation
evidence for replacement/removal and staged or aborted destinations.

Other configurations are outside the tested mapping. This includes a
persistent bar above several routes, route-less placement, sheets/overlays,
per-tab native navigators, More/overflow, regular-width iPad and sidebar
adaptation, older iOS, safe-area or IME changes, `extendBody`, scroll-edge
appearance/minimization and spoken VoiceOver. A 100 pt test slot proves local
geometry and input for the tested device. It does not establish a supported
intrinsic-height or appearance contract.
