# ADR-0018: Lazy Viewport Virtualisation, Bounded Child Materialisation, and Cache Ranges

## Status

Proposed — implementation present, developer verification pending

## Context

Phase 11A established native-backed scrolling foundations via `SingleChildScrollView`, `ScrollController`, and native host scroll views (ADR-0017). However, `SingleChildScrollView` eagerly lays out and mounts its entire child subtree, making it unsuitable for large or unbounded datasets such as lists or grids with tens or hundreds of thousands of items.

Natively Phase 11B introduces virtualised scrolling through `ListView` and `GridView`.

Key architectural constraints:
1. **Dart-Owned Structural Layout**: Natively must continue to own which logical children exist, which children are mounted, child identity, child geometry, content extent, and lifecycle (`docs/LAYOUT.md`, ADR-0001, ADR-0017).
2. **Forbidden Native Structural Ownership**: Structural ownership must NOT be handed over to platform list controls such as `UICollectionView`, `UITableView`, `RecyclerView`, or Compose/SwiftUI lazy components. Native hosts provide only the physical scrolling container (`UIScrollView` / `NativelyScrollView`) and momentum physics.
3. **Decoupled Physics and Virtualisation**: Physical scrolling must remain native and frame-independent. Dart must NOT rebuild or relayout every frame during active scrolling. Scrolling within a safe materialised cache window must produce zero builder calls, zero disposals, zero structural layouts, and zero native mutations.
4. **Bounded Scalability**: Datasets with 100,000+ items must maintain bounded Dart `Element`, `LayoutNode`, and native `UIView`/`View` counts proportional strictly to `(viewportExtent + 2 * cacheExtent) / itemExtent`, rather than total item count.
5. **Direct Large Jumps**: Large jumps (e.g. `jumpTo(5000000)`) on fixed-extent lists or grids must compute target ranges in O(1) time without building, mounting, or iterating through intermediate items.

## Decision

### 1. Reusable Lazy Viewport Architecture

Rather than building separate virtualisation engines for `ListView` and `GridView`, Natively introduces a unified lazy viewport pipeline:

`BoxScrollView` also owns Flutter-compatible ambient obstruction padding. When the public `padding` is null, the scroll view consumes `MediaQuery.padding` only on its main axis and leaves cross-axis padding visible to descendants. Explicit padding replaces this automatic padding. Because the behaviour reads the ambient `MediaQuery`, an ancestor that has already consumed an inset does not cause it to be added again.

```text
LazyScrollView (Widget)
  └── LazyScrollViewElement (Element)
        ├── ScrollPosition (Logical metrics & native event handling)
        ├── LazyViewportStrategy (Linear list or 2D grid geometry provider)
        │     ├── ListViewportStrategy
        │     └── GridViewportStrategy
        ├── SliverChildDelegate (Child generation & key-based identity)
        └── LazyScrollLayoutNode (MultiChildLayoutNode for viewport & children)
```

The viewport abstraction separates:
- **Scroll mechanics**: Viewport dimensions, logical scroll offset, `maxScrollExtent`, insets, reverse, directionality.
- **Child sourcing**: `SliverChildDelegate` (`SliverChildBuilderDelegate`, `SliverChildListDelegate`).
- **Range calculation**: `LazyViewportStrategy` calculates active item index ranges `[startIndex, endIndex]` from logical scroll offsets and cache extents.
- **Child layout and positioning**: Children are positioned in absolute content space without requiring unmounted siblings to exist.
- **Child lifecycle and reconciliation**: Key-aware diffing retains mounted elements and native views across range shifts.

### 2. Child and Grid Delegate Architecture

- **Child Delegates**:
  - `SliverChildDelegate`: Abstract contract exposing `build(BuildContext, int)`, `estimatedChildCount`, and `findIndexByKey(Key)`.
  - `SliverChildBuilderDelegate`: Lazily calls `itemBuilder(context, index)`. Phase 11B currently requires a finite `childCount` for scroll-content estimation; unknown/unbounded child-count discovery is deferred.
  - `SliverChildListDelegate`: Wraps an explicit `List<Widget>`. While widget objects are pre-instantiated by the caller, element and native view materialisation remains lazy and bounded by the viewport window.
