# Adaptive GlassContainer surfaces

The coordinating review accepted the adaptive surface amendment to
[ADR-0065](../adr/0065-native-glass-surfaces.md).

## Platform contract

| Backing | `regular` and `clear` | `isInteractive` and `GlassGroup` | System preferences |
| --- | --- | --- | --- |
| iOS/iPadOS 26+ with Liquid Glass capability 2 | Existing UIKit regular and clear effects, tint and corner configuration. | UIKit owns held feedback and native merging. | UIKit adapts the material. |
| iOS/iPadOS 16–18 with the new capability | `UIVisualEffectView` with `.systemMaterial` or `.systemUltraThinMaterial` behind the child. | The requested held effect and merge distance have no visual effect. The group is a virtual wrapper and descendants paint individually. | Materials inherit UIKit's appearance and contrast traits. Reduce Transparency selects an opaque, adaptive `secondarySystemBackground` without tint. |
| Android API 24+ with the new capability | An Android rounded background drawable. `regular` uses the current Material `colorSurfaceContainer` at 90% opacity. `clear` uses the same tone at 65% opacity. Moving content can show through with sharp edges. | The requested held effect and merge distance have no visual effect. The group is a virtual wrapper and descendants paint individually. | The existing native appearance refresh resolves light and dark roles. A positive system color-contrast preference on API 34+ switches both styles to the opaque, untinted Material tone. Older versions keep the baseline tones. Android's separate high-contrast text setting remains with the platform and controls. |
| Host lacking the matching capability | Ordinary padded child. | The group and surface appearance are transparent to composition. | Child behavior follows its own native contract. |

Both new backings default to 16 logical pixels of corner radius. Capsule shape
uses half the shorter painted side, capped by the optional maximum. Fixed
per-corner shapes use circular radii, including square zero-radius corners.
Adjacent radii fit the painted rectangle. Shape affects the backing only.
For ordinary appearance, iOS composites the optional ARGB tint above the blur
and below the child, at the authored alpha. Android composites the tint RGB
over the Material tone using the authored alpha, then applies the style's
surface opacity. Null and fully transparent tint preserve the base appearance.
Clearing the appearance restores platform defaults on the retained native view.

Every backing uses existing Dart `Padding`, including directional resolution.
The surface remains decorative and delegates accessibility and actions to the
original children. Empty areas pass hits through. The new backings have no
merge, refraction, or held surface effect. Only the iOS material backing samples
the same-window backdrop in this amendment.

## Platform evidence and ownership

