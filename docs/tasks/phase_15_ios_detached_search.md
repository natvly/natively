# Standalone native Search on iOS

The owning modules are `natively_widgets` for standalone Scaffold composition
and constraint layout, `natively_native_model` for the canonical item edge,
and the iOS host for UIKit containment and presentation. The Android and
older iOS paths continue to resolve the final declaration as an ordinary
controlled destination. The feature uses an independent optional host
capability. [Approved architecture](../adr/0053-scaffold-navigation-shell.md#standalone-detached-search-amendment)

## Ownership and platform contract

Existing abstractions inspected include the independent NativeNavigationBar,
paired tab controller, AppBarSearch editor and results lifecycle, detached
presentation roots, measured Scaffold slots, and native route removal.
UIKit requires UISearchTab to belong to an intact UITabBarController. The
standalone selector's independent UITabBar cannot supply this relationship.
The route-local host contains that controller and steers ordinary touches
back to the app-owned body outside the native chrome. It uses the existing
AppBarSearch association and the canonical results presentation contract.
[Apple tab and search guidance](https://developer.apple.com/videos/play/wwdc2025/284/)

Dart owns the selected ordinary branch, its State and native-scroll identity,
application query behavior, and result content. Natively associates the
editor and app result root, relays the host's chrome measurement to Scaffold,
and consumes keyboard geometry once in the detached results viewport.
UIKit owns the primary result scroll's chrome insets. It also owns the
tab strip, search activation, editor, IME,
dismissal transition, and return selection. Both Home and the conversation
remain in the same root UINavigationController. The nested Search navigation
item exists solely to satisfy UIKit's tab editor placement.

## Appearance

The earlier feasibility image used a white result panel painted in the
scratch fixture. The production control uses the existing UIKit semantic
result background. The Chat app's inherited Dart theme styles the result
content, and the `nativeTheme` projection applies effective brightness and
accent to the route-local native controller. UIKit retains field and software
keyboard appearance. The first unmodified Chat snapshot displayed the fixed
text “Search Results”. The current unmodified entry displays result rows
labelled “Search result 0” onwards. The query-aware acceptance fixture
exercised Dart editing delivery separately.

The light and dark runs on the same iPhone show the native field, material
and keyboard take their corresponding appearance. The results surface and
text remain legible in both. The live app mode test kept `gardes` and its
result as it switched to explicit dark and light, starting in each system
appearance. The Search chrome and keyboard adopted the effective style,
and Chat green remained visible.
The outer Home AppBar title became hard to read in explicit app dark with
the system in light. A live system light-to-dark change while Search stayed
active also left the fixture reporting Dart light. The same system change
left an ordinary Chat body in Dart light with Search never opened. These
shared-theme findings were sent to the owner. Explicit light against
system dark changed the result surface, field and keyboard together. The
system status-bar glyphs lost contrast on the light backing in that
fixture and remain a shared appearance follow-up.

![Chat and stock UIKit Search in system light and dark](phase_15_navigation_bar_evidence/ios-26-detached-search-appearance.jpg)

[Explicit app light and dark capture](phase_15_navigation_bar_evidence/ios-26-detached-search-explicit.jpg)

[Forced light under a dark system appearance](phase_15_navigation_bar_evidence/ios-26-detached-search-forced-light.jpg)

## Flutter API fidelity

Flutter API verified against Flutter 3.47.2 / Dart 3.13.2, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The complete existing bar,
destination, and theme classifications remain applicable. Flutter does not
declare `NavigationDestination.search` or `AppBarSearch`. Those are native
Natively extensions. The UIKit launcher preserves the ordinary Dart index
and uses the documented fallback selection elsewhere. Scaffold's constructor
and its ordinary composition contract are unchanged.
[Complete pinned inventory](phase_15_navigation_bar_production.md#complete-pinned-flutter-api-audit)

## Device evidence

The approved existing iPhone 17e and iPad mini ran iOS 26.4. A separate
existing iPhone 17e ran iOS 27.0. UIKit's accessibility hierarchy and interactions were inspected
with XCTest. Spoken focus, traversal, activation, typing, and restoration
require a physical device because Simulator does not support VoiceOver.
[Apple accessibility testing](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app)

The current Chat entry opened the editor from Chats and Calls. The software
keyboard accepted typing, native Close dismissed it, and the original tab
was selected again on iOS 26.4 and 27.0. The query-aware iPhone fixture
passed editing, branch counters, and scroll retention, including live
explicit app theme changes. The real conversation push, held short Back
cancellation, and long Back completion passed with the detached role and an
ordinary standalone selector. The captured conversation body moved 191
pixels at 3× in each configuration (63.7 points). The Back chevron ink
spanned x93–124 in both captures, with a center at 36.2 points.

![Matched held Back frames for the two standalone configurations](phase_15_navigation_bar_evidence/ios-26-detached-search-back.jpg)

Regular iPad placed the tab strip at y90–126 and its content boundary at
y150. The app heading sat below it. The layout kept Search results above a
docked landscape keyboard after the results viewport reported occlusion.
The actual Windowed Apps resize produced a 375-point-wide scene and the
compact bottom launcher. The test opened results and returned via Close
in the compact window and in full-screen landscape and portrait. Both the
route-local stock control and Natively expose a second native Search
button in the regular portrait layout, where UIKit fits the editor as a
button. In regular landscape the field was present after selecting the
launcher. The stock control retained Home's header in both orientations.
Natively removes the origin header by its standalone Search contract and
restores it after Close. Its own Search navigation item supplies the iPad
Close action. The simulator's full-screen setting was restored.

![Compact, regular landscape, and regular portrait Search on iPad](phase_15_navigation_bar_evidence/ios-26-detached-search-ipad.jpg)

The five Dart suites initially ran 2,210 tests across widgets, layout, FFI,
bootstrap, and the native model. SwiftPM ran 80 tests. The Dart regression
checks the OS and capability boundaries, the top-to-bottom chrome
handoff, and retained body identity while native geometry changes.

## Direct origin return and results scroll follow-up

On the iOS 27 actual Chat baseline, a drag through results dismissed the
keyboard. Tapping the collapsed Chats origin changed native selection
from Search to Chats, and the editor view left the window. UIKit still
reported `isActive=true` with no transition. A physical tap at x78, y285
hit the transparent tab overlay's UIView while the real Chat body was
visible. The conversation failed to open. The AppBar lives outside that
route-local overlay, consistent with its functioning controls in the
owner's recording.

The host yields body touches according to selected UIKit containment.
It finishes existing Search dismissal for the verified offscreen,
transition-free departure. The detached results scroll keeps its full
native viewport up to the keyboard exclusion. UIKit adjusts the
designated scroll for native chrome and the list retains the app's
explicit 20-point content padding.

With the keyboard open on the iOS 27 baseline, the result scroll began
at y101 and was 415 points tall. Row 0 was at x20, y121. The revised
scroll begins at y0 and spans 516 points to the keyboard, while row 0
stays at x20, y121. With the keyboard dismissed, the scroll spans the
full 844 points and row 99 rests at y724. The route-local UIKit control
with the same 20-point content padding adjusted its scroll by 101
points at the top and 83 at the bottom on the same 27.0 simulator. Its
18-point label ended at y741, equal to the latest Chat row's bottom
edge. The explicit list padding is
visible at its resting edges while rows can move under the native chrome.

The follow-up overflowing Chat fixture retained the same starting row
frame after a direct return on 26.4. A subsequent physical drag moved it
192.3 points, proving the recovered body accepted scrolling.

## Origin AppBar ownership

The Search editor belonged to a nested UIKit navigation item, so its
native presentation did not inherently remove the ancestor route's
AppBar. The matched stock fixture with a route-local tab controller
retained Home's title. The approved application contract gives the
detached page the same headerless presentation from either origin.
The existing route owner hides its actual native bar while Search is
selected. The AppBar item and actions stay retained for the ordinary
branch. Its measured 54-point safe-area contribution is released for
results and restored with the original UIKit header.

The actual Chat results began at x20, y67 from both Chats and Calls on
iOS 27.0 in dark appearance. The AppBar, Options and add were absent
from the accessible results scope with the keyboard shown and after it
folded. The final 30-point row ended at y741 in the full 844-point
results viewport. Directly selecting Chats restored its actual toolbar.
Physical taps opened the garden conversation, returned via root Back,
opened Options and invoked its Read all item, and opened and closed the
sheet from add. Returning to Calls preserved its headerless body, and
subsequently selecting Chats restored its Options control.

The iOS 26.4 native Close control passed the same header and body flow in
dark appearance. Both held-cancellation and completed Back scenarios
passed again after the header correction.

![Owner report, active Search from both origins, and restored Chats](phase_15_navigation_bar_evidence/ios-27-detached-search-chrome.jpg)
