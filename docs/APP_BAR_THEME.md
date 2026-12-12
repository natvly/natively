# AppBar theme

Use `ThemeData.appBarTheme` for native AppBar defaults. Set it on the light
and dark themes you pass to `NativeApp`. Every mounted AppBar under that
theme reads the same defaults, including AppBars in tab branches, pushed
pages and native sheets.

```dart
final appTheme = ThemeData(
  brightness: Brightness.light,
  appBarTheme: const AppBarThemeData(
    backgroundColor: Color(0xFFBDE3F7),
    foregroundColor: Color(0xFF142B64),
    titleTextStyle: TextStyle(fontWeight: FontWeight.w700),
    subtitleTextStyle: TextStyle(fontSize: 14),
    android: AndroidAppBarThemeData(startPadding: 18, endPadding: 12),
  ),
);
```

For one page, set a field on its AppBar. The page can override the title
color and keep the inherited background and padding.

```dart
const AppBar(
  titleTextStyle: TextStyle(color: Color(0xFF772842)),

  title: Text('Details'),
)
```

For an entire subtree, pass `AppBarTheme(data: ..., child: ...)`. The
nearest scope replaces the application AppBar theme as a complete value.
An empty local scope leaves the current semantic color scheme and native
defaults available. Removing the scope restores application lookup.
Replace a theme with data that omits a field to clear that field.
Passing null to `copyWith` retains its current value.

For title and subtitle color, explicit child Text color wins, followed by
the AppBar's label-specific style, the AppBar's foreground, the scoped
label-specific style and the scoped foreground. Unset colors then follow
the existing semantic palette and platform defaults. Font family, size,
weight and italic resolve independently. Composed titles keep their
own widget styling. Explicitly styled items and Search editors keep their
own defaults. The platform supplies disabled feedback.

`centerTitle` controls compact placement. Explicit Android
`titleAlignment` wins over explicit shared `centerTitle`. The Android
theme alignment comes next, followed by the shared theme placement.
Expanded title placement is independent. A per-bar Android value can
override either padding side while inheriting the other.
A theme `toolbarHeight` applies to a standard Android toolbar with Dart
allocated geometry. UIKit and expanded bars retain native height.

On Android standard toolbars, `AppBarThemeData(titleSpacing: 26,
actionsPadding: EdgeInsetsDirectional.fromSTEB(8, 3, 15, 7))` sets the
native title margins and the space around the trailing action menu. These
are independent of Android's outer row padding. The menu can increase the
measured toolbar height. Set either field directly on a bar to override its
theme. Omit it from both declarations to restore native placement.

Use `iconTheme: IconThemeData(size: 22, color: color)` for native toolbar
glyph defaults. Set `actionsIconTheme` when trailing icons need a separate
value. `toolbarTextStyle` supplies font and color defaults to plain hosted
button labels. Explicit item styles take precedence, and composed content
keeps its own styling.

Set `AppBarThemeData(elevation: 4)` to request native elevation on
eligible standard Android bars. Stock Material 3 Expressive can use a
transparent outline shadow. Use `shadowColor` to color the outline on
Android API 28 and later. A screen can use `AppBar(elevation: 0)`
to stay flat. Elevation is finite, nonnegative dp. Remove the field from
the selected component theme and the bar to restore stock elevation.
UIKit, older Android hosts, expanded or scroll-linked bars, and
bars hosting Search or a custom leading control keep native elevation.

Set `AppBarThemeData(scrolledUnderElevation: 7)` for a medium or large
Android AppBar with a primary vertical scroll view. Material still owns
when to lift the header and how to animate it. The header's resting
elevation follows the native style. Override the theme on the AppBar or
remove both values to restore the stock lift. A standard toolbar, Search,
UIKit, a missing primary scroll and older hosts keep their native behavior.

Set `statusBarIconBrightness: Brightness.light` on an ordinary full-window
page with a dark background. A bar-level value wins over the component
default. Use `Brightness.dark` for dark icons, or omit both values to
restore the current native contrast. This setting uses the participating
generated Android API 30+ application root. Existing generated
projects need to adopt the updated root adapter. Nested navigation, paired
tabs, Search, UIKit and modal presentations retain their native status behavior.
The setting leaves system bar backgrounds and navigation icons to the
application window.

On UIKit, ordinary and collapsed bars can apply background color to the
native bar. On iOS 26 and later, an expanded large-title bar keeps the
native scroll-edge background so the title stays visible. Title, subtitle
and supported separator styling can still apply there. UIKit subtitles
require iOS 26 or later. UIKit retains its bar materials, route transitions
and native Back surface. On Android the background covers the toolbar,
expanded surface and collapsed content scrim. Shadow color controls
native outline paint on Android API 28+, when the current native bar
draws an outline shadow. Earlier Android systems keep the default shadow.
Older hosts without the paint capability keep their existing appearance
and explicit child styling. Android row padding has its own host
capability, and Apple retains its own row spacing.

On current Android hosts, a standard `AppBar` placed directly in
`Scaffold.appBar` paints its full slot, including the status-bar area and
any side cutout insets. The toolbar controls stay inside the safe area
with their Material margins. `extendBodyBehindAppBar` lets the body underlap
the bar. Use a translucent or transparent `backgroundColor` to show body
content through that surface. When neither the bar nor the theme supplies
a background, the native AppBarLayout supplies the color. Search and
collapsing bars use their existing native surfaces.

The [runnable example](../examples/chat/lib/app_bar_theme_example.dart)
changes and clears one application declaration from retained pages,
tab branches and a sheet. The Details page overrides its own title color.
Use the system appearance setting to select its dark theme.

```shell
cd examples/chat
natively run -t lib/app_bar_theme_example.dart
```

[AppBar compatibility inventory](tasks/appbar_phase15_readiness.md)
· [ADR-0063](adr/0063-appbar-component-theme.md)
