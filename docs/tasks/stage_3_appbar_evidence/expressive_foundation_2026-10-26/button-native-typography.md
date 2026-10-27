# Native-default Android button typography — implemented, bounded acceptance

27 October 2026. Owner approved the scoped ADR-0037 amendment on this date:
independent typography capability 1, NATM/NATR v13 and marked mounted-property
semantics. This report supersedes the earlier Proposed/unimplemented status.
The broader Expressive migration and Phase 15 remain open.

## Historical diagnosis — before correction

MDC 1.14.0, `Theme.Material3Expressive.DayNight.NoActionBar`, Robolectric API 34.
An independently constructed `MaterialButton` using AppCompat's
`borderlessButtonStyle` provides the reference. It does not call Natively's
factory or resolver. The configured button is separately constructed through the
production factory, without explicit typography. Both use the same title and
brightness. This is a deterministic native-construction comparison, not emulator
visual acceptance or animation evidence.

| Theme | Independent native weight | Natively weight | Native / Natively size (test pixels) |
|---|---:|---:|---:|
| Light | 500 | 400 | 14 / 14 |
| Dark | 500 | 400 | 14 / 14 |

Letter spacing was 0.00714286 on both. The expected requirement is equality with
the equivalent **current native component**, not a permanent assertion of 500.
[Observations](button-native-typography.excerpt.log) and
[disposable test method](ButtonDefaultTypographyProbe.kt) are retained. To repeat,
insert the method into `StaticAppBarMeasurementTest`, run only that method using
`:app:testDebugUnitTest --tests '*StaticAppBarMeasurementTest.disposableCompareUnspecifiedButtonTypography'`,
then restore the file. The method uses that fixture's existing imports/context.
The diagnostic method was removed and the test file restored byte for byte.

## Confirmed cause and implemented contract

The ordinary Text metrics conversion replaced unspecified button size/weight/style
with 14/400/normal before projection, fitting and mutation emission. Consequently
the native updater correctly refreshed resources on brightness changes but received
an explicit 400 instead of permission to use the current themed component. Null
family also resolved against a generic face instead of the themed component face.
The shared path affected standalone and both AppBar slots. Ordinary Text semantics
are unchanged by this correction.

The existing shared button element now retains optional root and projected-run
metrics for Android capability-1 hosts. Existing explicit style precedence applies
field by field. Omitted root fields resolve from a detached **current themed MDC
component**; omitted run fields inherit that resolved root. The native factory and
retained updater use the same effective font semantics. Partial family, size, weight
and italic overrides preserve other unspecified fields. Scale is applied once.
Clearing refreshes the current default; it does not save a stale previous-theme
font, assign hardcoded 500 or replace the mounted button.

