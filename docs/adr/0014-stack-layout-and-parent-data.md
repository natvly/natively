# ADR-0014: Stack Layout, Positioned Virtualization, and Overlapping Child Architecture

- Status: accepted (Phase 8 repair in progress)
- Date: 2026-09-16
- Deciders: Natively Core Framework Team
- Consulted: ADR-0001, ADR-0003, ADR-0012, ADR-0013, Phase 8 Specification

## Context

Phase 8 introduces Natively's overlapping multi-child structural layout system: `Stack`, `Positioned`, `StackParentData`, and `StackFit`.

Following Phase 7 (ADR-0013), which introduced linear multi-child layout (`Flex`, `Row`, `Column`, `Flexible`, `Expanded`), `Stack` requires:
1. Pure Dart structural layout for overlapping children without delegating layout authority to UIKit (`Auto Layout`, `UIStackView`), Android (`FrameLayout`, `ConstraintLayout`, `Compose`), or external engines (`Yoga`).
2. Sizing and positioning algorithm matching the Phase 8 Stack oracle profile (Flutter 3.44.8 / Dart 3.12.2) for empty stacks, non-positioned children, positioned children, mixed children, and various `StackFit` policies (`loose`, `expand`, `passthrough`).
3. Total virtualization of `Positioned`: like `Flexible` and `Expanded`, `Positioned` is a virtual `ParentDataWidget` that produces zero `LayoutNode`s and zero native views (`UIView` / Android `View`).
4. Partial positioning support: children may be positioned on arbitrary subsets of edges (e.g. `left` only, `right` + `bottom`, `left` + `width`, `top` + `height`).
5. Strict constraint derivation for positioned children, matching the pinned Phase 8 Stack oracle equations.
6. Validation of incompatible parameter combinations (e.g. `left` + `right` + `width` or `top` + `bottom` + `height`), failing loudly rather than silently ignoring parameters.
7. Correct overlapping order: later children in the `Stack.children` list must render on top of earlier children in native host view hierarchies (`subviews` in UIKit, child views in Android `ViewGroup`).
8. Fine-grained native update behaviour: local position/size mutations on a positioned child must preserve native identity and minimise emitted frame mutations. The current Stack layout kernel may still scan all direct children when the Stack boundary is invalidated.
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
       - If the Stack is empty, it uses `constraints.biggest` when that size is finite, otherwise `constraints.smallest`.
       - If the Stack is non-empty but has only positioned children, it uses `constraints.biggest` and therefore requires bounded incoming constraints.
     - Non-positioned children are positioned within Stack bounds according to the Stack's `Alignment` (`topLeft`, `topCenter`, `topRight`, `centerLeft`, `center`, `centerRight`, `bottomLeft`, `bottomCenter`, `bottomRight`).
   - **Pass 2 (Positioned measurement and placement):**
     - Iterate through positioned children (`parentData.isPositioned == true`).
     - Derive horizontal constraints:
       - If `left != null` and `right != null`: width is `(stackWidth - left - right).clamp(0, double.infinity)`. Tight constraint `BoxConstraints.tightFor(width: ...)`. `x = left`.
       - If `left != null` and `width != null`: tight width `width`, `x = left`.
       - If `right != null` and `width != null`: tight width `width`, `x = stackWidth - right - width`.
       - If `left != null` only: width remains unbounded; `x = left`.
       - If `right != null` only: width remains unbounded; `x = stackWidth - right - childWidth`.
       - If `width != null`: tight width `width`. `x` is positioned via Stack `Alignment.x` when neither horizontal edge is specified.
       - If neither edge nor width is specified on a positioned child: width remains unbounded and `x` is positioned via Stack `Alignment.x`.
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
   - The public `Positioned` widget follows the Flutter-style constructor assertions for conflicting combinations (`left + right + width`, `top + bottom + height`).
   - `StackLayoutNode` also rejects malformed low-level `StackParentData` loudly as a Natively invariant. These low-level invariant tests are separate from Flutter RenderStack oracle fixtures.

5. **Native View Hierarchy Overlap and Child Ordering:**
   - Dart child list order defines the overlapping z-order. Later children in `Stack.children` appear visually on top of earlier children.
   - Native host views are added/ordered according to the flattened NativeNode order produced by Dart tree traversal.
   - Child reordering preserves existing `UIView` / Android `View` object identity, updating native view order via `InsertChildMutation` / `RemoveChildMutation` or full materialization fallback without object recreation.

6. **Layout Invalidation and Native Mutation Minimality:**
   - A local `Positioned` parent-data change invalidates the owning Stack layout boundary. The current Stack algorithm performs an O(N) child scan, matching the ordinary Flutter Stack cost model.
   - Incremental native materialisation remains precise: when Stack size and sibling geometry are unchanged, a local position or size update emits only the affected child's frame mutation and preserves native object identity.
   - Reordering children updates native order while preserving all child view instances.
   - Non-layout property updates (e.g. Text color) emit property mutations with zero frame mutations and zero native recreations.

