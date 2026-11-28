# AnimatedContainer background decoration

`AnimatedContainer.decoration` accepts `Decoration?`, the same type as
`Container.decoration`. The `color` shorthand constructs a
`BoxDecoration`. Providing both arguments asserts with the same
validation as `Container`. The constructor adds the `decoration` field
to the existing experimental surface. Foreground decoration, transform,
transform alignment and clipping remain deferred.

## Ownership

Existing abstractions inspected include Container composition, DecoratedBox
projection, BoxDecoration, Border, BoxShadow, Gradient, DecorationImage,
BorderRadius.lerp and the shared implicit layout clock. `Container`
continues to compute border padding and `DecoratedBox` publishes the
ordinary native paint properties. Dart samples the decoration alongside
dimensions. Natively reconciles both through one transaction, and the
native hosts draw the resulting values. The clock, native ABI and view
types keep their existing contracts.

The property samplers add the missing interpolation for immutable values.
A native paint-only animation could leave a growing indicator's dimensions
or border padding at a different phase. The shared sample keeps paint and
layout together and can retarget from an intermediate state.

## Flutter API verified

The reference is Flutter 3.47.2/Dart 3.13.2,
framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
The earlier [complete AnimatedContainer constructor audit](implicit_layout_animation_2026-11-28.md#pinned-flutter-api)
classifies the other arguments. The table below covers every pinned
BoxDecoration constructor field.

| Field | Animation contract |
| --- | --- |
| color | Interpolates 32-bit ARGB. A missing color inside an existing decoration fades from or to the other color at zero alpha. |
| borderRadius | Interpolates physical corner radii using BorderRadius.lerp. Equal radii stay fixed. Negative intermediate radii are clamped to native-valid geometry. |
| border | Interpolates four existing BorderSide values, including color and width. A missing border scales width. Where a side changes between none and solid, the invisible end contributes zero alpha. Uses the existing inside stroke and border insets. Flutter directional borders, stroke alignment and hairline rendering remain outside this native contract. |
| boxShadow | Pairs entries by index and interpolates color, offset, blur and spread. Unpaired entries scale geometry at the existing color. Only the existing normal native blur is admitted. Negative transient blur is clamped. |
| gradient | Matching native linear, radial and sweep gradients sample the union of color stops and interpolate the admitted geometry. Rotation and tile configuration follow midpoint selection. A missing gradient fades its stops. Different native gradient types fade through transparent at the midpoint. Existing native limits include clamp, physical alignment, radial gradients without focal parameters, and full-turn sweeps. |
| image | Equal paints remain stable. Adding or removing the image of an existing BoxDecoration fades opacity. A matching provider, fit, alignment, repeat and slice interpolates opacity in the existing image slot. Different provider or geometry switches at the midpoint. Flutter blends two image paints with an offscreen additive path. The native box exposes a single image slot. |
| shape | Switches at the midpoint. Circle frames omit rectangle radii to keep native geometry valid. |
| backgroundBlendMode | The existing static decoration validation applies. Non-null modes remain unadmitted. |

Adding or removing the entire `decoration` value applies immediately,
following the pinned implicit widget's nullable tween behavior. A
non-BoxDecoration uses the existing Container mapping and switches at the
midpoint if changed. Custom decoration painting and interpolation are
outside this admission.

## Verification

- 2,077 Dart package tests passed. The focused tests distinguish paint and
  geometry while checking that a 4-point radius produces no radius mutation,
  the same native node is kept, and a restarted run begins at the current
  width and color. The field test checks borders, shadows, gradient stops,
  image opacity and the midpoint image and shape switches.
- All seven pinned Flutter oracle cases passed, including the exact 500 ms
  indicator timing and BoxDecoration color, radius, border, shadow and gradient
  samples. [Oracle](../../tool/flutter_implicit_animation_oracle/README.md)
- iOS 27.0 on iPhone 18 Pro Max ran the authored FreshLine `Continue` flow.
  The native recording showed indicator center-line widths of approximately
  72/24/24 px initially, 48/49/24 through the transition and 24/72/24 at rest.
  At the intermediate frame the first two fills were both near halfway
  between the two palette colors. The upper outline remained inset from
  the center line as the pills changed width.
- Android 16 (API 36) on Pixel 9 Pro ran the same authored indicator widget
  in an isolated native route. Retargeting occurred after 240 ms. The
  letterboxed native recording, rescaled to display pixels, showed
  approximately 48/47/24 at the turn, 38/40/36 on the way to the third
  selection and 25/23/70 near its finish. The first two fills retained
  intermediate colors when the third began changing. Upper widths remained
  shorter than center-line widths. Compression and rescaling affect the
  sampled boundaries by a few pixels.
- The full FreshLine Android app passed the authored `Continue` flow with
  the original 4-point-radius source. Slow-motion samples near halfway
  measured approximately 47/49/24 px, with both changing fills close to
  the midpoint. A lossless screenshot at rest measured 24/72/24 px across
  the middle and 16/66/16 px nearer the top, confirming the rounded shape.
  A separate circle configuration painted circles within the same layout
  slots, as required by `BoxShape.circle`.
- One Android startup stopped at the splash route with configured
  `FilledButton` fitting error `-105` in ActionPill. A disposable static
  control and subsequent fresh launches of the animated app both passed
  onboarding. The startup failure was not reproduced during the final
  visual acceptance.

FreshLine's vendored SDK received the four verified widget source hunks
and a provenance entry. Analysis of the original indicator through
FreshLine's package configuration passed. The delivery touched the SDK
only, and authored-file hashes matched before and after that operation.

For the authored iOS flow, install a FreshLine simulator build on the
existing approved device and run
`ControlTests/FreshLineAnimatedDecorationAcceptanceTests` from
`tool/ios_navigation_control` with parallel testing disabled. For the Android
isolate, mount the authored indicator in a NativeApp Scaffold and change
`Intro.source` to `Intro.move` and then to `Intro.pay` at 240 ms while recording.
Keep the original 500 ms duration in the indicator.
