# ADR-0067: Display-driven implicit layout animation

**Status:** Accepted for the experimental surface, 2026-11-28

## Context

An animated constraint or inset changes the layout offer to descendants and the
size reported to parents. In a Row, that can move a sibling whose widget
configuration never changes. UIKit and Android render and hit-test the committed
native view frames. Per-view presentation animations cannot update the Dart
layout result or reliably supply the same geometry to siblings and native hit
testing. ADR-0007 permits a separately reviewed structural animation design.

The pinned Flutter Zero runtime does not expose
`PlatformDispatcher.scheduleFrame` or `onBeginFrame`. A compile probe of the
actual Counter runtime rejected those APIs on both iOS and Android. The native
hosts already coalesce lazy viewport work at a display boundary through
`NativelyRuntimeFrameScheduler` (CADisplayLink) and
`NativelyAndroidHost.scheduleRuntimeFrame` (Choreographer).

## Decision

- The native platform owns display cadence and continues to own rendering, hit
  testing and input. Extend the existing one-shot host frame service. The host
  continues all existing main-thread and reset rules.
- Offer optional main-thread `natively_ios_request_runtime_frame` and
  `natively_android_request_runtime_frame` exports. They ask the existing
  scheduler for one frame. On a real display tick, node 0 event
  `__natively_runtime_frame__` carries one little-endian signed 64-bit
  monotonic timestamp in microseconds. Existing synchronous flush sites keep the
  empty payload and never advance an animation. Existing consumers ignore
  the new payload. Neither the mutation wire nor event callback ABI changes.
- Natively's runtime composition supplies a per-root internal frame clock.
  Its callbacks compute the next values, invalidate through ordinary widget
  state and produce one canonical engine flush at the display boundary.
  The clock coalesces the active set and is idle with no subscribers.
  Programmatic state and native control events retain their existing async turn
  scheduling. The test clock has deterministic timestamps and uses the same
  widget lifecycle, layout and commit sequence.
- Dart owns target values, curves and interpolation where the public contract
  requires simultaneous geometry or decoration. Reuse Container, Padding,
  Align and Stack/Positioned for each frame. The hosts receive existing frame
  and property mutations via the canonical transaction. The clock generates no
  mutations and knows nothing about individual widgets. No animation command,
  native view kind, separate renderer or timer-driven visual loop is added.
  Solid color uses the same interpolation and interruption contract as the
  geometry, including when it is the only changed property.
- Experimental first slice: AnimatedContainer with alignment, padding, solid
  color, constraints through width/height or BoxConstraints, margin and child
  plus curve, duration and onEnd. AnimatedPadding and AnimatedAlign use the
  existing directional geometry. AnimatedPositioned, fromRect and its
  directional companion reuse Stack parent data. Container decoration,
  foreground decoration, transform, transformAlignment and clip behavior stay
  outside this slice until their interpolation and compatibility are verified.
- First build installs the target. A subsequent nonnull-to-nonnull target change
  restarts the shared run from the last sampled progress. A null property is
  removed immediately, and adding a previously null property has no
  interpolation. Duration-only changes apply to the next run. Pinned Flutter
  applies curve changes to the current progress before sampling a replacement
  run. The oracle verifies those semantics. Use a 5% duration for a newly
  started run when the root requests reduced motion. Zero-duration changes
  paint the endpoint immediately. Invoke the latest onEnd once after a
  successful endpoint commit. A retarget or removal before that commit
  discards the completion. Application callback execution occurs outside the
  frame transaction on an ordinary runtime turn.
- A host lacking the optional request function still mounts the same widget and
  commits target updates and completion without intermediate motion. This
  applies to older native host binaries. The current native display APIs
  exist on Natively's supported OS versions. Hot reload preserves a compatible
  state and live run. Unmount and hot restart remove the clock's registration
  and queued completion. If frame delivery pauses, the next timestamp advances
  a run already started.
- Measure dropped frames and commit time on both platform examples before
  promoting beyond experimental. Establish correctness with deterministic
  Flutter and Natively tests plus a real moving native control tap.

## Existing abstractions inspected

### Background decoration amendment · 2026-11-28

The same display-driven transaction admits `AnimatedContainer.decoration`
with the static `Container` type and color shorthand. Dart samples the
existing immutable decoration values. `Container` computes border insets
and `DecoratedBox` projects properties to the existing native drawing
path. Equal configurations retain their values, layout and native node.
The [amendment report](../tasks/animated_container_decoration_2026-11-28.md)
records interpolation, midpoint switches and native limitations.

### Display clock audit

- Container, Padding, Align, Positioned, Stack parent data and directional
  geometry own the semantic mapping from interpolated inputs to layout.
- RuntimeSession and FfiEventBridge own transaction and platform callback
  ingress. The existing display request paths serve the lazy viewport.
- Native scrolling owns its offset animation. Existing host opacity writes
  set view alpha. UIKit's alpha threshold for hit-testing diverges from
  Flutter AnimatedOpacity, which retains hit testing at zero.
- Curves, media accessibility preferences, State and its reconciliation
  lifecycle already have owners.

