# ADR-0016: Environment Propagation, Viewport Insets, Granular MediaQuery, and Directionality Architecture

## Accepted observed-keyboard amendment — 7 November 2026

Owner-approved K in
[framework contract](../tasks/interactive_keyboard_geometry_2026-11-07/README.md)
publishes actual intermediate native occlusion through the existing environment
snapshot, NATE v3/root and v2/route bytes, MediaQuery and runtime frame scheduler.
iOS uses a noninteractive private view observing UIKeyboardLayoutGuide layout;
Android API30+ uses WindowInsetsAnimation.Callback.onProgress. Earlier Android
retains the existing endpoint mapping. Native owns motion/editing/scrolling; Dart
owns structural geometry. Deduplication, idle-only flush and normal frame ingress
remain; no timer, display-link sampler, synthetic animator, offset/focus replay,
recursive commit, extra queue or epoch is admitted. Host disposal removes observers.
Native Auto Layout applies only to the observation view, never Dart descendants.
Integrated show/drag/reversal/cancellation/hide edge recordings are an acceptance
gate; scheduling failure requires a separate concrete decision.

- Status: accepted
- Date: 2026-09-18
- Deciders: Natively Core Framework Team
- Consulted: ADR-0001, ADR-0002, ADR-0003, ADR-0008, ADR-0013, ADR-0014, ADR-0015, Phase 10 Specification

## Context

Phase 10 establishes Natively's environment observation and propagation system:
- Viewport dimensions (logical width and height)
- Device pixel ratio
- System window insets (padding, viewPadding, viewInsets, system gesture insets)
- Platform accessibility text scale
- Viewport orientation (portrait, landscape)
- Ambient text direction (LTR, RTL)
- Directional geometry resolution (`EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`)
- Virtual composition of `SafeArea`
- Flutter-style `MediaQuery` with granular aspect dependency tracking (`InheritedModel`)

Prior to Phase 10:
1. Viewport sizes were assumed or fixed at fallback dimensions (`400x800`).
2. There was no standardized mechanism for the native UIKit / Android host to report runtime environment changes (rotation, safe area insets, window resizing) back into Dart.
3. Widgets requiring direction-sensitive layout had to hardcode left/right or rely on ambient values without dynamic RTL support.
4. There was no `InheritedWidget` / `InheritedModel` infrastructure in `natively_framework`, preventing standard Flutter-like inherited dependency propagation.

Core Constraints:
1. **Dart owns structural layout:** Native UIKit / Android platforms report observations. They must NOT make structural layout decisions or take ownership away from Dart.
2. **Deterministic, compact wire protocol:** Avoid JSON across the hot path. Use a compact fixed-size binary packet.
3. **Granular dependency invalidation:** Changes to padding must not cause widgets observing only viewport size or DPR to rebuild.
4. **Virtual composition:** `SafeArea`, `Directionality`, and `PositionedDirectional` must remain virtual without introducing native view wrappers or destroying native view identity.
5. **No app restart on rotation/insets:** Environment changes must update the Dart tree incrementally and emit delta mutations to existing native views.

## Decision

1. **Compact 176-Byte Binary Environment Packet (`NATE` v2):**
   - Defined a deterministic exact-size 176-byte binary layout:
     - `0x00`: Magic `0x4554414E` ('NATE') (UInt32 LE)
     - `0x04`: Version `2` (UInt32 LE)
     - `0x08`: `logicalWidth` (Float64 LE)
     - `0x10`: `logicalHeight` (Float64 LE)
     - `0x18`: `devicePixelRatio` (Float64 LE)
     - `0x20` - `0x38`: 4 Float64 values for `padding` (left, top, right, bottom)
     - `0x40` - `0x58`: 4 Float64 values for `viewPadding` (left, top, right, bottom)
     - `0x60` - `0x78`: 4 Float64 values for `viewInsets` (left, top, right, bottom)
     - `0x80`: `orientation` (UInt32 LE, 0 = portrait, 1 = landscape)
     - `0x84`: `textDirection` (UInt32 LE, 0 = rtl, 1 = ltr)
     - `0x88` - `0xA0`: 4 Float64 values for `systemGestureInsets`
     - `0xA8`: `textScaleFactor` (Float64 LE)
   - Decoding is fail-closed: packet length must be exactly 176 bytes; dimensions, DPR and text scale must be finite and strictly positive; insets must be finite and non-negative; orientation must agree with viewport dimensions; and `padding` must equal `max(0, viewPadding - viewInsets)` on every edge.
   - Synchronous host query: `natively_ios_get_environment` / `natively_android_get_environment` exported via C ABI so Dart queries the real initial viewport synchronously before first layout.
   - Dynamic notifications: Native hosts dispatch binary packets via `__natively_environment__` event through `FfiEventBridge`.

