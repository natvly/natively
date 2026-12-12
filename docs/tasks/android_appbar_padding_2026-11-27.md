# Android AppBar padding verification

Use `AndroidAppBarStyle(startPadding: 12, endPadding: 18)` on
`AppBar.android`. Each value controls horizontal padding, in dp, on one
logical side of the compact row. Omit a side to keep the active Material
style. A zero clears padding while preserving separate native margins,
content insets and button insets. [Contract and host support](../adr/0042-android-appbar-padding.md).

On the Pixel 9 Pro API 36, at 3 px/dp, the unconfigured collapsed toolbar
matched the [stock Expressive reference](chat_android_toolbar_edges_2026-11-27.md).
The screenshot's filled circles were 12 px (4 dp) from the start and 24 px
(8 dp) from the end. The stock toolbar contributes a 4 dp end margin and
the button contributes a 4 dp visual inset. With both sample values, the
painted gaps measured 48 px (16 dp) and 78 px (26 dp).

A full Dart-to-native test build exercised start-only, end-only, both,
zero, clearing, RTL and the integrated Search field. The configured
launchers kept 144 × 144 px (48 × 48 dp) touch targets. Both tapped
correctly after mirroring. Switching to integrated Search and clearing
the overrides restored the integrated style's spacing. Switching back to
the Search icon restored the ordinary toolbar's geometry.

Dart tests exercised retained mutation and native-fit projection, older
host and iOS omission, and independent v28 framing. Android tests checked
the native geometry and exact accepted/rejected v28 records, with nested
buttons and Search. The existing AppBar, Toolbar and native fitting
owners remain in place. The fields are Natively extensions to the existing
approved AppBar surface. Flutter 3.47.2 / Dart 3.13.2's audited
`actionsPadding` and `titleSpacing` classifications are unchanged.
