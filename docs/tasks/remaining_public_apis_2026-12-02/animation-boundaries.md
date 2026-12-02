# Native and layout boundaries for animation follow-ups

The animation work extends the owner boundaries in ADR-0067. The following
are investigation results and proposals. These APIs remain outside the
public package surface.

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

The proposal reuses the existing genuine display clock and shared
acknowledged layout commits. A new single-child layout policy detects
size changes after measuring the retained child and exposes the current
interpolated size to the parent. A frame invalidates layout through the
current owner. No platform-size animator can place siblings coherently
without changing the already approved ownership boundary. UIKit and
Android still paint and clip; an opt-in rectangle uses the same
layout-overflow and native clip division verified for Wrap. Completion is
delivered only after the final mounted geometry or an allowed fallback
endpoint is committed. Broader declarative animation or threading changes
require a separate approval.
