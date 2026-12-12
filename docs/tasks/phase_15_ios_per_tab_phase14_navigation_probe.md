# iOS per-tab Phase 14 navigation probe

**19 November 2026 · Disposable integration evidence · Natively `9760e5d6`**

Two real Phase 14 navigation stacks can retain their routes beneath a
`UITabBarController` in the tested compact iPhone configuration. The bar
stayed visible and interactive while Chats pushed a conversation. Switching
to Settings and back preserved the same conversation, and native Back
returned to the same chat list. This relied on first attaching each
navigator while its tab was in a live window.

## Actual integration and test wiring

Counter used the installed Flutter Zero generation `c61ae743ad8` on the
existing **iPhone Air**, iOS **26.4 (23E244)**, Xcode **27.1 (27A9275)**,
compact portrait. Dart used two real public `Navigator` widgets and
`NativePageRoute` through the existing FFI, host, publication and Phase 14
settlement paths. Each tab had actual Natively content. No tab received an
empty page purely to supply its bar item.

A disposable runner installed the whole tab controller under the app's root
controller with `addChild`, insertion of the child’s root view and
`didMove(toParent:)`. It moved the declared native branch wrappers into
their respective tab controllers **before** either branch navigator existed.
First selection attached the branch view. Starting the branch then let
`NativelyPageNavigation` find that tab controller through the navigator
container's responder chain. The two actual navigation controllers were
verified as children of their respective tab controllers. The runner did
not move an established navigator, replay selection or navigation state,
replace the Phase 14 delegate or synthesize a settled navigation outcome.
The wrapper move is test wiring outside the canonical projection.
[Apple tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller),
[UIKit containment](https://developer.apple.com/documentation/uikit/creating-a-custom-container-view-controller).

## Evidence

Both diagnostic XCUITests passed. Native UI actions, actual registered
navigator/controller references, UIKit transition completions and Dart state
were checked independently.

| Settled step | Chats / Settings depths | Observed |
| --- | --- | --- |
| Start Chats and increment list counter | 1 / 0 | Chats selected. List count became 1. Both tab buttons were hittable. |
| Open conversation and increment counter | 2 / 0 | The existing Chats navigator pushed a distinct conversation controller. Count became 1. Both tab buttons stayed hittable. |
| Tap Settings while the conversation is open | 2 / 0 → 1 | The real tab tap selected Settings. The conversation disappeared from the queried tree and its depth and controller were retained. The first attached Settings route then mounted and its count became 1. |
| Tap Chats | 2 / 1 | Same Chats and Settings navigators, original list and same conversation controller. Conversation count still 1. Both tab buttons hittable. |
| Cancel a native interactive Back | 2 / 1 | UIKit coordinator reported cancellation. The same conversation and count remained. Chats stayed selected. |
| Complete native interactive Back | 1 / 1 | UIKit coordinator reported completion. Chats alone popped. The original chat list returned with count 1, and the Dart push future settled once. Both tab items were hittable. A subsequent Settings tap restored the same Settings root with count 1. |

During the Chats animated push, all **32/32** timer samples found the tab
bar attached and visible and a sampled window hit landed in its subtree.
Across the cancelled and completed native Back transitions, the same was
true in **196/196** samples. These are sampled UIKit hit tests. The driver
also verified both native buttons' hittability at every settled checkpoint
and actually tapped Settings while Chats remained at depth 2. It did not
inject tap input during an in-flight animation or establish frame-by-frame
appearance guarantees.

## First-attachment blocker and implementation implications

A separate run requested the first Settings navigator while the Chats tab
was selected and Settings was physically detached. No Settings owner
registered. The real Dart/FFI log reported
`NativelyHostException(-28: Publication platform unavailable)`.
The existing [OPEN admission in NativelyIosHost](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift)
requires the publication boundary to have a foreground scene window and
nonzero geometry. The detached Settings boundary has no window, so this
composition fails before it can install the owner. STAGE independently
requires window attachment and live root ancestry.
[`NativelyPageNavigation.init`](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift)
also requires a container in the live host root tree. Its ancestry
requirement applies after publication admission permits initialization.
This is consistent with [ADR-0026](../adr/0026-coherent-native-replacement-publication.md)
and [ADR-0023](../adr/0023-native-navigation-and-routing.md).

A minimal production candidate would declare keyed tab roots and give the
host canonical association with their UIKit children. Initialize a branch's
existing navigator on its first attached selection, then retain it as tabs
switch. The probe needed no change to the existing Phase 14 push, interactive
Back or settlement logic. A product decision to initialize unselected,
detached branches eagerly would require an explicit publication/containment
contract. The observed live-window gate should not be bypassed.

The outer tab shell owns the bar and remains above each **tab-local**
navigation stack. In the [previous outer-stack probe](phase_15_ios_controller_owned_tab_content_probe.md),
an app-wide push covered the complete tab shell. Here a Chats-local push
leaves the shell present. This needs an explicit destination-to-content and
navigator relationship. The generic `Scaffold.bottomNavigationBar` slot and
an arbitrary independent body do not provide it. The tested public
`Navigator.of(context).push` and `NativePageRoute` used the existing API.

This probe does not establish inactive-branch programmatic navigation,
offscreen replacement, retirement, keyboard or safe-area handoff, modal and
sheet arbitration, simultaneous branch transitions, older iOS, iPad, or
spoken VoiceOver. The hidden Chats recognizer's enabled flag remained set
when Settings was selected. UIKit detached the Chats view, and the tested
native Back took place after Chats became active again.

## Reproduction and handoff

In a scratch Counter runner, use a public Dart root with two keyed native
pane wrappers at the same bounds. Put a first-start control at each root,
then replace it with that pane's `Navigator` when selected. Create a standard
managed AppBar on the three Dart routes and increment counters in the chat
list, conversation and Settings. Attach wrappers below the real tab child
controllers before starting branches. Record stack arrays directly from the
two registered Phase 14 owners. On Chats, use slow screen-edge drags from
normalized `(0.003, 0.55)` to `(0.22, 0.55)` and `(0.82, 0.55)`,
holding for 0.35 s and 0.20 s respectively. Use a separate launch to attempt
starting Settings before it has a window. Build the debug app with Flutter
Zero and run the UI driver with an explicit existing simulator destination
and `-parallel-testing-enabled NO`.

The disposable **Branch Tabs Probe** app is installed on the iPhone Air as
`com.natively.example.branchtabs`. Its independent icon launch starts Chats;
Settings starts on its first visit. A separate XCUITest with no launch
arguments verified this build and returned from Settings to the same
conversation counter. The simulator is intentionally left booted at the
Chats list for manual review. Tap **Open conversation**, increment its
counter, switch to **Settings** and back to **Chats**, then swipe Back from
the left edge. The instrumentation polls for initial attachment only and
stops once the manual Chats list is ready.
