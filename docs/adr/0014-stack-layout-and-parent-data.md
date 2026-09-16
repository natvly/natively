# ADR-0014: Stack Layout, Positioned Virtualization, and Overlapping Child Architecture

- Status: accepted
- Date: 2026-09-16
- Deciders: Natively Core Framework Team
- Consulted: ADR-0001, ADR-0003, ADR-0012, ADR-0013, Phase 8 Specification

## Context

Phase 8 introduces Natively's overlapping multi-child structural layout system: `Stack`, `Positioned`, `StackParentData`, and `StackFit`.

Following Phase 7 (ADR-0013), which introduced linear multi-child layout (`Flex`, `Row`, `Column`, `Flexible`, `Expanded`), `Stack` requires:
1. Pure Dart structural layout for overlapping children without delegating layout authority to UIKit (`Auto Layout`, `UIStackView`), Android (`FrameLayout`, `ConstraintLayout`, `Compose`), or external engines (`Yoga`).
2. Sizing and positioning algorithm matching the Flutter 3.47.2 baseline for empty stacks, non-positioned children, positioned children, mixed children, and various `StackFit` policies (`loose`, `expand`, `passthrough`).
3. Total virtualization of `Positioned`: like `Flexible` and `Expanded`, `Positioned` is a virtual `ParentDataWidget` that produces zero `LayoutNode`s and zero native views (`UIView` / Android `View`).
4. Partial positioning support: children may be positioned on arbitrary subsets of edges (e.g. `left` only, `right` + `bottom`, `left` + `width`, `top` + `height`).
5. Strict constraint derivation for positioned children, matching Flutter 3.47.2 oracle equations.
6. Validation of incompatible parameter combinations (e.g. `left` + `right` + `width` or `top` + `bottom` + `height`), failing loudly rather than silently ignoring parameters.
7. Correct overlapping order: later children in the `Stack.children` list must render on top of earlier children in native host view hierarchies (`subviews` in UIKit, child views in Android `ViewGroup`).
8. Fine-grained incremental invalidation: local position/size mutations on a positioned child must update only that child's frame without recreating native views or relayout of unaffected siblings when Stack bounds do not change.
9. Explicit boundary definitions for visual clipping (deferred to Phase 9/10) and ambient `Directionality` (deferred to Phase 10).

## Decision

1. **Pure Dart Multi-Child Stack Kernel (`natively_layout`):**
   - Introduce `StackLayoutNode extends MultiChildLayoutNode` in `natively_layout`.
   - Structural layout authority remains 100% in Dart: constraints go down, sizes go up, parents set positions. Native hosts receive final Dart-computed frames and never compute Stack layout via native managers.

2. **Two-Pass Stack Layout and Sizing Algorithm:**
   - **Pass 1 (Non-positioned sizing):**
     - Filter non-positioned children (`parentData.isPositioned == false`).
     - Under `StackFit.loose`, non-positioned children are measured with `constraints.loosen()`.
     - Under `StackFit.expand`, non-positioned children are measured with tight constraints matching `constraints.biggest`.
     - Under `StackFit.passthrough`, non-positioned children receive raw incoming constraints.
     - Determine Stack size:
       - If there are non-positioned children, Stack width is the max child width clamped to incoming constraints (or tight incoming width if tight), and Stack height is the max child height clamped to incoming constraints (or tight incoming height if tight).
       - If there are no non-positioned children (or stack is empty), Stack size defaults to `constraints.smallest` (or `constraints.biggest` if `StackFit.expand`).
     - Non-positioned children are positioned within Stack bounds according to the Stack's `Alignment` (`topLeft`, `topCenter`, `topRight`, `centerLeft`, `center`, `centerRight`, `bottomLeft`, `bottomCenter`, `bottomRight`).
   - **Pass 2 (Positioned measurement and placement):**
     - Iterate through positioned children (`parentData.isPositioned == true`).
     - Derive horizontal constraints:
       - If `left != null` and `right != null`: width is `(stackWidth - left - right).clamp(0, double.infinity)`. Tight constraint `BoxConstraints.tightFor(width: ...)`. `x = left`.
       - If `left != null` and `width != null`: tight width `width`, `x = left`.
       - If `right != null` and `width != null`: tight width `width`, `x = stackWidth - right - width`.
       - If `left != null`: loose width `0 <= w <= stackWidth - left`, `x = left`.
       - If `right != null`: loose width `0 <= w <= stackWidth - right`, `x = stackWidth - right - childWidth`.
       - If `width != null`: tight width `width`. `x` positioned via Stack `Alignment.x`.
       - If neither: loose width `0 <= w <= stackWidth`. `x` positioned via Stack `Alignment.x`.
     - Derive vertical constraints similarly with `top`, `bottom`, and `height`.
     - Child is laid out with derived constraints and positioned at `(x, y)`.

