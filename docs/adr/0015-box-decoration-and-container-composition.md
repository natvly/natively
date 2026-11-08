# ADR-0015: Box Decoration, Container Composition, and Visual Box Transformation Architecture

- Status: accepted
- Date: 2026-09-16
- Deciders: Natively Core Framework Team
- Consulted: ADR-0001, ADR-0002, ADR-0003, ADR-0012, ADR-0013, ADR-0014, Phase 9 Specification

## Context

Phase 9 introduces Natively's generic box/container rendering model:
`Container`, `DecoratedBox`, `BoxDecoration`, `Border`, `BorderSide`, `BorderRadius`, `Radius`, `Matrix4`, `Gradient` (`LinearGradient`, `RadialGradient`, `SweepGradient`), `BoxShadow`, `DecorationImage`, `ImageProvider` hierarchy (`NetworkImage`, `AssetImage`, `FileImage`, `MemoryImage`), `Transform`, and clipping primitives (`ClipRect`, `ClipRRect`, `ClipOval`, `Stack.clipBehavior`). Generic `ClipPath` is deferred.

This phase establishes the general-purpose visual presentation layer while preserving the core architectural principles established in earlier phases:
1. Pure Dart layout ownership: Dart computes all structural constraints and sizes. No structural layout delegation to UIKit Auto Layout, Android ViewGroups, Compose, or Yoga.
2. 0 NativeNode invariant for virtual layout: Unadorned `Container`s consisting purely of layout widgets (`Align`, `Padding`, `ConstrainedBox`, `LimitedBox`) produce 0 `NativeNode`s.
3. Separation of layout and presentation: `DecoratedBox`, `Transform`, and clipping primitives wrap a transparent single-child `ProxyLayoutNode`. Render-only changes (colors, borders, radii, shadows, gradients) must not invalidate layout geometry or recreate native host views.
4. Clean ABI v1 transport: All box decoration attributes serialize into platform-neutral `NativeValue` property representations over the unified binary FFI wire transport.
5. Strict exclusion: Apple Liquid Glass is strictly deferred to Phase 15 and is not introduced here.

## Decision

1. **Exact Flutter Composition Hierarchy for `Container`:**
   - `Container` is a `StatelessWidget` implementing the canonical Flutter composition sequence:
     ```text
     child
       -> LimitedBox (if child is null and unbounded)
       -> Align (if alignment != null)
       -> Padding (if padding != null or decoration.padding != null)
       -> decoration-derived ClipRect / ClipRRect / ClipOval (if clipBehavior != Clip.none)
       -> DecoratedBox (if decoration != null)
       -> DecoratedBox foreground (if foregroundDecoration != null)
       -> ConstrainedBox (if constraints != null)
       -> Padding margin (if margin != null)
       -> Transform (if transform != null)
     ```
   - When `Container` has no visual decoration, clipping, or transformation, it consists entirely of virtual layout widgets and produces **0 `NativeNode`s**.

2. **Transparent Layout Proxying (`ProxyLayoutNode`):**
   - Introduced `ProxyLayoutNode extends SingleChildLayoutNode` in `natively_layout`.
   - `DecoratedBox`, `Transform`, and `Clip*` native controls create proxy layout nodes that forward constraints directly to their child, adopt the child's size, and report child offsets without altering geometric layout.

3. **Box Decoration Properties & ABI Transport:**
   - `DecoratedBox` maps `BoxDecoration` fields to ABI v1 wire properties:
     - `backgroundColor`: `NativeColorValue` (ARGB integer).
     - `borderWidth`, `borderColor`: `NativeDoubleValue` and `NativeColorValue`.
     - `borderRadius`: `NativeDoubleValue` for uniform radii, or `borderRadiusCorners` (`NativeStringValue` with 8 corner radii) for non-uniform radii.
     - `shape`: `NativeIntValue` (`BoxShape.rectangle` or `BoxShape.circle`).
     - `shadows`: `NativeStringValue` serializing comma-separated shadow records (`color,dx,dy,blur,spread,style`).
     - `gradientType`, `gradientColors`, `gradientStops`, `gradientDescriptor`: serialized gradient shaders (`linear`, `radial`, `sweep`).
     - `imageUri`, `imageFit`, `imageRepeat`, `imageOpacity`: image providers and box fit options.
     - `clipBehavior`: `NativeIntValue`.

4. **Transform and 4x4 Matrix Support:**
   - Introduced `Matrix4` in `natively_geometry` with column-major 16-element storage.
   - `Transform` widget exposes `.rotate`, `.translate`, and `.scale` constructors, transmitting `transform` as a 16-element comma-separated string alongside `transformAlignment` and `transformOrigin`.

5. **Native Host Implementation:**
   - **iOS (`NativelyIosHost.swift`):**
     - Sets background colors, borders (`layer.borderWidth`, `layer.borderColor`), corner radius (`layer.cornerRadius`), shape (`layer.cornerRadius = width / 2`), clipping (`clipsToBounds`), drop shadows (`shadowColor`, `shadowOffset`, `shadowRadius`, `shadowOpacity`), transforms (`CATransform3D`), and gradient sublayers (`CAGradientLayer`).
   - **Android (`NativelyAndroidHost.kt`):**
     - Applies background colors, border/corner outlines via `ViewOutlineProvider` with `clipToOutline`, elevations via `View.setElevation`, translation/scale via `translationX/Y`, `scaleX/Y`, `rotation`, and clipping via `clipChildren`/`clipToOutline`.

