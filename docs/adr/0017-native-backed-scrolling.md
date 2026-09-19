# ADR-0017: Native-Backed Scrolling with Dart-Owned Structural Layout

## Status

Accepted

## Context

Phase 11 introduces scrolling into Natively. Previous phases established that:
- Structural layout is deterministic and owned exclusively by Dart (`docs/LAYOUT.md`, ADR-0001).
- The native host renders real platform controls without taking responsibility for Natively structural layout (ADR-0003, `docs/NATIVE_HOSTS.md`).
- A small, versioned C ABI communicates platform-neutral mutations (`docs/FFI_ABI.md`, ADR-0002).
- Zero-mutation and zero-recreation performance principles govern live interactions (ADR-0013, ADR-0014, ADR-0015, ADR-0016).

Scrolling presents a critical architectural choice:
1. Recreating physical scrolling in Dart (e.g. physics engines, drag recognizers, per-frame FFI offset updates) sacrifices authentic platform physics (UIKit momentum, bounce, dynamic deceleration, Android fling curves), introduces crossing overhead, and violates Natively's core mission to let the host OS render and behave natively.
2. Delegating structural layout to native scroll views (e.g. letting Auto Layout or Android layout managers position children) violates Dart layout authority, breaks custom cross-platform widgets, and fractures deterministic geometry.
3. Bridging active physical user gestures into Dart for per-frame layout recalculation causes frame drops and mutation floods.

Natively requires an architecture where:
- Dart owns structural layout, child frames, content extent, and programmatic scroll intent.
- The host platform owns touch gestures, momentum, deceleration, overscroll/bounce, viewport clipping, and active physical scrolling.
- Physical scrolling occurs at native display frame rates with zero per-frame Dart layout passes and zero child frame mutations.

## Decision

### 1. Ownership Boundary

```text
Dart owns:
- widget tree & element lifecycle
- structural layout (SingleChildScrollLayoutNode)
- child geometry & positioning
- scrollable content extent (contentWidth, contentHeight)
- reconciliation & native model identity
- programmatic scroll intent (ScrollController.jumpTo)

Native platform owns:
- touch gesture handling & touch slop
- active physical scrolling & multi-pointer tracking
- momentum & deceleration curves (OverScroller on Android)
- platform bounce physics (iOS UIScrollView bounce; Android EdgeEffect/stretch overscroll deferred)
- viewport clipping
- native scroll animations
```

### 2. Viewport and Content Container Hierarchy

To decouple viewport movement from child frames:
- On iOS: `UIScrollView` is the native scroll host. It encapsulates an internal content container `UIView`.
- On Android: `NativelyScrollView` (subclassing `ViewGroup`, implementing multi-pointer gesture tracking, and driving scrolling via `OverScroller`) is the native scroll host. It encapsulates an internal content container `NativelyViewGroup`.

The content container is sized to Dart's computed content extent (`Size(contentWidth, contentHeight)`). All descendant native controls are inserted as subviews of the content container at their Dart-computed frames relative to the content origin `(0, 0)`.

As the user scrolls, the platform adjusts its physical scroll offset (`contentOffset` on iOS, `scrollX`/`scrollY` on Android). The frames of descendant children inside the content container remain completely stationary.

### 3. Separation of Persistent State, Imperative Commands, and Events

Scrolling semantics are partitioned into three explicit domains:
- **Persistent Desired State**:
  - `scrollDirection`: `Axis.vertical` (0) or `Axis.horizontal` (1).
  - `contentWidth`, `contentHeight`: dimensions of the scrollable subtree.
  - `scrollEnabled`: boolean flag controlling user touch scrolling.
  - `reverse`: boolean flag inverting the scroll progression.
  These are encoded as persistent properties on the scroll `NativeNode`.
- **Imperative Mutation Command (`SCROLL_TO`, opcode `0x0A`)**:
  - Programmatic scrolling (`ScrollController.jumpTo`) is represented as a canonical mutation command:
    `SCROLL_TO`: `nodeId: uint64`, `offset: float64`, `animated: uint8`.
  - Negative offsets, NaN, and Infinite values are strictly rejected across Dart, iOS Swift, and Android Kotlin wire decoders with `INVALID_GEOMETRY`.
  - Imperative scroll commands participate in success-aware transaction staging (`stagePendingMutations()`). On commit success, staged mutations are acknowledged; on commit failure, staged mutations are rolled back and retained for retry, preventing silent desynchronisation between Dart and native.
  - Animated scrolling (`animateTo`) and persistent state restoration (`keepScrollOffset`) are explicitly deferred.
