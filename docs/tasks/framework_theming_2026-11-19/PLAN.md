# Framework semantic theming and selected destination icons

Status: direction approved by the coordinating owner, 19 November 2026;
implementation in progress under ADR-0054. The proposal below preserves the
reviewed scope. It is not a completion report or runtime acceptance claim.

## Decisions requested

1. Extend the existing ThemeData/Theme contract with optional ColorScheme and
   automatic consumption by admitted native controls. Preserve the existing
   required brightness constructor, accentColor, backgroundColor, textStyle and
   textButtonTheme. Add iconButtonTheme to close its recorded application-theme
   fallback gap. Theme remains a virtual nearest replacement scope.
2. Admit ColorScheme's complete semantic role value catalogue, default
   constructor, fromSeed, copyWith, equality/hash, and DynamicSchemeVariant.
   Use exactly material_color_utilities 0.13.0 (Apache-2.0), the pinned Flutter
   baseline's dependency, in natively_widgets. This new dependency needs an ADR;
   do not hand-write a competing tonal palette algorithm.
3. Admit NavigationDestination.selectedIcon using native selected-image state.
   Its ordinary icon fallback and selection ownership remain unchanged.
4. Approve the precedence and platform mappings below. Record the final native
   property schema and capability handshake in the ADR before production edits.

The existing Stage 1 specification explicitly excludes automatic accent
consumption and seed generation. This proposal supersedes those exclusions only
after review; implementation authorization is not inferred from this document.

## Existing abstractions inspected

- ThemeData/Theme in native_theme.dart: five current fields and granular
  InheritedModel dependencies; no ColorScheme exists.
- NativeApp and NativeApp.router: theme/darkTheme/themeMode selection above the
  existing Navigator, including darkTheme-to-theme fallback.
- TextButtonTheme and IconButtonTheme: component style inheritance. Only
  TextButtonTheme currently falls back to application ThemeData.
- Configured button Element, ButtonStyle state resolution, native button fitting
  and retained update factories; existing child and explicit iOS precedence.
- Scaffold background, Text/DefaultTextStyle, Icon/adaptive icons, native editor
  appearance, CircularProgressIndicator, AppBar/search, MenuAnchor rows.
- Android NativelyMeasurementHost uses stock Expressive native style factories
  and ColorStateList. Native menus separately use Compose MaterialExpressiveTheme.
- Standalone and paired native navigation controls and canonical descriptors in
  navigation_shell.dart, NativelyTabShell.kt and NativelyTabShellView.swift.
- Existing native property mutation/clear, full-batch prevalidation, measurement
  context and feature capability negotiation. No second transport is needed.

Reason a new abstraction is necessary:
- A semantic color value object and deterministic seed generation have no
  existing owner. They belong beside ThemeData in natively_widgets.
- No new theme manager, scheduler, route coordinator, native wrapper view or
  transient interaction state machine is justified.

## Public API and precedence

Proposed usage; not yet implemented:

```dart
const green = Color(0xff16834a);

NativeApp(
  theme: ThemeData(
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(seedColor: green),
  ),
  darkTheme: ThemeData(
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: green,
      brightness: Brightness.dark,
    ),
  ),

  home: const HomeScreen(),
);
```

For an exact brand tint without requesting a generated surface palette:
`ThemeData(brightness: Brightness.light, accentColor: green)`. That becomes an
automatic native accent input. It does not imply green text on a green fill.
A seed produces tonal colors; primary is not promised to equal the seed.

Explicit semantic customization uses `scheme.copyWith(primary: ..., onPrimary:
...)` or the default constructor. A caller that overrides a role is responsible
for its pairing; generation cannot guarantee contrast after arbitrary overrides.
Keep all roles readable for app-owned compositions, even where UIKit has no
matching automatic control role. Document those consumers rather than claiming
every role affects every control.

Resolution is per property:

1. Existing explicit child/component/platform override precedence stays intact.
2. Nearest component theme, then its application ThemeData component fallback.
3. Explicit legacy accentColor for accent responsibilities, or backgroundColor
   for Scaffold background, then the relevant ColorScheme role.
4. Current native default when all applicable inputs are absent.

Local Theme replaces its ancestor data, as today. Copying ambient data explicitly
retains desired fields. Null copyWith arguments retain fields; constructing fresh
data removes overrides. Scheme brightness must agree with ThemeData brightness;
reject an inconsistent declaration before native effects. NativeApp's existing
selection/fallback semantics remain unchanged. Omitted scheme stays null: do not
silently synthesize a Material palette for an otherwise unthemed app.

Explicit iOS style continues to isolate component geometry and appearance as
specified in ADR-0038. Ambient accent remains a fallback for omitted color inputs,
including an empty IOSButtonStyle. Explicit foreground/state colors remain above
ambient colors. A prominent system bar item receives fill/tint, never an injected
glyph color that defeats its native contrast owner.

## Complete ColorScheme role inventory

