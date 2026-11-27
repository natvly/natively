# ADR-0052: Lazy rows without State are reused for entering rows

- **Status:** Accepted — owner approved on 2026-11-17 ("Go for what is best,
  but everything goes into Phase 15").
- **Date:** 2026-11-17
- **Amends:** ADR-0018's range-only maintenance (exiting rows are no longer
  always disposed) and the iOS host's handling of `moveChild` inside a scroll
  view.
- **Preserves:** ADR-0001 (Dart owns layout), ADR-0003 (one mutation pipeline),
  keyed reconciliation, State lifetime, and retained native identity semantics.

## Context

When a lazy list scrolls, rows leave the retained range at one end and enter at
the other. Before this decision each exiting row's element was disposed, its
native views were deleted and recycled, and each entering row was built and
materialised from nothing. On the owner's iPhone 14 Pro Max (iOS 27.0.1), a
100,000-row chat list dragged fast with the scrollbar spent its frame time
creating and configuring native views that differed from the deleted ones only
in their text and image.

UIKit's own lists reuse cells for this reason. Natively's row construction stays
in Dart, so reuse here means reusing the Dart element (and with it the native
views it owns) rather than a native cell.

## Decision

1. In range-only maintenance, an exiting row is offered to entering rows before
   it is disposed. An entering row takes the first offered row whose widget
   `Widget.canUpdate` accepts (same runtime type and key), via the ordinary
   `updateChild` path with the entering index as the new slot. Reconciliation
   then sends only what differs.
   A descendant removed while rebinding an exiting row belongs to the
   ordinary range update. It does not open a separate retained-slot
   publication. A child removal within a row that keeps its logical identity
   still uses the existing ADR-0026 admission rules.
2. **A row whose subtree contains any `StatefulElement` is never offered.**
   State always belongs to exactly one row for its whole life, so no
   `initState`, `didUpdateWidget` or `dispose` contract changes and no State is
   carried to another index. Rows holding State (text fields, animations, focus,
   anything with a `State`) keep today's dispose-and-build behaviour.
3. Keys keep their meaning: a keyed row only matches an entering row with an
   equal key, which never happens for different indexes, so keyed rows are not
   reused.
4. On iOS, `moveChild` inside a `NativelyScrollView` updates Natively's child
   order but no longer removes and reinserts the physical subview. Scroll content
   children are positioned by their frames and do not overlap. Without this, each
   reused row was physically re-sorted every batch (about 9 moves per batch) and
   reuse was 10–18% slower than no reuse.

## Ownership analysis

- Dart owns: widget/State identity and the decision to reuse an element.
- Natively owns: retained native identity for a reused element and the
  reconciled mutations.
- Native platform owns: drawing, hit-testing and accessibility of the reused
  views.
- Platform requirement being satisfied: rows entering a fast-moving list must be
  drawable within the frame; creating native views from nothing is the cost UIKit
  avoids with reuse.
- Why existing ownership is insufficient: disposing every exiting row discards
  native views the entering row would immediately recreate.

Existing abstractions inspected: `LazyScrollViewElement` range-only and full
reconciliation paths, `Widget.canUpdate`/`updateChild`, the native recycle pool
in `NativelyIosHost` (deleted views by recycling key), and `moveChild`
application. The recycle pool is kept for disposed rows; no new class, state
machine or native view type is added.

## Evidence

Instruments' Hitches instrument, fast scripted scrollbar test, four runs each on
the owner's iPhone: 18.8 hitches and 184 ms lost per run before, 8.3 and 77 ms
with row reuse plus the spread runway (`dd12f8c`). The chat rows are stateless.

## Tests

`list_view_test.dart`: an exiting stateless row's native nodes are reused by the
entering row (fails without reuse); unkeyed rows holding State are disposed and
never reused (fails if State-holding rows are offered); existing keyed and
lifecycle tests are unchanged.

## Open checks

- VoiceOver order with reused rows on a device: UIKit is expected to order a
  container's accessibility elements by position, not subview order. To be
  confirmed on the owner's iPhone before the Phase 15 acceptance.
- Android is unchanged by item 4; its host's handling of moves is not altered.
