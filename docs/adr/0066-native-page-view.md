# ADR-0066 Native scrolling for PageView

## Status

Accepted in coordinating review on 28 November 2026 for the finite,
full-viewport experimental slice. See the
[test record](../tasks/page_view_2026-11-28.md) for the verified boundaries.

## Decision

Add `PageView`, `PageView.builder`, and `PageController` as experimental APIs.
Pages are children inside one route. Their selection does not affect the route
stack. Initially admit finite, full-viewport pages. Paging runs horizontally by
default, and vertical and reversed axes use the existing logical offset mapping.
Default touch paging settles on a page, while `pageSnapping: false` uses the
ordinary native scroll settlement. Release speed and deceleration follow the
platform mapping verified in the native probes.

### Existing abstractions inspected

- `LazyScrollView`, `LazyViewportStrategy`, and the list child delegates already
  own Dart child reconciliation, layout, retention, keyed moves and prepared
  viewport ranges. Add fixed viewport-sized page geometry within that path.
- `ScrollController` and its attached position already deliver scroll samples,
  stage programmatic moves and complete interrupted native animations. Extend
  the attached position for logical page units and reuse existing pixel
  commands and events. A page-specific controller is necessary because callers
  request and observe pages independently of the physical viewport size.
- `NativelyScrollView` on both hosts already owns drag and animation lifetimes,
  bounds, direction, prepared range and keyboard interaction. `PageView`
  adds a page boundary contract to that viewport.
- The route already determines whether a native pan belongs to Back. Keep
  that arbitration. The pager's descendants keep independent scroll positions
  under the existing nesting policy. An orthogonal descendant scroll remains
  a real scroll view. Automatic selection of a route's content scroll for a
  horizontally paged series of vertical lists is outside this proposal.

### Ownership and transport

Dart supplies the tight viewport-sized child frames, finite count and
prepared children. Existing virtualization retains the range that surrounds
the visible pages. The existing key and delegate mapping preserves retained
child identity. State outside the kept range follows the existing lazy
lifecycle. Keep enough adjacent children ready for a native page turn.

Natively observes fractional logical page from native scroll pixels and the
measured page extent. It emits `onPageChanged` when the rounded page changes,
including a reversal before settlement, with no mount callback for the
initial page. Native events remain coalesced as for ScrollController. Reuse
the existing launch-position, explicit move and animation-completion
mechanisms. A request after attachment and before a nonzero viewport becomes
the first layout's startup page. A viewport-size change preserves its logical
page. Remap at the existing native geometry boundary, subject to the current
native interaction rules, and prepare the corresponding range in Dart.
Native input still owns the offset during a drag.

UIKit uses `UIScrollView.isPagingEnabled` when the page size matches its
viewport. UIKit owns target selection, deceleration and bounce. The existing
scroll host observes live fractions and UIKit arbitrates child scrolls and route
Back. In a matched stock `UIScrollView` probe, a direct request to the public
`accessibilityScroll` hook returned false. The paging host implements that
documented hook for a backed adjacent page and posts UIKit's page-scrolled
notification with the localized page numbers. At a boundary, the request
continues through the normal accessibility chain.

Android has an existing native `ViewGroup` scroll host that uses
`ViewConfiguration`, `VelocityTracker`, `OverScroller` and `EdgeEffect`. Android
SDK scrolling primitives lack a page-snap switch. The existing host supplies a
page-aligned destination to that host's existing native settlement, using its
velocity threshold, direction and scroll bounds. A slow release settles to
the nearest page. A cancelled tracked drag has no fling velocity. The pager
intercepts touch movements on its dominant axis and handles Android's standard
accessibility scroll forward/back actions.
AndroidX `ViewPager2` and `RecyclerView` with `PagerSnapHelper` were considered.
Their native adapters would own page attachment and layout, which would change
the existing transactional, Dart-laid-out child hierarchy. The proposed
mapping keeps the current Android host and native physics primitives. A
separate pager, recognizer, or Kotlin animation driver is unnecessary.

One optional typed scroll property selects the paging mode in the existing
canonical mutation stream. Validate it before effects, negotiate it through
the existing host capability mechanism, and leave ordinary scrolling,
record encoding, node types, event kinds and rendering paths unchanged.
Fresh SDK snapshots must carry both native hosts and the Dart capability
reader. Older hosts must fail clearly for the experimental request rather
than silently degrading its snap or interaction contract.