7. **Explicit Boundary for Visual Clipping and Overflow:**
   - Flutter's `clipBehavior` (`Clip.hardEdge`, `Clip.none`, etc.) requires native host clipping infrastructure (`clipsToBounds` on iOS, `setClipChildren` on Android).
   - In Phase 8, visual clipping is explicitly classified as deferred to Phase 9/10.
   - Stack geometry calculations remain 100% deterministic and match the pinned Phase 8 Stack oracle bounds regardless of overflow. Children positioned outside Stack bounds retain their exact computed geometry.
   - No faked wrapper views or partial clipping APIs are introduced.

8. **Explicit Boundary for Directionality:**
   - Inherited environment `Directionality` is deferred to Phase 10.
   - `PositionedDirectional` is deferred to Phase 10 to avoid introducing implicit LTR defaults or violating the Phase 10 boundary.
   - All Phase 8 Stack and Positioned APIs use absolute horizontal coordinates (`left`, `right`) and absolute `Alignment`.

## Consequences

### Positive
- Stack compatibility is gated by fixtures regenerated from the exact Phase 8 Stack oracle profile (Flutter 3.44.8 / Dart 3.12.2, framework `058e0af2...`, engine `0cd61071...`); the repository-wide Flutter 3.47.2 / Dart 3.13.2 baseline remains unchanged for other fixture categories.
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

## Accepted amendment — standalone IndexedStack, 2026-11-19

`IndexedStack` is a Class B composition with Dart-owned geometry. Its
Flutter 3.47.2 constructor admits `key`, `alignment`, `textDirection`,
`clipBehavior`, `sizing`, `index`, and `children`. All children participate in
the existing Stack kernel, including `Positioned`; the inherited text direction
and all three Stack fits resolve identically to Stack. A null index selects no
branch. Empty children accept the default index 0 or null. Other non-null
indices must identify a child. Reconciliation still uses the ordinary sibling
keys and slots, including retained keyed moves. Inactive children stay mounted
and continue to receive configuration and layout.

The stack uses one retained passive native container. It accepts child hits
and leaves hits on its own blank surface available to siblings behind it.
UIKit uses a thin UIView subclass to decline self-hits. Android uses the
existing non-clickable ViewGroup. At each inactive branch's
first native views, the existing boolean `hidden` property suppresses that
subtree. A virtual branch can project several first views. This avoids a
Dart layout wrapper that would interrupt `Positioned` or change constraints.
Index-only changes keep native parent edges and update only the old/new branch
frontiers. Nested stacks combine ancestor visibility through native ancestry
and through the same logical activity check. For clipping, the Stack kernel
reports direct positioned geometry overflow, including inactive children.
`IndexedStack` applies its rectangular native clip when that overflow exists
and clipping is requested. The current native clip-quality contract still
applies. Plain `Stack` retains its existing projection and clip behavior.

The app owns the selected index. Natively uses branch activity for user-action
delivery, focus eligibility and the existing route-local primary scroll
selection. It releases logical focus only if its owner becomes inactive.
UIKit and Android own the editing session and end editing in the native
subtree before hiding it, preserving editor contents and scroll identity.
Revealing a branch does not issue a focus request. The platform owns native
hit testing and accessibility visibility. Active native editing and selection
are not replayed across a switch. Structural layout remains in Dart, and the
existing mutation transports carry identical properties. The passive container
has its own native view type to avoid changing ordinary UIView hit testing.
No opcode, route session, or new platform capability is introduced.

Route presentation roots inside stack branches remain outside this containment
slice. The [preimplementation probe](../tasks/phase_15_navigation_bar_indexed_stack_preimplementation.md)
records the API audit and platform evidence behind the decision.

## Accepted amendment — branch Scaffold AppBar, 2026-11-19

An ordinary Scaffold AppBar inside an IndexedStack branch supplies chrome
while every enclosing stack selects that branch. The app owns the index.
Android retains the toolbar in the existing branch view hierarchy. On iOS,
the existing nearest route owns the UINavigationItem. The host applies the
selected branch's AppBar to that item and clears it when the route has no
active AppBar. More than one active iOS AppBar on a route is invalid. An
AppBar outside the stack remains active across branch switches.

Branch elements, scroll views, and action identities stay mounted. UIKit
continues to own navigation bar visibility, top safe-area geometry, and
button presentation. Native activity and existing Dart activity checks
limit actions to the selected branch. The existing hidden property carries
branch visibility. AppBarSearch, Android collapsing AppBar envelopes, and
separately attached native route presentations remain outside this slice.

