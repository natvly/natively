# Phase 14A content-area pop: proposed ADR-0024 amendment

Status: **historical proposal; accepted into ADR-0024 by explicit project-owner
approval on 2026-10-01; production implementation remains pending**.

## Evidence and contract gap

On 1 October 2026, the project owner supplied an iPhone 17 Pro Simulator
recording of Settings performing an interactive page pop that the owner
started away from the leading edge. The video shows the transition but does
not display a touch indicator; the start location is the owner's direct
observation. Apple's public
[`UINavigationController.interactiveContentPopGestureRecognizer`](https://developer.apple.com/documentation/uikit/uinavigationcontroller/interactivecontentpopgesturerecognizer)
documentation says that UIKit can recognize a leading-to-trailing pan across
the navigation controller's content area when the edge recognizer does not
cover it.

The isolated UIKit control in `tool/ios_navigation_control` used a slow
horizontal pan from 35% to 95% of screen width at 55% of height. On the tested
iOS 26.0 iPhone 17 Pro Max Simulator, the visible-bar configuration popped
(`testVisibleContentSwipe`); the hidden-bar configuration did not
(`testHiddenContentSwipe`). Both expectations passed in separate XCUITest
runs. This is configuration-specific evidence, not a claim for every iOS
release, device or content hierarchy. Natively's existing public-example test
asserts that a mid-screen swipe is rejected by its accepted edge-only
fallback. This is intentional under current ADR-0024 but differs from the
native interaction the owner demonstrated.

## Proposed normative change to ADR-0024

Replace the edge-only restriction in the Decision section with:

> For supported configurations where standard UIKit navigation is observed to
> admit a leading-to-trailing content-area pop, the no-chrome fallback may
> admit a native horizontal pan beginning away from the leading edge. The
> existing iOS page-navigation adapter owns admission, progress and
> finish/cancel decisions; UIKit continues to own the navigation-controller
> transition and lifecycle. The same internal custom animator is selected only
> for an admitted interactive page pop. Programmatic transitions continue to
> use UIKit's standard animator. Dart receives no progress and the existing
> ADR-0023 terminal settlement remains authoritative.
>
> Content-area admission must be selective, not an unconditional full-screen
> gesture capture. Native scroll views, controls, text editing, presented
> overlays and system gestures retain their appropriate priority. Before this
> capability is enabled on a claimed configuration, real native tests must
> verify root/overlay rejection, horizontal and vertical scroll competition,
> leading-edge controls, RTL, focus/editing, cancellation, exactly-once commit,
> accessibility and reset/teardown. Do not widen a supported range from an OS
> version number alone.

This proposal extends only the native gesture-admission surface. It does not
approve a new logical stack, ABI event, Dart-driven animation, private UIKit
API, generic animation primitive or Phase 15 navigation chrome. The existing
fallback recognizer and transition path should be inspected first; any new
native mechanism needs separate justification under `AGENTS.md`.

At the time of this proposal production was edge-only. The owner subsequently
approved the amendment now recorded in [ADR-0024](../adr/0024-ios-no-chrome-interactive-page-pop.md).
This document preserves the proposal and evidence; it is not a claim that
production content-area swipe has been implemented or verified.