Pinned source inspected locally at Flutter 3.47.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart baseline 3.13.2.
The default constructor has brightness plus these 49 color entries (46 current,
three deprecated). All are proposed value admission, with pinned fallback and
copyWith semantics, and named fromSeed overrides:

- primary, onPrimary, primaryContainer, onPrimaryContainer, primaryFixed,
  primaryFixedDim, onPrimaryFixed, onPrimaryFixedVariant;
- secondary, onSecondary, secondaryContainer, onSecondaryContainer,
  secondaryFixed, secondaryFixedDim, onSecondaryFixed, onSecondaryFixedVariant;
- tertiary, onTertiary, tertiaryContainer, onTertiaryContainer, tertiaryFixed,
  tertiaryFixedDim, onTertiaryFixed, onTertiaryFixedVariant;
- error, onError, errorContainer, onErrorContainer;
- surface, onSurface, surfaceDim, surfaceBright, surfaceContainerLowest,
  surfaceContainerLow, surfaceContainer, surfaceContainerHigh,
  surfaceContainerHighest, onSurfaceVariant;
- outline, outlineVariant, shadow, scrim, inverseSurface, onInverseSurface,
  inversePrimary, surfaceTint;
- deprecated background, onBackground, surfaceVariant.

fromSeed additionally admits required seedColor, brightness default light,
contrastLevel default 0 within [-1,1], and dynamicSchemeVariant default tonalSpot.
Proposed variants: tonalSpot, fidelity, monochrome, neutral, vibrant, expressive,
content, rainbow, fruitSalad. Expected seed values must come from a retained pinned
Flutter oracle, independently of Natively's implementation.

Other public helpers are explicitly classified:

| Member | Proposed classification |
| --- | --- |
| default constructor, all role properties, brightness, copyWith, equality/hash | Admit value semantics |
| fromSeed and DynamicSchemeVariant | Admit with pinned dependency and oracle |
| light, dark, highContrastLight, highContrastDark | Deferred to preset factory completion; concrete constant-value mapping, not native defaults |
| fromSwatch | Deferred to legacy swatch compatibility; ColorSwatch/MaterialColor absent |
| fromImageProvider | Deferred to image-palette extraction; existing image acquisition needs a separately approved decoded-pixel boundary |
| lerp | Deferred to explicit theme interpolation; no implicit animation added |
| of | Defer pending nullable native-default scheme decision; do not fabricate a concrete scheme when ThemeData.colorScheme is null |
| debugFillProperties / Diagnosticable inheritance | Not admitted: no public DiagnosticPropertiesBuilder contract |

The previous complete ThemeData/Theme inventory in the Phase 15A task remains
the starting audit for their large Flutter surface. Re-audit and enumerate the
changed classifications before production work. Natively ThemeData intentionally
does not claim the complete Material ThemeData factory/default contract.

## Native consumer inventory and intended mappings

| Existing consumer | iOS | Android |
| --- | --- | --- |
| Generic Button, TextButton, TextButton.icon | Existing system/configured UIButton tint and native factories; preserve title/icon explicit sources | Existing framework/Material button native foreground/state lists |
| Four IconButton profiles, body and hosted/composed | Plain/glass uses tint; filled/prominent uses native fill input and native contrast; explicit foreground wins only where already admitted | Native Material profile roles: filled primary/onPrimary, tonal secondaryContainer/onSecondaryContainer, ordinary/outlined native profile role/state defaults |
| AppBar system items, leading/Back, configured actions | Existing bar/item tint, prominent fill and UIKit contrast; no opaque replacement for glass | Toolbar/navigation/menu native role colors; preserve Expressive shape, ripple and typography |
| NavigationBar and paired shell | Native selected tint; UIKit owns glass/indicator/foreground adaptation | BottomNavigationView selected indicator secondaryContainer, selected glyph onSecondaryContainer, labels/on-surface and native disabled states |
| Scaffold and ordinary text | Explicit background, then scheme surface; textStyle/DefaultTextStyle precedence, scheme onSurface only where admitted ordinary text defaults apply | Same semantic roles through existing properties |
| Standalone passive Icon | Explicit icon color, then scheme onSurface; action accent only in action context | Same role distinction; do not turn all decorative icons into actions |
| TextField/TextFormField and AppBarSearch | Native editor tint where public; preserve selection/composition/IME and native search appearance | Retained native text/hint/tint setters, focused accent, native disabled/unfocused states; shared suffix decoration must be assessed explicitly |
| CircularProgressIndicator | Native activity tint from accent/primary; current iOS no-ops retained | Indicator primary; documented track role; native animation unchanged |
| MenuAnchor command/checked/submenu rows and automatic overflow | UIKit native menu foreground/background, explicit image tint and destructive role; no Material title recoloring | Existing Compose MaterialExpressiveTheme receives scheme; native menu state/disabled behavior and destructive error role preserved |
| Native sheets and navigation presentation surfaces | UIKit material/background ownership; app content can consume surface, no opaque glass replacement | Stock sheet surface role through its existing appearance owner; no height/dismissal/state changes |
| Decoration, Image, scrolling, layout-only widgets | No blanket recoloring; explicit app composition consumes scheme | Same |
| Switch, checkbox/radio/slider and unadmitted button families | Not implemented by this task | Not implemented by this task |

