# ADR-0049: `ScrollView.keepsEndVisible`

- **Status:** Accepted — owner approved in conversation on 2026-11-08,
  including opening at the end (the open decision below).
- **Date:** 2026-11-08
- **Amends:** [ADR-0017](0017-native-backed-scrolling.md) (native-backed scrolling).
- **Preserves:** ADR-0001 (Dart layout), ADR-0003 (single mutation pipeline),
  ADR-0018 (prepared native viewport), ADR-0036 (keyboard-following geometry).

## Context

A forward chat list (oldest at the top, newest at the bottom) must keep its
newest message visible while the keyboard opens, and show newly appended
messages, as the owner's WhatsApp reference recording shows (2026-11-08).

UIKit and Android do not do this automatically. When a scroll view's viewport
shrinks, both keep the current offset, so the trailing content is covered. A
native application keeps the end in view by adjusting the offset in the same
layout pass that resizes the scroll view (for example in `viewDidLayoutSubviews`
or `onLayout`).

A Natively application cannot do that today:

1. Application code is Dart. `jumpTo`/`animateTo` are scroll commands that reach
   the native view after the native resize, and they clamp to the
   `maxScrollExtent` known *before* the next layout, so a jump issued with an
   append lands short. No public post-layout hook or scroll-metrics
   notification exists.
2. Re-issuing a jump on every keyboard frame would replay Dart offsets during a
   native-owned animation and fight the finger during interactive dismissal,
   which AGENTS.md forbids.

The existing native scroll hosts already own exactly this moment: on iOS and
Android every standalone viewport resize and every host geometry batch (frames
and content extent) passes through `applyCurrentLogicalOffset`, which works from
a geometry snapshot taken before the change. ADR-0017's reverse-host anchoring
lives there. A reversed list gets end-following for free because its logical
zero is the newest edge; a forward list has no equivalent.

Flutter has no such parameter; Flutter chat applications use `reverse: true`.
This is therefore a **Natively-specific public extension**, not a Flutter
compatibility claim.

## Decision

Add `bool keepsEndVisible = false` to `ScrollView` (and so to every `ListView`
and `GridView` constructor), forwarded to the native scroll host as a property.

### Contract

"The end" is the logical `maxScrollExtent`: the trailing edge of the scroll
axis in the view's own scroll coordinates (the bottom of a forward vertical
list).

1. **Following.** If the position is at the end (within half a physical pixel)
   immediately before a viewport-size change or a content-extent change, it is
   at the new end immediately after that change, in the same native layout
   pass. This covers the keyboard opening or closing, rotation, and appended or
   removed content.
2. **Not at the end.** A position that was not at the end is not moved by this
   rule. Existing ADR-0017 mapping and clamping apply unchanged.
3. **Platform ownership wins.** While the platform owns the position — touch
   tracking, drag, deceleration or fling, iOS status-bar scroll-to-top, an
   in-flight scroll animation — the host adopts the live position and applies
   no end-following. This includes interactive keyboard dismissal: the content
   follows the finger, then UIKit/Android settle it. No position is replayed
   afterwards.
4. **Explicit intent wins.** A `jumpTo`/`animateTo` command, an ADR-0018 pending
   prepared destination, or a keyed relative correction in the same batch takes
   precedence over end-following.
5. **Prepared window.** If the new end lies beyond the prepared native window
   (ADR-0018), the host uses the existing prepared-destination gate; Dart
   prepares the trailing rows and the host completes the move.
6. **Observation.** The resulting position is published through the existing
   scroll observation path, so `ScrollController.offset` and the lazy range
   follow. The Dart lazy viewport also treats an at-end position as following
   the end when it computes the retained range, so trailing rows are
   materialised before the host moves; Dart issues no scroll command for it.
7. **Default off.** `false` keeps today's behaviour for every existing list.

### Initial position (owner decision: open at end)

**Initial position.** An application cannot reliably open a long history at its
end today (no post-layout hook; trailing extents are estimates until measured).
Decided: when `keepsEndVisible` is true and the attached controller's
`initialScrollOffset` is 0, the list's first layout starts at the end. A nonzero
`initialScrollOffset` keeps its existing meaning. The owner chose this over leaving
the initial position unchanged.

## Ownership analysis

- Dart owns content, row identity, structural layout, the `keepsEndVisible`
  declaration, and explicit scroll intent.
- Natively's native scroll hosts own applying the declared end-following in the
  layout pass, and logical/physical conversion.
- UIKit/Android own the keyboard animation, gestures, bounce and deceleration.

Platform requirement being satisfied: the end of a forward scroll view must stay
in view through a native viewport resize without a lagging Dart command.
Why existing ownership is insufficient: only reversed hosts follow their newest
edge; a forward host keeps its top offset, and application code cannot act inside
the native layout pass.

Existing abstractions inspected:
- `ScrollView`/`BoxScrollView`, `LazyScrollView` properties, `ScrollController`.
- iOS `NativelyScrollView` (`resizeViewport`, `updateContentSize`, host batches,
  `applyCurrentLogicalOffset`, prepared gate) and the Android equivalents
  (`onSizeChanged`, `onLayout`, batches, `applyCurrentLogicalOffset`).
- ADR-0017 idle reverse anchoring and active top-overscroll preservation.

Reason a new abstraction is necessary: none. One declarative property is
evaluated by the existing snapshot-based offset owner on each platform.

## Validation plan

- iOS and Android native tests: viewport shrink/grow at end and not at end;
  append and removal at end; standalone and batched changes; tracking, drag,
  fling and animation exclusions; explicit command and correction precedence;
  prepared-gate completion; reverse and horizontal axes; density rounding on
  Android.
- Dart tests: property publication on every constructor; lazy range keeps
  trailing rows prepared while at end; no scroll command emitted by the rule.
- Chat example (forward list, `keepsEndVisible: true`) on the approved iPhone 18
  Pro Max and Pixel 9 Pro Fold: keyboard open/close at the newest message,
  sending and receiving, reading older history (must not move), and held
  interactive dismissal with reversal.
- API_FIDELITY and SUPPORTED_SURFACE record it as a Natively extension.