2. **Core Framework Inherited Dependencies (`InheritedWidget` & `InheritedModel`):**
   - Implemented `InheritedWidget` and `InheritedElement` in `natively_framework`.
   - Implemented `InheritedModel<T>` and `InheritedModelElement<T>` providing granular aspect dependency tracking (`dependOnInheritedElement(..., aspect: ...)`).
   - In `_MediaQueryAspect`, distinct aspects (`size`, `orientation`, `devicePixelRatio`, `textScaleFactor`, `padding`, `viewPadding`, `viewInsets`, `systemGestureInsets`) allow granular subscription:
     - `MediaQuery.sizeOf(context)` subscribes only to `_MediaQueryAspect.size`.
     - `MediaQuery.paddingOf(context)` subscribes only to `_MediaQueryAspect.padding`.
     - `MediaQuery.viewPaddingOf(context)` subscribes only to `_MediaQueryAspect.viewPadding`.
     - `MediaQuery.viewInsetsOf(context)` subscribes only to `_MediaQueryAspect.viewInsets`.
     - `MediaQuery.devicePixelRatioOf(context)` subscribes only to `_MediaQueryAspect.devicePixelRatio`.
     - `MediaQuery.textScaleFactorOf(context)` subscribes only to `_MediaQueryAspect.textScaleFactor`.
     - `MediaQuery.systemGestureInsetsOf(context)` subscribes only to `_MediaQueryAspect.systemGestureInsets`.
     - `MediaQuery.orientationOf(context)` subscribes only to `_MediaQueryAspect.orientation`.
     - If only insets change, size-dependent widgets do NOT rebuild.

3. **Directionality & Directional Geometry:**
   - Introduced `TextDirection` enum in `natively_foundation`.
   - Created `Directionality` (`InheritedWidget`) propagating ambient `TextDirection`.
   - Introduced `EdgeInsetsGeometry`, `EdgeInsetsDirectional`, `MixedEdgeInsets` in `natively_geometry`.
   - Introduced `AlignmentGeometry`, `AlignmentDirectional`, `MixedAlignment` in `natively_geometry`.
   - Resolving directional geometry (`EdgeInsetsDirectional.resolve`, `AlignmentDirectional.resolve`) without a valid `TextDirection` asserts loudly rather than silently defaulting to LTR.
   - Updated `Padding`, `Align`, `Container`, `Stack`, `Transform` to accept `EdgeInsetsGeometry` / `AlignmentGeometry` and resolve against `Directionality.maybeOf(context)`.
   - `Stack.alignment` defaults to `AlignmentDirectional.topStart` and resolves against ambient `Directionality` or explicit `textDirection`.
   - Added `PositionedDirectional` in `natively_widgets` as a virtual parent-data-only widget that resolves `start`/`end` to `left`/`right` before populating `StackParentData`, preserving 0 `NativeNode`s and retained native child identities.

4. **SafeArea Virtual Composition:**
   - `SafeArea` is implemented as a `StatelessWidget` wrapping computed `Padding`.
   - It reads `MediaQuery.paddingOf(context)` (and `viewPaddingOf(context)` when `maintainBottomViewPadding` is true) to compute its own geometry.
   - Its descendant `MediaQuery` is produced through the canonical `MediaQuery.removePadding(context: ...)` transformation. This intentionally keeps the complete descendant media snapshot current when unrelated fields such as viewport size, DPR, text scale, gesture insets, or IME insets change.
   - Generates 0 `NativeNode`s of its own.

