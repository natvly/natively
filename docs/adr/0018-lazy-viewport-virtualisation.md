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

## Proposed amendment — leading-measurement correction for variable extents (2026-10-24)

**Status: Proposed, awaiting owner decision. Nothing below is approved or
implemented.** It amends §6 (variable-extent strategy) and proposes one ABI
addition. It does not change fixed-extent lists, grids, the prepared-window
protections, ADR-0043, or the approved status-bar scroll-to-top exception
except where condition 6 states otherwise.

### Problem and evidence

The owner reported on iPhone (iOS 27, 24 October 2026), after rapid flinging
deep into `examples/counter/lib/icon_button.dart` (100,000 rows, about 112 pt
each), a block of rows drawn about 56 pt apart. Each row kept its full height, so
each row covered the lower half of the row above. The block persisted while
the list was still and was corrected only by later scrolling.

Reproduced deterministically in Dart: a `ListView.builder` of 112 pt rows,
`jumpTo(2,800,000)`, then 60 native `scroll` reports moving up 40 pt each. The
visible rows overlapped in 424 frame/pair samples. After settling, eleven
visible rows still had 56 pt spacing and 112 pt heights. The disposable probe is
kept outside the repository; it becomes the regression test if this amendment is
approved.

Cause, from source:

1. The unmeasured-row estimate is a stable 56 pt (§6). It does not learn from
   measured rows.
2. `_recordMeasuredExtentsAfterLayout` deliberately skips children before the
   first visible child. Recording them moves the visible anchor's content
   offset, so the native offset would need a correction during active native
   scrolling.
3. Rows entering from the top while scrolling towards the start are therefore
   laid out in 56 pt slots and drawn overlapping. Momentum inside the prepared
   window causes no layout pass (ADR-0018 §3), so nothing re-measures them
   when they become visible or when scrolling stops.

Scrolling towards the end is unaffected: a row measured below the anchor moves
only rows after it, which are not yet visible. The same Dart code runs on
Android, so Android has the same defect; it was not reached in the Fold
performance check because those flings were short.

### Platform behaviour and precedent

- **Native ownership.** UIKit owns momentum on iOS (`UIScrollView`). Natively's
  `NativelyScrollView` owns it on Android through `OverScroller` (ADR-0017).
  Dart owns row geometry and content extent.
- **Today's correction path stops momentum.** Geometry corrections use
  `ScrollToMutation` with an absolute offset. Android's `jumpTo` aborts the
  `OverScroller`; iOS applies `setContentOffset(_:animated: false)`. Both are
  jumps. An absolute value is also stale during momentum: by the time it is
  applied, the platform has moved past the offset Dart last observed.
- **Flutter** (open source; studied as public behaviour) lays out leading
  sliver-list children backwards from the first laid-out child, using measured
  sizes. It reports a scroll-offset correction only when the leading edge
  becomes inconsistent with index 0. Flutter owns its physics, so its ballistic
  simulation simply continues from the corrected position.
- **UIKit.** Apple does not document whether shifting `contentOffset` (or
  `bounds.origin`) during deceleration preserves momentum. Content-recentering
  techniques rely on it in practice, but that is not a documented contract. The
  probe below settles it before any iOS mid-momentum correction is admitted.

### Ownership analysis

- Dart owns: which rows exist, their measured extents, their content-space
  offsets, the content extent, and any leading correction.
- Natively owns: carrying a geometry correction to the host atomically with the
  frames that require it, as a relative shift.
- Native platform owns: momentum, deceleration, bounce, and the current physical
  offset at the moment a correction arrives.

Platform requirement satisfied: native momentum must not be replaced or replayed
by Dart. Why existing ownership is insufficient: the only correction primitive
is an absolute jump, so Dart avoids corrections by leaving visible rows
unmeasured. That is Natively-created complexity, classified **replace**.

### Proposed decision

1. **Measure every laid-out child.** Remove the leading-child skip. Every mounted
   child is recorded in the pass that lays it out, so no row is ever drawn in an
   estimated slot once it exists natively.
