# ADR-0013: Flex Layout, Multi-Child LayoutNode, and ParentData Architecture

- Status: accepted
- Date: 2026-09-14
- Deciders: Natively Core Framework Team
- Consulted: ADR-0001, ADR-0003, ADR-0012, Phase 7 Specification

## Context

Phase 7 introduces Natively's multi-child structural layout system, specifically `Flex`, `Row`, `Column`, `Flexible`, and `Expanded`.

Prior to Phase 7:
- Layout was limited to single-child primitives (`SizedBoxLayoutNode`, `PaddingLayoutNode`, `AlignLayoutNode`, `CenterLayoutNode`) and leaf controls (`NativeLeafLayoutNode`).
- Multi-child layouts were simulated in tests only by `Phase4VerticalFixture`.
- Intrinsic text measurement (Phase 6, ADR-0012) was validated on single-child leaves and fixed containers.

Flex requires:
1. Multi-child layout node management in pure Dart (`MultiChildLayoutNode`).
2. Protocol for communicating layout metadata from child widgets (`Flexible`, `Expanded`) to parent layout nodes (`FlexLayoutNode`) via `ParentData`.
3. Strict two-pass proportional space distribution matching Flutter 3.47.2 baseline semantics without delegating layout to native view hosts.
4. Total layout virtualization: Flex, Row, Column, Flexible, and Expanded must create zero `NativeNode`s and zero native views (`UIView` / Android `View`).
5. Safe composition with Phase 6 intrinsic text measurement without introducing guessing heuristics or unverified batching.
6. Clear boundaries regarding Directionality (Phase 9) and Text Baseline alignment.

## Decision

1. **Pure Dart Multi-Child Layout Kernel (`natively_layout`):**
   - Introduce `MultiChildLayoutNode extends LayoutNode` as the canonical abstraction for nodes managing an ordered child collection.
   - Introduce `FlexLayoutNode extends MultiChildLayoutNode` implementing the exact two-pass Flex layout algorithm:
     - Pass 1: Measure non-flex children under appropriate constraints and accumulate consumed main-axis extent and maximum cross-axis extent.
     - Pass 2: Partition available free main-axis space proportionally among flex children (`flex > 0`) according to flex factors and `FlexFit` (`tight` or `loose`).
     - Positioning: Position children along main axis according to `MainAxisAlignment` (`start`, `end`, `center`, `spaceBetween`, `spaceAround`, `spaceEvenly`) and `spacing`, and along cross axis according to `CrossAxisAlignment` (`start`, `end`, `center`, `stretch`).
   - Structural layout authority remains 100% in Dart. No Yoga, UIStackView, Android LinearLayout, or Compose is used.

2. **ParentData Architecture:**
   - Define `FlexParentData extends BoxParentData` containing `int flex` (must be non-negative) and `FlexFit fit` (`tight` or `loose`).
   - Introduce `ParentDataWidget<T>` and `ParentDataElement<T>` in `natively_widgets` to attach and update `ParentData` on target child elements during reconciliation without creating layout nodes or native nodes.
   - `Flexible` and `Expanded` are implemented as `ParentDataWidget<FlexParentData>`. `Expanded` is the `FlexFit.tight` specialization of `Flexible`.
   - The Phase 7 repair uses a shared `LayoutElement.attachToLayoutHost` hook in `natively_widgets`. New descendant layout roots notify the nearest layout-bearing Element using their direct Element branch; multi-child hosts insert them in branch order without requiring a host rebuild. During host reconciliation, adoption waits for the final keyed child order. No Flex logic or layout dependency is added to `natively_framework`.
   - ParentData validates the nearest layout-bearing Element before mounting its child. The host initializes relationship data, then ParentData configuration is applied; descendant root replacement reapplies that configuration. `Flexible`/`Expanded` require a Flex host and cannot convert arbitrary relationship data into `FlexParentData`.

3. **Explicit Boundary for Directionality:**
   - Inherited environment `Directionality` is an ambient capability owned by Phase 9.
   - Phase 7 admits explicit `textDirection` (`TextDirection.ltr` / `TextDirection.rtl`) and `verticalDirection` (`VerticalDirection.down` / `VerticalDirection.up`). `verticalDirection` defaults to `down`; `textDirection` deliberately has no implicit LTR fallback. A null text direction is accepted only when the selected Flex configuration is direction-independent and fails loudly when horizontal ordering or start/end semantics require it.
   - Ambient inherited lookup is not pulled forward into Phase 7.

4. **Explicit Deferral of `CrossAxisAlignment.baseline`:**
   - Natively does not yet possess native text baseline measurement infrastructure.
   - In accordance with `AGENTS.md` and `QUALITY_BAR.md`, `CrossAxisAlignment.baseline` is NOT approximated with font metrics or bounding-box fractions.
   - Specifying `CrossAxisAlignment.baseline` fails loudly by throwing `UnsupportedError` identifying Phase 7 limitations.

5. **Layout-Only Virtualization:**
   - `Flex`, `Row`, `Column`, `Flexible`, and `Expanded` are purely structural concepts. They never produce `NativeNode` entries in the logical tree, and never allocate native platform views.
   - Native view hierarchies only contain actual native controls (`UILabel`, `UIButton`, `UIView` root).

6. **Phase 6 Text Measurement Composition:**
   - Flex nodes pass structural constraints directly down to intrinsic text leaves.
   - Text leaves continue to query `IntrinsicMeasurementService` with exact incoming maximum extents.
   - Cache hits and non-metric updates (e.g. text color) preserve layout geometry and trigger only property mutations.

7. **Deterministic Invariant Enforcement:**
   - Flex configurations that require expansion into an unbounded main axis throw a descriptive `StateError` (for example `Expanded` under unbounded height, or `MainAxisSize.max` with flex children). Flutter's valid shrink-wrap configuration, `MainAxisSize.min` with only loose `Flexible` children, is supported under an unbounded main axis.

## Consequences

### Positive
- Full Flutter 3.47.2 layout compatibility for supported Flex semantics.
- Fast, deterministic, pure-Dart Flex execution with $O(\text{affected children})$ layout scaling.
- Native view tree depth remains minimal, decoupled from Dart widget depth.
- Layout-only geometry invalidation carries the smallest safe relayout-boundary subtree to the native root, which incrementally rematerializes affected native frames and diffs them with zero object recreations. Structural native membership/order changes retain the full-materialization fallback as a correctness oracle.

### Negative / Limitations
- `CrossAxisAlignment.baseline` is unsupported until a future text-baseline capability is specified and implemented.
- Ambient `Directionality` inherited propagation remains deferred to Phase 9.

## Alternatives Considered

1. **Native UIStackView / LinearLayout delegation:**
   - Rejected. Violates the core architecture principle: "Constraints go down, sizes go up, parents set positions. Native layout systems do not own Natively structural layout."
2. **Approximating baseline alignment:**
   - Rejected. Violates `AGENTS.md` clean-room rule and quality bar ("never approximate unmeasured baselines").
3. **Yoga Engine integration:**
   - Rejected per ADR-0001.

## Reversal Conditions

This ADR may only be revisited if:
1. Native baseline measurement ABI is accepted in a future typography phase, allowing `CrossAxisAlignment.baseline` to be implemented with independent native verification.
2. Phase 9 introduces ambient environment `Directionality`.
