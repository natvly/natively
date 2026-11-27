# Box decoration geometry on iOS

[Issue #27](https://github.com/binemmanuel/natively/issues/27) reports that
`SizedBox.square(dimension: 60)` around a `DecoratedBox` with
`BoxShape.circle` and translucent `Color(0x3341F523)` does not paint a circle.

Dart's `SizedBox` and transparent `ProxyLayoutNode` produce a 60 × 60 frame.
The binary mutations preserve that frame, the child frame, the ARGB value and
the circle tag. The iOS host computed the centered circle path, but ordinary
solid colors bypassed it through `UIView.backgroundColor` or the rectangular
foreground layer. The pre-fix UIKit test read alpha 51 outside both circular
and oversized-radius shapes, where the Flutter oracle read 0.

The iOS host owns the fix. Its existing `NodeDecorationState.colorLayer` now
uses a Core Animation shape layer for nonrectangular fills and fills that
require a blend filter. The retained background and foreground planes
preserve paint order. The existing path builder limits a uniform radius to
half the shorter side and scales asymmetric radii together when adjacent
radii exceed a side. Frame mutations refresh the path. Only an explicit clip
sets a mask on the view containing the child. Android's existing
`NativelyBoxDecorationDrawable` follows its decoration path for the fill.

Existing abstractions inspected: `SizedBox`, `ProxyLayoutNode`,
`DecoratedBox` property encoding, `NodeDecorationState` and its existing
color layer, `buildAsymmetricPath`, and `NativelyBoxDecorationDrawable`.
The fix extends the existing paint path and introduces no framework
abstraction, wire change, or architecture change.

## Flutter API and geometry

Verified against Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
`DecoratedBox` already admits `key`, `decoration`, `position`, and `child`
for its documented decoration types. `BoxDecoration` already admits
`color`, `image`, `border`, `borderRadius`, `boxShadow`, `gradient`,
`backgroundBlendMode`, and `shape` within the current capability limits.
`padding` remains derived from the border. The effect of `color`, `shape`,
`borderRadius`, and `position` was checked for the combinations in the
oracle. Both `BoxShape` values retain their experimental status.

Existing deviations include concrete `Border` and `BorderRadius` inputs
instead of arbitrary `BoxBorder` and `BorderRadiusGeometry`. Flutter checks
the invalid circle-plus-radius combination during decoration validation.
Natively asserts it in the constructor. Custom decoration painters, their
paint/geometry hooks, and Flutter-only interpolation and diagnostics are
outside this native decoration slice. Save-layer clipping and exact
hard-edge versus antialiased clip fidelity remain deferred.

## Verification

- Flutter oracle passed. It samples rendered alpha for square and
  rectangular circles, radius 100, asymmetric normalization, foreground
  paint, and separate child clipping. It checks the child frame and identity
  across a resize.
- 133 Dart tests passed, including the widget-to-binary regression, decoration,
  clip and container tests, and existing layout conformance.
- The new UIKit pixel test failed at six expected transparent pixels before
  the fix and passed after it on the existing iOS 26.4 iPhone 17 Pro Max
  simulator. Seven related native tests passed, including retained identity,
  border ordering, foreground changes, and scroll editor anchoring.
- Android API 36 passed the host-to-Canvas regression on the existing Pixel 9 Pro
  emulator. The scratch test build excluded an unrelated
  `MountedNavigationRuntimeTest.kt` compilation failure at the tested baseline
  (`interactionCancelled` unresolved). The tested production Android host was
  the branch baseline.

These results cover simulator and emulator rendering at the sampled points.
Physical devices and additional OS versions were outside this verification.

To rerun the Flutter oracle, copy
[`decoration_geometry_test.dart.template`](../../tool/flutter_container_oracle/decoration_geometry_test.dart.template)
to `test/decoration_geometry_test.dart` in a disposable Flutter package with
Flutter and `flutter_test` SDK dependencies. Check `flutter --version --machine`
against the revisions above and run `flutter test test/decoration_geometry_test.dart`.
