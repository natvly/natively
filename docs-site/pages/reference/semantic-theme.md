## Choose roles by purpose

Use a surface role for a container background and the matching text role for content on it. For example, pair `ColorScheme.surface` with `ColorScheme.onSurface` when styling a page background and body text. Keep a similar pairing when you customize the dark palette.

## Apply a light and a dark palette

Create a light and a dark `ColorScheme` and pass them through `NativeApp` using `theme` and `darkTheme`. Make the brightness of each `ThemeData` match its scheme. Read the nearest scheme with `Theme.colorSchemeOf(context)`. The [theme example](/theming/#supply-light-and-dark-themes) shows the full app setup.

A native control can use its platform appearance where it has no matching app setting. Check the control on both platforms when adjusting colors for text, badges, or selection.

`ColorScheme.fromSeed` accepts a `DynamicSchemeVariant` to choose how the seed becomes a full tonal palette. Start with the default variant. Try a different value while keeping the same seed and brightness, then compare foreground and surface pairs. Use `onSurface` for text on a `surface`, and change matched role pairs together when you adjust contrast.
