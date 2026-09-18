# Phase 9 Property Admission Audit

Phase 9 remains **IN PROGRESS**. This audit records the targeted-repair
admission contract as implemented on 2026-09-18. A row is admitted only when
the Dart emitter, ABI validator, native application, and a focused regression
test agree.

| Property | Dart emitter | Wire | iOS validator/application | Android validator/application | Evidence |
|---|---|---|---|---|---|
| background color / foreground | `DecoratedBox` | `backgroundColor`, `isForeground` | UIView or retained foreground color layer; clears nil | decoration drawable background/foreground | iOS removal and reparenting tests; native host suites |
| border / radii / shape | `DecoratedBox`, `ClipRRect`, `ClipOval` | border/radius/shape fields | layer/path/border sublayers | drawable/path/outline | existing Phase 9 host acceptance |
| shadows | `DecoratedBox` | `shadows` records | normal-style CALayer shadows | normal-style BlurMaskFilter | Dart admission test and host shadow tests |
| gradients | `Gradient.wireDescriptor` | type/colors/stops | CAGradientLayer, clamp-only | Shader, clamp-only | Dart gradient admission tests and host gradient tests |
| decoration image | `DecoratedBox` | URI/scale/fit/repeat/opacity/alignment | CALayer destination geometry | drawable bitmap destination geometry | `scaleDown` regression and existing image tests |
| background blend | `DecoratedBox` | deferred | non-null values rejected | non-null values rejected | Dart + native rejection tests |
| clipping | `ClipRect`/`ClipRRect`/`ClipOval` | `clipBehavior` (`0` none, `1` geometry clip) | layer mask | outline/custom path | hardEdge/antiAlias normalisation tests; save-layer mode rejected |
| transform | `Transform` | matrix/alignment/origin/hit tests | CATransform3D after 2D validation | View rotation/scale/translation after 2D validation | Dart shear/hit-test rejection and existing transform host tests |

Deferred inputs are rejected before host application: arbitrary `ClipPath`,
`Clip.antiAliasWithSaveLayer`, non-normal shadow blur styles, image text
direction matching, non-clamp tile modes, radial focal parameters, partial
sweep ranges, generic gradient transforms, all background blend modes, perspective
or 3D/sheared matrices, and `transformHitTests: false`.

Clip quality note: `Clip.hardEdge` and `Clip.antiAlias` remain constructible for Flutter-like source compatibility, but Phase 9 intentionally normalises both to the same geometry-clipping ABI value. Exact edge-filtering fidelity is deferred and is not claimed as implemented.
