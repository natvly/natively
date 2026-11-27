# Proposed ADR-0054 amendment: detached Search status-region ownership

Status: **held; current reproduction does not justify implementation**.
This document records a draft, not approved for production. It proposes an
amendment to ADR-0054 and the detached Search ownership contract in ADR-0053.
It does not admit Flutter `systemOverlayStyle` or general window theming.

## Updated evidence, 20 November

The latest Chat-based fixture, rebuilt with the current native code including
origin-header hiding, displays readable status glyphs in forced dark and light
Search under a dark system, with both legacy and full schemes. No production
status forwarding was added. The more production-shaped stock baseline also
did not differ visibly from conditional forwarding. The earlier full-chain
probe was therefore insufficient to justify a new framework mechanism.

Recommendation: retain current production ownership and do not implement this draft unless a current
reproducible failure establishes the missing requirement. This is not a claim
that every older runtime, transition or window configuration is accepted.

The coordinator explicitly held this proposal on 20 November. The candidate
mapping below is retained as investigation history, not an implementation
backlog or normative requirement. Current inverse-system iPhone and regular
portrait iPad checks also show readable native glyphs without forwarding.

## Problem

Detached Search can provide a light native surface across the status region
while the application/window remains dark. UIKit's default status style is
then selected through an ancestor that does not represent the visible Search
surface. Forcing a page/window appearance from an AppBar is the wrong boundary.
Unconditional forwarding to a standalone tab controller is also wrong: its
ordinary inert panes do not own the Dart route body.

## Proposed minimum decision

Only while an attached detached Search controller owns the visible status
region, the existing native containment chain may delegate status style to
that controller. UIKit resolves the final style from the native controller's
existing effective appearance. Natively does not choose black/white glyphs,
infer luminance from arbitrary colors, or replay a Dart status-bar state.

The query is per presentation root and its actual window. It must not inspect
the application's key window, search globally across scenes, or store a global
active Search. The existing host currently admits one presentation controller
while navigators exist (`setPresentationController` rejects replacement).
This amendment does not silently promise simultaneous multi-window framework
hosting; independent native windows must remain unaffected.

Ordinary routes return their previous UIKit status-style behavior. A local
NavigationBar Theme or an inactive Search launcher cannot own the status bar.
Presented sheets retain their current native presentation ownership; this
proposal does not make a partially covering sheet inherit Search's style or
change modal capture rules.

## Native mapping under investigation

- Runner's root container delegates only to its own mounted navigation owner
  when that owner has an attached visible detached Search status owner.
- The native navigation controller delegates only for that visible route;
  otherwise it uses its existing UIKit behavior.
- The route delegates to its attached Search tab controller only while UIKit
  has selected the Search destination and that surface covers the status
  region. An ordinary tab selection yields no override.
- Native selection/containment changes request UIKit status appearance
  invalidation along that existing chain. There is no new queue, epoch,
  snapshot, or restore state machine.

The complete forwarding chain is necessary in the stock reproduction; merely
returning the child from custom UIViewControllers leaves the outer navigation
controller as the style owner. Setting Search's modal capture flag alone did
not fix the full chain.

## Restoration and transitions

Close, direct origin selection, removal and completed push must make the
delegation query return the currently visible native owner. The existing
Search dismissal and navigation transition contracts remain authoritative.
Cancellation must use UIKit's surviving containment; it must not replay a
cached foreground or manufacture a second settlement protocol.

Interactive transitions require evidence that UIKit's visible controller
query and invalidation lifecycle provide the intended boundary. The draft
does not assume `topViewController` or a Dart route list is sufficient during
an active gesture. If the native query is insufficient, investigate its
documented lifecycle before adding coordination.

On iPad, Search selection and editor activation may differ. Delegation follows
the surface that actually covers the status region, not keyboard visibility
or `UISearchController.isActive` alone. Regular and compact layouts need
matched evidence, including restoration after Close.

## Existing abstractions inspected

- Root presentation-controller registration and environment observation.
- Native page navigation, route controller and current Search chrome owner.
- Detached tab selection, native Search controller, results controller,
  dismissal and direct-origin return handling.
- UIKit `childForStatusBarStyle`, `preferredStatusBarStyle` and modal capture.

Reason a new abstraction is necessary:
- No new cross-platform abstraction is proposed. A conditional native
  navigation-controller override/root forwarding hook may be required because
  UIKit owns the status query through that controller chain. Its exact API
  and location remain unapproved pending empirical evidence.

Ownership analysis:
- Dart owns declared application theme and result content.
- Natively owns correct containment and identification of the visible surface.
- UIKit owns effective trait inheritance, status glyph style, Search and
  transition lifecycles.

Platform requirement being satisfied:
- Custom container controllers must nominate the child that supplies status
  appearance when their own surface does not represent the visible region.

Why existing ownership is insufficient:
- The root/outer navigation chain can retain system appearance while a nested
  Search surface intentionally adopts the opposite appearance.

## Evidence required if this candidate is reopened

Matched baseline/proposal captures for light/dark and dark/light, inherited
default in both system modes, ordinary route, active Search, native Close,
direct return, push, cancellation, and sheets. Validate independent windows
and regular/compact iPad without introducing a global appearance override.
Stock containment evidence alone does not accept the framework implementation.

Flutter API verified: no new public API; `systemOverlayStyle` remains deferred.

Flutter baseline: 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: UIKit controller appearance is authoritative; no
Flutter status overlay emulation or automatic arbitrary-color contrast policy.

[Apple container status ownership](https://developer.apple.com/documentation/uikit/uiviewcontroller/childforstatusbarstyle)

[Apple preferred status appearance](https://developer.apple.com/documentation/uikit/uiviewcontroller/preferredstatusbarstyle)
