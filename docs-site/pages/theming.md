## Supply light and dark themes

Set `theme`, `darkTheme` and `themeMode` on `NativeApp`. `ThemeMode.system` follows platform brightness by default. Dark mode uses `darkTheme`, then falls back to `theme`. With no selected theme, Natively creates a `ThemeData` with the selected brightness.

Use a semantic `ColorScheme` when you want related roles for your own surfaces and text. Read individual theme aspects from a context below `NativeApp` or a scoped `Theme`. In this example, the page takes its colors explicitly from the nearest scheme.

{{example:appearance.dart}}

## Use Android system colors

`ThemeData.useSystemColors` defaults to `false`. Set it to `true` on each
`NativeApp.theme` and `NativeApp.darkTheme` that should use Android's palette.
`ThemeMode` still selects the light or dark app theme. On supported Android
devices with a current Natively host, `Theme.of(context).colorScheme` and mapped
native controls use the same system palette for that theme's brightness.

**On iOS the flag has no effect.** iOS, Android devices without dynamic colors,
and older Natively hosts use the supplied `ColorScheme` or the ordinary defaults.
Android dynamic color requires Android 12 or newer and device support.
Explicit theme tokens such as `accentColor` and `backgroundColor`, and explicit
component overrides, retain precedence over palette defaults. A color defined
inside the supplied fallback scheme is used when the system palette is unavailable.

Generated Android apps declare the `assetsPaths` configuration change. For an
existing app, compile with SDK 36 or later, add `assetsPaths` to the main Activity's
`android:configChanges`, keep forwarding configuration changes to the native host,
and rebuild. On Android 16 and later this lets the Activity receive live palette
changes. On earlier Android versions the OS can recreate the Activity, and the
next app session reads the current palette.

Run this example in a generated app. On supported Android, keep the app open
and change the palette in Wallpaper & style. On iOS, the seed supplies the
fallback in both light and dark appearance.

{{example:system_colors.dart}}

## Style a component

Customize a single control through its own options. Use `TextButtonTheme`, `IconButtonTheme` or `NavigationBarTheme` to share a style across several controls. Check the control's reference for which values it uses on each platform. When a value is unspecified, the control can use its UIKit or Material default.

Use `ThemeData.appBarTheme` with `AppBarThemeData` for application-wide AppBar
defaults. Wrap a subtree in `AppBarTheme` to give that part of the app its own
defaults. Set `AndroidAppBarThemeData` for Android toolbar settings such as
logical start and end padding. Explicit options on a bar override inherited
defaults for the same fields.

## Check native behavior

Try the same palette on the [native buttons and menu](/actions/) and the [adaptive profile](/adaptive-layout/). Check text, focus and disabled-state contrast on both platforms.

Test light and dark appearance on the OS versions you target. Typography, tint, shape and large-text behavior can vary by platform and control. See [color roles](/contracts/semantic-theme/) and [navigation bars on iOS and Android](/contracts/navigation-bar/).

## Decorate and transform a card

