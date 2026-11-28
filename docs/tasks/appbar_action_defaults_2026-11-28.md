# Native AppBar item defaults

`AppBar` and the nearest `AppBarThemeData` can supply `iconTheme`,
`actionsIconTheme`, and `toolbarTextStyle`. The icon themes set size and
color for projected native glyphs. The typography default applies to
plain labels hosted in the toolbar. Existing explicit button and child
styles take precedence. Clearing a declaration restores the existing
component or native value.

## Ownership

- Existing abstractions inspected include AppBar slots, component theme
  resolution, configured button measurement and native item fitting.
- The existing slot now passes item defaults through a private inherited
  dependency. A button can adopt a changed default without remounting
  its element or replacing its native toolbar item. `IconThemeData` is
  the public immutable size and color value for the two icon roles.
- Dart resolves the theme and explicit item styles. Natively projects
  the resulting glyph or plain label through the existing button
  fields. UIKit and Android own placement, fitting, interaction and
  enabled states. The transport needs no new property or version.

## Verification

The public widget fixture changed and cleared defaults on the same
mounted AppBar. Native observations came from the actual controls.

| Target | Native observation |
| --- | --- |
| iPhone 17e simulator, iOS 26.4 | A retained leading system item went from a 21 pt image width to 42.33 pt with magenta tint. The trailing item went from 18.33 to 30.33 pt with green tint. The color-only declaration changed it to blue at the original size. Clear restored both glyphs and tints. The same hosted Save button and native item went from white 14 pt text to `#AA0000` at 22 pt and back. |
| Pixel 9 Pro emulator, Android API 36 | The retained menu item's glyph width went from 72 to 84 px and back. Drawn icon pixels confirmed the declared green and blue phases. The same hosted Save label went from 42 px to 66 px with red paint and back. |

The public Dart test covers nearest theme resolution, separate leading
and action icons, explicit style precedence, clear and retained
identity on both platform projections. The native tests inspect the
existing UIKit image and title attributes and the existing Android
menu drawable and hosted label. Other OS versions, disabled colors,
and spoken accessibility were outside these native runs.

Flutter API verified against Flutter 3.47.2 / Dart 3.13.2 at
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The selected action icon
theme falls back to the overall icon theme as a whole value. Natively
limits this API to native AppBar button projections. Flutter's general
inherited IconTheme and variable glyph, shadow, opacity and scaling
fields remain outside this admission. See [API fidelity](../API_FIDELITY.md)
and [ADR-0063](../adr/0063-appbar-component-theme.md).
