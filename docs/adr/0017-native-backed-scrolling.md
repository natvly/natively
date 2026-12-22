# ADR-0017: Native-Backed Scrolling with Dart-Owned Structural Layout

## Status

Accepted

## 2026-09-22 amendment: native ensure-visible command

Phase 13 adds a second imperative scrolling command, `ENSURE_VISIBLE` (opcode
`0x0B`). This advances the mutation ABI from v2 to **v3**. The command carries
Dart-computed descendant geometry, scroll padding, and viewport occlusion, but
not a requested offset. The native host alone reads its actual physical offset,
decides whether movement is necessary, and applies the minimum movement. This
replaces and removes the rejected one-shot native scroll-offset query design.

For keyboard occlusion, the host may temporarily extend its native end range
without changing Dart-owned content geometry. It removes that range only after
the keyboard is actually hidden and clamps safely. Ensure-visible animation is
native-owned (250 ms, ease-out), is suppressed during drag/deceleration, and
stale reveal intent is not replayed after a user-owned scroll. It does not
enable the ordinary scroll event stream. Phase 13 also admits
`ScrollViewKeyboardDismissBehavior.manual/onDrag`: iOS maps `onDrag` to
native immediate drag dismissal (`.onDrag`); Android requests IME hide only after native touch
slop establishes a drag.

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
- platform bounce physics (iOS `UIScrollView` bounce remains drag-responsive
  on the active axis even when the content extent is smaller than the
  viewport; Android EdgeEffect edge overscroll, stretch on Android 12+, admitted
  24 October 2026 under the same platform ownership)
