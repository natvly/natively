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
