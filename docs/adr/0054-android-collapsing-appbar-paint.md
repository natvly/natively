# ADR-0054 amendment · Android collapsing AppBar paint

Accepted on 27 November 2026 by the coordinating reviewer under the owner's
delegated authority. This adds the following Android role mapping to ADR-0054.
The [native collapse decision](0042-native-appbar-large-titles.md) still governs
geometry and transitions.

A complete ColorScheme supplies `surfaceContainer` for the native
CollapsingToolbarLayout content scrim. The expanded AppBar continues to use the
existing surface mapping. An omitted or accent-only scheme restores the
current component's native content scrim. MDC continues to choose scrim
opacity, threshold, transition and elevation. The expanded surface follows
the owning palette when a native AppBarLayout is installed or rebuilt.
[Search paint](0054-android-appbar-search-paint.md) has its own native roles.

The mounted title reflects the latest resolved typography even when the
characters are identical. The existing AppBar owner refreshes its native
label on that update.

### Collapsing label opacity

For medium and large Android AppBars, resolved title and subtitle
foregrounds configure the corresponding expanded and collapsed MDC color
properties. A foreground span sets the full ARGB value during text draw,
which replaces the opacity MDC has just calculated for that scroll
position. Use the existing label foreground precedence and allow MDC to
combine the resolved color with its opacity. When a foreground clears,
the title uses its existing AppBar and palette fallbacks, and the
collapsing subtitle uses its current native style. The pinned toolbar
continues to use its own fallback paint. Typography spans, static toolbar
label styling, start/end padding and existing scroll ownership are
preserved. No event or mutation fields change.

[Task evidence](../tasks/chat_android_appbar_theme_2026-11-27.md).
