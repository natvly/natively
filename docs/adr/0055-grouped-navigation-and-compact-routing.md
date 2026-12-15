# ADR-0055 — Grouped navigation and compact routing

Status: scoped production implementation approved in the coordinating
review on 25 November 2026. Public admission depends on the verification
below. The review rejected projecting independently routed sibling branches
directly as the children of a UIKit tab group.

## Context

[ADR-0053](0053-scaffold-navigation-shell.md) assigns a stable identity and
local Navigator to each paired branch. The app commits selection and UIKit
owns the presentation and its native interactions. Apps can already use an
ordinary Library branch with in-branch routes for Albums, Artists, and an
artist detail screen.

On the iPad Pro 11-inch simulator on iPadOS 26.4, a stock
`UITabBarController` rejected a root `UITabGroup` with a nil controller
provider. With a real Library root, selecting Artists changed
`selectedTab` and `selectedChild` to Artists, but the visible controller
was Library with the sidebar both visible and hidden. The same result held
after a controlled compact trait change and restoration to regular width.
Using the default Albums controller as the group provider instead left
Albums visible while Artists was selected. The inactive Artists controller
retained its two-screen stack in both runs. This rules out using leaf identity
and branch retention alone as proof that the selected content is displayed.
The first probe used programmatic selection.
[Apple tab bar and sidebar guide](https://developer.apple.com/documentation/uikit/elevating-your-ipad-app-with-a-tab-bar-and-sidebar)

A follow-up stock run used one Library navigation controller. A cold
link showed Artist Sunset detail and selected Artists. A declined Albums
tap kept the detail. With permission enabled for the second launch,
sidebar taps showed Albums, Artists and Library Overview. The overview
opened the same artist detail. A controlled compact trait kept the detail
visible. Two native Back taps then returned to Artists and Overview.
The instrumented run confirmed that the compact strip kept Library
selected. Returning to a regular trait showed Overview with the
corresponding selected child.

The stock nested navigation bar's Back item sat at x=10 while the
visible sidebar covered that region, making regular-width Back
unreachable in that arrangement. The passing follow-up closed the
sidebar before exercising the compact route and Back. Applying the native
guide's left inset moved Back to x=290, but the sidebar's modal scrim still
intercepted the tap. In this test window, requesting UIKit's tiled sidebar
also left the original Back position unhittable. Those probes did not
establish a regular-width mapping that keeps both controls interactive.
After closing the stock sidebar in the same regular-width window, the
native Back button at x=10 became hittable. Two native taps returned
from Artist detail to Artists and then Library Overview. Compact Back
also passed after dismissal. The reproduced restriction was while UIKit
presented the modal sidebar. In a separate stock iPadOS 26.4 XCTest, the
same iPad at 1210 × 834 points presented the sidebar docked with
`sidebar.preferredLayout = .tile`. The Artists row was visible at x=26
and the native detail Back button was hittable at x=300. Two actual Back
taps, with the sidebar left open, reached Artists and Library Overview.
The resolved presentation varies by window geometry, so Back acceptance
must cover both the open docked sidebar and the modal sidebar after
dismissal.

### Disposable Natively landing-branch integration

UIKit rejected replacing the already mounted ordinary Library tab with a
group that returned the same pane. Its assertion stated that a view
controller cannot be shared between multiple tabs. The working fixture
created the group as the pane's sole owner from the first tab
configuration. Each UIKit sidebar leaf represented an intent for the
existing Library Navigator. The app could decline that intent and the
fixture reflected the visible route in the selected sidebar row after
commit.

On iPadOS 27, a cold URL passed through Natively's ingress store and
Router to Artist sunset detail. The test injected the URL at the native
scene boundary. Domain association and external app delivery remain
unverified. The Artists row showed selected. Declining Albums retained
the detail and selection. In the 834-point window, UIKit's modal sidebar
made Back unhittable at x=10. Dismissing the sidebar made Back hittable
at the same position. Dragging the actual window handle to approximately
375 points retained the selected Library tab, artist route and a changed
state value. Two native Back taps returned through Artists to Library
Overview. After restoring the regular width, an accepted Albums tap
showed Albums and selected its sidebar row.

At 1210 × 834 points, the same Natively fixture kept the tiled sidebar
open. The native detail Back button was hittable at x=290. Two native
Back taps returned to Artists and then Library Overview. The sidebar
kept Artists selected on the first pop and selected Overview on the
second.

An enclosing Back test opened the group from a launcher, opened the
detail again, and used two native Back taps to unwind to Library
Overview. In the 1210-point docked window, the enclosing gesture began at
x=542 while the sidebar row ended at x=264. The short swipe reached
6.5% interactive progress and cancelled on the existing outer Navigator
with Overview still selected. The longer swipe reached 52.5%, committed
one outer pop and returned to the launcher. Stock UIKit on the same
iPadOS 27 simulator used an enclosing `UINavigationController` with its
visible native navigation bar and public content-pop recognizer. With the
same pane origin and the sidebar open, its transition coordinator reported
cancellation after the short swipe and the longer swipe returned to the
launcher. An earlier swipe that originated inside the sidebar stayed in
the grouped route.

The fixture used existing Natively ingress, Router, route-first branch
and local Back behavior. It used a test-only UIKit group projection.
App code owned section routes and selection veto. Natively retained the
Library branch and projected its viewport. UIKit owned chrome, resolved
sidebar placement and hit routing. The experiment did not add a
production API or change the admitted flat shell.

## Decision

Use a canonical Library branch with ordinary in-branch routes. In a
regular-width sidebar, an optional Albums or Artists row invokes the
same route the Library landing page can open. The scoped production
decision follows the demonstrated UIKit ownership of the group pane,
native selection and Back.

On compact iPad, iPhone, Android and earlier iOS, Library remains an ordinary
destination. The Library landing page provides reachable links into the same
route tree. A link to an artist detail selects Library and opens the
canonical artist route under the same app and local navigation ownership.
Width changes preserve the logical selection, visible route and retained
state. UIKit owns whether the regular sidebar or compact strip is visible.

### Scoped public declaration

```dart
IOSNavigationBarOptions(
  mode: IOSTabPresentation.tabSidebar,
  sidebarGroup: IOSNavigationSidebarGroup(
    destinationIndex: 1,
    sections: [
      IOSNavigationSidebarSection(
        location: '/library',
        label: 'Overview',
        symbol: SFSymbols.book,
      ),
      IOSNavigationSidebarSection(
        location: '/library/artists',
        label: 'Artists',
        symbol: SFSymbols.person,
      ),
      IOSNavigationSidebarSection(
        location: '/library/albums',
        label: 'Albums',
        symbol: SFSymbols.recordCircle,
      ),
    ],
    shouldSelectSection: (section) => libraryPolicy.allows(section.location),
  ),
)
```

The optional group lives on the paired `NavigationBar.ios` declaration
with `mode: IOSTabPresentation.tabSidebar`. It addresses one ordinary
route-first branch by index. The existing
destination supplies the group title, icon, enabled state and compact
entry. The first section is the branch's default concrete page. The rest
are distinct concrete immediate child pages in that same Router. Match
selected sections using the committed route's existing ancestor entries,
so Artist detail selects Artists. A presented overlay keeps the covered
page's section. An unmatched page retains the ordinary group selection.
Use the mounted branch's existing identity and the canonical section path
for the UIKit root and leaf identities. Titles and symbols can update in
place. A change in group or section identity requires a remount, and a
width change retains identity. Customization and persisted placement are
deferred.

A sidebar tap supplies an intent through the paired host. An optional
`bool Function(IOSNavigationSidebarSection)` allows an app to veto it once
before any branch or route change.
With permission, the existing Library Navigator resolves that location
through its normal Router, including its route guards. Committed route
publication updates native selection once. App links, Back and
programmatic routing do not issue sidebar callbacks. When Library is
inactive, the ordinary destination callback must first commit the
Library index. As with the existing controlled selector, the callback may
decline and leave the current branch in place. An approved tap can wait for
the paired shell's existing lazy Navigator readiness. A later independent
programmatic branch selection retains the branch's committed route.

The initial production candidate is paired iPadOS 27 with host capability
9. An iPad can resolve to the compact strip without losing Library or its
routes. The same declaration uses ordinary destinations on iPhone, Android,
earlier iPadOS, older native hosts and standalone compositions. Keep the
section links available in the Library landing page on every platform.
The candidate requests UIKit's tiled preference for this grouped
presentation. UIKit decides when it can dock and handles modal dismissal
and Back hit routing.

The proposed ABI delta is one optional `iosSidebarGroup` object on the
existing paired configuration. It carries the destination index, ordered
section IDs, labels and symbols, and the nullable committed section index.
`tabSectionIntent` carries two unsigned index bytes for the destination
and section. Validate exact payload length, index bounds and the current
group before dispatch. The Dart veto remains local. Use the existing
route-first branch, Navigator commit and viewport paths. Each native
leaf represents a sidebar row within the same Library pane. It
contributes no app route stack. Capability 8 and earlier hosts receive the
current ordinary payload. Approval would add this paired-only
amendment to ADR-0053 and the paired ABI inventory while retaining
ordinary index intent, Search, prominence and accessory capabilities.

## Alternatives considered

| Option | Selection and deep links | Back after a window change |
| --- | --- | --- |
| Canonical landing branch with routable leaves | UIKit can expose a Library root and section links. The existing Library Navigator owns the section and detail routes. A deep link uses the same paths as an in-app link. A sidebar tap must commit the matching visible route once and show the matching section title and selected trait. | The current Library route remains visible through resize. A native Back inside Library follows its existing local stack. Back at the Library root follows the enclosing navigator. The app should be able to reach any essential section from Library in compact widths. |
| UIKit managing navigation controller | UIKit constructs the selected ancestor and leaf stack. Natively must decide how to reconcile app links, app veto and local pushes with the UIKit-owned hierarchy using public APIs. The active UIKit leaf must identify the same route the app exposes. | Prove which stack owns Back with an active detail during regular-to-compact transitions. Interactive cancellation must preserve the detail and full selection. This option changes existing branch and native interaction ownership and needs explicit ADR approval before implementation. |

Using the group's default child as a substitute for the root controller
failed the visible-content check above. The chosen contract has to keep
the active route and visible content in agreement throughout UIKit's
adaptation.

## Consequences and acceptance

Before admitting either option, drag the same iPad window through regular
and compact widths with an active detail. Verify the selected row, visible
pane and retained detail after a section switch. Exercise disabled rows,
cancelled and completed native Back with a docked sidebar visible, after
dismissing a modal sidebar, and through enclosing routes. Verify the
ordinary Library flow on earlier iOS
and Android and confirm accessible reachability of every essential
section. An accepted implementation will use the existing Router,
Navigator, viewport and native tab host where their ownership contracts
suffice.

User customization stays open until a grouped presentation and stable
authored identity have been accepted. Reordering, persisted placement,
user hiding, nested groups, and managing multiple mounted branch graphs
are separate decisions.

## Reversal conditions

Prefer the managing-controller option only if the landing branch cannot
provide native selection and visible content through public UIKit APIs,
and a stock managing-stack probe proves the deep-link, resize and Back
contract. Keep the ordinary Library destination if neither option meets
it.