The internal frame subscriber clock is needed to share a timestamp and one
pending request between Dart widgets. Scroll and mutation transactions do not
expose a subscriber cadence. A static target or repeated ordinary timers cannot
drive coherent intermediate layout during native input tracking. No public
AnimationController, ticker or tween type is introduced.

## Deferred API boundaries

| Surface | Disposition |
| --- | --- |
| AnimatedOpacity | Native subtree compositing and accessibility. Prove a native grouping that keeps native hit testing at zero alpha and handles alwaysIncludeSemantics separately from visual opacity. |
| AnimatedFractionallySizedBox | Pinned constraints and factor interpolation conformance on the layout clock. |
| AnimatedScale, AnimatedRotation, AnimatedSlide | Native presentation transitions. Prove native paint, hit testing and relative size semantics. Avoid mapping these to structural relocation. |
| AnimatedDefaultTextStyle, AnimatedTheme | Text measurement and Material theme interpolation. Audit which property changes are discrete and which alter native intrinsic sizes. |
| AnimatedPhysicalModel | Not admitted with the current native decoration model. Requires a compatible shadow/elevation, clip and compositing mapping. |
| SliverAnimatedOpacity | Not admitted with the current list/grid native viewport contract. No public Sliver rendering model. |
| TweenAnimationBuilder, public implicit animation base classes and tween families | Animation API follow-up. Requires a deliberate public lifecycle and type contract beyond the private interpolation used here. |
| AnimatedCrossFade, AnimatedSwitcher | Transition and child lifetime follow-up. Requires opacity/hit testing and native accessibility ownership plus retained outgoing child identity. |
| FadeInImage | Image lifecycle follow-up. Needs native image success/error and transition ownership. |
| AnimatedList, AnimatedGrid and sliver counterparts | Collection transition follow-up. Coordinate retained removal, sizing and recycling with native scrolling. |
| AnimatedBuilder, AnimatedIcon, AnimatedModalBarrier, AnimatedWidget and transition widgets | Explicit animation or native presentation follow-up. These consume an animation or listenable rather than implicitly animating values. |

## AnimatedSize amendment

Implementation scope approved 3 December 2026. Admission follows pinned and
two-platform verification. Reuse the existing display clock and acknowledged
geometry commit, with no ABI change.

- The retained single child receives the original parent constraints.
  Initial layout, tight constraints and childless layout adopt their endpoint.
  A stable child's new measured size starts a forward transition from the
  last laid-out size. A second change before a confirming layout shows an
  unstable sequence. The allocation follows the child immediately until a
  layout observes the same target again. A follow-only sequence that settles
  before an endpoint does not deliver a completion.
- Parent layout and siblings consume the constrained, sampled size. Alignment
  resolves against ambient directionality and positions the measured child,
  including a negative offset when the child is larger than the allocation.
  Baseline follows that offset. The clip participates only while the reported
  size is smaller than its measured target on either axis. The optional native
  boundary follows the same lifetime and rectangular clip properties as Wrap.
- The layout policy reports internal run and overflow changes. The widget
  element is the clock subscriber. It samples the configured curve and uses
  standard layout and geometry invalidation. It queues the latest `onEnd` on
  the ordinary Dart turn after the endpoint commit. A retarget, tight/empty
  reset or unmount can retire a pending completion. A frame without a native
  display request uses the existing immediate endpoint fallback.
- Grow and shrink both run forward using `duration`. Flutter's pinned
  `reverseDuration` field configures an unused reverse operation in this
  widget. Keep the same public compatibility behavior. Zero duration and
  the root's reduced-motion preference follow the existing clock policy.
- Default rectangular clipping is `Clip.hardEdge`. The existing limit for
  `Clip.antiAliasWithSaveLayer` applies. A virtual `Clip.none` boundary uses
  ordinary native ancestor hit testing when a child visually overflows.

## Alternatives and reversal conditions

Independent view animations serve presentation-only changes when the
platform preserves touch, accessibility and interruption semantics. A
layout run needs new descendant and sibling geometry at each sample.
The pinned Flutter Zero dispatcher cannot provide display cadence, and
ordinary timer turns are independent of display timing and native input
tracking.

Revisit the frame source if a runtime adapter exposes a display callback
with equivalent threading and lifecycle guarantees. Revisit the scope
of Dart sampling if profiling shows a budget issue and a native plan can
preserve the same intermediate layout and hit testing.

## References

- [Apple CADisplayLink](https://developer.apple.com/documentation/quartzcore/cadisplaylink)
- [Android Choreographer](https://developer.android.com/reference/android/view/Choreographer)
- [UIKit UIView hit testing](https://developer.apple.com/documentation/uikit/uiview/hittest(_:with:))
- [Flutter 3.47.2 implicit widget source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/implicit_animations.dart)

### Distribution clarification

The application bootstrap consumes the existing clock and scope through the
widgets package barrel, within the existing dependency direction. They serve
runtime composition only and remain absent from package:natively's application
exports. No listener, scheduling, ownership or transport semantics change.
