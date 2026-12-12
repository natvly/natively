# Complete Color and native system colors

Implementation and verification are complete for the admitted color surface.
FreshLine received that verified SDK on 11 December 2026. The subsequent\n[Android native color extension](../android_native_colors_2026-12-11/README.md)\nadds OS resources, palette shades and native theme attributes.
The owner approved the [plan](https://chatgpt.com/space/page_ac8eea7603bc81919fd13e6e6ac7a6d8)
and [ADR-0078](../../adr/0078-color-values-and-native-resolution.md).

## Delivered contract

- Floating-point components, sRGB, extended sRGB and Display P3; complete audited
  Color constructors, methods and properties.
- Full Material palette and swatches. Standard Material red/green/blue replace
  the old pure-RGB constants, with migration documented.
- All 54 admitted native UIKit named colors and required authored Android
  fallback, using `Color.iosSystem(IOSSystemColor.label, fallback: ...)`.
- Immutable adaptive replacements, interpolation and blends; numeric access
  requires `await resolveColor(context, color)`.
- Lossless shared native records, local UIKit paint refresh, and automatic
  conversion at native color-space/setter limits. No second rendering path.
- Existing native view/state/selection/action owners remain authoritative.

The [API audit](API.md) classifies every pinned member. The
[consumer matrix](CONSUMERS.md) records the affected owners. The
[package guide](../../../packages/natively/doc/colors.md) gives full usage and
compatibility details.

## Existing abstractions inspected

Color/Colors, NativeValue/NativeTextRun, the shared mutation encoder/decoder,
NativeControlRoot/bootstrap services, existing native theme and component
records, UIKit text/color resolution, and the existing decoration/control paint
owners were inspected and extended.

Reason a new abstraction is necessary: the bounded ColorSnapshotService uses
existing service injection for an explicit read; it does not fit intrinsic
measurement or clipboard semantics. Platform color descriptors represent the
approved value/operation union inside the existing hosts. No new public widget,
native view type, event scheduler, global appearance registry or state machine
was added. The existing private native container class supplies local paint
callbacks while preserving ordinary UIView admission and hit testing.

## Ownership analysis

- Dart owns immutable components, space, native role/fallback declarations and
  numeric/deferred arithmetic.
- Natively owns canonical validation, negotiated transport, selecting a committed
  native environment and native setter conversion.
- UIKit owns genuine UIColor resolution, local traits, controls and compositing.
  CGColor consumers refresh only through their owning native views.
- Android owns ColorSpace/Paint/Shader and native state/color setters; iOS roles
  use the developer's fallback without a guessed Material substitution.

Platform requirement being satisfied: native semantic colors change with local
traits, and native setters have different precision/gamut capabilities.

Why existing ownership is insufficient: the previous uint32 projection discarded
precision and native semantic identity before the platform received the value.

## Independent verification

Flutter API verified: Color, ColorSpace, ColorSwatch, MaterialColor,
MaterialAccentColor and every Colors primary/shade/collection.

Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Arithmetic fixtures execute extracted
pure Dart Color code from that exact source, independently of Natively. This is
not a claim that a full Flutter engine oracle ran. Palette fixtures contain all
52 named primaries and every shade, plus collection checks. Source hashes are
retained in the compact evidence packet.

Intentional deviations: adaptive declarations/snapshots, getter-backed modern
channels, native UIKit roles and authored Android fallback, extended luminance
and interpolation, mixed-space source-over, higher-precision standard conversion
matrices, consistent structural swatch hashing, finite argument validation and
native color-space conversion. Legacy spellings retain documented modern-use
guidance without adding compiler deprecation warnings to existing applications.

- Full Dart package suite passes on Dart 3.13.2.
- iPhone 18 Pro Max / iOS 27: selected native color/navigation/recycling suite
  passed 57 tests with one existing foreground-scene skip. Final focused color
  checks also cover schema-2 embedded themes and P3 data.
- Actual public iOS fixture passes light → dark → light, explicit snapshots,
  palette replacement, retained editor text/keyboard, rich text, decoration and
  independent grouped row/trailing actions.
- Existing visible Pixel 9 Pro / API 36 public fixture passes authored fallback,
  light → dark → light, live palette replacement, retained editor/action state,
  rich text and native decoration. Host GPU rendering remained enabled.
- Android native ColorSpace/conversion/wire/theme checks pass on Robolectric
  API 24 and 34. Older actual iOS/Android hardware, spoken screen-reader output,
  HDR and physical wide-gamut display output were not exercised.

A native alpha-only inherited-tint transform uses UIKit's own
withAlphaComponent. A custom provider assigned back to the tint it resolves
from recursed in the probe; other self-referential tint assignments receive a
clear diagnostic and an explicit snapshot alternative. No frozen/hardcoded tint
was substituted.

The API 37 public attempt is excluded: its visible emulator reported a hung
QEMU CPU0 thread and ADB protocol fault. That is not proof of an app or GPU
cause. No device was created, cloned, wiped or launched headless.

Compact logs, runnable public fixture, source-oracle inputs and captures are at
`/Users/binemmanuel/.codex/tmp/natively-color-audit-2026-12-11/evidence`.
Task-owned raw result/build products are removed after compact export.