- **Event Return Path (`"scroll"`) and Dynamic Subscription**:
  - Native `"scroll"` event delivery is registered only when an observer (`ScrollController`) is attached to the scroll view. When no observer exists, native event delivery is unregistered, producing 0 FFI event payloads and 0 Dart callbacks during native physical scrolling.
  - The payload carries an 8-byte Little-Endian IEEE-754 `Float64` normalized logical offset.
  - Dart updates `ScrollController.offset` and notifies listeners without triggering an engine flush pass or framework relayout unless an observer explicitly invokes `setState()`.

### 4. Normalized Logical Offset Convention

To guarantee identical behaviour across platforms and writing directions, Natively defines a single normalized logical offset convention:
- `logicalOffset` ranges from `0.0` (start) to `max(0, contentExtent - viewportExtent)` (end).
- Vertical: `0.0` is Top.
- Horizontal LTR: `0.0` is Left.
- Horizontal RTL: `0.0` is Right.
- When `reverse: true`, the start edge is inverted.

The native host translates between platform physical coordinates and this logical offset:
- iOS: `contentOffset.y` (vertical) or `contentOffset.x` (horizontal, normalized for RTL/reverse).
- Android: `scrollY` (vertical) or `scrollX` (horizontal, normalized for RTL/reverse).

Initial offset (`initialScrollOffset`) is synchronised to the native scroll view upon initial layout.
When runtime properties that alter the mapping between logical and physical coordinates change (such as `reverse` toggles, `Directionality` flips between LTR and RTL, or viewport/content resize), the logical scroll offset is preserved and re-applied to the native view behind the platform abstraction, clamping deterministically if bounds shrink.

### 5. Insets, Padding, and SafeArea Integration

UIKit's `UIScrollView.contentInsetAdjustmentBehavior` is explicitly set to `.never`. Automatic platform inset adjustment is strictly forbidden from interfering with Dart-owned `SafeArea` and `MediaQuery` geometry. Insets are consumed solely in Dart layout.
Directional padding (`EdgeInsetsDirectional`) derives from ambient `Directionality` and updates cleanly upon inherited dependency changes.

### 6. Mutation Minimality Invariant

Ordinary physical user scrolling MUST produce:
```text
Dart rebuilds: 0
Dart layout passes caused by scrolling: 0
Native child SET_FRAME mutations: 0
Native platform view recreations: 0
```
When no `ScrollController` is attached, native scroll event emission is completely disabled (0 FFI dispatches, 0 Dart callbacks, 0 flush requests).
When a passive `ScrollController` is attached, offset updates run with 0 framework flushes and 0 native mutation batches unless a listener explicitly calls `setState()`.

### 7. Deferred Lazy List Architecture

This primitive establishes single-child native scrolling. Lazy list virtualisation (`ListView.builder`, item recycling, viewport cache extents) is explicitly deferred to Phase 11B and will build upon this native scroll host foundation.

## Consequences

### Positive
- Real native scrolling feel and deceleration curves on both iOS and Android.
- Zero per-frame Dart layout passes or mutation commits during active user scrolling.
- Zero FFI events or callbacks when no observer is listening.
- Retained native object identity for scroll container, content container, and children.
- Pure Dart layout authority is fully preserved.
- Full compatibility with SafeArea, MediaQuery, text measurement, transforms, decorations, and directionality.
- Reliable transactional staging ensuring imperative scroll commands survive failed native commits.

### Negative / Trade-offs
- Offscreen children in `SingleChildScrollView` are laid out and instantiated up front; lazy virtualisation is not provided by this primitive.
- Android platform `EdgeEffect` / stretch bounce is deferred to avoid synthetic physics; pure clamped scrolling with `OverScroller` fling momentum is provided.
- `keepScrollOffset` and `animateTo` are deferred to future phases.