2. **Leading correction instead of an anchor move.** `_SparseExtentIndex` gains
   one scalar, the leading correction `C`, added to every item's offset:
   `offset(i) = estimatedPrefix(i) + measuredDelta(i) + C`, with `offset(0) = C`.
   When a child before the anchor is measured with delta `d`, `C -= d`. The
   anchor and every item after it keep their content offsets; items before it
   take their measured positions upwards from the anchor. The Fenwick tree still
   holds only real measured deltas, so offsets stay monotonic and
   `indexForOffset(o)` becomes a lookup of `o - C`. The anchor is the first
   visible child that was already measured before this pass. When none exists
   (a deep jump's first layout), the anchor is the jump destination, which Dart
   already owns.
3. **When `C` is resolved.** A non-zero `C` is harmless while the leading region
   is far from the viewport: content in `[C, 0)` is unreachable, or, when
   `C > 0`, `[0, C)` is empty. It is resolved by shifting every offset by `-C`
   and the scroll position by `-C`, so nothing visible moves:
   - immediately on any Dart-owned offset change (`jumpTo`, `animateTo`
     start, `ensureVisible`);
   - when the leading region would enter the cache window (`pixels` within
     viewport plus leading cache extent of `|C|`). If native momentum is active
     at that moment, the correction is a relative shift (decision 4), subject to
     the probe.
4. **ABI addition: relative offset correction.** A new mutation,
   `CorrectScrollOffset(id, delta)`, is applied by the host in batch order,
   together with the batch's frames: physical offset `+= delta`, active momentum
   preserved.
   - On Android, `NativelyScrollView` adds `delta` to its fling origin, so
     `OverScroller`'s curve continues unchanged. This is Natively-owned code;
     no platform uncertainty.
   - On iOS, the host assigns `contentOffset` (public API) shifted by `delta`
     and never uses `setContentOffset(_:animated:)` for a correction. The probe
     below showed that this preserves UIKit deceleration on iOS 27.0 and 26.4,
     while `setContentOffset(_:animated: false)` ends it. No iOS deferral is
     needed.
   `ScrollToMutation` keeps its meaning: an authoritative jump.
5. **The estimate stays stable.** §6's stable-estimate rule is unchanged; this
   amendment needs no estimate learning. A learned estimate would reduce `|C|`
   and the scroll-indicator error after deep jumps. It is a separate decision.
6. **Status-bar scroll-to-top.** The approved exception's synchronous
   preparation at `scrollViewShouldScrollToTop` (ADR-0043) also resolves `C`,
   before UIKit starts its animation. UIKit then animates to true item 0. No
   write happens during the animation or after settlement, preserving that
   exception's conditions.

### Momentum probe (disposable evidence, before implementation)

Question: when the host shifts the physical offset and all content by the same
`Δ` in one main-thread turn during native momentum, does momentum continue with
unchanged velocity and no visible jump?

- **iOS 27.0 (394B2939) and iOS 26.4 (21D1D23A), simulator, plus the owner's
  iPhone 14 Pro Max only with the owner's permission.** A disposable probe app
  with a plain `UIScrollView`, 300 rows of 112 pt and no Natively code. An
  XCUITest fast swipe starts deceleration. On the first `scrollViewDidScroll`
  with `isDecelerating == true`, the probe shifts every row's frame and
  `contentSize` by `Δ = +560` and applies the offset shift with one variant
  per run:
  1. `contentOffset.y += Δ`;
  2. `bounds.origin.y += Δ`;
  3. `setContentOffset(_, animated: false)` as the negative control.

  A `CADisplayLink` logs offset per frame; the probe also logs
  `isDecelerating` and `scrollViewDidEndDecelerating`. **Pass:** frame-to-frame
  velocity across the shift is continuous within 5% of an unshifted control
  run, deceleration ends at the control's resting distance `+ Δ`
  (± 1 row), and a screen recording shows no visible jump. Also measure the
  same shift with `Δ = −560`.
- **Android Pixel_9_Pro_Fold (emulator-5554).** An instrumentation test on
  `NativelyScrollView` with nested scrolling off and on: inject a real fling,
  apply the proposed fling-origin shift at the third animation frame, and log
  `scrollY` per frame. **Pass:** the per-frame deltas match an unshifted control
  fling exactly, and the final position is the control's `+ Δ`.

The probe and its results are in
`docs/tasks/lazy_leading_correction_probe_2026-10-24/`. The probe code was
deleted afterwards.

### Momentum probe results — 2026-10-24

Run on the iOS 27.0 (394B2939) and iOS 26.4 (21D1D23A) simulators and the
Pixel_9_Pro_Fold emulator. The owner's iPhone was not used. Gestures were
injected touches, not a finger.

**UIKit.** The probe was a standalone app (`swiftc`, no Natively code) with
300 rows of 112 pt. One injected flick was used for every run, and the shift
was applied at the 20th deceleration callback. A control frame step decays by
about 0.97 per frame, and its two-frame bridge ratio across the marker is
0.926–0.933.

| Variant | iOS 27.0 | iOS 26.4 |
|---|---|---|
| control | 188 frames, 3.12 s | 188 frames, 3.12 s |
| `contentOffset.y += 560` | step 40.7 → 600.7; decay 0.958–0.974; bridge 0.937; 185 frames, 3.07 s | step → 606.7; bridge 0.932; 190 frames, 3.15 s |
| `contentOffset.y -= 560` | step → −516.7; bridge 0.933; 188 frames, 3.12 s | step → −538.7; bridge 0.939; 164 frames, 2.72 s (slower flick) |
| `bounds.origin.y += 560` | step → 605.3; bridge 0.943; 189 frames, 3.13 s | step → 594.0; bridge 0.943; 179 frames, 2.97 s |
| `bounds.origin.y -= 560` | step → −511.0; bridge 0.934; 190 frames, 3.15 s | step → −518.7; bridge 0.938; 186 frames, 3.08 s |
| `setContentOffset(_, animated: false)` | deceleration ended at the shift (20 frames, 0.32 s) | same (20 frames, 0.32 s) |

On the shift frame, the step equals UIKit's natural step plus Δ. The decay
ratio after the shift matches the decay before it and the control's.
`isDecelerating` stayed true, and deceleration ran its normal length.
Remaining run-to-run differences come from injected-flick velocity, not from
the shift. Rows and offset moved in the same main-thread turn, so the row's
on-screen position is unchanged by construction; this was not separately
screen-recorded.

**Android.** A temporary patch to `NativelyScrollView` added the proposed
fling-origin shift (`currY + shift` in `computeScroll`); it has since been
removed. Identical timed events were dispatched to a 200,000 dp
`NativelyScrollView`, and ±1400 px was applied 15 frames after release.

| Path | control | +1400 | −1400 | control repeat |
|---|---|---|---|---|
| plain fling | 7539 px | 7539 px (shift step 168 → 1568) | 7539 px (→ −1236) | 7539 px |
| nested fling | 7539 px | 7539 px (→ 1569) | 7539 px (→ −1247) | 7539 px |

Travel is shown after subtracting Δ. It is identical to the pixel in every
run, and the steps after the shift continue the control's decay. The nested
fling is already delta-based, so it needs only the content and `scrollY`
shift. The plain fling needs the origin shift.

**Conclusion.** Decision 4's relative correction preserves momentum on both
platforms. iOS uses `contentOffset` assignment; Android uses the fling-origin
shift. Not covered: a physical device, a real finger, and a visual recording
of the shift frame.

### Acceptance if approved

- Dart (independent geometry invariants, no expected values from
  `_SparseExtentIndex`):
  - during upward momentum after a deep jump, no visible rows overlap and
    visible rows keep their on-screen positions between reports;
  - after settling, every visible row's spacing equals its height;
  - reaching the top resolves `C`, and item 0 lands at offset 0;
  - corrections are relative and occur only per decision 3;
  - fixed-extent lists and grids emit no corrections;
  - the existing back-scroll stability test still passes.
- Native: host tests for `CorrectScrollOffset` in batch order on both
  platforms. On the Fold and the iOS 27/26.4 simulators, the owner's example is
  flung deep and back up, and recorded frames show no overlapping rows.
  Optionally, the owner judges feel on the iPhone.
- Documentation: `docs/FFI_ABI.md` gains the mutation; `docs/NATIVE_HOSTS.md`
  and `docs/SUPPORTED_SURFACE.md` are updated after tests pass.

### Alternatives considered

- **Learn the estimate (UITableView-like).** It reduces, but does not remove,
  leading overlap: rows differ from any single estimate. It also moves every
  unmeasured row and contradicts §6. Kept as a separate, optional decision.
- **Absolute correction during momentum.** Rejected: it stops native momentum
  and snaps back by the distance travelled since Dart's last observation.
- **Re-measure only when scrolling stops.** Rejected alone: rows still overlap
  for the whole momentum phase, as observed. It also needs a correction after
  settlement.
- **Native self-sizing (`UITableView`/`RecyclerView`).** Rejected by ADR-0018
  constraint 2.

### Owner decision — 2026-10-24

The owner approved this amendment, then accepted the following revision, which
was raised during implementation. It replaces decisions 2, 3 and 6.

- **Why.** A deferred leading correction would have needed ADR-0043's scoped
  synchronous preparation to carry a mutation it rejects, plus an
  end-of-animation signal from UIKit. Otherwise status-bar scroll-to-top lands
  away from item 0, or needs an offset write after settlement.
- **Revised 2.** Every laid-out child is measured. A measurement before the
  visible anchor still moves the rows after it in content space, and the visible
  anchor is kept stationary by correcting the scroll position in the same batch.
  That correction is now `CorrectScrollOffset(delta)`, relative and
  momentum-preserving (decision 4), not an absolute `SCROLL_TO`. No leading
  correction persists between batches, so offsets are always exact from item 0.
- **Revised 3.** No deferred resolution is needed.
- **Revised 6.** ADR-0043's scoped synchronous preparation keeps its approved
  shape: while it runs, children before the visible range are not recorded, as
  before this amendment. During the status-bar scroll-to-top exception, an iOS
  host applies the content change of a correction but not the offset shift;
  scroll-to-top therefore lands on item 0 with no write during the animation or
  after settlement.
- **Verification addition.** Before acceptance, a correction during an active
  finger drag must be checked on iOS and Android. If UIKit mishandles it, the
  host holds the correction until the touch ends, which needs owner approval.

### Implementation checkpoint — 2026-10-24

Implemented as revised by the owner decision above.

- **Dart.** `LazyScrollViewElement` measures every laid-out child, except during
  ADR-0043 scoped preparation. The existing anchor-preserving correction is now
  sent as `CorrectScrollOffsetMutation(delta)` with the layout's geometry,
  instead of an absolute `SCROLL_TO`. While a Dart-owned `SCROLL_TO` is
  uncommitted, or a Natively scroll animation runs, there is no on-screen anchor
  (or the native animator replays absolute positions), so no correction is
  sent: the destination offset stays authoritative and rows are still measured
  and positioned exactly. `controller.offset` after `jumpTo(x)` therefore stays
  `x`.
- **ABI 6.** It adds opcode `0x0E` (`CORRECT_SCROLL_OFFSET`, `nodeId`,
  `delta: float64`) in Dart, iOS and Android. Shared publication fixtures were
  renamed `_v6` and differ only in the header version. The owner's git-ignored
  `examples/navigation` project still references `_v5` fixtures and was not
  touched.
- **iOS.** The correction is applied at the end of its batch, by assigning
  `contentOffset` inside `applyHostMapping`. It has no offset effect during
  status-bar scroll-to-top.
- **Android.** `NativelyScrollView` shifts the offset and the running fling's
  origin.

Evidence:

- **Dart.** `lazy_back_scroll_overlap_test.dart`: no overlapping visible rows,
  and on-screen rows move exactly with each 40 px momentum step, through 60
  frames after a 2.8M jump; momentum gets relative corrections and no
  `SCROLL_TO`; scrolling back to the top lands on item 0 at offset 0. With the
  old skip rule restored, the first two fail. The back-scroll stability test now
  asserts one relative correction (a multiple of the 6 px estimate error) and no
  `SCROLL_TO`. Widgets: 944 passed; FFI wire tests cover the record and reject
  non-finite deltas.
- **Android.** 229 passed, including decoder, host (relative after geometry;
  unknown node, wrong type and NaN rejected), a correction mid-fling (plain and
  nested travel identical to a control fling) and a correction mid-drag (one
  shift, then the content follows the finger).
- **Devices.** On Pixel_9_Pro_Fold, a disposable fixture (since deleted) using
  the owner's rows jumped 2.8M deep, to item 49,975. Fast flings and slow drags
  back up through unmeasured rows showed evenly spaced rows mid-scroll and
  settled. The same on the iOS 27.0 simulator; status-bar scroll-to-top from
  item ~49,914 landed exactly on item 0.
- **Drag check (owner's verification addition).** A UIKit probe shifted
  `contentOffset` by 560 pt during an active drag. Every finger step moved
  content 20 pt before and after, the shift frame was 20 + 560, and the content
  kept following the finger. No hold-until-lift fallback is needed.

- **iOS RunnerTests, iOS 27.0 simulator.** Run with the Runner holding one
  Dart target. Both new correction tests passed (relative after geometry;
  unknown node, wrong type and NaN rejected; no offset shift during status-bar
  scroll-to-top). 56 tests passed. Of the 51 failures, 49 are mounted
  inspections that each need their own Dart fixture app, so they cannot pass in
  a single-target run. `testPublicationOpenMatchesDartV5ExternalLiteral` held a
  stale unspaced v5 literal; it was fixed and now passes.
  `testPublicationStageKeepsRealCandidateUnpublishedThroughContentReady` fails
  identically on `HEAD` without this change (it samples LTR where it expects an
  RTL route), so it predates this amendment.

Not covered: the owner's iPhone, a real finger, iOS 26.4 RunnerTests, and the
mounted inspections run per fixture. Phase 15 remains open.

### Geometry-order correction checkpoint — 2026-10-25

The relative correction baseline is the live logical offset at outer host-batch
entry, before any extent/direction properties in that batch. Both hosts retain
that baseline until batch completion. This fixes double-counting an extent change
for reversed/horizontal RTL lists; it does not change the approved interaction
policy or wire semantics. Real property-before-correction regression tests pass
on Android and iOS 27.0/26.4. See the [review evidence](../tasks/stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/README.md),
and the [scoped commit validation](../tasks/stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/commit-validation.md).
The stale wire headers introduced by b34f006 are repaired in the test fixtures;
no production decoder change was needed. Indicator scrubbing has not been
accepted by this geometry checkpoint.

### Proposed amendment — absolute indicator scrubbing (2026-10-25)

**Proposed; awaiting owner review.** This section does not amend any accepted
interaction policy. ADR-0043 remains approved for status-bar scroll-to-top only.

The [disposable comparison](../tasks/stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md)
reproduced blank viewports on b34f006 on iOS 27.0, absent in the same downward
indicator gesture on its parent. The prepared-window clamp already caused lag
on the parent. With leading corrections, Dart's prepared interval can move past
the pending absolute scrub request while a correction shifts the held native
position far outside that interval. iOS 26.4 reproduced the same mismatch.
This evidence does not authorize removing leading measurements or the overlap fix.

Ownership analysis:
- Dart owns row measurements, structure and canonical frames.
- Natively owns content-coordinate mapping and readiness acknowledgement.
- UIKit owns the absolute offset during indicator dragging.
- Android's current Scrollbar mapping supplies an indicator, not an admitted
  interactive fast-scroller; no Android ownership change is proposed here.

Platform requirement being satisfied: do not clamp, shift or replay a competing
position over UIKit's absolute indicator interaction.
Why existing ownership is insufficient: asynchronous protection can hold an
offset for rows no longer retained by a corrected random-access preparation.
Ordinary tracking/dragging flags do not distinguish indicator dragging, so a
private knob-recognizer class check is not an acceptable narrow guard.

Existing abstractions inspected: random-access base cache, leading measurement,
CORRECT_SCROLL_OFFSET, preparedBounds/pending prepared offsets, and ADR-0043's
existing range-only request/result boundary. No new abstraction is implemented.

**Proposed direction for review:** reuse ADR-0043's native-layout visible-range
readiness boundary for native absolute scrub progress. A Complete result must
cover the position actually owned by UIKit, including rows behind translucent
chrome; content-coordinate updates must not leave the pending position and
committed range referring to different coordinates. A native-owned absolute
interaction must not receive an anchor-preserving offset shift. Preserve exact
leading measurement and ordinary momentum behavior. Do not merely drop the
correction while leaving Dart pixels/ranges inconsistent.

There is no verified public indicator-only lifetime. Applying that boundary in
general native visible layout instead would broaden synchronous preparation to
ordinary touch/fling too. That requires explicit approval of ADR-0043's broader
scope and its still-open release cost gates; it must not be smuggled into a
scrub-specific boolean. Reuse its admission/failure results and canonical
transport; no new timer, queue, epoch, retry, prediction or replay is proposed.
Not-admitted behavior retains the currently approved asynchronous protection
until an owner decision specifies otherwise. That fallback does not promise
continuous, lag-free scrubbing.

An alternative is a narrower coordinate-consistency correction within the
existing asynchronous policy. It can target the new blank-viewport regression,
but cannot establish lag-free native scrubbing while the prepared-window clamp
continues to oppose UIKit. A concrete design for either option must preserve
the leading-measurement invariant, acknowledgement and listener ordering.

**Owner decision required:** approve investigation/design of the broader existing
range-only boundary (recommended for both responsiveness and readiness), or
limit the next fix to coordinate consistency and explicitly retain clamp lag.
Implementation and permanent scrub acceptance remain pending that decision.
Neither option changes ABI by this proposal alone; any discovered wire change
needs separate approval before implementation.

Acceptance after approval must cover acquired thumb motion in both directions
on iOS 27.0/26.4, prepared-range/content-coordinate consistency, displayed blank
rows and finger tracking, busy/failure admission, and the existing deep-jump
overlap, drag/fling momentum and status-bar return regressions. Simulator capture
is not device hitch/latency evidence. No physical device was used in this pass.

#### Owner decision — 2026-10-25

The owner approved the narrower option only: a coordinate-consistency fix,
within the existing asynchronous policy, for the blank viewports that b34f006
introduced during indicator scrubbing. The parent commit's prepared-window clamp
lag is explicitly retained for now. Lag-free scrubbing (broadening ADR-0043's
synchronous preparation to native scrolling) is a separate decision, taken after
measurement; it is not approved. No ABI change, new timer, queue, epoch, retry,
prediction or replay is approved by this decision.

#### Coordinate-consistency implementation checkpoint — 2026-10-25

The approved narrow fix translates an existing pending prepared destination by
every relative correction, alongside the held offset. Both hosts do this in
`correctOffset`, using the existing batch completion and prepared-range admission.
Multiple corrections accumulate on both targets. After the corrected geometry is
installed, the translated destination is admitted against the corrected prepared
interval and released within the batch. This narrow fix adds no new state,
interaction classifier, ownership exception, ABI, or synchronous preparation
scope. The earlier geometry-baseline fix separately introduced
`batchInitialLogicalOffset`; that field is not part of this pending-destination
translation.

The asynchronous clamp and its lag remain unchanged and observable. Exact leading
measurements, relative drag/fling corrections and the status-bar-only scope remain.
The iOS implementation and its non-UIKit counterpart use the same rule; Android
uses its existing correction/fling mapping.

[Evidence](../tasks/stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md#approved-coordinate-consistency-fix):
zero complete blank-body candidates were detected in the recorded runs in either
direction on iOS 27.0 or 26.4. This is bounded recording evidence, not a claim of
universal absence of blanks. Host regressions fail before and pass after the fix. Dart coverage
checks the emitted corrected range but cannot alone reproduce a stale host-held
destination. Physical-device latency, partial missing rows beneath chrome and
lag-free scrubbing remain outside this acceptance. Phase 15 remains open.

Review follow-up: the native regression now covers vertical forward/reverse and
horizontal LTR/RTL with both reverse settings, positive/negative corrections,
two-command accumulation and stability after an empty batch. Expected physical
positions are derived independently from fixed content and viewport dimensions.
Removing only the pending-destination translation fails the Swift and Kotlin
regressions; restoring it passes. The two self-contained correction RunnerTests
are explicitly classified as native, rather than deferred or excluded. Fresh
suite results and the separation from earlier working changes are recorded in
the [follow-up evidence](../tasks/stage_3_appbar_evidence/scroll_indicator_scrub_2026-10-25/README.md#review-follow-up--2026-10-25).

## Amendment — learned estimate from the leading row (2026-11-17)

**Status: Accepted.** The owner approved it on 2026-11-17 ("Go for what is
best, but everything goes into Phase 15"). It amends §6's stable-estimate rule.

### Decision

Every `ListView` constructor learns the unmeasured-row estimate from its leading
cycle: the first row for `ListView`, `ListView.builder` and `ListView.custom`,
and the first item and separator for `ListView.separated` (which already did).
Learning happens only while no row outside the leading cycle has been measured.
Once any later row is measured, the estimate is fixed for the life of that index.

So §6's guarantee holds where it matters: once the user can see rows beyond the
first, unmeasured rows never move because of an estimate change. A list opened
away from its start (an initial offset, or a reversed list opened at its end)
never learns and keeps 56 pt; a leading row resized later does not change the
estimate. Fixed-extent lists and grids are unchanged.

### Evidence

On the iPhone 14 Pro Max (iOS 27.0.1), a 100,000-row chat list whose rows are
taller than 56 pt: with the fixed 56 pt estimate every far scrollbar jump built
26–27 rows for the estimate and dropped 16–17 of them once they were measured.
Instruments' Hitches instrument, fast scripted scrollbar test, four runs each on
otherwise identical builds: 12, 6, 7 and 8 hitches (100, 58, 75 and 75 ms) with
the fixed estimate against 5, 4, 6 and 6 (42, 42, 50 and 50 ms) with the learned
one. Every learned run beat every fixed run.

### Tests

`list_view_test.dart`: a list opened at its start estimates every unmeasured
row from row 0; a list opened deep keeps 56 pt, and measuring row 0 later moves
no unmeasured row (with the stop rule removed, its extent jumps from about
0.56M to 1.12M points).