Use `DecoratedBox` or `Container.decoration` to paint a surface and use `Padding` to control the space around content. A `BorderRadius` rounds the painted shape. Use `ClipRRect` to clip the child too, as in [the image example](/text-and-images/#load-a-bundled-image). Choose `ClipRect` for a rectangular crop or `ClipOval` for an oval. Use `Clip.none` when overflowing content should remain visible and a supported clipping mode when it should be cut off.

The trail card combines a `LinearGradient`, a solid `Border`, normal `BoxShadow`, and a small `Transform.rotate`. Run it and compare the painted angle with the unrotated layout slot. A transform applies after layout. Use finite rotation, translation and scale values; changing the transform does not request a different slot from the parent.

{{example:styled_card.dart}}

## Add native Liquid Glass

Wrap the content of one surface in `GlassContainer`. Wrap nearby surfaces in
`GlassGroup` to let UIKit merge their appearance. `GlassGroup.spacing` is the
merge distance in logical pixels. Use `Row.spacing`, `SizedBox`, or `Padding`
to control actual spacing and sizing. Leave the merge distance unset for the
native default.

Use `shape: GlassShape.capsule()` for a badge that rounds to its actual size,
or `GlassShape.rounded(...)` with a `BorderRadius` for fixed corners. Shape
affects the surface paint. Use `padding` to inset the child. `tintColor` colors
the surface and the foreground retains its own colors. The child owns its
action and accessibility. An empty area of the surface passes touches through.

| Compatible host | `GlassStyle.regular` | `GlassStyle.clear` |
| --- | --- | --- |
| iOS and iPadOS 26+ | UIKit regular Liquid Glass | UIKit clear Liquid Glass |
| iOS and iPadOS 16–18 | UIKit standard backdrop material | UIKit ultra-thin backdrop material |
| Android API 24+ | Translucent Material tone, 90% opacity | Translucent Material tone, 65% opacity |
| Earlier host binary | Ordinary child with padding | Ordinary child with padding |

Only Liquid Glass supports visual press feedback through `isInteractive`
and surface merging through `GlassGroup`. The other backings paint each
surface independently. On earlier iOS versions, Reduce Transparency uses an
opaque system background. Android follows the system light or dark appearance.
Increased system color contrast on API 34+ selects an opaque Material tone.
These accessibility modes use the system tone in place of the tint.

Tap **Shift backdrop** to move the sharp color boundary behind the native
surfaces. The boundary softens under the UIKit backdrop material and retains
its edge through the translucent Android tone. Tap **Count up** to use the
native foreground button. On Liquid Glass, **Toggle merge** changes how the
two surfaces join while their controls stay in place.

{{example:glass_surfaces.dart}}

## Choose a decoration option

| Option | App behavior and limits |
| --- | --- |
| `BoxDecoration.shape`, `BorderSide`, `BorderStyle` | Use solid sides for a border. Choose rectangle or circle and size its widget. A radius applies to a rectangular shape. Verify the rendered shape on your target host. |
| `DecoratedBox.position` with `DecorationPosition` | Paint a supported `Decoration` before or after the child. Use a background for card color and a foreground only when it can cover the child. Decoration and clipping are separate. |
| `Gradient`, `RadialGradient`, `SweepGradient`, `TileMode` | Use clamped gradients in a `BoxDecoration`. Choose radial for a center-outward fill or a full-turn sweep for an angular fill. Repeating/mirrored gradient tiles are outside the admitted clamp scope. |
| `GradientRotation`, `GradientTransform` | `GradientRotation` is the admitted transform. Use it for a finite 2D gradient rotation. |
| `DecorationImage` with `AssetImage`, `NetworkImage`, `FileImage`, or `MemoryImage` | Paint a background with the supported providers, fit and alignment. This contract is separate from the standalone `Image` widget. Check the effect of clipping and interaction on foreground content. |
| `BlendMode`, `BlurStyle`, `ImageRepeat` | Leave `BoxDecoration.backgroundBlendMode` unset. Use `BlurStyle.normal` for shadows. Use `ImageRepeat.repeat`, `.repeatX`, or `.repeatY` in a decoration image to fill uncovered areas, or `.noRepeat` to leave them clear. |
| `Transform` and `Matrix4` | Use finite 2D rotation, translation or scale. Keep hit targets and spacing in ordinary constraints. Perspective and arbitrary path clipping are outside this layout recipe. |

Use `ClipRect`, `ClipRRect` or `ClipOval` for supported clip shapes. Arbitrary `ClipPath` is outside the application import.

For `DecorationImage.centerSlice`, use a managed `AssetImage`, null or `BoxFit.fill`, and `ImageRepeat.noRepeat`. The slice must be a positive rectangle strictly inside the image. Keep the destination large enough for the fixed edges. This is a decoration-painting option and requires a matching native host. Use a plain decoration image when you need a regular crop or tile instead.

## Apply a WidgetStateProperty to a button

In the trail-card example, `WidgetStateProperty.fromMap` chooses an explicit disabled foreground color and `WidgetState.any` supplies the ordinary foreground. Tap **Save trail** and check the label and disabled state. A `WidgetStatePropertyAll` is appropriate when all supported states should receive one value. A matched state can still resolve to null to keep the native default.

`ButtonStyle` holds these values. Scope it with `TextButtonTheme` and `TextButtonThemeData`, or use `IconButtonTheme` and `IconButtonThemeData` for icon controls. A scoped style affects matching descendants. Local control options take precedence over the shared scope where supported. Read [the button options](/actions/#configure-button-size-and-appearance) before relying on a platform override.

`FilledButtonTheme` applies to filled and tonal buttons, including their icon forms. `OutlinedButtonTheme` and `ElevatedButtonTheme` apply to their respective families. The nearest matching scope wins. With no matching scope, the button reads `ThemeData.filledButtonTheme`, `outlinedButtonTheme`, or `elevatedButtonTheme`. A local `style` value overrides the applicable component value for each field and state. When both resolve to null, the control uses its native default. [Native button variants](/actions/#choose-a-native-button-variant)

`WidgetStatesConstraint`, `WidgetStateMap` and `WidgetPropertyResolver` describe how a value is resolved from a set of states. `WidgetStateMapper` is an implementation for a state mapping. A `WidgetStatesController` is an observable state input for a control that accepts one; it does not trigger native activation or replace the control's ownership of focus and press feedback.

## Stretch an asset and paint file or memory images

Use the same [64 × 64 sample PNG and asset declaration](/text-and-images/#load-a-bundled-image) for the first sample. `DecorationImage.centerSlice` stretches the central rectangle while preserving the slices outside it. With a 64 × 64 source at scale 1 and `Rect.fromLTRB(16, 16, 48, 48)`, each fixed cap is 16 logical units. The 174 × 60 box has room for all four caps. Try changing the width to 120 and compare the corners on both hosts. A rectangle outside the image, a destination smaller than its fixed caps, or a tiling repeat is invalid. Android rounds the source divisions to physical pixels.

The second swatch passes generated PNG bytes to `MemoryImage`. Tap **Write and display local file** to store those same bytes under the app's temporary directory and load them via `FileImage`. For app data, obtain files from the sandbox or platform picker and handle read errors before building the decoration. The file and memory cases use normal fill. The experimental nine-slice option applies to managed `AssetImage` with null or fill fit and no repeat on matching iOS and Android hosts.

{{example:decoration_sources.dart}}

## Use explicit native color sources

Choose an OS color, native theme attribute or exact system palette shade with
`Color.androidSystem`, `Color.androidTheme` and `Color.androidPalette`. Each
requires an iOS fallback. See [native and numeric colors](/colors/) for the
complete catalogs, adaptive transformations and explicit snapshots.
