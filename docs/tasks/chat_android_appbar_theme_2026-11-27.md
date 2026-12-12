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

## Developer-run follow-up

The second recording showed the dark body with a light collapsed bar and a
low-contrast expanded title, then a lavender expanded bar after switching
to light. The existing developer process began after the original AppBar
commit. Its on-disk debug APK contained the original scrim correction and
MaterialIcons assets. That APK went through a cold dark launch and Quick
Settings dark → light → dark on the free API 36 emulator. The settled
title, expanded surface and collapsed scrim matched the table above.
The exact mixed sequence from the API 37 recording remains unconfirmed on
the free emulator.

Two paint retention gaps were reproduced independently. Detached Search
results could block the parent's Dart AppBar configuration update during
an inherited theme change. Separately, the native appearance handler
applied the AppBar's current palette before it replaced the
AppBarLayout, and the new container received the stock expanded fill.
The current palette now applies when the replacement host is installed,
including when the Dart palette is fixed or there is no additional palette
mutation. The new native regression failed on the original host with a
missing expanded tint, then passed with the fix. It also checks that the
separate collapsed scrim survives and omitted palette clears the tint.

The final uninstrumented Chat example used the normal Natively debug
command with startup paused and resumed through the Dart VM service.
Cold dark, collapse, expansion and Quick Settings dark → light → dark
were exercised in the same process. Expanded and collapsed chrome and
the title matched the independent role values, and the selected Chats
tab and retained body interaction remained usable.

The earlier scratch startup rejection was traced to an isolated first
build that synced assets before the package graph existed. Its generated
font manifest contained no bundled fonts, so the NavigationBar's
MaterialIcons glyphs could not be measured. After package resolution,
both baseline and patched APKs contained the font and cold mounted.
This packaging observation does not explain the second recording.
