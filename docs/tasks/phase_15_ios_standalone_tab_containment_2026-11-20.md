# Standalone iOS tab containment probe

20 November 2026 · iOS and iPadOS 26.4

The existing detached Search architecture keeps its ordinary body in the
route beside a `UITabBarController` with placeholder ordinary panes. The
stock UIKit probe kept that shape in one arm and moved the same retained
body controller into the active ordinary pane in the other arm. The
body contained two persistent table views behind an app-selected index,
modeling the lifetime of an IndexedStack. Neither arm used another
navigation stack for ordinary tabs. The outer `UINavigationController`
owned the conversation push and edge-swipe Back. Search used a separate
`UISearchTab` and editor within the tab controller.

Both arms set the UIKit controller to `.onScrollDown`. The hosted arm
associated the real active list with the selected pane using
`setContentScrollView(_:for: .bottom)`. The detached arm left the
ordinary pane empty and passed ordinary body input through the overlay.
UIKit owns the tab, scroll and Search behaviors. The XCTest driver used
real taps, scroll gestures, text entry and edge swipes on existing
simulators. [UIKit tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller) · [Content scroll association](https://developer.apple.com/documentation/uikit/uiviewcontroller/setcontentscrollview(_:for:)) · [Native Search activation](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)

## iPhone comparison

The same drag moved list content in both configurations. The selected
Chats element stayed 94 points wide with the sibling body. With the list
hosted in the active pane, UIKit reduced it from 94 to 48 points. Tapping
the collapsed item restored the strip. The test measured accessibility
element frames in points, with actual list interaction.

An additional sibling arm kept the body in the outer route and gave the
selected placeholder pane the real scroll view using the same public
`setContentScrollView` call. UIKit also reduced the item from 94 to
48 points. On this runtime, the association can cross the containment
boundary. A change to body containment is therefore unnecessary to
demonstrate native minimization. The full selection, Search and Back flow
also passed with the explicit sibling association. The retained row stayed
at y=200.0 points throughout that run. Its initial position differed from
the first two arms, so the measurements establish retention within each
arm rather than a matched inset or drag-distance result.

In both arms, tapping Saved and returning to Chats emitted one
ordinary callback per tap. Programmatically setting Saved changed the
visible body and kept the callback count unchanged. Entering `tea`
through native Search and closing the editor restored Chats with one
editor open and close and no additional ordinary callback. A subsequent
conversation push and leading-edge Back succeeded. The retained row
stayed at y=351.3 through tab switching, Search and Back in both arms.
Tapping the selected item to restore the expanded strip did not emit a
selection callback in this run.

The unmodified Dart Chat example was built from a disposable copy and
checked separately with the existing detached architecture. Calls
selection showed its IndexedStack branch, and Chats restored the Garden
body. The native Search launcher brought up the field, accepted `tea`,
showed the example's results and restored Chats on Close. Opening the
Garden conversation and swiping Back from the leading edge restored the
same home route. The example's Search results are fixed sample rows.

## iPad sidebar

The hosted arm used `.tabSidebar` on the iPad mini. UIKit offered its
sidebar toggle and Saved cell. Selecting Saved emitted one ordinary
callback and showed the retained Saved table. It remained visible after
rotation from 744 × 1133 to 1133 × 744 points. This exercised regular
width in both orientations. It did not exercise a narrow window.

The sibling arm also passed the sidebar tap and rotation with an overlay
that passed taps within UIKit's content guide through to the route and
left UIKit in charge of the surrounding chrome. Saved was selected with
one ordinary callback and remained visible. This establishes the tested
hit region and selection. It does not establish that the sibling body
consumes the correct side or top insets during the animation.

## Ownership decision for review

Dart retains the IndexedStack, ordinary selected index, callback, and
outer route stack. UIKit owns the visible tab pane, presentation, scroll
response and Search. For minimization, review a route-local association
from the existing standalone controller's selected placeholder pane to
the live primary scroll in the sibling body. Preserve the outer route
navigator as the Back owner. The association would follow the app's
visible body and clear with pane or route release. The ordinary
standalone selector without Search uses a bare `UITabBar`; it would
need a separately reviewed opt-in controller path and equivalent
selection behavior before it could use this association.

For sidebar, use the same sibling arrangement as the first candidate
and review how the route would consume UIKit's unobscured content guide
and preserve body touches and accessibility through the transition.
The hosted and sibling controls establish native sidebar selection and
regular-width rotation. A stock test cannot establish Natively's
publication, focus, or native view identity.
Framework proof must also check declined and delayed selection, native
insets, Search restoration, and cancellation as well as completion of
interactive Back. Earlier iOS and real narrow iPad windows remain
unverified. This stock probe preceded production admission. Later
acceptance is recorded in the [release checks](phase_15_navigation_bar_release_checks.md#standalone-production-controller-and-sidebar).

## First Natively framework proof

A disposable build of the Chat example exercised the existing standalone
footer, route, AppBar, IndexedStack and primary-scroll projection. The
prototype handled policy in the scratch native host so it could inspect
the native mapping without changing the public wire. It reused the
detached controller both with Search and with ordinary placeholders only.
It observed the AppBar's existing primary scroll across the containment
boundary. Native diagnostics identified the same list view after returning
to Chats, confirmed that it was outside the tab pane, and observed the
association clear on the Calls body, which had no candidate.

| iOS 26.4, iPhone 17e | Selected Chats width | UI evidence |
| --- | --- | --- |
| Ordinary standalone | 82 → 48 pt | Collapse and restore; native Calls and Chats taps; programmatic Calls; retained chat row at y=494 after switching; conversation push and leading-edge Back. |
| Detached Search | 74 → 48 pt | Same ordinary flow, plus native Search opening, text entry, results and Close. Chat row stayed at y=494 after Search and ordinary tab switches. |

On iPad mini 26.4 the same framework probe opened the native sidebar,
selected Calls through its accessibility cell and retained Calls on
rotation to 1133 × 744 points. UIKit's content guide changed from
`(0, 150, 744, 958)` to `(280, 86, 464, 1022)` when opening the
sidebar in portrait. In landscape it reported `(280, 32, 853, 687)`.
Coordinates are in the route-local overlay and are recorded as
`(x, y, width, height)`. The probe used this guide for hit testing.
Dart's current `tabChrome` event reports only the top boundary, leaving
the leading obstruction without a layout mapping. Selection passing
does not establish complete sidebar layout.

### Option and runtime coverage

| Option | Standalone evidence and boundary |
| --- | --- |
| Mode `.automatic` | Omission continues to use the existing selector. Equivalence to explicit controller automatic mode is unverified. |
| Mode `.tabBar` | The existing flat bar is the pre-iOS 18 fallback. Explicit controller mode remains unverified in the framework proof. |
| Mode `.tabSidebar` | Native selection and rotation verified on iPadOS 26.4. Leading geometry and transitions need a mapping. iOS 18–25 has mode but lacks the content-guide API used in the probe. |
| Minimization `.automatic` | Omission keeps existing presentation. Explicit controller default is unverified in this slice. |
| Minimization `.never` | Expanded behavior remains the earlier-iOS fallback and the existing detached controller default. Explicit standalone forwarding remains unverified. |
| Minimization `.onScrollDown` | Verified through the scratch framework with and without Search on iOS 26.4, with a managed AppBar supplying the primary scroll. |
| Minimization `.onScrollUp` | Native option starts on iOS 26. The standalone bottom-anchored flow remains unverified. |

Bootstrap regressions cover iOS 17 flat fallback, iOS 18 and 25
expanded fallback for minimization, and Android Material fallback.
The iOS SDK declarations establish availability. There was no installed
pre-iOS 26 simulator for native acceptance. The proof observed tab
and sidebar labels, selection and content through XCTest. Spoken
VoiceOver, decline and delay behavior, Back cancellation, no-AppBar
discovery and native focus remain open. No standalone policy was admitted.
