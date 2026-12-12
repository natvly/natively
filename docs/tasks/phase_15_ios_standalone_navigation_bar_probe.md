# Standalone NavigationBar on iOS

**19 November 2026 · Native API probe · Natively `9760e5d6`**

UIKit buttons can implement independent, app-controlled selection at the
bottom of the screen. The tested row presents labeled buttons with a selected
state. It does not expose the system tab bar role in XCTest. If the contract
requires both genuine UIKit tabs and an independently owned Scaffold body,
keep the shared standalone bar deferred. If an independently controlled
selector is the priority, consider the button row with its own documented
appearance and accessibility contract.

## Public UIKit APIs considered

Standalone `UITabBar` offers native bottom-tab visuals and accessibility.
The previous device probe found that UIKit changed selection after
`didSelect` even when the delegate synchronously reassigned the old item. The
delegate has no pre-selection veto. `UITabBarController.shouldSelect` provides
that veto when the controller manages real child content. This probe reused
that evidence. [Previous iOS and Android observations](phase_15_navigation_bar_indexed_stack_preimplementation.md#observations)
· [UITabBar](https://developer.apple.com/documentation/uikit/uitabbar)
· [UITabBarDelegate](https://developer.apple.com/documentation/uikit/uitabbardelegate)
· [UITabBarController selection](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselect:))

A sibling `UIStackView` held three system `UIButton` controls with labels
and SF Symbols. Each primary action delivered intent. The app committed
`isSelected`, filled or plain button configuration, and the selected
accessibility trait together. A separate view owned the body. One variant kept
an arbitrary persistent body. The other retained three body views and hid the
inactive ones, matching the relevant ownership model of `IndexedStack`.
No tab controller or selection-reset write was used. [Selected accessibility trait](https://developer.apple.com/documentation/uikit/uiaccessibilitytraits/selected)
· [Tab-bar accessibility trait](https://developer.apple.com/documentation/uikit/uiaccessibilitytraits/tabbar)

## Results on iPhone 17e

The already-booted iPhone 17e ran iOS 26.4 (23E244) under Xcode 27.1.
The probe used XCTest taps, element selection queries, and screenshot
comparisons restricted to the settled button crops.

| Checkpoint | Callback count | Committed highlight and accessibility selection |
| --- | ---: | --- |
| Initial Alpha | 0 | Alpha |
| Decline Beta | 1 | Alpha. Both compared crops were identical to baseline. |
| Delay Beta | 2 | Alpha. Both crops were still identical to baseline. |
| Apply the pending Beta selection | 2 | Beta. Both crops changed. |
| Accept Gamma immediately | 3 | Gamma |
| Reselect Gamma | 4 | Gamma |
| Select Alpha programmatically | 4 | Alpha |
| Accept Beta immediately | 5 | Beta |

The callback observed the previously committed button on entry. The arbitrary
body kept its counter at 1. Both visited retained panes returned at count 1,
on the same registered views, and hidden panes were absent from the queried
tree. The UIKit harness models this ownership boundary. The existing
`IndexedStack` and Scaffold tests separately passed 47/47.

XCTest reported zero `TabBar` elements with `.tabBar` on the non-element
container. Repeating with a named `.semanticGroup` container gave the same
result. The destinations appeared as ordered buttons and each selected
trait matched the committed index. This evidence covers the queried
accessibility tree. Spoken VoiceOver role, position announcements and
assistive activation remain open.

The persistent `UISegmentedControl` comparator exposed an independent
segmented control. The first declined Beta tap entered the callback with Beta
already selected, and Beta stayed selected while the app's index was Alpha.
Tapping Beta again emitted no additional `valueChanged` event. Assigning Alpha
programmatically sent no event. This rules out the tested persistent
segmented control for the controlled contract. [UISegmentedControl selection](https://developer.apple.com/documentation/uikit/uisegmentedcontrol/selectedsegmentindex)

## Tradeoff and scope

- **Genuine tabs on both platforms.** Keep iOS tabs coupled to real child
  content using the existing NavigationShell. Android's independently
  controlled `BottomNavigationView` is established separately by the earlier
  standalone probe, including listener veto and explicit checked-item
  projection. [Android standalone evidence](phase_15_navigation_bar_indexed_stack_preimplementation.md#observations)
- **Independent selection on both platforms.** An explicit product decision
  could pair Android's Material bar with a documented iOS native button row,
  using the existing Scaffold slot and app-owned body. Before admission, verify
  VoiceOver announcements and activation, focus and reading order, Dynamic
  Type, and geometry on supported older and regular-width runtimes. The probe
  establishes button semantics and settled visual selection on one runtime.

Production sources, the pairing guard and public admission were left intact.