UIKit documents that `UIBlurEffect` acts on content behind the effect view.
`UIVisualEffectView` requires full alpha on the effect and its ancestors for
reliable compositing. Apply the shape to the decorative effect view itself.
Keep the ordinary foreground in a separate, unmasked native content container
so shaping the material leaves child geometry, paint and hit testing intact.
Opacity and ancestor masking remain subject to UIKit's effect-view compositing
limits. [UIKit backdrop](https://developer.apple.com/documentation/uikit/uiblureffect) · [Effect view masking and alpha](https://developer.apple.com/documentation/uikit/uivisualeffectview) · [Reduce Transparency notification](https://developer.apple.com/documentation/uikit/uiaccessibility/reducetransparencystatusdidchangenotification)

Android's API 31 `setRenderEffect` applies to the view's rendered content.
The window blur APIs operate across window boundaries. Android 37.2 introduces
public `View.setBackdropRenderEffect` and `RenderNode.setBackdropRenderEffect`,
which sample content already drawn behind the target. The current checkout and
installed SDK use 37.0. Keep the drawable on all Android versions in this slice.
Defer Android backdrop blur until the 37.2 SDK and an authorized runtime can
verify a separately shaped decoration, sharp native children and fallback for
non-hardware drawing. [RenderNode effects](https://developer.android.com/reference/android/graphics/RenderNode#setBackdropRenderEffect(android.graphics.RenderEffect)) · [View backdrop API](https://developer.android.com/reference/android/view/View#setBackdropRenderEffect(android.graphics.RenderEffect)) · [Window blur](https://developer.android.com/reference/android/view/Window#setBackgroundBlurRadius(int)) · [Android drawable geometry](https://developer.android.com/reference/android/graphics/drawable/GradientDrawable) · [System color contrast](https://developer.android.com/reference/android/app/UiModeManager#getContrast())

Dart owns composition, layout, child state, callbacks and argument validation.
`natively_widgets` reuses its `NativeControl` proxy, `Padding` and the existing
appearance record. `natively_ffi` negotiates one additive optional fallback
capability on each platform through its existing measurement context. The
current iOS capability and wire keep their existing meaning. The fallback
capability authorizes `GlassContainer` only. The native hosts validate appearance
in preflight, apply paint to retained views, and preserve ordinary child
attachment and branch visibility. The OS owns compositing, native control actions
and accessibility. There is no new layout engine, transport path, mutation
opcode, or input coordination. This is Class B native composition.

Existing abstractions inspected include the `GlassContainer` native node and
appearance record, `NativeControl`, `Padding`, `DecoratedBox`, `ClipRRect`, iOS
`NativelyGlassView`, and Android's Material theme and environment refresh. A
regular decoration cannot sample UIKit's backdrop. Stock clipping would also
clip child content. The extra UIKit layer therefore belongs inside the existing
surface's native presentation. Android uses the existing native frame and
appearance lifecycle to paint the backdrop tone.

`GlassContainer`, `GlassGroup`, `GlassStyle` and `GlassShape` are Natively
extensions. [Pinned Flutter API inventory](../API_FIDELITY.md#native-glass-surfaces--adr-0065).

## Verification

The 2,388 Dart tests across the layout, widgets, FFI and application packages
passed with Dart 3.13.2. The regression tests include capability negotiation,
unknown hosts, frame and child identity, appearance clearing, and group spacing.
Scoped Dart analysis passed. Dartdoc reported zero warnings or errors, and the
site verified 59,672 local links and search targets.

The native Android regression passed at API 24 and 34. It checks the retained
view and button, density conversion, tint, regular and clear opacity, capsule and
asymmetric geometry, contrast, clearing, and rejecting an invalid batch before
mutating the view.
The iOS native tests on the iPhone 17 Pro Simulator with iOS 26.4 exercised the
existing Liquid Glass contract and the material view directly. They checked
an asymmetric mask, an unmasked foreground, empty-area hit testing, and the
opaque appearance selected for Reduce Transparency. The test for automatic
pre-26 host selection skipped on iOS 26.4.

The [public example](../../docs-site/examples/glass_surfaces.dart) ran on the
existing Android API 24 emulator and in a disposable iOS app that forced the
material backing on iOS 26.4. Each used an adjustable yellow and blue boundary,
an independently shown badge, and native foreground buttons. Real taps moved
the boundary, toggled the group distance, and incremented `Count: 0` to `Count: 1`.
The Android `Count up` bounds stayed at (299, 905)–(477, 1001) physical pixels.
The iOS button stayed at (109.5, 427.5), 60 by 29 logical points. UIKit and
Android exposed the labels and controls through their UI hierarchies.

An Android badge sample at row 825 changed abruptly at the visible part of the
boundary. Shifting it changed 211 of 1,364 sampled pixels by 9.065 mean absolute
RGB channel values out of 255. Under the UIKit badge, the boundary became a
continuous transition across the sampled 210-pixel interior. Shifting it changed
all 1,680 sampled pixels by 29.310 mean absolute channel values. The foreground
labels stayed sharp. The sampled badge and inter-button gap matched exactly
before and after each group toggle at a fixed backdrop position.

An additional iOS 26.4 run toggled Reduce Transparency through system Settings
while the forced-material app stayed mounted. The 1,680-pixel badge crop changed
by 68.555 mean absolute RGB channel values. The center sample row became the
uniform secondary system background, RGB (242, 242, 247), while a separate
background crop matched exactly. A real foreground tap advanced the counter.
The original setting was restored.

On the existing Pixel 9 Pro emulator at API 36, the same badge sample measured
RGB (222, 229, 182) in light mode, (243, 237, 247) in increased color contrast,
and (122, 130, 82) in dark mode. The contrast crop was uniform, and the sample
between buttons stayed identical. The app process and `Count: 1` remained live
while changing appearance. The emulator's original settings were restored.

FreshLine's standalone Android APK and iOS simulator app built from a scratch
copy with the scoped SDK overlay. The installed vendor sources match those
builds. The overlay was appended after all nine existing entries. All 24
authored Dart and asset files matched their before-update hashes.

## Runtime gates

The installed iOS simulators start at iOS 26.4. The forced material build
verifies composition on current UIKit; iOS and iPadOS 16–18 runtime acceptance
and spoken accessibility remain open. The fallback contract excludes native
merging, refraction and held surface feedback.

Android 37.2 backdrop blur is deferred until a shaped, same-window effect can
be validated against its SDK and runtime.
The connected 37.2 emulator and iPhone 18 Pro Max were in active FreshLine
debugger sessions. Verification used separate, previously approved devices.
The disposable apps, raw screenshots, XCTest results, and scratch build products
were removed after recording the measurements.