6. **Mutation Minimality & Invariants:**
   - Pure render changes (e.g. updating background color or gradient) mark properties dirty in `NativeControlElement.update` without marking layout dirty.
   - Layout is not invalidated (`needsLayout == false`).
   - The differ emits only a `SetPropertyMutation` for the changed property; native object instances (`UIView` / Android `View`) are preserved with 0 recreations.

## Consequences

### Positive
- Full Flutter-compatible `Container` composition model matching developer expectations.
- 0 NativeNode overhead for unadorned containers.
- Render-only updates execute in < 300 µs without triggering layout reflows or native view recreations.
- Conformance verified against the pinned Flutter oracle baseline (Flutter 3.44.8 / Dart 3.12.2).
- Native host rendering supports high-fidelity borders, radii, shapes, shadows, gradients, and transforms on both iOS and Android.

### Negative / Limitations
- Non-uniform borders on rounded rectangles follow standard platform capabilities (uniform corner radii when borders are stroked).
- Apple Liquid Glass remains strictly deferred to Phase 15.
- Generic `ClipPath`, `Clip.antiAliasWithSaveLayer`, non-normal `BoxShadow` blur styles, `DecorationImage.matchTextDirection`, non-clamp tile modes, radial focal rendering, partial sweep gradients, and generic `GradientTransform` are not admitted in Phase 9.
- `backgroundBlendMode` is deferred entirely in Phase 9; any non-null value fails explicitly because Natively does not yet have a cross-platform compositor with Flutter-compatible semantics.
- Phase 9 admits clipping geometry but not the exact `hardEdge` versus `antiAlias` quality distinction. Those two values normalise to the same native geometry clip; `antiAliasWithSaveLayer` remains rejected.
- Transforms are limited to finite 2D translation, rotation, scale, reflection, alignment, and origin; perspective, 3D, shear, and `transformHitTests: false` fail explicitly.

## Oracle Provenance and Independent Verification

### Accepted centerSlice amendment — 7 November 2026

Owner-approved proposal B in
[framework contract](../tasks/stretchable_image_decoration_2026-11-07/README.md)
admits optional `DecorationImage.centerSlice: Rect?` (pinned Flutter 3.47.2).
The existing decoration owner maps a managed asset's logical source rectangle
through its provider scale to UIImage resizable cap insets / NinePatchDrawable.
No new view, renderer, Image-widget API or structural layout owner is introduced.
Default null retains existing behavior; clearing removes stretch decoration.
The initial bounded combination is managed asset, positive interior rectangle,
fit null/fill and noRepeat. Null fit means fill for this opt-in. Invalid source
rectangles and destinations smaller than the fixed cap sums fail clearly in all
builds instead of violating constraints or inventing minimum sizes. Native asset
loading supplies source dimensions; no duplicate Dart image decoder is admitted.
Native validation/capability gates protect opt-in use on old hosts. Native density,
updates/clearing and pinned-oracle boundary regressions are acceptance requirements.

The Phase 9 Container oracle is pinned to Flutter 3.44.8 / Dart 3.12.2 (framework revision `058e0af2c2b57e369d905a03ac9748b0ebf543c6`, engine revision `0cd610717bde95fd88343c64f81c11ba4e5c0010`).

Upstream Flutter implementation files for the admitted Phase 9 surface (`Container`, `BoxDecoration`, `Decoration`, `Border`, `BorderSide`, `BorderRadius`, `Radius`, `BoxShadow`, `DecorationImage`, clipping, `BoxFit`, and proxy render objects) were independently verified to be byte-for-byte identical between Flutter `3.44.8` and `3.47.2`. `Clip` widgets and `Transform` executable implementation are likewise unchanged. A single known upstream difference exists in `gradient.dart` (`Gradient.fromColor()` added in 3.47.2 for `ShapeDecoration` color↔gradient interpolation in commit `b79192e735bb13bfcb20f982689e9792d5c485cf`), where Flutter's commit explicitly states `BoxDecoration` is unaffected. `ShapeDecoration` interpolation is not part of the admitted Phase 9 surface.

Equivalence is strictly limited to the Phase 9 surface verified here and must not be broadened to unverified APIs.

The accepted centerSlice representation is the optional existing node property
`imageCenterSlice` (`left,top,right,bottom` numeric geometry string); null clears.
Independent native stretch capability 1 gates opt-in through existing ingress.
iOS reuses the existing image CALayer's native contentsCenter nine-grid and
provider contentsScale; Android reuses native NinePatch painting with rounded
source-pixel divisions and an explicit density/provider-scale canvas mapping.
Native preflight checks final combined properties and frame before mutation.
No new image loader, structural owner, node kind or renderer is introduced.
