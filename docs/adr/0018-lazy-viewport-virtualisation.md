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
