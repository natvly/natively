# ADR-0054 amendment · Android collapsing AppBar paint

Accepted on 27 November 2026 by the coordinating reviewer under the owner's
delegated authority. This adds the following Android role mapping to ADR-0054.
The [native collapse decision](0042-native-appbar-large-titles.md) still governs
geometry and transitions.

A complete ColorScheme supplies `surfaceContainer` for the native
CollapsingToolbarLayout content scrim. The expanded AppBar continues to use the
existing surface mapping. An omitted or accent-only scheme restores the
current component's native content scrim. MDC continues to choose scrim
opacity, threshold, transition and elevation. SearchBar and SearchView keep
their existing native surface roles.

The mounted title reflects the latest resolved label spans even when the
characters are identical. An explicit label foreground continues to take
precedence. The existing AppBar owner refreshes its native label on that
update. The correction uses the existing ColorScheme transport and Android
continues to own collapse and Search interactions.

[Task evidence](../tasks/chat_android_appbar_theme_2026-11-27.md).