- **Grid Delegates**:
  - `SliverGridDelegate`: Computes `GridTileGeometry` based on cross-axis constraints and spacing.
  - `SliverGridDelegateWithFixedCrossAxisCount`: Calculates tile dimensions from an integer `crossAxisCount`, aspect ratio, and spacings.
  - `SliverGridDelegateWithMaxCrossAxisExtent`: Computes cross-axis count dynamically from `maxCrossAxisExtent` and available width/height.

### 3. Adaptive Materialisation Runway & In-Cache Scrolling Invariant

Lazy scrolling keeps the public `cacheExtent` as the guaranteed base cache in
both directions, but the runtime may temporarily extend the retained range in
the current direction of travel. The extension is derived from observed native
scroll distance and velocity, capped to a fixed number of viewport extents, so
memory remains bounded by the viewport rather than dataset size.

The host also coalesces dense physical-scroll notifications to a display-scale
cadence (with a 120 Hz upper bound) while preserving an immediate first sample
and the latest offset. This
prevents native callback floods from starving the deferred framework commit that
materialises the next range.

```text
slow scroll:
  base cache <- viewport -> base cache

fast downward scroll:
  base cache <- viewport -> base cache + predictive runway

scrollbar/random relocation:
  synchronously prepare the bounded destination Dart range
  -> defer layout/native commit until the native event stack unwinds
```

The safe window is derived from the currently prepared cache before/after the
viewport while reserving a guard band. Movement inside that safe window performs
zero structural work. Crossing it schedules one coalesced lazy-layout pass. A
discontinuous relocation larger than the viewport may reconcile the destination
range synchronously in Dart, but it still MUST NOT perform a native mutation
commit from inside the native event callback.

This preserves the runtime reentrancy contract while preventing the physical
viewport from repeatedly outrunning a small static cache during fast flings or
scrollbar scrubbing.

### 4. Sparse Content-Space Children & Native Stacking Order

Mounted children in a lazy list or grid are positioned at their absolute content-space frames:
- Child `5000` at `y = 280000, height = 56` is positioned directly in content space without requiring children `0 ... 4999` to exist.
- Native host view hierarchies contain:
  ```text
  UIScrollView / NativelyScrollView (viewport clipping & physical scrolling)
    └── Content Container (sized to total contentExtent)
          ├── Child 4988 (frame: y=279328)
          ├── Child 4989 (frame: y=279384)
          └── ...
  ```
- The native content container size reflects the full logical extent (e.g. `5,600,000` pt), allowing the native scroll view to maintain accurate scroll indicators and momentum without mounting offscreen children.

### 5. Fixed-Extent Fast Path and O(1) Large Jumps

For fixed-extent lists (`itemExtent`) and regular grids:
- Range calculation uses direct integer arithmetic:
  ```dart
  startIndex = max(0, (minVisibleOffset / itemExtent).floor());
  endIndex = min(itemCount - 1, (maxVisibleOffset / itemExtent).ceil());
  ```
- Executing `jumpTo(4500000)` jumps directly to target indices `[80350 ... 80370]` in O(1) time without building, measuring, or iterating through intermediate items.

### 6. Variable-Extent Strategy and Sparse Position Index

Variable-height lists use a sparse prefix-sum position index rather than walking
measured children or maintaining an O(itemCount) table. Unknown children use one
stable estimated extent; measured children are stored as corrections in a sparse
Fenwick tree. This provides:

```text
measured extent update:  O(log n)
prefix/item offset:      O(log n)
offset -> item lookup:   O(log n)
content extent:          O(log n)
storage:                 O(measuredItems * log n) sparse nodes
```

The estimate is deliberately stable while a list is mounted. Measurements refine
only the items actually observed, avoiding global estimate changes that would move
every unmeasured item and cause visible scroll-position jumps. `prototypeItem`
remains deferred until prototype measurement can be implemented without a hidden
eager/native control.

Fixed-extent lists and regular grids retain their O(1) arithmetic fast paths.

### 7. Child Identity, Keyed Reconciliation, and Lifecycle

