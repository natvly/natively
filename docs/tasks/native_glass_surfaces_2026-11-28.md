# Native Glass surfaces

`GlassContainer` and `GlassGroup` are experimental Natively composition widgets.
The declarations and native availability live in [ADR-0065](../adr/0065-native-glass-surfaces.md).
The [developer example](../../docs-site/examples/glass_surfaces.dart) shows a
standalone surface, grouped controls and a live change in merge distance.

## Ownership

- `natively_widgets` reuses `NativeControl` and its proxy layout for capable
  hosts. The transparent fallback uses the existing zero-padding layout widget.
- `natively_ffi` reads the optional capability during the existing context
  query. The native node names and spacing reuse ordinary mutations.
- The iOS host attaches the existing native children to `UIVisualEffectView`
  through its public content view. The two native semantic roles exist because
  UIKit uses different effects for painting a surface and grouping surfaces.
  UIKit draws and merges the material. The live children handle interaction and
  accessibility.

The existing `DecoratedBox` and `ClipRect` projections were inspected. Their
ordinary backing views can decorate and clip. Native Liquid Glass requires an
effect view and each of its two native compositing modes. The implementation
reuses the existing frame, child-attachment and visibility paths, with no input
or animation coordination.

## Verification

The independent UIKit probe on iPhone 18 Pro Max Simulator, iOS 27.0, used
stock `UIVisualEffectView`. Two surfaces with an 18-point physical gap stayed
separate at zero merge distance and merged at 56 points. This occurred both
with direct effect children and with an intermediate ordinary `UIView`.

The generated Natively app ran the public example on the same simulator.
XCUITest found and tapped both native buttons. Count advanced from 0 to 1.
The two button bounds stayed fixed at `(128.5, 496, 60, 29)` and
`(222.5, 496, 89, 29)` logical points through merge, separation and remerge.
In a 1,056-pixel crop between them, the mean absolute channel difference
between merged and separated was 28.051 on a 0–255 scale. The remerged crop
matched the initial crop exactly. The standalone count surface remained
visually independent.

The exact Dart example also passed the same tap and frame assertions with the
pre-change UIKit host from `6fe93241`. The linked host had no glass capability
export. The bridge crop stayed byte-identical over both toggles, and the child
controls continued to render and respond.

The iOS native regression covers the actual effect-view types, content-view
attachment and moves, child hit testing, empty-space pass-through, clearing
to stock native spacing, and invalid spacing leaving retained paint settings
untouched. The Dart tests cover geometry, stable native IDs and unchanged
callbacks, invalid spacing, transparent fallback, and additive capability
negotiation. All 2,034 widget, FFI and application Dart tests passed with the
pinned Dart 3.13.2 SDK.

The site generated 322 pages and 7,328 search entries. Dartdoc reported zero
warnings and errors, and the site checked 59,455 local links and search targets.

Android, older iOS and unrecognized host versions are covered at the Dart
projection boundary. No Android, older iOS runtime, iPad, physical device or
spoken VoiceOver check was performed. No Flutter API parity is claimed.

## Styled glass and the FreshLine SDK

The styling amendment keeps one optional glass capability. The complete
contract advertises value 2. An unmatched host uses the transparent fallback
without attempting glass mutations. Existing `Padding` owns the child's
layout on every platform. UIKit owns regular and clear material, tint,
capsule and fixed per-corner geometry, and held feedback. The shape adds no
child clip, action, or accessibility element. The group still controls the
native merge distance.

An independent stock UIKit probe used real presses on equivalent passive
and interactive glass surfaces containing native buttons. Both release
actions fired. A held sample had zero mean RGB channel difference on the
passive effect and 10.226 of 255 on the interactive effect. The styled
Natively app showed a peak 28.358 of 255 difference in a held sample from
its glass padding, outside the child button.

The exact FreshLine app built and rendered with the updated vendor sources.
A disposable build used the real onboarding art, labels and farm photo to
render `Adeyemi Farms` and `Grade A` as native capsules. XCTest found them as
ordinary text and did not find a button named `Adeyemi Farms`. A separate
styled count surface reset to the regular untinted default and then returned
to clear tinted capsule. The count label, badge and action boxes kept their
frames when the effect changed. The existing native count action advanced
once on each request. The reset changed the sampled corner by 23.515 mean
RGB channel values of 255. Reapplying the authored style came within 0.011
of the first sample.

The active FreshLine vendor update touched only glass-related Dart and native
files and preserved its earlier overlays. The package import worked against
FreshLine's own package configuration, and all 14 authored application source
files matched their pre-update SHA-256 hashes.

The simulator's Reduce Transparency setting changed both stock UIKit and
the styled FreshLine badge appearance. The FreshLine badge edge sample
changed by 7.395 mean RGB channel values of 255 over 1,260 pixels. Its text
remained accessible and the native count action worked with the setting
enabled. The simulator's original setting was restored.

All 2,037 Dart tests and scoped analysis passed. Dartdoc completed with zero
warnings and errors, and the site verified 59,672 local links and search targets.
The styled verification uses an iPhone 18 Pro Max simulator with iOS 27.0.
Android, prior iOS, and unmatched hosts have fallback projection coverage.
iPad, physical and spoken VoiceOver acceptance remain outside this run.
