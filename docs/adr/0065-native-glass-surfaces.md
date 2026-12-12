# ADR-0065: Native Liquid Glass surfaces

- Status: accepted for experimental implementation
- Date: 2026-11-28
- Related: ADR-0006 and ADR-0015

`GlassContainer({key, required child})` adds one native regular glass surface.
`GlassGroup({key, spacing, required child})` groups descendant surfaces without
adding a surface. Its optional finite nonnegative `spacing` sets UIKit's merge
distance in logical pixels. Null uses the current native default. Widget layout
still determines the distance between children. Both constructors are const.

Dart owns composition, constraints, frames and ordinary child reconciliation.
Natively hosts native children in the effect view's public `contentView`. UIKit
owns material, grouping, adaptation and appearance. A grouped surface paints
in the group's backdrop. Use ordinary layout widgets for padding and sizes, and
keep independently painted backdrop content behind the group. The effect views
have no action or separate accessibility element. The native children continue
to own their existing actions, focus and accessibility.

This is Class B native composition. On iOS and iPadOS 26 or later, a compatible
host uses `UIVisualEffectView` with `UIGlassEffect` and `UIGlassContainerEffect`.
Earlier UIKit offers backdrop blur but lacks the material and merging contract.
Android `RenderEffect` operates on view-rendered content, while native window
blur acts between windows. Neither provides this native view grouping. Android,
earlier iOS and older host binaries use a transparent layout proxy and keep
ordinary child rendering and interaction. No glass-specific record is emitted on
that path. The contracts follow the separate effect and grouping roles in Expo's
native glass component without promising its complete styling API.

The optional `natively_ios_glass_version` capability gates the two view names
and group spacing on the existing mutation stream. This creates no mutation
opcode, version, event, layout engine, or transport-specific renderer. Native
preflight validates the view names and spacing before application. Clearing a
spacing property restores a fresh native default without replacing the view or
its children.

The widgets are Natively extensions. The pinned Flutter 3.47.2 / Dart 3.13.2
framework at `d3b14c876900e553bc736ca19295fc09e3853e8e` declares neither.

