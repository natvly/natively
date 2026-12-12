# ADR-0056 — Hosting a standalone primary scroll in the selected UIKit pane

Status: Approved in coordinating review for the bounded production scope below.

## Context

[ADR-0053](0053-scaffold-navigation-shell.md#standalone-containment-evidence)
keeps a standalone Scaffold body in its enclosing route. The selected UIKit
pane observes the route's nominated sibling scroll through
`setContentScrollView(_:for:)`. This works when the scroll participates in
the pane's first appearance. In the matched iOS 27 control, UIKit could read
a newly assigned sibling scroll after appearance and still left the bar
expanded. Search Close restored the same pane with its observation already
available and the next drag minimized.

Chat first builds a progress indicator while it fetches remote rows. Its
first list is created after the pane has appeared. Binding an existing scroll
earlier cannot change that order. Stock UIKit minimized on the first eligible
drag both when an empty scroll received data later and when the selected pane
received a new descendant scroll after appearance. The disposable Natively
probe tested the latter with Chat's original loading-to-list flow.
[Release evidence](../tasks/phase_15_navigation_bar_release_checks.md#cold-chat-data-readiness)

## Approved boundary

Use one native placement for the direct standalone Scaffold's already
nominated primary scroll, when UIKit owns an active scroll minimization
policy. Keep that exact native scroll and descendant content. Place them in
the selected ordinary UIKit pane when the app's committed selection matches
that pane. This lets UIKit discover a late scroll within its own descendant
hierarchy. The existing route continues to own its Dart body, selection,
AppBar and Back. The same Navigator and existing standalone tab and Search
controllers own their current destinations and transitions.

Natively must resolve the nominated node and canonical route owner, preserve
parent-relative Dart geometry and view order in the host, and retire the
placement before its former parent or scroll is released. Hidden branches
and Search need their normal activity and routing rules. On Search and
enclosing Back cancellation the subtree must retain its state and native
identity. UIKit remains the source of tab minimization, clipping, hit testing
and child appearance. Android and existing standalone iOS fallback paths
continue to use their ordinary route placement when this scope is unavailable.

Start with a direct route whose primary scroll already uses UIKit's automatic
inset adjustment. The pane's adjusted bottom inset includes its tab chrome.
Hosted placement must withdraw the standalone sibling's extra Dart scroll
padding for the acknowledged hosted scope. In the iPhone probe the sibling
used 9,105 points of scroll content and a 34-point adjusted bottom inset.
Moving the same scroll to the pane added a 139-point adjusted bottom inset
while retaining the 105 points of Dart padding. A single-owner control used
9,000 points of content and the pane's 139-point adjusted inset, restoring
the same resting clearance. The route's 153-point top and 34-point bottom
safe area remained the source for its other content.

This amends the containment allowance in ADR-0053. Placement uses the existing
primary scroll nomination and the registry's validated route association.

## Capability and acknowledgement contract

Navigation bar options capability 11 admits this placement on iOS 27 and
later for the compact iPhone standalone controller. The first scope is the
direct Scaffold's already nominated automatic-inset vertical primary scroll,
with its normal full-body viewport and `.onScrollDown` policy. Natively
requires a published route, a current ordinary pane matching the app's
committed selection, and a supported route and pane geometry. Split, sidebar,
competing content and explicit extension keep the existing sibling path.

Standalone metadata version 11 adds `iosHostedPrimaryScroll: true` alongside
the existing positive `iosPrimaryScroll` ID. The value is only valid with a
scrolling minimization policy admitted above. The same ID is the primary
observation and the placement candidate. There are no new node types, opcodes
or application parameters. Intrinsic requests omit native associations.
Older runtimes, hosts below capability 11 and routes without a candidate keep
their existing metadata versions and ordinary observation.

The bar's `tabHostedScroll` event carries one little-endian `uint64`. A
positive value names the canonical scroll that is physically attached to the
committed UIKit pane and uses UIKit's adjusted insets. Zero retires the
acknowledgement. The host reports the current attachment after reconciling the
published tree. Search can cover the same pane and scroll while preserving
their placement and clearance ownership. A retained ordinary route that
temporarily leaves the window during a push keeps its hosted pane and its
UIKit insets until the route or canonical placement is retired. Stage and
abort never acknowledge candidate content. A publication hold restores the
old projection before installing its existing native shield. The native
mutation lifecycle also restores canonical placement before any structural
release. These operations
keep the registered scroll, its children and the app's Navigator identities.
The existing ordinary-refill gate still requires a `UIView` root for a
direct keyed replacement.

Dart accepts an acknowledgement on its owning direct footer only when the ID
still matches its current nominated automatic scroll. It withdraws only the
supplemental sibling bottom padding of that scroll. A new nomination, cleared
policy, revoked acknowledgement or retired footer restores the ordinary
padding path. The existing main-thread event callback samples the current
attachment at dispatch and calls Dart synchronously. A replacement published
before a queued revocation is dispatched supersedes that revocation. Bar
retirement invalidates the existing event registration and native identity.

## Verification required for admission

- Confirm the exact same app-authored late list cold-minimizes and reverses,
  with matching stock UIKit behavior and matched ordinary sibling controls.
- Verify AppBar actions, regular and inline accessory allocation and hits,
  keyboard occlusion, Search selection and Close, ordinary branch switches,
  app selection callbacks, and enclosing Back cancellation and completion.
- Verify a stable native and Dart identity through compatible updates,
  layout transactions, late replacement, removal, stage/abort, reassembly and
  restart. Test safe areas, rotation, regular and compact widths, and bottom
  list reachability. Validate the scope of clipping, overlapping controls and
  accessibility before admitting additional body compositions.
- Verify omission and old-host or earlier-OS fallback, including an app with
  no primary scroll. Keep the existing detached Search and accessory contracts
  on those paths where their independent capabilities apply.

## Existing application alternative

A route can keep its ordinary list mounted while data loads and update the
same scroll when rows arrive. That route already fits the sibling mapping.
The disposable retained-list arm isolated this behavior separately from the
hosted-scroll arm.
[UIKit content scroll observation](https://developer.apple.com/documentation/uikit/uiviewcontroller/setcontentscrollview(_:for:)) ·
[UIKit table data reload](https://developer.apple.com/documentation/uikit/uitableview/reloaddata())
