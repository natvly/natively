# Android native color extension

Status: implemented, verified and delivered. Documentation and cleanup checks
are complete; compact evidence is retained.

Owner-approved complete API: Color.androidSystem, Color.androidPalette and
Color.androidTheme; required iOS/availability fallback, explicit appearance for
system roles, complete typed catalogs, adaptive arithmetic and explicit snapshots.
[Full public guide](../../../packages/natively/doc/android_colors.md).

Existing abstractions inspected:
- Color/ColorDescription and the pinned complete Color audit.
- NativeValue, shared wire records and component descriptions.
- NativeControlRoot, ColorSnapshotService and bounded JNI reads.
- PlatformNode's authoritative native registry and paint/configuration callbacks.
- Existing Material/Android controls, state lists, decoration and theme owners.

Reason a new abstraction is necessary: one private immutable Color variant
represents the three source kinds. The existing native Color value retains its
canonical expression; the same native PlatformNode retains only adaptive paint
inputs for configuration refresh. No second node registry, view, public widget,
rendering path, synchronization state machine or polling loop is introduced.

Ownership analysis:
- Dart owns immutable sources, fallbacks, operations and numeric identity.
- Natively owns validated transport, availability projection and destination binding.
- Android owns resource/theme/state resolution, native drawing and interactions.
- UIKit owns native iOS fallback colors and their local traits.

Platform requirement being satisfied: native resources/theme colors can change
without a Dart declaration changing, and arbitrary Android roles have no UIKit
mapping. Existing ownership was insufficient because Android previously consumed
only numeric colors and already-selected UIKit fallbacks.

Flutter API verified: reuse the complete pinned Color/ColorSpace/ColorSwatch/
MaterialColor/MaterialAccentColor/Colors audit from
[the preceding color task](../color_model_2026-12-11/API.md). No pinned constructor,
parameter, method or palette entry is removed or reclassified.
Flutter baseline: 3.47.2 / Dart3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: Android sources and snapshots are Natively extensions,
not a claim of Flutter rendering or Android theme emulation.

ABI: [ADR-0078 amendment](../../adr/0078-color-values-and-native-resolution.md).
Native public resource names and availability were audited against the installed
Android37.0 SDK api-versions.xml and public Android R.color documentation.
Material native attributes use MDC1.14.0. SDK metadata and Android public docs can
differ on preview additions; runtime presence must govern newer documented roles.

Deferred/not admitted separately: arbitrary resource IDs, private resource names,
a Dart wallpaper-palette generator, HDR color APIs and component-specific
non-color theme parameters. They are not part of the approved source catalog.

## Verified delivery

Implemented and delivered to standalone FreshLine's `natively_sdk` on
11 December 2026. SDK source manifest:
`1bad112d5d1e8af95971a0af4c6fb3fd14e023eeed7fbfbcc97b47d2d758035e`.
The 24-file overlay preserves all pre-existing SDK overlays and the generated
`com.example.freshline` JNI/application identity. No authored app source,
project identity, existing staged changes, commit or remote was modified.

Validation:
- Dart3.13.2: all 3,067 package tests pass; focused analyzer has no findings.
- Native Android: 28 checks on API24/34 (Robolectric), against direct native
  resource/theme/state-list results, missing-resource fallbacks, exact palette
  suffixes, forced appearance, default-state snapshots and native alpha changes.
- Existing visible Pixel9Pro API36: final public light → dark → light sequence
  matches direct Android OS and native theme reads and snapshot results. Entered
  draft and independent row/action counts survive; native background, gradient,
  text, border, editor and row/action paint were captured.
- Existing visible iPhone18ProMax iOS27: public Android-source declarations select
  actual adaptive UIKit fallbacks. Light → dark → light snapshot, keyboard/text,
  mounted palette changes and independent row/action sequence pass.
- Both standalone FreshLine iOS simulator debug app and Android debug APK build
  using exactly the delivered SDK manifest. Source/binary hashes and the authored
  build snapshot are retained in SDK provenance and compact evidence.
- Documentation website: full API reference and guide build succeeds with zero
  Dartdoc warnings/errors. Native color guide is in sidebar/search; all native
  enums/constructors and fallback/availability/snapshot behavior are documented.
  The existing usage index also needed entries/notes for already-exported APIs;
  these are lookup documentation, not new runtime support promises.

Concurrent app edits were preserved, including account_tab.dart,
account_glass_toggle.dart, morph_liquid_glass.dart and widgets.dart. They changed
between the frozen successful build input and SDK delivery. The report records
both authored hashes; it does not claim later unsaved/live edits were compiled.
Two intermediate build attempts caught incomplete app edits (an uninitialized
sfSymbol and earlier isExpanded/symbol requests); no app workaround was added.
The final frozen build input compiled on both targets after those edits changed.

Existing abstractions, ownership and complete pinned API audit above remain
unchanged. The independent platform evidence validates Natively's native mapping;
these Android constructors are not presented as Flutter APIs.

## Limits and retained evidence

No physical-device, actual older iOS, actual API24/34, Wear37.2, spoken assistive
technology or manual wallpaper-change run was performed. Resource/configuration
refresh is integrated into the existing host callback; mounted system appearance
and native theme resolution were exercised. Minor-SDK availability is verified
against public Android metadata and older-runtime fallback tests, not a new Wear
emulator. No new, cloned or headless device was created or launched.

Compact logs, test XMLs, reference availability metadata, public fixture source,
light/dark PNGs, source manifests and delivery JSON are retained at
`/Users/binemmanuel/.codex/tmp/natively-android-colors-2026-12-11/evidence`.
The framework changes remain local. Native SDK changes require a native rebuild
and restart; Dart hot reload alone cannot load the new Kotlin/JNI host.

Final website validation: 381 pages, zero Dartdoc warnings/errors, and all
68,347 local links/search targets checked. The rendered color guide was reviewed.
Task-owned public fixture apps were uninstalled, original appearances restored,
and disposable build/result directories removed; source fixtures and compact
evidence remain. Existing devices stay visible/running; FreshLine was not
reopened.
