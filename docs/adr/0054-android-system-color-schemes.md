# ADR-0054 amendment · Android system color schemes

Accepted on 27 November 2026 by the coordinating reviewer under the owner's
delegated authority.

`ThemeData.useSystemColors` defaults to false when omitted or null. It
participates in value equality, hashing and copyWith. For NativeApp's
selected theme, true chooses the available Android system scheme for the
theme's declared brightness. The supplied scheme is the fallback. Without it,
existing native defaults apply on iOS, unsupported devices and older hosts.
ThemeMode independently selects the app theme. Explicit theme tokens,
component colors, and the ordinary replacement behavior of local Theme
scopes retain precedence.

Android owns the availability and the resolved light and dark palettes.
The host resolves the pinned MDC 1.14 DynamicColors overlays in separate
themes without applying an overlay to the Activity. Availability follows
MDC's Android support check. The existing role names describe the dynamic
scheme. MDC supplies error and inverse colors. Shadow and scrim are black,
and surface tint uses primary, as in the existing semantic role model.
A root session samples both palettes at startup and on native configuration
changes, with change detection by value. Dart resolves the selected scheme
once in NativeApp before the inherited Theme. Dart and native consumers then
use the same effective scheme and the existing native-theme descriptor.

The Android host adds the optional synchronous
`natively_android_get_system_color_schemes` query. It writes UTF-8 JSON
`{"version":1,"light":{...},"dark":{...}}` with complete 46-role unsigned
ARGB maps, returning bytes written, zero for unavailable, and a negative
status for failure. Callers supply a 4096-byte buffer on the platform thread.
The root NATE v3 notification also signals changed palette values. Geometry,
brightness and both NATE wire formats stay identical. The Dart binding
treats an absent symbol as an unavailable palette. iOS requires no ABI change.

The Android manifest for Chat and generated apps declares `assetsPaths`
so the supported Android lifecycle can deliver a runtime overlay change
to the existing Activity. Existing generated apps can compile with SDK 36
or later, add that flag to their Activity and forward configuration changes
through the normal host integration, then rebuild their native app.
Android exposes the flag from API 36. If the OS relaunches an Activity,
the new session reads the
current palette at startup and the usual Android restoration behavior
applies. The feature adds no restart or state restoration protocol.

[Flutter 3.47.2 ThemeData source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/theme_data.dart)
· [Android Dynamic Color](https://developer.android.com/develop/ui/views/theming/dynamic-colors)
· [Android configuration flags](https://developer.android.com/reference/android/content/pm/ActivityInfo#CONFIG_ASSETS_PATHS)