- Children entering the retained range are inflated into `Element` instances and have native views created.
- Retained children that remain in the active range across a shift preserve their `Element`, `State`, and native node identities intact.
- Children exiting the retained range are cleanly unmounted; their `State.dispose()` is invoked and their native nodes are deleted via canonical `DELETE_NODE` mutations.
- Re-entering a previously unmounted logical item creates a fresh `Element` and `State` (state preservation without keep-alive follows the clean-room lifecycle).
- Keyed children (`ValueKey`, etc.) use a two-pass reconciliation algorithm matching keys across index shifts (e.g., inserts, deletes, reorders), ensuring state and native identity follow the key rather than the raw array slot.

### 8. Mutation Minimality

Range updates emit mutations strictly for differential changes:
- In an incremental scroll where the range shifts from `[10 ... 30]` to `[11 ... 31]`:
  - Exactly 1 `DELETE_NODE` mutation is emitted (for item 10).
  - Exactly 1 `CREATE_NODE`, `INSERT_CHILD`, and `SET_FRAME` mutation batch is emitted (for item 31).
  - Items `11 ... 30` receive 0 redundant mutations.

### 9. No Native Platform View Recycling

Phase 11B explicitly avoids native view recycling (e.g., reusing an offscreen Button view for a Text widget). Native object pooling introduces state leakage, type mismatches, and native-host complexity. Bounded materialisation with prompt destruction and creation via canonical FFI mutations satisfies all performance targets while maintaining clean architectural boundaries.

## Consequences

### Positive
- Large datasets (100,000+ items) run with bounded memory and predictable CPU performance.
- Physical scrolling remains native and frame-independent while the viewport stays inside the current safe materialisation window; hardware frame-rate delivery is not established by this ADR.
- Structural layout and widget composition remain 100% in Dart, preserving cross-platform consistency.
- `ListView` and `GridView` share identical virtualisation machinery, preventing duplication.

### Negative
- Variable-extent scrolling with unmeasured items requires progressive estimation of `maxScrollExtent`.
- Offscreen state is destroyed upon leaving the cache range; `KeepAlive` support is deferred to a future phase.

## Alternatives Considered

1. **Native Platform Collections (`UICollectionView` / `RecyclerView`)**: Rejected. Violates Natively's core architecture by surrendering layout, ordering, and data ownership to the host OS.
2. **Dart-Driven Per-Frame Scrolling**: Rejected. Causes bridge saturation, FFI overhead, and unnatural gesture physics.
3. **Eager Subtree Layout (`SingleChildScrollView` with Column/Wrap)**: Rejected. Unusable for large lists due to O(N) memory and layout blowup.

## Proposed amendment — native scroll-to-top ownership (2026-10-24)

**Narrowly approved by the owner, 2026-10-24, subject to the conditions below;
implementation pending.** This amendment does not approve a new scheduler,
synchronous native commit, ABI, or threading model. The approval applies only
to this amendment, not to the remainder of this Proposed ADR.

### Evidence and platform boundary

The owner supplied an iOS 27.0 probe of a status-bar tap from logical offset
24403. UIKit requested 21402 outside the prepared interval 24129–24668;
the gate ran once, completion was reported at 21402, and one subsequent
preparation batch released that intermediate destination. This is supplied
runtime evidence, not a new run performed for this amendment. Source inspection
confirms that `NativelyScrollView.scrollViewDidScroll` clamps using
`setContentOffset(..., animated: false)` and later releases only the requested
intermediate offset in `applyPendingPreparedOffsetIfPossible`.

