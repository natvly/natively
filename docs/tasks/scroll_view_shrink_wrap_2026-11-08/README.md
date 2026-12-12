# Reversed anchoring and `ScrollView.shrinkWrap`

8 November 2026. **Owner-approved in conversation and implemented.** ADR-0017
records the amendment.

## Problem

An application could not choose where short scroll content sits. Natively's
`reverse: true` placed short content at the top (Flutter places it at the
trailing edge), and `shrinkWrap`, Flutter's way to choose top-to-bottom for a
reversed list, was not admitted. Changing the layout required framework edits.
The top-start result was recorded only as a Chat result, never as a deviation.

## Flutter oracle (pinned 3.47.2, revision d3b14c8769)

Source: [evidence/shrink_oracle_test.dart.txt](evidence/shrink_oracle_test.dart.txt),
run with `/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter test`.
Viewport 300 wide; rows 40 tall; positions are global (list at the origin
unless aligned).

| Case | Configuration | Recorded result |
| --- | --- | --- |
| A | reverse, 3 rows, padding top 4 / bottom 8, 300x200 | list 300x200; item-0 y152; item-2 y72; max 0 |
| B | A + shrinkWrap in Align(topCenter) | list 300x132; item-0 y84; item-2 y4; max 0 |
| C | reverse + shrinkWrap, tight 300x200, no padding | list 300x200; item-0 y160; item-2 y80; max 0 |
| D | forward + shrinkWrap in Align(bottomCenter) | list 300x120 at y80; item-0 y80 |
| E | reverse + shrinkWrap in Align, 10 rows | list 300x200; item-0 y160 (on screen); max 200 |
| F | shrinkWrap in Column after a 10-unit spacer | list 300x120 at y10; max 0 |
| G | shrinkWrap in Column, 10 rows (unbounded) | list 300x400; Column overflow error |
| H | horizontal RTL, 2 rows, itemExtent 50, 300x60 | item-0 x250; item-1 x200 |
| I | reverse + shrinkWrap in Align, 4 rows; height 200, 120, 300 | 160 (max 0); 120 (max 40); 160 (max 0) |
| J | GridView.count 3 columns, aspect 2, 4 cells, shrinkWrap in Align | grid 300x100; item-3 y50 |
| K | non-shrink-wrapped ListView in Column | Flutter assertion (unchanged in Natively) |

## API-fidelity audit (`ScrollView` family)

Flutter API verified: `ScrollView.shrinkWrap` (`bool`, default `false`) on
`ListView`, `ListView.builder`, `ListView.separated`, `ListView.custom`,
`GridView`, `GridView.builder`, `GridView.custom`, `GridView.count` and
`GridView.extent`; `reverse` semantics. Flutter baseline: 3.47.2.

- `shrinkWrap`: **admitted now**, experimental, every constructor above.
- `reverse`: **admitted now**, corrected to trailing-edge anchoring.
- Every other ScrollView parameter keeps its existing classification in
  [API_FIDELITY.md](../../API_FIDELITY.md).

Intentional deviations: a shrink-wrapped view never resolves an implicit
`primary` to true (iOS route content scroll views fill the route), and
`primary: true` with `shrinkWrap: true` throws `ArgumentError`.

Existing abstractions inspected:
- `ScrollView`/`BoxScrollView` public hierarchy and `NativelyBoxScrollView`.
- `LazyScrollView`, `LazyScrollViewElement._updateContentGeometry`, and
  strategy `computeContentSize`/`computeChildFrame`.
- `LazyScrollLayoutNode.performLayout` and `LayoutNode.sizedByConstraints`.
- iOS `NativelyScrollView.resizeViewport`, `updateContentSize` and the active
  top-overscroll clarification.

Reason a new abstraction is necessary: none. Existing owners are extended.

Ownership analysis:
- Dart owns content, structural size (including shrink-wrapping) and placement.
- Natively owns logical/physical mapping and native frame application.
- UIKit/Android own gestures, bounce, keyboard motion and deceleration.

Platform requirement being satisfied: an anchoring-only content change during
an active top overscroll must not let UIKit's size setters replace the finger's
position. Why existing ownership is insufficient: the existing clarification
excluded every content change, including the extent that now tracks the
viewport for short reversed content.

## Implementation

- `LazyScrollLayoutNode.shrinkWrap`: main axis = natural extent clamped to the
  constraints, iterated with the measurement loop; starts from the last known
  extent; not a relayout boundary while wrapping; the setter re-lays out the
  parent so the native host and rows are kept.
- `LazyScrollViewElement`: publishes `naturalMainExtent`; reversed content is at
  least viewport-long.
- `ScrollView`/`BoxScrollView`/`ListView`/`GridView`: `shrinkWrap` parameter;
  `NativelyBoxScrollView` resolves `primary` and passes it through.
- iOS `NativelyScrollView`: frame and content-size setters restore the same-call
  live position for anchoring-only changes of a vertical reverse host.
- Chat example: the owner later switched it to a plain forward `ListView` with
  chronological rows (no `reverse`, no `shrinkWrap`); it no longer exercises
  this feature.

## Validation

- Dart: `packages/natively_widgets/test/list_view_shrink_wrap_test.dart`
  (13 tests from cases A-J, toggling identity, primary rejection).
- Native: `testActiveReverseResizePreservesOverscrollThroughAnchoredContent`
  plus the existing active-resize, reader-anchoring and keyboard-handoff tests.
- Actual application: Chat (then using `Align` + `shrinkWrap`) on the approved
  iPhone 18 Pro Max (iOS 27) simulator; keyboard open, held interactive drag
  with reversal. The chat has since moved to a forward list.

Not covered here: Android actual-application motion for shrink-wrapped lists.
