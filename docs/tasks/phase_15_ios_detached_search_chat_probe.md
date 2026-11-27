# iOS detached Search with app-owned Chat tabs

This feasibility probe used the existing iPhone 17e on iOS 26.4, compact
portrait. The scratch app used the real Chat home and conversation screens,
the ordinary root Navigator, and its app-owned IndexedStack. It added
counter witnesses to Chats and Calls and the ordinary Search destination
for the standalone reference. The working example files and production
UIKit host were preserved.

## Public UIKit composition

An independent UITabBar uses UITabBarItem. UIKit exposes its detached
UISearchTab launcher through UITabBarController. The probe contained the
whole UIKit controller under the existing Home route controller. Its view
spanned the route. Its two ordinary tab controllers owned transparent
placeholder views, while the original Dart IndexedStack remained mounted
beneath them in the existing route hierarchy. The managed tab bar stayed
in its UIKit controller.
[Native tab controller](https://developer.apple.com/documentation/uikit/uitabbarcontroller)
[Custom controller containment](https://developer.apple.com/documentation/uikit/creating-a-custom-container-view-controller)

The Search destination supplied a UINavigationController containing the
navigation-item-managed UISearchController. Its separate native magnifier
was at x307, y761 with a 62 × 62 point hit area, while Calls was in the
ordinary group. The automaticallyActivatesSearch property let UIKit
activate the field and restore the previous selection on Close. The app
continued to own its ordinary tab index and content. The search controller
owned its editor, keyboard and Close.
[UISearchTab](https://developer.apple.com/documentation/uikit/uisearchtab)
[Automatic activation and restoration](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch)
[Apple's detached Search example](https://developer.apple.com/videos/play/wwdc2025/284/?time=680)

During ordinary use the scratch overlay offered touches to UIKit within the
tab bar, letting the real Chats and Calls controls receive existing input.
During Search, UIKit received its native controls. A temporary query adapter
copied the tested query into a Dart value and woke the existing frame. Dart
placed the query result in a sibling over the retained IndexedStack. The
fixture transport covered short queries. Production admission requires an
approved route-local ownership and result attachment design, with the
existing editor, event, text and lifecycle contracts.

## Controls and interaction

| Configuration | Measured or observed behavior |
| --- | --- |
| Standalone Chat reference | A normal independent UITabBar displayed Search as an ordinary item. Tapping it opened the app's Search Results pane without the native editor or software keyboard. The same real ChatScreen opened on the root Navigator. |
| Paired controls | The retained same-device paired Chat control used the existing child Navigator. At roughly 68 points of body travel its Back control moved to x105. Separate paired Search acceptance used genuine UIKit and real Dart results. [Paired Chat and UIKit measurements](indexed_stack_2026-11-19/branch-appbars.md#root-push-and-interactive-back) [Paired Search acceptance](phase_15_navigation_bar_production.md#verification-on-the-approved-devices) |
| Detached candidate in the standalone Chat configuration | A full XCTest run passed in this configuration. In Chats and Calls, the detached UIKit magnifier brought up the real focused editor and software keyboard. Typing `garden` made the Dart-built result “Search result: Garden plans” visible. Native Close dismissed the editor and keyboard, selected the original tab and showed the original body and its counter at 1. The run then opened the real garden conversation from Chats through the root Navigator, cancelled a short Back swipe, and completed a long Back swipe to return to Chats with count 1. |

## Matched root Back

The final full run passed both the candidate and the standalone control.
The rear Chats route and forward conversation remained under root Navigator
1. UIKit reported one cancelled Back outcome followed by one committed
Back outcome in each configuration. A longer held geometry run repeated
those outcomes in both configurations. An earlier long swipe that held
before releasing sometimes failed to complete in both configurations.
The final run used the same short held cancellation followed by an
unheld committed swipe in both.

Both captures used native 3× pixels in the same viewport and the same
physical drag. At the held plateau the outgoing body edge was at x193 px
in both images, about 64.3 points of travel from x0. The back chevron
spanned x93–122 px in both, with a center at 35.8 points. This aligns with
the previous standalone control around x37 at approximately 68 points of
travel. In the full run with the corrected result text contrast, the
candidate also held the same x35.8 chevron at 68.3 points of body travel.
The active Search captures show readable Dart results in that full
passing run. The two comparison frames use the exact matched 64.3-point
held geometry run of the same controller configuration. The later fix
changed only the probe's result text color.

![Dart results and native keyboard from Chats and Calls, followed by standalone and detached Back at matched body travel](phase_15_navigation_bar_evidence/ios-26-detached-chat-probe.jpg)

The feasible mapping preserves one ordinary root UINavigationController
for both route items and puts only the Search-capable tab controller
under Home. Shipping it would require decisions on route-local controller
attachment and removal, viewport and result attachment through the existing
AppBarSearch pipeline, hit testing outside native chrome, iPad, appearance,
and dismissal and accessibility parity. The experiment used short query
transport, compact portrait, and ordinary pushed routes.
