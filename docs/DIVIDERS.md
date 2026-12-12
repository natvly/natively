# Dividers

Use `Divider` between rows and `VerticalDivider` between columns. The
reserved `height` or `width` is independent of the centered line's
`thickness`. Defaults reserve 16 logical pixels and paint a one-logical-pixel
line in the nearest color scheme's `outlineVariant`.

This replaces a full-width, one-logical-pixel FreshLine `Rule` while
preserving its paint and space even inside a customized divider theme.

```dart
const Divider(
  height: 1,
  thickness: 1,
  indent: 0,
  endIndent: 0,
  radius: BorderRadius.zero,
  color: FreshPalette.darkLine,
)
```

Use `color: FreshPalette.of(context).line` for a color selected from the
current palette. `thickness: 0` requests a hairline in device pixels.
Horizontal indents follow text direction. Vertical indents apply to the
top and bottom. A bounded parent such as a `SizedBox` with a height gives
a vertical divider room to paint.

Set common values in `ThemeData.dividerTheme`.

```dart
final theme = Theme.of(context).copyWith(
  dividerTheme: DividerThemeData(
    space: 12,
    thickness: 1,
    color: FreshPalette.of(context).line,
  ),
);
```

Use `theme` as the application theme or pass it to an enclosing `Theme`.
A nearer `DividerTheme` replaces the application's divider defaults in
its subtree. Individual widget arguments take precedence. Physical
corner radii can be set on either widget or in the theme.

Run the [Counter example](../examples/counter/lib/divider_example.dart) and
tap **Switch divider theme** to update mounted horizontal and vertical
dividers.

```sh
cd examples/counter
natively run -t lib/divider_example.dart
```

The [API audit and pixel evidence](tasks/divider_2026-11-29.md) explain
native hairlines, physical radii and the generic border helper.
