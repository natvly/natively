# Android system color scheme verification in Chat

## Scope and ownership

The [accepted ADR](../adr/0054-android-system-color-schemes.md) extends the
existing root environment observer, NativeApp theme selection, inherited
Theme and native theme descriptor. The new internal root scope carries both
observed schemes because route environments own local viewport data and the
app selects brightness above those routes.

- **Dart** owns the opt-in, ThemeMode selection, supplied fallback, and explicit
  component overrides.
- **Natively** observes the Android palette through MDC, carries it through
  the existing root notification and resolves the inherited app theme.
- **Android** owns dynamic color availability, resource-overlay updates and
  Activity configuration delivery. Native controls keep focus, selection and
  other active interaction state.

Before the amendment, equal environment packets suppressed palette-only
notifications. Separately, Android recreated Chat's Activity on the tested
resource overlay change while keeping its process alive. The Activity
configuration declaration and palette change detection cover those two cases.

## API audit

The [complete ThemeData inventory](phase_15a_theme_foundation_preimplementation.md#complete-constructorproperty-inventory-classifications)
was checked against Flutter 3.47.2 / Dart 3.13.2, Flutter framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The factory argument
`bool? useSystemColors` is now admitted for Natively's native theme, with the
pinned normalization of omitted and null values to false. Natively stores
the flag on ThemeData and supports it in copyWith and equality. The pinned
Flutter factory applies optional engine-provided system colors and component
overrides during construction. Natively resolves an Android MDC scheme at
the selected NativeApp theme and gives explicit component tokens precedence.
The classifications for the rest of the baseline inventory and existing
Natively theme members carry forward.

On iOS, unsupported Android devices and older hosts the experimental flag
preserves the supplied scheme or existing native defaults. Automatic styling
of controls outside the existing semantic palette consumers remains deferred
to each component's mapping. Flutter Material constructors, interpolation
and automatic component replacements have no admission in this slice.

## Android device results

Pixel 9 Pro emulator, Android 16/API 36. The actual Chat debug app was built
with normal tooling. Google Wallpaper & style applied the user-selectable
Primary dynamic and Primary expressive palettes. Android resource lookups
were sampled separately from Chat paint.

| Fixed system brightness | Android primary | Chat body / Search results (surface) | Open Search header (surfaceContainerHigh) |
| --- | --- | --- | --- |
| Light, dynamic → expressive | `#495D92 → #2D6A3B` | `#FAF8FF → #FCF8FF` | `#E8E7EF → #EAE6F2` |
| Dark, expressive → dynamic | `#95D69B → #B2C5FF` | `#13131A → #121318` | `#2A2931 → #292A2F` |

The process and Activity survived both live changes. The open editor kept
focus and its query. After each return, typing a character replaced only
the final three selected letters of `chinedu`. Closing Search revealed the
same selected Chats tab. The expanded toolbar and list used the updated
surface, and the light collapsed toolbar used `#F0ECF7`
(`surfaceContainer`). Chat's explicit navigation badge stayed `#00FF00`
across palettes and brightnesses. A separate build with opt-in disabled
kept its `#F5F1EA` body and native toolbar while Android primary changed.

The Dart bootstrap tests cover fixed light and dark theme selection,
unchanged environment notifications, changed schemes, explicit tokens,
opt-out, unavailable hosts and loss of a palette with and without an app
fallback. Generated-project tests cover the Android configuration flag.
Device checks establish retained Activity behavior on API 36. For earlier
Android versions and hosts, see the ADR's configuration and fallback limits.
