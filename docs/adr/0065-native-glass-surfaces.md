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
