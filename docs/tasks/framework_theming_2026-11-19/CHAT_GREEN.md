# Chat green ThemeData example

19 November 2026. The owner's actual examples/chat entry point now declares
`const chatGreen = Color(0xFF00AF5A)` once and passes `chatTheme(.light)` and
`chatTheme(.dark)` to NativeApp.router, with ThemeMode.system. Existing routes,
IndexedStack/NavigationBar, widgets, sheet options and explicit component styles
were preserved. Concurrent shorthand edits in main.dart were retained.

## Teaching example

```dart
const chatGreen = Color(0xFF00AF5A);

ThemeData chatTheme(Brightness brightness) => ThemeData(
  brightness: brightness,
  accentColor: chatGreen,
  colorScheme: ColorScheme.fromSeed(
    seedColor: chatGreen,
    brightness: brightness,
    primary: chatGreen,
    onPrimary: Colors.black,
  ),
);

// Inside the application's existing runApp:
NativeApp.router(
  router: router,
  theme: chatTheme(Brightness.light),
  darkTheme: chatTheme(Brightness.dark),
  themeMode: ThemeMode.system,
);
```

Accent/primary explicitly request the exact brand; the remaining semantic roles
are derived tonal colors. FromSeed alone does not promise primary equals the seed.
The explicit primary/onPrimary pair has contrast 7.28:1. UIKit's prominent/glass
controls retain native contrast transformations rather than receiving forced black
glyphs. Exact brand text on the generated light surface has only **2.75:1** contrast
(dark surface: 6.40:1); this example therefore does not claim every branded label
meets normal-text contrast targets. Using a generated tonal primary instead would
change that tradeoff. This is a concrete owner-review point, not a hidden promise.

| Role | Light | Dark |
| --- | --- | --- |
| Exact accent / primary | ff00af5a | ff00af5a |
| onPrimary | ff000000 | ff000000 |
| surface | fff6fbf3 | ff101510 |
| secondaryContainer | ffd3e8d3 | ff394b3b |
| onSecondaryContainer | ff394b3b | ffd3e8d3 |

## Framework integration used

Existing abstractions inspected:
- NativeApp.router theme selection and Theme's inherited dependencies.
- Public natively.dart export allowlist and FFI optional capability query.
- Configured button/hosted item palette factories and native tab appearance.
- AppBar's existing native appearance owner and iOS per-route applyChrome.

Reason a new abstraction is necessary:
- None for Chat. No per-control green styles or app-only bridge/workaround added.
  Canonical ColorScheme/DynamicSchemeVariant exports and native capability exports
  finish the existing public-to-native bridge. AppBar now projects its ambient
  palette; Android refreshes retained native surface/title paint, and iOS carries
  tint through the existing per-route chrome owner, preserving glass backgrounds.

Ownership analysis:
- Dart owns theme values, light/dark selection and explicit component overrides.
- Natively owns validated projection and retained paint updates.
- Native platform owns rendering, state/contrast, glass, selection and navigation.

Platform requirement being satisfied: theme updates must reach retained controls
without recreating their navigation state. Existing ownership was sufficient;
the missing mapping/export steps were completed in those existing owners.

## Actual app evidence

Normal commands from examples/chat, using the managed runtime:

- `dart run ../../packages/natively_cli/bin/natively.dart build apk --debug`
- `dart run ../../packages/natively_cli/bin/natively.dart build ios --simulator --debug`
- `dart run ../../packages/natively_cli/bin/natively.dart run -d 8D536F6A-00FF-469D-A1C6-6E1C9BA6D858 --no-resident`

Both builds passed. The iOS run retried once after a concurrent Xcode build and
then launched normally. A bare simctl debug launch initially stayed at an empty
screen; it was stopped and replaced by the normal managed run, not counted as
runtime acceptance. No scratch native source insertion or modified app entry was
used. The main.dart analyzer passed.

Approved devices only:
- NativelyAvatarApi24, emulator-5554, Android API24.
- iPhone17, iOS26.4, 8D536F6A-00FF-469D-A1C6-6E1C9BA6D858.

Observed through actual Chat UI in light and dark:
- Android Open garden chat and sheet Email/Apple text actions receive the green
  accent. Tonal header actions and selected tabs use the derived green container
  pair. AppBar initially retained its old surface; the framework correction was
  rebuilt and verified with the theme's surface in both appearances.
- Android selecting You shows You content and the native selected indicator.
  System appearance changes preserve application tab state. Selected native item
  was also checked in the UI hierarchy. The earlier independent retained-bar
  runtime test supplies the stronger identity/native-default evidence.
- iOS Open garden chat, native prominent + and selected tab receive green through
  the same public theme. UIKit retains glass surfaces and its light/mint prominent
  glyph treatment. Selecting You, changing to dark, then back to light retained
  You content and its green native selected item without relaunch.
- Existing iOS-specific Apple fill and blue Terms span were not replaced by Chat
  styles; Android correctly retains the iOS appearance no-op contract. Native
  sheets/menu surfaces are not claimed to consume every Material role.

20 focused Dart value/theme/selected-icon tests and eight Android palette/button/
navigation/AppBar tests passed. The canonical value oracle includes 49 roles in
288 pinned-source cases. No blanket accessibility or whole-framework acceptance
is inferred from these checks or screenshots.

Flutter API verified: complete ColorScheme role/default/fromSeed/copyWith surface,
plus the previously audited ThemeData/Theme subset and NativeApp theme selection.
Flutter baseline: 3.47.2 source d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: required ThemeData brightness and nullable native-default
scheme; native UIKit/Material appearance ownership; only the documented subset of
Flutter ThemeData and ColorScheme helpers is admitted.

## Remaining scope and cleanup

This completes the requested green Chat teaching example and representative
button/tab verification. Broader editor/search/generic Button/sheet-surface
mapping, full consumer matrix, changed-code hot-reload acceptance and older iOS
coverage remain unfinished; native capability availability is not production
readiness for that larger task. No commits or pushes.

Both approved devices' original light appearance was restored (Android setting 1;
iOS query light). Test-only UIKit probe was stopped before Chat. No measurement,
launch or UI-test loop remains on the devices. No physical phone or emulator-5556
was operated. Screenshots were inspected only after settling; a mid-transition
iOS image was discarded. Console/read operations encountered temporary ADB delays;
the final restoration query returned 1. Temporary probe build products and raw
screenshots were removed after retaining this compact report. Normal Chat build
products remain for owner review.
