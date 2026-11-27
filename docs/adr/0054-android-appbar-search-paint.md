# ADR-0054 amendment · Android AppBar search paint

Accepted on 27 November 2026 by the coordinating reviewer under the owner's
delegated authority. This extends the Android consumer mapping in ADR-0054
and the styling defaults in [ADR-0044](0044-adaptive-native-appbar-search.md).

Android AppBar search consumes its owning AppBar's complete ColorScheme from
the existing descriptor. It keeps MDC 1.14 Expressive's separate paint roles.

| Paint | ColorScheme role |
| --- | --- |
| Idle entry | `surfaceContainer` |
| Fully lifted entry | `surfaceContainerHighest` |
| Active toolbar | `surfaceContainerHigh` |
| Active surround | `surfaceContainerLow` |
| Query text and active back icon | `onSurface` |
| Idle and active hints and active clear icon | `onSurfaceVariant` |

The explicit `queryTextStyle.color` applies to the active editor and takes
precedence there. Absent or accent-only palettes use the current themed
MDC component defaults. Application results consume their own theme as
ordinary widgets. The mapping applies to Android field, icon and application
trigger configurations wherever the corresponding native component is visible.

For retained container and lift paint, the Android adapter uses the
installed native shape, pinned MDC SearchView layout IDs, and MDC's public
lift progress. The clear action uses MDC's vector, supplied explicitly
when the Activity inflater leaves its compatible source unresolved. MDC
keeps control of lift timing, stateful ripple and focus, elevation, search
motion, editor, keyboard and native actions. An in-place scheme change
retains the editor and its editing value. Native configuration changes
continue to follow the existing search theme lifecycle. The amendment is
scoped to Android paint using the existing scheme descriptor.

[SearchBar source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchBar.java)
· [SearchView source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/SearchView.java)
· [Expressive styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/res/values/styles.xml)
· [SearchView layout](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/search/res/layout/mtrl_search_view.xml)