[UIKit paging](https://developer.apple.com/documentation/uikit/uiscrollview/ispagingenabled),
[UIKit accessibility scroll](https://developer.apple.com/documentation/objectivec/nsobject-swift.class/accessibilityscroll%28_%3A%29),
[Android OverScroller](https://developer.android.com/reference/android/widget/OverScroller),
and [AndroidX ViewPager2](https://developer.android.com/reference/androidx/viewpager2/widget/ViewPager2).

## Pinned API inventory

Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The pinned
[`page_view.dart` source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/page_view.dart)
governs signatures and defaults.

| Surface | Proposed disposition |
| --- | --- |
| `PageView` and `PageView.builder` fields `key`, `scrollDirection`, `reverse`, `controller`, `pageSnapping`, `onPageChanged` | Admit using the existing Axis, keys, native scroll ownership and defaults. |
| Default `children = const <Widget>[]` and resulting `childrenDelegate` getter | Admit list delegate composition with Natively's finite child model. |
| Builder `itemBuilder`, `findChildIndexCallback`, `itemCount` | Admit required finite `itemCount` and Natively's non-null indexed builder. Flutter's omitted count and null-terminated builder are deferred to the unbounded lazy-delegate slice. |
| `PageView.custom` and its `childrenDelegate` argument | Deferred until custom PageView delegates have a native range/readiness contract. Its other fields are the same as the ordinary constructor. |
| `allowImplicitScrolling` | Flutter's cross-page implicit accessibility focus traversal is deferred to a native accessibility focus slice. Ordinary platform page-scroll actions are in scope and must be verified. |
| `scrollCacheExtent` | Deferred to the viewport-relative cache API slice. The native readiness runway is internal. |
| `restorationId` | Deferred to the scroll restoration subsystem. |
| `physics`, `scrollBehavior`, `dragStartBehavior`, `hitTestBehavior`, `clipBehavior` | No admission of arbitrary Flutter physics, input, hit-testing or clip overrides. Use the existing native behavior, selection and viewport clipping. |
| `padEnds` | Deferred with variable page extent. Both values have the same effect for full-viewport pages in Flutter. |
| `PageController.initialPage = 0`, `page`, `jumpToPage`, `animateToPage`, `nextPage`, `previousPage` | Admit with Natively's single-position ownership, clamp to finite bounds, and the admitted native curves and durations. `page` is nullable before viewport dimensions are available and uses the existing unattached/disposed error policy. |
| `PageController.viewportFraction = 1.0` | This slice uses the default full extent. Fractional and oversized page widths are deferred to the variable-extent native snap slice. This does not constrain fractional progress. |
| `PageController.keepPage` | Flutter PageStorage persistence is deferred to the page storage subsystem. Compatible mounted state and resize continuity are covered here. |
| `PageController.onAttach`, `onDetach`, `createScrollPosition` | Deferred with ScrollController's Flutter-specific attachment hooks and position subclass API. |
| Inherited `initialScrollOffset`, `position`, `hasClients`, `offset`, `jumpTo`, `animateTo`, `attach`, `detach`, `hasListeners`, `addListener`, `removeListener`, `notifyListeners`, `dispose` | Existing Natively single-position and native pixel contract. Replacing the controller applies the new controller's initial page. |
| Inherited `positions`, `debugLabel`, `debugFillDescription`, `debugAssertNotDisposed`, `maybeDispatchObjectCreation` | Flutter multi-position and diagnostic surfaces are outside the admitted controller API. Ordinary Dart object methods remain available. |
| Inherited `keepScrollOffset` | Deferred to scroll storage. |
| `PageMetrics`, `PageScrollPhysics`, Flutter diagnostic builder and ScrollNotifications | No new Flutter rendering/physics/notification API in this slice. |

## Acceptance

- Flutter oracle covers fractional drag, centered-page events, a cancelled
  advance, initial page, lazy identity, resize and programmatic navigation.
- Dart regression tests assert geometry and retained identity from independent
  expected page sizes, bounds, callback ordering, axis and direction mapping,
  short/empty lists, pre-layout commands and disposed controllers. Verify
  native properties, capability rejection and animation terminal handling.
- Test real touches on approved idle iOS and Android devices. Exercise
  fractional movement, released and reversed partial drags, isolated vertical
  scrolling and diagonal movement, edge Back, Continue, rotation, and
  accessibility page navigation. Verify host inputs, observable Dart callbacks
  and painted pages independently.
- Update the FreshLine source snapshot and add its overlay provenance after
  the scope passes. Preserve its authored screens and current source overlays.