3. **ParentData Architecture:**
   - Define `StackParentData extends BoxParentData` in `natively_layout` holding:
     - `double? top`, `double? right`, `double? bottom`, `double? left`, `double? width`, `double? height`.
     - `bool isPositioned` getter (`top != null || right != null || bottom != null || left != null || width != null || height != null`).
   - Introduce `Positioned extends ParentDataWidget<StackParentData>` in `natively_widgets`.
   - `Positioned` produces zero `LayoutNode`s and zero `NativeNode`s.
   - Validates that its target child resides within a `Stack` ancestor; throws `StateError` if mounted outside a Stack.
   - When `Positioned` is removed or replaced with an unpositioned widget, the child's `StackParentData` is reset to defaults.

4. **Incompatible Parameter Validation:**
   - Positioned validates that conflicting constraints are not provided:
     - Providing `left != null && right != null && width != null` throws `ArgumentError`.
     - Providing `top != null && bottom != null && height != null` throws `ArgumentError`.
   - Validation occurs eagerly at construction time and during parent data application.

5. **Native View Hierarchy Overlap and Child Ordering:**
   - Dart child list order defines the overlapping z-order. Later children in `Stack.children` appear visually on top of earlier children.
   - Native host views are added/ordered according to the flattened NativeNode order produced by Dart tree traversal.
   - Child reordering preserves existing `UIView` / Android `View` object identity, updating native view order via `InsertChildMutation` / `RemoveChildMutation` or full materialization fallback without object recreation.

6. **Layout Invalidation Minimality:**
   - Local position update (e.g. `left: 10 -> left: 20`) marks only the affected child as needing layout. When Stack size is unchanged, only one `SetFrameMutation` is emitted for the moved native view.
   - Local size update (e.g. `width: 100 -> width: 120`) relayouts the child and emits only the affected frame mutation.
   - Reordering children updates native order while preserving all child view instances.
   - Non-layout property updates (e.g. Text color) emit property mutations with zero frame mutations and zero native recreations.

7. **Explicit Boundary for Visual Clipping and Overflow:**
   - Flutter's `clipBehavior` (`Clip.hardEdge`, `Clip.none`, etc.) requires native host clipping infrastructure (`clipsToBounds` on iOS, `setClipChildren` on Android).
   - In Phase 8, visual clipping is explicitly classified as deferred to Phase 9/10.
   - Stack geometry calculations remain 100% deterministic and match Flutter 3.47.2 bounds regardless of overflow. Children positioned outside Stack bounds retain their exact computed geometry.
   - No faked wrapper views or partial clipping APIs are introduced.

8. **Explicit Boundary for Directionality:**
   - Inherited environment `Directionality` is deferred to Phase 10.
   - `PositionedDirectional` is deferred to Phase 10 to avoid introducing implicit LTR defaults or violating the Phase 10 boundary.
   - All Phase 8 Stack and Positioned APIs use absolute horizontal coordinates (`left`, `right`) and absolute `Alignment`.

## Consequences

### Positive
- Full Flutter 3.47.2 layout compatibility for supported Stack and Positioned semantics, proven by 39 deterministic oracle fixtures.
- Zero native wrapper overhead for `Positioned`.
- Direct subview mapping in UIKit and Android ViewGroup matching Dart-computed geometry.
- Minimal frame mutation emission on localized updates (1 mutation for moved child, 0 native view recreations).
- Seamless composition with Phase 7 Flex/Row/Column and Phase 6 native text measurement.

### Negative / Limitations
- `PositionedDirectional` and ambient RTL/LTR layout are deferred to Phase 10.
- Visual overflow clipping (`clipBehavior`) is deferred to Phase 9/10.

## Alternatives Considered

1. **Native FrameLayout / AbsoluteLayout / Auto Layout delegation:**
   - Rejected per ADR-0001 and the core prime directive: native hosts must never calculate structural layout geometry.
2. **Creating a native wrapper view for `Positioned`:**
   - Rejected. Adding native wrapper views adds unnecessary layout pass overhead, native view hierarchy bloat, and complicates touch routing. Virtual `ParentDataWidget` is the canonical Flutter and Natively pattern.
3. **Approximating Directionality with hard-coded LTR defaults:**
   - Rejected per `AGENTS.md` and Phase 10 boundary rules.

## Reversal Conditions

This ADR may only be revisited if:
1. Phase 9/10 introduces native clipping primitives, enabling `clipBehavior` support.
2. Phase 10 introduces ambient `Directionality`, enabling `PositionedDirectional`.