- viewport clipping
- native scroll animations
```

### 2. Viewport and Content Container Hierarchy

To decouple viewport movement from child frames:
- On iOS: `UIScrollView` is the native scroll host. It encapsulates an internal content container `UIView`.
- On Android: `NativelyScrollView` (subclassing `ViewGroup`, implementing multi-pointer gesture tracking, and driving scrolling via `OverScroller`) is the native scroll host. It encapsulates an internal content container `NativelyViewGroup`.

The content container is sized to Dart's computed content extent (`Size(contentWidth, contentHeight)`). All descendant native controls are inserted as subviews of the content container at their Dart-computed frames relative to the content origin `(0, 0)`.

### 2.1 Public scrolling API compatibility layer

Phase 11 keeps the native scrolling architecture above unchanged while
preserving Flutter's useful public type relationship: `ListView` and `GridView`
are `BoxScrollView` subclasses, and `BoxScrollView` is a `ScrollView`. The
internal `LazyScrollView` remains the Natively-specific native-control
implementation. `SingleChildScrollView` remains separate from the `ScrollView`
hierarchy.

Constructor compatibility is intentionally capability-gated. Natively exposes
only options whose semantics are implemented by the current Dart layout and
real native scroll hosts. Flutter options that would require a synthetic
physics layer, custom scrollbar painting, restoration, primary-controller
inheritance, or other unimplemented behaviour are omitted
from the public API rather than accepted and rejected later at runtime.

`Scrollbar` is therefore a native-indicator opt-in with an optional explicit
controller association. Platform appearance and transient/fading behaviour stay
owned by UIKit and Android Views.


As the user scrolls, the platform adjusts its physical scroll offset (`contentOffset` on iOS, `scrollX`/`scrollY` on Android). The frames of descendant children inside the content container remain completely stationary.

### 3. Separation of Persistent State, Imperative Commands, and Events

Scrolling semantics are partitioned into three explicit domains:
- **Persistent Desired State**:
  - `scrollDirection`: `Axis.vertical` (0) or `Axis.horizontal` (1).
  - `contentWidth`, `contentHeight`: dimensions of the scrollable subtree.
  - `scrollEnabled`: boolean flag controlling user touch scrolling.
  - `scrollbarVisible`: boolean flag controlling the platform-native transient scroll indicator. It defaults to `false`; the public `Scrollbar` wrapper opts supported descendant scrollables into the indicator.
  - `reverse`: boolean flag inverting the scroll progression.
  These are encoded as persistent properties on the scroll `NativeNode`.
- **Imperative Mutation Command (`SCROLL_TO`, opcode `0x0A`)**:
  - Programmatic scrolling (`ScrollController.jumpTo` and `ScrollController.animateTo`) is represented as a canonical mutation command:
    `SCROLL_TO`: `nodeId: uint64`, `offset: float64`, `animated: uint8` [, `durationMicros: uint32`, `curveId: uint8` if `animated == 1`].
  - Adding the animated duration/curve suffix changes the mutation record shape from the earlier Phase 4-10 wire contract. The mutation protocol therefore advances from ABI v1 to **ABI v2**. Dart, iOS, and Android advertise/require v2 together; a v1 host must be rejected during bootstrap rather than interpreting the new record under the old version number. The independently versioned text-measurement ABI remains v1.
  - The Phase 13 `ENSURE_VISIBLE` record subsequently advances the mutation
    protocol to ABI v3 as described in the amendment above. Hosts and Dart must
    negotiate v3 together; v2 hosts are rejected before mutation delivery.
  - Negative offsets, NaN, and Infinite values are strictly rejected across Dart, iOS Swift, and Android Kotlin wire decoders with `INVALID_GEOMETRY`. If `animated == 1`, `curveId > 4` is rejected with `INVALID_PROPERTY_TYPE`.
  - Imperative scroll commands participate in success-aware transaction staging (`stagePendingMutations()`). On commit success, staged mutations are acknowledged; on commit failure, staged mutations are rolled back and retained for retry, preventing silent desynchronisation between Dart and native.
  - Native animation ownership: Dart issues a single animation command (`SCROLL_TO` with `animated == true`, duration in microseconds, and a curve identifier). Native platforms (iOS via `CADisplayLink` on the main runloop, Android via `ValueAnimator`) execute the frame-by-frame animation, driving the physical content offset.
  - Supported curves: `linear` (0), `ease` (1), `easeIn` (2), `easeOut` (3), `easeInOut` (4), mapped to cubic Bézier curves on iOS and `PathInterpolator`/`LinearInterpolator` on Android.
  - Completion & Cancellation: The returned `Future<void>` from `animateTo()` completes when the native animation reaches its terminal state or is interrupted/replaced/disposed. The native host emits a `scrollAnimationEnd` event to signal a native terminal state. User touch gestures (`touchesBegan` on iOS, `ACTION_DOWN` on Android) immediately cancel active animations, report the actual logical offset once, and yield control to the user. Programmatic replacement or `jumpTo()` cancels the superseded native animator silently because the Dart-side supersession already resolves the superseded Future.
  - Dart distinguishes a **pending** animation command (queued/retryable but not yet committed) from an **active** native animation (commit acknowledged). Only an active animation may consume `scrollAnimationEnd`. This prevents a stale completion from animation A from completing replacement animation B while B is still awaiting native commit. Commit failure leaves B pending for transaction retry.
  - Disposing an attached `ScrollController` actively detaches it from its `ScrollPosition`, resolves controller-owned animation waiters, unregisters observation, and queues an immediate non-animated scroll command at the current logical offset when necessary to stop the native animator without recreating the scroll view.
  - Dynamic event subscription: The `scrollAnimationEnd` event is registered while an animation is pending or active and unregistered upon completion/cancellation, maintaining the zero-event-overhead invariant when idle.
  - Native events caused synchronously by applying `SCROLL_TO` are copied at FFI ingress but deferred by `NativelyEngine` until the mutation transaction succeeds and the engine has left `COMMITTING_NATIVE`. Events produced by a failed transaction are discarded. This prevents native -> Dart -> native framework reentrancy during commit.
  - Persistent state restoration (`keepScrollOffset`) remains deferred.
- **Event Return Path (`"scroll"`) and Dynamic Subscription**:
  - Native `"scroll"` event delivery is registered only when an observer (`ScrollController`) is attached to the scroll view. When no observer exists, native event delivery is unregistered, producing 0 FFI event payloads and 0 Dart callbacks during native physical scrolling.
  - Dense native scroll callbacks are coalesced by the host: the first sample is delivered promptly, subsequent samples are bounded to a display-scale cadence (120 Hz upper bound) and collapse to the latest logical offset, and a pending scroll sample is delivered before `scrollAnimationEnd`. This bounds FFI event pressure without changing native physical scrolling.
  - The payload carries an 8-byte Little-Endian IEEE-754 `Float64` normalized logical offset.
  - Dart updates `ScrollController.offset` and notifies listeners without triggering a full application rebuild. Lazy viewports may mark their dedicated layout boundary dirty when their retained cache runway is crossed. Resulting native commits remain deferred until the native event stack unwinds.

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

#### Approved amendment — reversed anchoring and `shrinkWrap` (2026-11-08)

The owner approved implementation in conversation on 2026-11-08 after the
[audit and oracle record](../tasks/scroll_view_shrink_wrap_2026-11-08/README.md).

- **Reversed anchoring.** A reversed main axis (`reverse`, or horizontal RTL)
  places offset zero at the viewport's trailing edge, so content shorter than
  the viewport sits against that edge, as in pinned Flutter 3.47.2. The Dart
  lazy viewport owns this as structural layout: its reported main-axis content
  extent is at least the viewport extent, so the scroll range stays zero and
  reversed child frames land on the trailing edge inside native content bounds.
  This replaces the earlier undocumented top-start result for short reversed
  content. Forward lists are unchanged.
- **`ScrollView.shrinkWrap`.** The Dart `LazyScrollLayoutNode` sizes its main
  axis to the natural content extent clamped to its constraints, re-running the
  retained-range/measurement loop until size and content agree. Unbounded main
  axes measure every row, as in Flutter. A wrapping node is not a relayout
  boundary; toggling `shrinkWrap` re-lays out the parent and keeps the native
  host. Applications choose top-to-bottom short history with
  `Align(alignment: Alignment.topCenter, child: ListView(reverse: true, shrinkWrap: true))`.
- **Intentional deviation.** The iOS managed route content path fills the route
  under native chrome, which contradicts content sizing. A shrink-wrapped view
  never resolves an implicit `primary` to true, and `primary: true` with
  `shrinkWrap: true` throws `ArgumentError`. Flutter has no such path.
- **Active resize.** Because anchored short reversed content changes its extent
  with the viewport, the active top-overscroll clarification below also accepts
  a content-height change that is only anchoring (content equals the viewport
  before or after, unchanged width) in both the frame setter and the content
  size setter of a vertical reverse host. Real content edits remain excluded.

#### Approved amendment — vertical reverse viewport anchoring (2026-11-07)

The owner approved the bounded exception in
[Native scroll viewport anchoring](../tasks/native_scroll_viewport_anchoring_2026-11-07/README.md).
For an idle vertical reverse host, a height-only viewport resize preserves the
physical reading position when the prior logical offset is greater than zero,
clamping only to the new physical range. Logical zero continues following the
content end. This intentionally differs from pinned Flutter 3.47.2's reverse
resize behavior; it adds no public API.

The existing native geometry batch captures the initial viewport, content extent,
mapping, insets and physical/logical offsets. Standalone native size changes use
the same snapshot. Only unchanged width, content, mapping, adjusted insets and
keyboard reveal range qualify. Explicit commands, relative keyed corrections,
content changes and mapping changes retain their prior precedence and semantics.
The resulting logical observation uses the existing scroll event path.

Native tracking, dragging, deceleration and status-bar scroll-to-top remain
authoritative: geometry updates adopt their live physical position, never a
snapshot from before the gesture. This amendment does not change prepared-window
admission, N1, keyboard animation/focus ownership, forward or horizontal scrolling.

#### Approved clarification — active top overscroll during allocation (2026-11-08)

The owner approved the bounded [active-resize correction](../tasks/native_scroll_viewport_anchoring_2026-11-07/ACTIVE_OVERSCROLL_DECISION.md).
For a vertical host (forward or reverse; the physical top elastic boundary is
the same for both — extended to forward hosts on 2026-11-08 after the same
interactive-dismissal snap reproduced in a forward form list) while UIKit is
both tracking and dragging beyond the
adjusted physical top, a height-only allocation preserves the immediately current
native physical position through that synchronous size setter. An incidental
UIKit resize clamp must not replace the finger-owned coordinate. Width, content,
insets, mapping and keyboard reveal range must remain unchanged. Explicit commands
and relative content corrections keep their precedence. No batch-start or Dart
offset is replayed, and no value survives the setter. The existing mapping
suppression hides intermediate allocation callbacks; normal observation adopts the
resulting live position. UIKit continues owning release, bounce, reversal and
deceleration. Idle anchoring and other axis/mapping policies remain unchanged.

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

### 7. Lazy List Architecture Layering

This primitive establishes the single-child native scrolling contract. Phase 11B builds lazy `ListView`/`GridView` viewport virtualisation on this same native scroll-host foundation while keeping structural child ownership in Dart. Native object pooling/recycling remains a separate optimisation rather than part of the Phase 11A host contract.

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
- `keepScrollOffset` is deferred to future phases.


## Accepted amendment — explicit interactive keyboard dismissal (31 October 2026)

**Owner approved, 31 October 2026:** the explicit interactive option, Android
immediate-on-drag fallback and independent property capability. Implement through
the existing scroll, capability and transport owners; no new gesture owner.

Extend `ScrollViewKeyboardDismissBehavior` with `interactive`. Flutter 3.47.2
contains only `manual` and `onDrag`; this third value is a Natively extension,
not a Flutter compatibility claim. Apply the same choice to ListView, GridView,
ScrollView and SingleChildScrollView through their existing native scroll owner.
Omission/null remains manual. Existing onDrag remains immediate native dismissal
once dragging starts; changing it back to interactive would remove that choice.

Mappings:

- iOS: manual → UIScrollView.KeyboardDismissMode.none; onDrag → .onDrag;
  interactive → .interactive. UIKit owns gesture progress, reversal, cancellation
  and keyboard animation. Do not move the keyboard or replay inset/scroll state.
- Android: manual and onDrag retain their existing mappings. Interactive
  uses the **documented immediate-on-drag fallback**, not an equivalence claim.
  The current native ViewGroup scroll host and InputMethodManager hide request do
  not supply UIKit's reversible scroll-coupled mode. WindowInsetsController's
  application-controlled animation API would require Natively to own gesture/
  progress coordination; that is outside this proposal. No such mechanism is
  added. The owner explicitly approved this platform difference.

Wire contract: preserve ABI 8 framing and existing generic integer property
`keyboardDismissBehavior`; retain 0=manual and 1=onDrag, add 2=interactive. This is
an explicitly negotiated property semantic extension, not an unannounced ABI
reinterpretation. Independently advertise `scrollKeyboardDismissal: 1` through
existing Dev capability/context owners and optional FFI native capability
exports `natively_ios_scroll_keyboard_dismissal_version` and
`natively_android_scroll_keyboard_dismissal_version`.
Only value 2 requires it; missing/unknown capability rejects the explicit request
before effects. Hosts independently validate 0…2 only when implementing this
capability. Older hosts already reject 2 during whole-batch prevalidation; do not
infer support from OS, search or transport ABI version. No measurement record,
new opcode, event or renderer is required. Dev/FFI behavior must agree.

Focused acceptance after approval: native mappings and missing-capability
preflight, malformed values and failed-batch recovery, retained policy changes,
ordinary and search ListView/SingleChildScrollView. Real iOS partial downward
keyboard drag followed by upward reversal must retain the keyboard; a completed
drag must hide it. Compare immediate and manual under equivalent input on iOS
26.4/27.0. Verify Android's documented immediate fallback with actual input,
without claiming interactive cancellation. Preserve callbacks, scroll ownership,
local keyboard environment updates, retention and default disposal.

Approval recorded above covers the third public enum value, its Android fallback
and independent capability/property-semantic extension. ABI 8 framing is unchanged.

Primary references: [Flutter pinned enum](https://github.com/flutter/flutter/blob/3.47.2/packages/flutter/lib/src/widgets/scroll_view.dart),
[UIKit interactive](https://developer.apple.com/documentation/uikit/uiscrollview/keyboarddismissmode-swift.enum/interactive),
[Android IME hide](https://developer.android.com/reference/android/view/inputmethod/InputMethodManager#hideSoftInputFromWindow(android.os.IBinder,int)),
[Android controlled insets animation](https://developer.android.com/reference/android/view/WindowInsetsController#controlWindowInsetsAnimation(int,long,android.view.animation.Interpolator,android.os.CancellationSignal,android.view.WindowInsetsAnimationControlListener)).

### Owner-requested independent UIKit content adjustment

ScrollView and SingleChildScrollView accept nullable contentInsetAdjustmentBehavior.
Dart declares intent independently of primary, explicit padding and Scaffold geometry.
The existing iOS scroll owners keep their route-selected default separately from
the override. UIKit computes adjustedContentInset and owns scrolling. Clearing
restores the current default. No offset replay or change to edge nomination.
The optional natively_ios_content_inset_adjustment_abi_version v1 enables the
existing set-property channel on UIScrollView, NativePlainList and NativeGroupedList
with 0 automatic, 1 scrollableAxes, 2 never, 3 always, null clear.
Android and older hosts omit the request and retain their defaults.