[Accepted ADR-0037 contract](../../../adr/0037-button-content-projection-and-native-fitting.md#accepted-amendment--native-default-android-button-typography-2026-10-27)
and [FFI_ABI v13](../../../FFI_ABI.md#native-default-android-button-typography--v13)
specify the exact boundary. Independent capability 1 selects v13 kinds 1/3;
content-button ABI 5 / mapping 3 and AppBar capability 1/2 remain independent.
Existing widths and bounds are retained. Optional root/run size=0, weight=0,
style=255 and absent family mean native default/inheritance. Mounted Android
properties carry `buttonTypographyVersion: 1`. Unmarked legacy buttons, ordinary
Text and iOS retain concrete validation. Old/mismatched hosts fail explicitly;
this does not silently upgrade their button mapping or AppBar capability.

The same platform-neutral descriptors reach dev and FFI transports. Cache keys
include optional root/run metrics, brightness, scale and existing resource identity;
no omission is canonicalised to 400. Failed batches publish no partial cache result.

Native-source precedent: MDC's [1.14.0 component styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/button/res/values/styles.xml)
and Android's [TextView text appearance API](https://developer.android.com/reference/android/widget/TextView#setTextAppearance(android.content.Context,%20int)).

## Fresh independent checks

Android native suite: **253 pass**, 0 failures/errors across 12 suites. Four new
`NativeButtonTypographyTest` methods compare against independently constructed
MDC controls, not Natively's font resolver. They cover all five existing native
profiles, default → explicit 400 → 700 → clear, repeated light → dark → light,
partial size/family/italic, rich-run inheritance, scales 1/1.5/2, effective native
fitting, wire/mounted equivalence, nested AppBar records and stale contexts.
Retained update assertions protect control/background/state-animator identity and
current callbacks. Host tests protect atomic marker validation and ordinary Text.
These are functional/metric assertions, not a fresh visual measurement of native
shape animation or focus traversal.

Independent Dart wire bytes cover v13 root/nested records, malformed boundaries,
legacy/capability rejection and invalid response version/serial/flags/dimensions.
Cache tests cover native-default versus explicit keys, hits, deduplication and
atomic failure. Shared projection tests cover partial/explicit/cleared typography
and dev mutation values without changing iOS behavior.

| Fresh check | Result |
|---|---:|
| natively_layout | 299 pass |
| natively_ffi | 119 pass |
| natively_widgets | 1,027 pass |
| natively | 111 pass |
| root test/tool | 34 pass |
| Android host unit suite | 253 pass |
| Affected-package analysis | 0 errors/warnings; 6 existing deprecated alias infos |
| Real Dart/JNI mounted typography flow | 1 pass, 21.23 s |

## Live input and visual evidence

Pixel_9_Pro_Fold AVD, **emulator-5554**, API 37, folded 1080 × 2424 viewport,
debug pinned Flutter Zero build; MDC **1.14.0** Expressive Light/Dark NoActionBar.
Separate `lib/native_button_typography_acceptance.dart` fixture; owner example
unchanged. `NativeButtonTypographyAcceptanceTest` drives real touchscreen events
through leading TextButton, action TextButton.icon and standalone TextButton.
All use the shared path; this is not a claim that all seven constructors were
newly exercised live.

Three cycles run on the same mounted controls across light → dark → light:
native default → 400 → 700 → size-only 19 → clear. Independently constructed MDC
buttons provide current native typography/color expectations. The observed default
weight is 500, explicitly requested weights are 400/700; size-only leaves native
weight/italic unchanged. The requirement is agreement with the native component,
not a permanent 500 constant. Background/control identity is retained, pressed
state is observed, disabled taps do not activate, and callback replacement invokes
the current callback exactly once: **117 callback increments** in total.

[Close-up comparison](button-native-typography.png) shows native light, native
dark, explicit 700 and cleared light on those mounted controls. Inspection confirms
visible text-weight changes and readable default labels in both themes. This is
not a new contrast-ratio audit; reuse the separate [palette evidence](dark-mode-contrast.md).
[Selected observations and validation](button-native-typography-validation.excerpt.log)
retain the successful run only. Full local logs/build outputs are under
`/tmp/natively-typography-20261027` and `/tmp/natively-typography-live-visual.log`;
these local artifacts are **not included in Git**. Screenshots are resting-state
captures after release; no pressed-animation timing claim is made.

Reproduce: build the separate Dart fixture with the pinned runtime, install that
APK plus the example's instrumentation APK, then run
`NativeButtonTypographyAcceptanceTest#nativeDefaultsOverrideClearAndThemesOnRetainedControls`
with explicit emulator serial. Running it with another fixture is invalid.
The test restores the starting system night-mode setting.

## Ownership, scope and remaining limits

Existing abstractions inspected: shared button inputs/element, label projection,
button-specific metrics, measurement service/cache/codec, native themed factory,
retained updater, resource invalidation and state/event paths.
Reason a new abstraction is necessary: **none**. The approved independent
capability versions existing boundaries; it is not a renderer, scheduler or public
button abstraction.

Ownership analysis: Dart carries explicit configuration, constraints and identity;
Natively preserves optional intent consistently; MDC owns unspecified typography,
shapes, rendering and state animation. Existing ownership was sufficient; converting
absence into concrete defaults violated it. No interaction ownership changes.

Flutter API verified: reuse the full pinned **Flutter 3.47.2** button/style audit.
Intentional deviation: unspecified typography follows native components, not
Flutter's theme tokens. Constructor APIs and explicit precedence are preserved.
No complete Flutter compatibility claim.

No fresh physical-device, older-Android, generated-project v13 runtime, full iOS,
focus-traversal or new native-shape-animation recording is claimed. Existing native
shape/theme acceptance remains separate evidence; this change retains those owners.
Generic public Button policy, broader platform acceptance and generated-iOS gaps
remain open. Native AppBar dimensions are recorded independently in
[native-default-sizing.md](native-default-sizing.md). No claim that this slice
completes the migration or Phase 15.

No staging, commits, pushes or physical-device operations. Owner example and Xcode
files match their starting hashes. Disposable diagnostic code was restored;
retained fixture/tests are reproducible acceptance assets rather than probes.
