# iOS controller-owned tab content probe

**19 November 2026 · Disposable UIKit integration probe · Natively `9760e5d6`**

A `UITabBarController` can own real Natively tab bodies beneath the existing
Phase 14 Home route. In this topology a push from a tab belongs to the
enclosing app navigator. The pushed page covers the whole tab shell,
including its bar. The mapping requires explicit tab roots and a tab-content
container contract.

## What ran

The Counter runner used the installed Flutter Zero generation `c61ae743ad8`
on an existing iPhone Air simulator, iOS **26.4 (23E244)** and Xcode
**27.1 (27A9275)**, in compact portrait. A Dart `NativeApp` built a real Home
route with a `Scaffold` and two separately keyed, stateful panes. Each pane
contained a Natively counter and a button that called the existing
`Navigator.of(context).push(NativePageRoute(...))` from inside that pane.

A disposable runner harness used the actual mounted Phase 14 Home controller
as parent and put the **whole** `UITabBarController.view` in its body region.
It created two child `UIViewController`s and attached one real native pane
view and its controls to each child. It used the public `addChild`, view
insertion and `didMove(toParent:)` sequence for the tab controller. The
existing UIKit navigation stack, delegate and route root stayed in place.

UIKit's `shouldSelect` synchronously read a test permission marker committed
by the Dart pane. A declined request returned false. An accepted request
returned true and UIKit selected and displayed the corresponding child.
The harness did not reapply `selectedIndex`, toggle visibility, or restore
a saved selection. A test-only timer discovered the once-mounted panes and
recorded selected child, object identities, bar attachment and actual
navigation coordinator outcomes. [UIKit tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller),
[selected child](https://developer.apple.com/documentation/uikit/uitabbarcontroller/selectedviewcontroller),
[containment](https://developer.apple.com/documentation/uikit/creating-a-custom-container-view-controller).

This is real UIKit containment of real Natively Dart/FFI content. The
harness moved the two ordinary pane views once after publication, outside
the canonical native projection. The test establishes containment and
interaction behavior for those mounted roots. A production mapping must
represent those native parent edges and child layout offers explicitly.

## Observed

The XCUITest passed on the final run. The native coordinator recorded two
interactive transitions, one cancelled and one completed.

| Case | Settled evidence |
| --- | --- |
| Decline Beta from Alpha | One `shouldSelect`, zero `didSelect`. Alpha stayed selected and its count remained 1. Beta content was absent from the queried accessibility tree. |
| Permit Beta and switch | One more `shouldSelect` and one `didSelect`. UIKit selected Beta and exposed its body. Returning to Alpha and then Beta preserved each counter at 1. The Home, tab-controller and both native pane references stayed identical. Four tap requests produced one decline and three accepted selections. |
| Push Detail from Beta | The actual Phase 14 stack reached depth 2. Detail identified Beta as its source. The tab bar's `window` became nil and both tab buttons were absent from the UI tree. There was no tab destination to tap while this global detail was open. |
| Cancel interactive Back | A real screen-edge drag started one interactive UIKit transition. Its coordinator reported cancellation. Detail retained the same controller at depth 2. The bar remained out of the window after settlement and Beta remained the selected index of the covered shell. |
| Complete interactive Back | A second real edge drag completed. The existing Phase 14 owner returned to depth 1 and Beta's push future settled once. The same Home, tab controller and pane objects returned, with Beta selected, its counter still 1 and the bar back in the window and accessibility tree. The tab callback counts remained unchanged across both Back gestures. |

The evidence combines XCUITest touch injection and tree assertions, native
object identity and window membership, UIKit transition-coordinator completion,
and the Dart push future and counters. It covers settled bar visibility at
route boundaries. Spoken accessibility and frame-by-frame transition appearance
were outside the probe.

## What a container would declare

- A controller-owned shell needs an explicit destination-to-content
  relationship. Declare a stable key, destination label and icon data, and
  one retained content root per tab. Allocate and associate each native root
  with its tab controller child before ordinary native attachment. Specify
  child viewport and safe-area measurement, active-branch input and focus,
  and lifetime during tab changes and route publication.
- The tested shell leaves `NativeApp`, `Navigator.of(context)`, public
  `push`/Back and `NativePageRoute` intact. An ordinary `Scaffold` still
  has independent `body` and `bottomNavigationBar` slots. Optional
  `IndexedStack` is still useful for app-owned body selection. A generic
  bottom-slot bar receives no declarations from which to infer or take
  ownership of a set of tab bodies.
- The delegate evidence is for synchronous UIKit approval and native
  selection. A public controlled index with deferred app approval would
  require its own specified intent/commit contract. No such contract was
  exercised in this controller-owned probe.
- A bar that stays visible over tab-local details, and switching tabs while
  those details remain open, would need a different navigation topology.
  One candidate is an independently retained navigation owner in each tab.
  This run exercised one real outer Phase 14 owner. It supplies no evidence
  for multiple retained owners' Back arbitration, detail retention or
  visibility policy.

[ADR-0023](../adr/0023-native-navigation-and-routing.md) and
[`NativelyPageNavigation`](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift)
supply existing route containment, stack ownership and settlement. The
[earlier footer-only probe](phase_15_ios_controller_tab_bar_containment_probe.md)
tested a compatibility candidate with an arbitrary app body. Here the
content belongs to UIKit tab children. This isolates the contract difference
before any production or ADR change.

## Reproduce

In a scratch Counter copy, build a public Natively entrypoint with a standard
managed AppBar and a Home `Scaffold.body` containing a decorated
`Stack(fit: StackFit.expand)`. Give each of the two keyed pane widgets a
native `DecoratedBox` root. Keep the fixture controls below the managed
chrome with a 120 pt leading spacer.
Use counters to observe State, a Boolean Alpha-side policy button for
Beta, and an ordinary Beta push that records completion. In the runner,
after Home is in the window, create the child tab controller and adopt the
two mounted pane wrappers into its tab roots as described above. Observe
the existing Phase 14 owner's transition coordinator without altering its
delegate. Build the debug simulator app with Flutter Zero and run XCUITest
using an explicit existing simulator identifier and
`-parallel-testing-enabled NO`.

Tap Alpha's counter, decline Beta, open the permission, accept Beta, and
increment Beta's counter. Switch A → B and compare counter values and view
references. Push Detail from Beta and check native bar attachment and tree
absence. Cancel an edge drag from normalized `(0.003, 0.55)` to
`(0.22, 0.55)` at slow velocity with a 0.35 s end hold. Complete a second
drag to `(0.82, 0.55)` with a 0.20 s end hold. Compare route depth, actual
coordinator cancellation/commit, view identity, callback counts, and the
Dart push future. Earlier runtime releases, iPad, rotation, keyboard/inset
resizing, unmount/remount, staged failure and nested tab navigation remain
outside this evidence.