Every row needs either verified consumption or an explicit platform-native
limitation in the final matrix. The proposal must not be called production-ready
while an existing control's required consumer remains unimplemented.

Ownership analysis:
- Dart owns immutable schemes, app/subtree selection and explicit overrides.
- Natively owns inherited invalidation, per-control semantic mapping, canonical
  immutable property projection, validation and clear-to-current-default behavior.
- Native platform owns rendering, contrast transformations where native, control
  state resolution, shape/ripple/glass, focus, selection, gestures and navigation.

Platform requirement being satisfied: update supported native appearance inputs
without replacing controls or replaying transient native interaction state.
Why existing ownership is insufficient: existing accent is lookup-only and the
native factories have no shared semantic palette input. Extend those owners.

## Selected-icon mapping and ownership

Pinned NavigationDestination constructor inventory: key, required icon, nullable
selectedIcon, required label, nullable tooltip, enabled=true. Admit selectedIcon
with the existing default-styled adaptive Icon restriction. Keep tooltip deferred
to native destination tooltip admission. Arbitrary widget icon trees remain not
admitted. The current NavigationBar full inventory remains in the ADR-0053 task;
this change adds no bar sizing, motion or layout parameters.

Both images must reach native in one validated declaration. UIKit uses
UITabBarItem.selectedImage and ordinary UITab.selectedImage; Android uses native
StateListDrawable checked state. Never substitute the image based solely on the
last Dart callback: standalone iOS selection is native-owned between explicit
selectedIndex changes, while paired iOS and Android permit declined selection.
Omission/clearing uses the ordinary image. Retain native item identity.

For NavigationDestination.search, selectedIcon is a fallback asset for Android
and pre-iOS26. UISearchTab keeps its system Search image/role on iOS26+, just as
its label/icon are currently system-owned. Document and test this intentional
platform behavior rather than modifying the native Search interaction.

## Transport and implementation sequence

Use existing typed SET_PROPERTY and pre-effect validation, with an independently
negotiated native theme capability. Keep theme intent separate from explicit
component colors so native factories can preserve state/contrast and restore
defaults. Avoid encoding theme as explicit foreground on every node. No native
pointer, extra event channel, native structural layout or global UIAppearance.

Before finalizing the ADR, answer two narrow questions with primary APIs and,
where needed, a disposable native probe:

1. How to resolve arbitrary scoped Material role values into the existing Views
   factories on API24+ while retaining native ColorStateList states, shape and
   object identity? Public dynamic resource overrides have runtime limits; do not
   assume API30 resources loaders cover API24. The existing Compose menu scheme
   path is direct and does not answer the Views question.
2. Verify UIKit tint-only green prominent/glass and selected destinations against
   independent UIKit controls, including clearing and increased contrast, rather
   than hard-coding white foreground or flattening state colors.

Then implement in order: value/oracle tests; inherited and precedence tests;
native palette projection/factories; all consumer mappings; selected-image schema
and native tests; actual application integration and documentation. No commits,
pushes, new devices, app-specific workaround or unrelated formatting.

## Finite verification matrix

- Pinned Flutter oracle: all seed roles, nine variants, light/dark, contrast
  boundaries, explicit overrides, default-constructor fallbacks/copy/equality.
- Deterministic framework: nearest replacement, explicit precedence, legacy
  accent/background, component theme fallback, removal, color-only mutation
  minimality, no measurement from paint-only changes, retained State/native IDs.
- Native iOS and Android: independent stock control comparisons for enabled,
  disabled, pressed, focused, selected, explicit override and clearing; preserve
  Expressive shape animation and UIKit material behavior.
- Contrast: generated semantic pairs and actual enabled rendered foregrounds,
  light/dark and increased contrast. Do not claim arbitrary custom colors pass.
- Navigation: standalone and paired selected image, omitted fallback, programmatic
  selection, decline/reselect, disabled standalone destination, native Search,
  existing local/root Back and retained branch state.
- Public runtime: green once, scheme replacement/removal and subtree override,
  stateful changed-code VM hot reload, sheet/search/editor active state retained.
- Existing approved devices only, with no concurrent device measurement loop.
  Report exact OS/build/mode, compact evidence and cleanup. Older-runtime and
  spoken accessibility gaps remain explicit if execution cannot establish them.

## Primary platform references

- [UIKit button configuration](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct)
- [UITabBarItem selected image](https://developer.apple.com/documentation/uikit/uitabbaritem/selectedimage)
- [UITab selected image](https://developer.apple.com/documentation/uikit/uitab/selectedimage)
- [Android StateListDrawable](https://developer.android.com/reference/android/graphics/drawable/StateListDrawable)
- [Material Components 1.14.0](https://github.com/material-components/material-components-android/releases/tag/1.14.0)
- [Pinned Flutter color API](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/color_scheme.dart)

These are contract/reference evidence, not fresh Natively runtime acceptance.
