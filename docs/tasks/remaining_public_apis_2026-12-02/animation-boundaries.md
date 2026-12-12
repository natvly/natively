# Native and layout boundaries for animation follow-ups

The animation work extends the owner boundaries in ADR-0067.
[AnimatedSize is experimental](animated-size-validation.md). AnimatedOpacity
remains under investigation.

## AnimatedOpacity

| Stock probe | UIKit 26.4 | Android 16, API 36 |
| --- | --- | --- |
| View opacity set to zero | Neither `UIView.alpha` nor writing the same view's backing `CALayer.opacity` allowed the native child button to receive a touch. | `ViewGroup.alpha = 0` left the child tappable. Its accessibility node disappeared. |
| Independent native compositor setting | A `CALayer` mask at opacity 0 preserved `UIView.alpha == 1`, the button hit, and the accessible node. An independent accessibility hide removed the node while retaining touches. | The native hardware layer's compositing `Paint.alpha` preserved `View.alpha == 1`, the button hit, and its accessibility node. `NO_HIDE_DESCENDANTS` removed it from the compressed accessibility tree without losing the hit. |
| Paint independently measured | A red region over white sampled [255,255,255] at mask opacity 0 and [255,127,127] at 0.5. | A red region sampled [255,38,0] at full layer opacity, [26,23,32] at zero, and [157,24,11] at half after image color space conversion. |

The stock tests distinguish composited paint, physical hit testing and
accessibility. They use no extra gesture recognizers or touch routing.
A mask or hardware layer could also alter rendering outside an overflowing
child's group or around platform-native effects. Validate overflow, nested
groups, moving children, host resize, and native visual-effect isolation
before choosing a production projection. Older runtime behavior, production
animation interruption and screen-reader actions remain unverified. These
probes do not approve an ABI or a renderer.

### Visible overflow comparison

The [Flutter 3.47.2 oracle](opacity_overflow_oracle_test.dart.txt) painted a
150-point red child through a 100-point unclipped size. The outside sample
was red at opacity 1 and had the same composited color as the inside sample
at opacity 0.5. Dart was 3.13.2 at framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, fixture schema 1,
3 December 2026.

| Platform and compositor | Inside RGB | Overflow RGB |
| --- | --- | --- |
| UIKit 26.4, ordinary unclipped view | 255, 0, 0 | 255, 0, 0 |
| UIKit, mask sized to view bounds | 255, 127, 127 | 255, 255, 255 |
| UIKit, mask expanded to the known overflow | 255, 127, 127 | 255, 127, 127 |
| Android API 24, ordinary unclipped ViewGroup | 255, 0, 0 | 255, 0, 0 |
| Android, hardware layer Paint alpha | 255, 127, 127 | 255, 255, 255 |
| Android, View alpha | 255, 128, 128 | 255, 255, 255 |
| Android, Canvas saveLayerAlpha over child drawing with default or explicit expanded bounds | 255, 127, 127 | 255, 255, 255 |

The [UIKit fixture](opacity_overflow_ios_probe.swift.txt) and [pixel driver](opacity_overflow_ios_test.swift.txt)
passed on iOS 26.4. The [Android probe](opacity_overflow_android_probe.kt.txt)
passed on the API 24 emulator. Their ordinary unclipped controls establish
that the outside pixel is visible before changing compositing. The Android
data for the overlapping red target also remained white outside the group,
including with the explicitly expanded `saveLayerAlpha` rect.
[Core Animation mask](https://developer.apple.com/documentation/quartzcore/calayer/mask),
[Android Canvas](https://developer.android.com/reference/android/graphics/Canvas#saveLayerAlpha(android.graphics.RectF,%20int)).

The fixed mask and native Android layer candidates cannot be admitted for an
ordinary `AnimatedOpacity` subtree with visible overflow. UIKit's expanded
mask works for the known static extent. A shared production proposal still
needs a native way to carry Android overflow, stable ownership of any
extended paint bounds, and evidence that movement, resize, nested groups
and native visual effects preserve accessibility and hits. Existing Natively
layout bounds describe layout and explicit clipping. They supply no verified
complete visual overflow extent for this purpose. No ABI is reserved.

## AnimatedSize

The pinned Flutter 3.47.2 widget takes `key`, `child`, `alignment`,
`curve`, required `duration`, `reverseDuration`, `clipBehavior` and
`onEnd`. The child receives the original parent constraints. Its measured
size is the target and the animated size is what siblings see. Initial,
childless and tight layout adopt their endpoint. A one-frame child size
change begins interpolation from the displayed size. Consecutive child
size changes can enter the pinned unstable state and follow child size
until it stabilizes, avoiding a runaway animation behind a moving child.
The pinned shrink and grow both advance the animation forward through
`duration` even when `reverseDuration` differs.

The [Flutter oracle](animated_size_oracle_test.dart.txt) exercises
intermediate growth and shrink geometry, moving sibling placement,
completion and an unstable child sequence.

The approved [ADR-0067 amendment](../../adr/0067-implicit-layout-animation.md#animatedsize-amendment)
records the layout and frame lifecycle. The child measurement policy remains
in `natively_layout`. The mounting element uses the shared clock and native
clip projection. No change to host ABI is needed.