- [Apple's UIKit Liquid Glass session](https://developer.apple.com/videos/play/wwdc2025/284/)
- [UIKit group spacing](https://developer.apple.com/documentation/uikit/uiglasscontainereffect/spacing)
- [Expo GlassEffect](https://docs.expo.dev/versions/latest/sdk/glass-effect/)
- [Android RenderEffect](https://developer.android.com/reference/android/graphics/RenderEffect)
- [Android cross-window blur](https://developer.android.com/reference/android/view/WindowManager.LayoutParams)

## Accepted styling amendment · 28 November 2026

`GlassContainer` additionally accepts `style`, `shape`, `tintColor`,
`isInteractive` and `padding`. `GlassStyle.regular` is the existing default.
`GlassStyle.clear` asks UIKit for its clear material. An omitted `shape`
preserves the existing UIKit corners. `GlassShape.capsule` uses UIKit's
adaptive capsule with an optional maximum radius. `GlassShape.rounded`
uses a `BorderRadius` with finite nonnegative circular radii in logical
pixels. Zero means a square corner. Natively does not clip the child as
part of shaping the glass. `Color? tintColor` sets the material tint,
and null preserves the stock tint. `isInteractive` defaults false.

UIKit owns visual press feedback for the retained surface. The effect
adds no action or accessibility element. Empty glass continues passing
touches through, and native descendants keep their existing control action.
System accessibility settings are interpreted by UIKit. The `padding`
argument uses existing Dart `Padding` with directional resolution. It
applies on every platform and defaults to zero.

The `natively_ios_glass_version` capability 2 gates the complete native
glass projection, including one optional atomic appearance record on
`GlassContainer`. A host without capability 2 keeps transparent child
presentation and the same padding. Removing an
appearance restores native defaults in place. `GlassGroup` still exposes
only merge distance and its child. Its wire stays the same.

The public surface covers regular and clear material, native regular
and capsule corners, per-corner fixed rounded geometry, tint, UIKit
visual interaction and ordinary padding. Expo's animated style removal
and duration require a separate transition contract. Per-view color
scheme would change native traits for descendants and is deferred.
Arbitrary paths, elliptical radii, clipping, and UIKit's concentric or
proportional radius variants remain outside admission. App appearance
and layout widgets keep their existing roles. A glass surface does not
promise visible transparency when UIKit changes contrast or chooses its
accessible material.

- [UIKit corner configuration](https://developer.apple.com/documentation/uikit/uicornerconfiguration-swift.struct)
- [UIKit glass effect](https://developer.apple.com/documentation/uikit/uiglasseffect)

## Accepted adaptive surface amendment · 28 November 2026

On iOS and iPadOS before 26, the native host uses UIKit's `systemMaterial`
for regular and `systemUltraThinMaterial` for clear. UIKit samples the
same-window backdrop and adapts the material to appearance and contrast.
Reduce Transparency selects an opaque, adaptive secondary system background
without tint. A mask shapes the decorative effect independently of the
foreground. In ordinary appearance, an optional tint overlays the effect
at its authored alpha.

On Android API 24+, the host uses its Material `colorSurfaceContainer` at
90% opacity for regular and 65% for clear. It composites an optional tint
over the tone at the tint's authored alpha before applying style opacity.
The backing follows native light and dark appearance. A positive system color
contrast preference on API 34+ uses the opaque, untinted tone. Older APIs
keep the baseline tones. The Android surface uses a native drawable. Backdrop
blur is deferred until the Android 37.2 public API and its shaped hardware
compositing can be verified and admitted.

The two backings use a default radius of 16 logical pixels. A capsule uses
half the shorter side capped by the authored maximum. Fixed radii fit adjacent
corners to the painted rectangle. Shape affects paint only. Padding and child
identity, geometry, actions and accessibility follow the existing contract.
The two backings add no held feedback, refraction or merging. `GlassGroup` is
virtual and its `spacing` only affects Liquid Glass. Liquid Glass continues
using capability 2 and its existing UIKit effect and grouping mapping.

An optional `natively_<platform>_glass_fallback_version` equal to 1 admits
the existing `GlassContainer` name and `glassAppearance` record on the new
backings. There is no new wire record or opcode. Older and unrecognized
hosts retain the ordinary padded child when the matching capability is absent.

## Foreground morph amendment · 11 December 2026

`GlassGroup(transition: GlassTransition.morph)` opts into a native presentation
transition when surfaces enter or leave a mounted group. Dart still determines
membership, identity and the final rectangles. A retained surface starts at its
current presentation rectangle. The host may keep a decorative UIKit glass
surface for an outgoing view until its animation finishes. That surface is
outside the logical registry and exposes no input or accessibility. Initial
attachment and ordinary layout changes without a membership change settle
directly to their canonical frames.

`GlassContainer(foregroundTransition: GlassForegroundTransition.blurAndFocus)`
opts its passive Text, Image or Icon descendants into synchronized foreground
blur. The host captures the native foreground only. Core Image filters that
capture and Core Animation presents the transient versions in the same glass
surface. Existing foregrounds remain native and preserve their logical identity
and accessibility. The presentation is cancelled on detach or host reset. A
reversal uses visible rectangles from the interrupted transition.

Image acquisition keeps its existing lifecycle. A pending image supplies no
pixels to the transition and appears normally when its native source finishes.
A loaded image participating in the transition blurs and refocuses using its
native rendered pixels. Siblings outside the glass group reach their final
allocation in the ordinary commit.

This is Class B native composition owned by `natively_widgets` and the iOS
glass host. Optional capability `natively_ios_glass_morph_version` 1 enables the
Boolean `glassMorph` and `glassForegroundBlur` properties on the existing group
and surface, respectively. No new mutation opcode or measurement record is
needed. Existing glass capability 2 is unchanged. Android, pre-Liquid-Glass
iOS, older hosts, and Reduce Motion use ordinary layout and platform backings
with readable foregrounds. Native controls such as editors remain live and sharp.

Verification covers opt-in transport, older-host behavior, opening, closing,
interruption, widget identity, and visible blur and refocus of Text, Image and
Icon. The icon fixture is compared with the native SwiftUI reference. The API
is a Natively extension. The pinned Flutter baseline has no GlassGroup or
GlassContainer counterparts.

The [adaptive surface task record](../tasks/adaptive_glass_fallback_2026-11-28.md)
describes native alternatives, verification and constraints.
