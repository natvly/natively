# Android Chat AppBar theme

The recording shows the Chats title become unreadable after a live switch
to the Android dark theme. In light mode, scrolling also changes the warm
title area to lilac. Both symptoms reproduced in the actual Chat example on
the existing Pixel 9 Pro emulator, API 36.

The source selects `ThemeMode.system` and distinct light and dark schemes.
The Activity handles `uiMode` and publishes new environment data without
recreation. The warm expanded surface measured `#F5F1EA`. The collapsed
chrome drew the MDC default content scrim `#F3EDF7`, while the application
already supplied `surfaceContainer=#EBEFE7`.

On the live switch, the retained MDC title initially carries the light
scheme span `#181D18`. Dart then publishes the current `#DFE4DC` span
and dark palette. The MDC helper compares only label characters and ignores
the new spans when they still spell “Chats”. Its old foreground remains
over the dark surface. Cold dark creation is a separate control because its
title starts with the current palette.

The Android AppBar host owns the correction. The investigation reused
NativelyAppBar's existing Material title and subtitle configuration,
NativelyThemePalette, the AppBar envelope's retained scroll and the existing
Search owner. Dart owns palette and label configuration. Natively maps those
values onto the mounted native label and existing content scrim. MDC owns
collapse, transitions, and Search UI. The public Android setters are sufficient.
[Pinned MDC collapsing layout](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java).

The coordinating reviewer approved the [ADR-0054 mapping](../adr/0054-android-collapsing-appbar-paint.md).
The Flutter 3.47.2 / Dart 3.13.2 AppBar and ColorScheme inventories retain their
classifications. This slice consumes the existing surfaceContainer role and
retains the native AppBar appearance contract.

## Verification

The cold and live runs used an uninstrumented debug APK built from the actual
Chat source and the patched host. The Pixel 9 Pro ran Android 16 / API 36
at 1280 × 2856. Pixel samples compared the rendered title and the chrome in
each AppBar state.

| Scheme | Expanded surface | Collapsed content scrim | Rendered title |
| --- | --- | --- | --- |
| Light, cold and live | `#F5F1EA` | `#EBEFE7` | `#181D18` |
| Dark, cold and live | `#101010` | `#1C211C` | `#DFE4DC` |

Cold launches and live light → dark → light covered both expanded and
collapsed states. The live snapshots confirmed the same app process, selected
Chats tab and visible row bounds throughout each cycle. The closed search
entry stayed in its existing native position. A separate Quick Settings
round trip kept the entered query in the open native search field. Back
returned to the Chats screen, and its Options menu subsequently opened.
Dark contrast between the title and AppBar increased from 1.11:1 to 14.74:1
expanded and from 1.05:1 to 12.67:1 collapsed.

The two native regression tests fail against the original AppBar and pass
with the correction. They cover equal-character title replacement, an
explicit foreground overriding the scheme, both sizes, native transition
settings and palette removal. All 18 targeted AppBar, search and subtree
tests passed. The wider 38-test run retained one pre-existing failure in
`StaticAppBarMeasurementTest.retainedSubtitleUsesCurrentNativeThemeAndPreservesExplicitSpans`,
confirmed independently against the original code.

The first baseline cold launch returned a NavigationBar NATM v27 rejection.
A later baseline cold launch and both final cold launches mounted the Chat
screen. The startup rejection has no established cause in this task.
Verification is limited to the existing API 36 emulator and the scoped
Android tests. The app sources were used as supplied.

The emulator's original APK and night mode were restored. Temporary APKs,
screenshots, test logs and test-only builds were removed.