5. **Native Hosts Integration:**
   - **iOS (`NativelyIosHost.swift`):**
     - Queries full root-view bounds, screen scale, `safeAreaInsets`, Dynamic Type text scale, and keyboard frame notifications.
     - Maps edge-attached keyboard occlusion to `viewInsets` while keeping `viewPadding` persistent; transient zero-sized root states are suppressed rather than dispatched.
     - Deduplicates snapshots: only updates and dispatches when metrics actually change.
     - Hooked into `viewDidLayoutSubviews`, `viewSafeAreaInsetsDidChange`, `viewWillAppear`, `traitCollectionDidChange`, keyboard frame/hide notifications, and content-size-category changes.
   - **Android (`NativelyAndroidHost.kt`):**
     - Configures edge-to-edge window display in `MainActivity`.
     - Converts physical pixels to logical units using `displayMetrics.density`.
     - Queries platform `android.view.WindowInsets` for `WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout()` (`viewPadding`), `WindowInsets.Type.ime()` (`viewInsets`), and `WindowInsets.Type.systemGestures()` (`systemGestureInsets`), and computes effective `padding = max(0, viewPadding - viewInsets)`.
     - Propagates `Configuration.fontScale` as `textScaleFactor` and suppresses transient zero-sized root snapshots.
     - Deterministic first-layout hook via `OnLayoutChangeListener` in `MainActivity` ensures Dart is initialized only after the root container has measured non-zero bounds, eliminating startup races and arbitrary fallback geometry.
     - Hooked into `NativelyViewGroup.onSizeChanged` and `onApplyWindowInsets`.
     - Deduplicates snapshots before dispatching `__natively_environment__`.

## Consequences

- Dart runtime receives accurate initial geometry on launch without two-phase layout hacks.
- Rotations, insets, system gesture regions, and text-scale changes propagate through the environment model. Aspect-specific consumers rebuild only for the values they registered; widgets that intentionally transform a full descendant `MediaQuery` (such as `SafeArea`) preserve correctness of that complete child snapshot.
- Native view identities (`NativeNodeId`) are fully preserved across rotation and orientation changes.
- Directional layouts switch seamlessly between LTR and RTL without recreating underlying native platform views.


## Phase 15A amendment — accepted 2026-10-09

Explicit project-owner approval accepts Section 5 of
[the Phase 15A record](../tasks/phase_15a_theme_foundation_preimplementation.md).
The initial substrate gate remains passed with accepted limitations.

- Application-root query/events use exact **192-byte NATE v3**: existing offsets
  8–175 unchanged; version 3 at offset 4; brightness u32 at 176 (dark=0,
  light=1); preferences u32 at 180 (highContrast=bit0, disableAnimations=bit1);
  availability u32 at 184 (brightness=bit0, contrast=bit1, motion=bit2);
  reserved u32 at 188 is zero. All integers are little endian.
- Unknown bits, invalid enums, mismatched length/version and nonzero reserved
  fields fail closed. Unavailable observations have canonical zero encodings.
  Preserve all existing geometry validation. Unavailable brightness maps to the
  public light fallback; contrast/motion map to false, without claiming support.
- Existing root query/event ownership is unchanged. Legacy root v2 must fail the
  new contract clearly. Route metrics remain exact 176-byte **NATE v2** and
  mutation **ABI v5 is unchanged**. Context-specific root encoding is separate
  from the existing route encoder, not a second environment channel.
- Native v2 MediaQuery scopes provide geometry/scale, leaving appearance aspects
  to ancestors. Root v3 supplies all three appearance aspects even where native
  availability is absent. Aspect presence and availability remain distinct
  internal provenance. Whole lookup registers inherited appearance dependencies.
  Explicit MediaQueryData is a complete local override, including defaults.
  Copy/inset transformations preserve provenance; explicit copy fields acquire
  their corresponding aspect. No Router/Navigator change is authorised.
- Existing native host observation owns registration, deduplication and disposal;
  root changes use existing scheduling. Native platforms retain transient
  interaction ownership. No new scheduler, dependency graph or native view owner.

The owner also approved the minimum NativeTheme/NativeThemeData public slice and
existing linear text scaling limitations. This amendment authorises work, not an
acceptance claim. See the linked record for exact API inventory and finite gates.

### Approved guide-layout service boundary — 7 November 2026

See ADR-0036's approved native-layout handoff and the
[integrated findings](../tasks/interactive_keyboard_geometry_2026-11-07/INTEGRATED_FINDINGS.md).
An iOS guide layout callback can expose the model endpoint of a UIKit-owned
animation. The existing environment callback stages structural work; after root
and route callbacks return, one existing idle-only frame offer lets retained
frames join that current transaction. Environment dispatch itself never commits
reentrantly. NATE bytes and public MediaQuery semantics remain unchanged; ordinary
pending fallback does not establish motion acceptance.