The private passive subtree root used by [ADR-0045](0045-native-subtree-hosting-for-appbar-composition.md)
is detached for measurement and attachment to an existing native slot. It
does not open its own platform presentation. Both visible and initially
hidden branches may retain this content in their existing AppBar slots.
Selection still controls each AppBar's native projection and action eligibility.

## Approved for implementation — Search owned by a branch Scaffold AppBar

A retained branch can declare an ordinary Scaffold AppBar with
`AppBarSearch`, including when the branch first mounts hidden. Each
search retains its controller, leaf identity and detached results root.
The mount exception is limited to that search element's own results
root, identified by its direct owner and results slot. Route or modal
presentation roots inside an IndexedStack remain subject to the existing
guard. This amendment starts with the existing Android standard toolbar
and the iOS route navigation item. Android collapsing envelopes are a
separate composition decision.

The authored stack index determines which branch can present or accept
input. Hidden branches retain an empty or previously retained results
root under the existing results lifecycle. The app can change a hidden
controller's query. Open requests and native edits, submits and positive
presentation events from an inactive branch are ignored. Completion
events from a formerly active editor may finish that search's own close
and release its results under the existing retention option. Revealing
a branch does not reopen its previous editor.

On iOS, use the existing active AppBar association to select one Search
entry for the route's navigation item. Validate inactive declarations
and result reservations without installing their controllers. Let an
outgoing editor complete its native dismissal before replacing its
Search entry. Reuse its current exact-root results release proof.
Any attachment after completion must use the currently selected AppBar
and validate the retained search and result identities again.

On Android, the SearchBar entry remains in its owning retained toolbar.
The active branch can use the existing route-local Material SearchView
overlay. Losing the branch hides that overlay and releases its keyboard
and Back participation through the Material control. The route overlay
cannot rely on the branch view's inherited visibility because the overlay
is outside that branch view. Use the host's committed AppBar ancestry to
determine eligibility. The existing wire command and event shapes suffice.

Verify initially active and inactive declarations, both branch indices,
query and results identity, native Close or Back, switching during an
editor presentation, and inactive input. Use the existing ordinary-title
and route-presentation guards as independent regression controls.

## Approved for implementation — Android large AppBar in an IndexedStack branch

Admit a direct branch Scaffold with a large Android AppBar and the
existing collapsing envelope. The Scaffold continues to project one
envelope with one bar and one body. Its ordinary direct AppBar, body,
scroll, and actions retain their existing native identities across
branch selection. Apply the branch's existing native ancestry visibility
to the whole envelope. Leave the outer Scaffold and its footer under
the app's existing layout and selection.

Dart owns the branch index and static body constraints. MDC owns each
envelope's scrolling child association, collapse position, and expansion.
The branch change must retain the outgoing envelope, its offset, and its
body offset. Only the selected envelope can receive input. The existing
layout restrictions on large AppBars still apply. Limit this first slice
to large titles without branch AppBarSearch. Combining the two native
projections and medium-title acceptance require their own checks.

The published API needs no extra parameter, native node type, or wire
field. The isolated API 37.2 proof omitted the collapsing-branch mount
guard in a copy of the framework. It moved the Feed header height from
443 to 292 pixels during a real list drag. Saved opened at 443 pixels
with its own action. On return, Feed retained its 292-pixel header and
visible rows. Reverse scrolling restored 443 pixels and Feed's counter.
The admission keeps the existing guard for medium titles and for a
collapsing branch AppBar with Search.

## Approved for implementation — Android large branch AppBar with Search

Admit the two approved projections together for a direct Android large
AppBar with `AppBarSearch`. The existing MDC envelope retains the
toolbar, search entry, nested-scroll association and collapse position.
The branch's Search still uses its existing route-local Material
SearchView. The same active branch rules cover its editor, results,
keyboard and Back. Collapsing the toolbar changes the entry's existing
native geometry without transferring any ownership to the results.

The disposable API 37.2 fixture combined the direct large AppBar
with an explicit Search field and a real list in each branch. Its
collapsed Feed header and visible rows survived query entry, Close
and switching from the results to Saved. Saved used its own expanded
header, action and query. Android Back dismissed its editor and
returning to Feed restored the previous list position. Reverse
scrolling expanded Feed and exposed the retained counter.

The matching fixture with a widget resolving to the AppBar used the
then-existing static large-toolbar projection. Its title bounds stayed
fixed while the list scrolled. It preserved branch Search and toolbar
ownership through the same interactions.

The accepted [ADR-0042 mounted top slot amendment](0042-native-appbar-large-titles.md#accepted-amendment--resolve-a-wrapped-android-appbar-in-the-scaffold-top-slot)
also admits a single large AppBar reached through component-only
wrappers in the branch Scaffold's top slot. Scaffold settles the
mounted terminal's envelope eligibility before publication. The same
Search owner and active branch rules apply. Other wrapped compositions
retain their measured toolbar and the direct medium-title guard remains.