Apple documents [scrollsToTop](https://developer.apple.com/documentation/uikit/uiscrollview/scrollstotop)
as a native status-bar interaction, enabled by default. On iPhone, multiple
onscreen scroll views with this enabled prevent the interaction. Natively does
not override that policy. Horizontal nested scroll views are not automatically
excluded by Natively; actual eligibility remains UIKit's decision.
Apple documents [didScrollToTop](https://developer.apple.com/documentation/uikit/uiscrollviewdelegate/scrollviewdidscrolltotop(_:))
as completion notification, and [setContentOffset](https://developer.apple.com/documentation/uikit/uiscrollview/setcontentoffset(_:animated:))
with `animated: false` as an immediate offset change. These documents do not
promise a particular intermediate sample frequency or define all animation
interruption behavior. The supplied probe, rather than an inferred Apple
guarantee, establishes the interruption in this reproduction.

Apple's [list and collection-view lifecycle presentation](https://developer.apple.com/videos/play/wwdc2021/10252/)
describes preparing and sizing cells before display. It is precedent for native
content preparation, not proof that arbitrary Dart children can be committed
synchronously inside a scroll callback. Exact intermediate visibility and timing
against an independent UITableView remain an empirical acceptance requirement.
Natively's deferred mutation contract cannot obtain that behavior merely by
calling `layoutSubviews` on its UIScrollView.

### Other offset paths: source audit, not runtime certification

| Path | Existing behavior | Evidence classification |
| --- | --- | --- |
| Status-bar scroll-to-top | UIKit animation enters the unconditional prepared-window clamp | Same failure observed in the supplied iOS 27.0 probe |
| VoiceOver/accessibility scroll | No Natively accessibility-scroll override; any resulting didScroll outside the window reaches the same clamp | Exposed by source; actual animation and failure not reproduced |
| UIKit scrollRectToVisible | No host override; an animated call can reach the same delegate clamp | Exposed by source; not an admitted direct Dart call and not reproduced |
| Natively ensure-visible | Native reveal sets suppressEnsureVisibleScrollDispatch, bypassing the clamp; touch interaction prevents reveal | Not the same clamp path; settled lazy-content coverage still needs verification |
| Keyboard reveal/cleanup | Uses the ensure-visible suppression path and native range cleanup | No basis to claim the observed status-bar cancellation applies |
| Large-title/inset adjustment | Logical conversion includes adjustedContentInset; host mapping is separately guarded | UIKit-originated changes may reach didScroll; no reproduced cancellation or basis for treating every adjustment as an animation |
| ScrollController jumpTo/animateTo | Host-batch application bypasses the gate; later CADisplayLink samples can encounter it | Natively's native animator differs from UIKit's status-bar animation; identical terminal failure is unproven |

The second scroll implementation in the Swift file is the non-UIKit macOS
compilation/test stub, not another runtime iOS scroll container.

Android uses a custom ViewGroup with OverScroller/ValueAnimator, not Android's
ScrollView. Its scrollTo also clamps outside the prepared window and releases
pending offsets; ensure-visible bypasses this. There are no host overrides of
smoothScrollTo, requestChildRectangleOnScreen, or accessibilityScroll in the
inspected sources. Therefore the clamp pattern exists, but a platform-owned
Android smooth-scroll cancellation has not been established. No Android change
is proposed without a reachable reproduction and platform evidence.

### Ownership analysis and classification

- Dart owns: item materialisation, structural geometry, cache selection and
  requested controller destinations.
- Natively owns: transport, prepared-range bookkeeping and deferred publication
  of coherent native children.
- Native platform owns: status-bar animation, touch physics and supported native
  accessibility interactions.
- Platform requirement being satisfied: let UIKit complete its own scroll-to-top
  interaction without an offset write that replaces its progress.
- Why existing ownership is insufficient: Natively's asynchronous preparation
  guard treats UIKit's intermediate offset as a new final destination, then
  overwrites the animation. The never-unbacked-window guarantee is imposed by
  Natively's preparation design, not by a UIKit requirement to clamp scrolling.

**Classification: remove the clamp/release intervention for an identified
UIKit-owned scroll-to-top interaction; keep the touch prepared-window protection
pending independent evidence.** This is a proposed contract change, not approval
to bypass all non-dragging offsets. `isDragging == false` alone cannot distinguish
status-bar animation, controller movement, accessibility, and inset adjustment.
No replacement animation, queued replay, timer, or enlarged eager materialisation
is proposed.

### Original proposal and acceptance scope

Approve allowing native scroll-to-top progress outside the committed prepared
window, with deferred Dart preparation following native progress. This relaxes
the existing no-unbacked-content guarantee during that interaction: transient
unbacked content may be visible. It does not relax settled-content correctness.
If transient unbacked content is unacceptable, this proposal must not be
implemented; a separate ownership design is required rather than another clamp.

Before implementation, identify the minimum supported native lifecycle signal
that scopes the exception, including user interruption and teardown. If this
requires new synchronization machinery rather than existing lifecycle handling,
return for approval with that specific design. The owner decision below supersedes the original request for approval and
limits implementation to the specified delegate lifecycle.

Acceptance must demonstrate one native animation reaching the top on both iOS
27.0 and 26.4, no replay after settlement, correct first-row materialisation,
unchanged touch drag/fling protection, and honest intermediate rendering compared
with UITableView. Include a real status-bar tap and bounded post-settlement
observation, not merely a call to setContentOffset. Audit retained pending offsets
and ordinary host-batch mapping so they cannot overwrite active native progress.
Test each admitted affected path from the inventory or explicitly retain its
unverified limitation. Reversed lists require preserving UIKit's physical-top
meaning rather than silently redefining it as Dart logical zero.

No new simulator/device runs were performed for this investigation. iOS 26.4,
VoiceOver, intermediate UITableView comparison, and Android runtime behavior
remain unverified. The owner's finger-scroll evidence (gate=0 over 54 seconds)
does not prove that touch protection is unnecessary in every workload.


### Owner decision — 2026-10-24

The owner approved the exception **only during UIKit status-bar scroll-to-top**.
Native progress may leave the prepared window and transient unprepared rows may
be visible. Settled content must be complete. Touch drag/fling protection remains
unchanged. VoiceOver, scrollRectToVisible and Android remain unverified and out
of scope; their inventory above is not permission to alter them.

This revised decision supersedes the earlier same-day condition requiring
preparation of only the destination top window. That condition is withdrawn.

Implementation conditions:

1. Begin the exception at `scrollViewShouldScrollToTop`; end it at
   `scrollViewDidScrollToTop`, `scrollViewWillBeginDragging`, or teardown. Use
   existing UIScrollViewDelegate lifecycle only. No new queue, epoch, timer,
   replay, destination prediction or preparation skipping. Dart preparation
   follows native progress through the existing coalesced scroll path.
2. Implement only after the iOS registry-lookup fix lands. Measure acceptance on
   top of that fix:
   - a real status-bar tap reaches the top in one native animation on iOS 27.0
     and 26.4;
   - report frames with visible unprepared rows during the animation and at
     settlement, against a plain UITableView baseline;
   - verify no offset write after settlement;
   - verify touch protection remains unchanged.
   If unprepared rows remain visible at or after settlement, report that with
   evidence; do not add a mechanism without owner approval.

Earlier dependency check on 2026-10-24 (superseded): implementation was held
until the direct `nativeView(_:)` lookup existed. The current implementation
preserves that lookup and the active-touch remap correction.

### Implementation and acceptance checkpoint — 2026-10-24

`NativelyScrollView` scopes the approved exception with the existing delegate
callbacks. While active, prepared-window clamping, pending-offset release and
logical remapping cannot write the physical offset. Completion, a new drag and
host cleanup discard pending prepared offsets and adopt UIKit's position.
Preparation still follows ordinary coalesced scroll events. No ABI, Dart
preparation mechanism, timer or replay was added.

Physical top is unchanged for reversed lists: it corresponds to the maximum
logical offset, so users see the content at the physical top, not necessarily
logical item zero.

Evidence and remaining acceptance limits are recorded in
[the status-bar acceptance record](../tasks/stage_3_appbar_evidence/status_bar_scroll_to_top_2026-10-24/README.md).
This checkpoint does not complete Phase 15 or broaden the approved exception.

### Owner lifetime clarification — 2026-10-24

The follow-up owner instruction excludes already-at-physical-top taps from the
exception and ends an active exception on content `touchesBegan`, including a
tap that never begins dragging. The existing completion, drag and teardown exits
remain. This corrects the lifetime used by ADR-0043; it does not admit synchronous
preparation for ordinary touches. Reverse retains UIKit's physical-top meaning.
