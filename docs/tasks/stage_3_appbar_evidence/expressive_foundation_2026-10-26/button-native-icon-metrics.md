# Android native-button icon defaults — 27 October 2026

**Scoped correction approved and implemented; bounded acceptance passes.**
This is an independent follow-up to the implemented typography and AppBar sizing
work. It does not claim the migration or Phase 15 complete.

## Source and controlled method

Branch `phase/15-android-page-transition`, base HEAD
`7f87e526350a1480eda96a5ff3667d83c754dfa9`, with the pre-existing uncommitted
Expressive migration. Changes are not identified by HEAD alone. A local pre-task
SHA-256 inventory of modified/untracked files is retained in
`/tmp/natively-icon-metrics-20261027/baseline.json` (local, not in Git).
The approved v14 changes extend the existing shared button, measurement and native
factory owners. Owner example and Xcode project were excluded and checked
byte-for-byte against that inventory.

[Reproducible native probe](IconMetricsOwnershipProbe.kt) temporarily compiled
under the example's unit-test source set, then removed from that source set.
Run `:app:testDebugUnitTest --tests '*IconMetricsOwnershipProbe'` using Java 17.
The reference constructs ordinary MDC MaterialButton controls independently using
Theme.Material3Expressive.DayNight.NoActionBar and each selected public component
style attribute. Robolectric API 34, native graphics, density 1; text scales
1/1.5/2 and both appearances. A 24-pixel intrinsic reference drawable keeps image
input constant. These are metric/contract observations, not device performance or
visual shape-animation acceptance.

The compared Natively input reproduces today's concrete Dart size/gap output;
expected metrics come from the independent component's public getters. The
probe's fitting values are diagnostic only: its reference text-scaling setup is
not a complete independent equivalent of the v13 font resolver. They do **not**
prove before/after fitting equality or establish another sizing defect.

## Confirmed metrics and cause

| Selected native style | Native icon size / gap, dp | Previous forced size / gap, dp | Cases |
|---|---:|---:|---:|
| TextButton component | 20 / 8 | 24 / 8, 24 / 6, 24 / 4 at scales 1/1.5/2 | 6 mismatches / 6 |
| IconButton standard, filled, tonal, outlined | 24 / 0 | 24 / 0 | 24 matching / 24 |

[Filtered observations](button-icon-metrics.excerpt.log): **2 probe tests pass**,
30 measured configurations, 6 metric mismatches. Matching icon-only values do not
justify forcing them; another selected style/theme may legitimately differ.
These numbers must not become framework tokens.

Before correction, `text_button.dart` resolved the child icon through
`Icon.resolvedSize`, importing the standalone leaf's 24 fallback. It independently
computed the 8→4 text-scaled gap. The former request/cache/encoder used concrete doubles; mounted properties carried
the same values. `makeConfiguredButton` builds the correct themed component, but then
assigns both fields. The retained updater copies those forced effective values
from a freshly built template. Refreshing on brightness cannot recover absence
that was already erased in Dart. Both slots and standalone share these owners.

MDC's public [1.14.0 MaterialButton source](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/button/MaterialButton.java)
provides get/setIconSize and get/setIconPadding; default style resources determine
them. Zero icon size denotes drawable intrinsic dimensions. Public setters can
reapply current independent component metrics on the **same** button. The probe
performs 15 default → custom-metric → clear cycles across five styles and
light/dark/light, retains each background, toggles pressed/disabled and verifies
15 callbacks. This establishes a usable public restoration path; it is not fresh
visible animation evidence. This was the diagnosis-stage probe; the implemented
retained clearing checks are recorded below.

## Approved correction and implemented contract

Owner approved the scoped capability/v14 extension on 27 October 2026.
[Accepted ADR-0037 amendment](../../../adr/0037-button-content-projection-and-native-fitting.md#accepted-amendment--native-default-android-button-icon-metrics-2026-10-27)
and [exact wire contract](../../../FFI_ABI.md#native-default-android-button-icon-metrics--v14)
record independent Android icon-metrics capability **1**, NATM/NATR **14** and
marked mounted semantics. Content-button ABI remains 5 / mapping 3; typography
capability 1 and AppBar capability 1/2 remain independently negotiated.

The shared resolver now retains absent Android icon size and gap. Explicit child
Icon.size still precedes ButtonStyle.iconSize. Explicit size is scaled as before;
absent size carries the icon's own inherited scaling multiplier, applied once to
the native component's default. Cache identity includes optional intent, scale,
capability/context and theme inputs. v14 preserves v13 typography, adds exact -1
metric sentinels plus a length-framed scale trailer, and supports complete nested
button records for AppBar fitting. Legacy records cannot reinterpret absence.

Detached fitting and mounted controls use the same correctly themed factory. It
reads the selected component's public metrics before creating its glyph. The
existing retained-template updater reapplies fresh current defaults on clearing
or theme/style changes, without replacing the button or background. Complete
merged mounted properties are validated before a batch applies; malformed/stale
measurement responses cannot partially populate the cache. Dev transport uses
the same platform-neutral properties and validation. No public spacing API,
copied tokens, renderer, shape copying, replacement, scheduling or scrolling
change was introduced. Standalone Icon and iOS semantics are unchanged.

## Fresh validation — final v14 plus v13 contract

| Check | Result |
|---|---:|
| natively_widgets full suite | 1,029 pass |
| natively_layout full suite | 301 pass |
| natively_ffi full suite | 123 pass |
| natively full suite | 111 pass |
| root test/tool | 34 pass |
| Android host unit suite | 257 pass; no failures/errors/skips |
| Analyze affected Dart packages | no errors/warnings; six existing deprecated-alias infos |
| Generated-project real Dart/JNI input flow | 1 pass, 21.290 s |

[Compact validation excerpt](button-icon-metrics-validation.excerpt.log).
Independent native comparisons cover five component profiles × light/dark × text
scales 1/1.5/2: **30 size/gap/fitting comparisons**. Reference controls are built
independently from public MDC style attributes and equivalent label constraints;
expected values do not call Natively's factory. Five styles × three theme phases ×
five default/explicit/clear states retain the same controls and backgrounds,
including pressed/disabled checks and **75 current callback activations**.

New Dart tests cover all seven constructors, optional/default versus explicit
values, child/style size precedence, icon-local text scaling, retained identity,
capability absence, independent wire goldens, nested bounds, malformed/stale and
mixed-error responses, cache hits/misses/deduplication and atomic cache failure.
The pre-correction independent probe above establishes the default-forcing defect.
One existing static-wire malformed-version test now uses unknown version 15 rather
than newly valid 14; its rejection and bounds requirements are unchanged.

Generated a fresh project through the current CLI, refreshed its SDK/native copy,
and built the separate `native_button_icon_metrics_acceptance.dart` fixture with
the pinned Flutter Zero runtime. MDC **1.14.0**; generated LaunchTheme/NormalTheme
inherit Expressive DayNight.NoActionBar including night resources. Pixel_9_Pro_Fold,
explicit `-s emulator-5554`, API **37**, debug mode, system font scale **1.0**, density
**2.4375**. Native metrics were 49 px icon / 20 px gap at default, 74 px at explicit
30 dp, 88 px at explicit 36 dp, then 49 px after clearing. These rounded pixel
values match independent controls, not hardcoded framework tokens.

The generated live flow checks leading, action and standalone TextButton.icon on
the same mounted controls across light → dark → light; default → 30 dp/400 →
36 dp/700/current callback → clear with partial text-size override → full clear.
Real down/up input verifies native pressed state, disabled suppression and exactly
**117 callback increments** with no stale callback. Full visible horizontal hit
regions are checked; no leading/action cross-activation occurred in this fixture.

![Generated final contract: light, dark, light again; native and explicit metrics](button-icon-metrics-generated.png)

Captures inspected: both glyph and label are visible without clipping in these
three controls, explicit icons grow, clearing restores native size and gap, and
appearance adapts through the mounted theme transitions. These are settled visual
and real-input checks, not a new contrast study, accessibility traversal, frame
performance, overflow-crowding or visible shape-animation recording. Larger text
is covered independently in native fitting tests, not by this live font-scale-1 run.

An initial generated launch failed before tests with a JNI symbol mismatch after
refreshing the SDK copy. Reapplying the CLI's normal generated package-name
substitution to that disposable copy resolved it; the final run above passes.
No production or owner fixture workaround was used. Build logs/raw captures remain
local under `/tmp/natively-icon-metrics-20261027/`; only the compact excerpt and
contact sheet are retained here. No physical-device operation occurred.

## Historical generated-project integration — v13 only

Generated a new project with the current CLI under locally ignored
`tmp/expressive-foundation/icon_metrics_generated`; it contains a fresh SDK/native
copy. Synced its managed assets using the existing CLI asset owner, built the
`native_button_typography_acceptance.dart` fixture with the pinned Flutter Zero
runtime, and built/installed its test APK. Generated dependency is MDC **1.14.0**;
LaunchTheme and NormalTheme both inherit Expressive DayNight.NoActionBar, including
the night resource. JNI exports the existing independent typography capability.

Pixel_9_Pro_Fold, explicit `adb -s emulator-5554`, API **37**, debug build, system
font scale 1.0. `NativeButtonTypographyAcceptanceTest`: **1 passes**, 21.934 s.
Three retained controls (leading, action, standalone), light → dark → light,
native default → explicit 400 → 700/current callback → partial size → clear,
pressed/disabled checks, native background identity, **117 current callback
increments**. [Build/input excerpt](generated-v13-icon-review.excerpt.log).

![Fresh generated-project v13 light and dark](generated-v13-icon-review.png)

The captures were inspected: both appearances render the three controls with
adaptive foregrounds. They are bounded visual evidence, not fresh contrast ratios,
accessibility traversal or icon-default acceptance. Existing valid v13 unit/wire/
cache evidence is reused. This historical generated run closed the previously unverified v13 generation/input
slice; it did not establish the final v14 combined contract.
No physical-device operation occurred. This earlier run is historical; the fresh
combined v14/v13 run above supersedes its final-integration limitation.

## Other default-path findings and remaining validation

- Android unspecified padding remains native-owned; min/max/fixed dimensions are
  explicit constraints/requests, not component tokens. The existing owner-approved
  arbitrary-shape rejection remains, preserving native stateful shapes.
- The factory also sets one-line/ellipsis, content gravity, icon order and disables
  all-caps. These implement existing admitted label/alignment contracts; this
  focused metric comparison does not establish a new unsolicited-design defect
  in them. They were not removed merely because they are assignments.
- No additional confirmed unsolicited metric override is asserted by this probe.
  Fitting differences printed by the probe need equivalent font setup before any
  separate diagnosis; they are not evidence for another production change.
- Fresh optional-metric validation and final generated integration are recorded
  above. No fresh iOS suites, older Android runtime, full accessibility traversal,
  icon-metric-specific RTL/crowded overflow flow or shape-animation video was run.
  Prior valid evidence is reused where those paths were unchanged; these focused
  results must not be presented as complete platform acceptance.
- Generic public Button policy and broader Android/iOS migration gates remain
  separate; no completion claim is changed.

Existing abstractions inspected:
- Shared NativeButton inputs/element, label projection and configuration resolver.
- ConfiguredButtonMeasurementRequest/context, intrinsic service and cache.
- Measurement encoder/decoder/capabilities and mounted mutation validation.
- Android makeConfiguredButton/makeHostedButton, AppBar detached fitting, retained
  template/resource updater and native event routing.

Reason a new abstraction is necessary:
- No new owner/class/service is needed. A separately negotiated capability and
  record version are necessary to distinguish absent metrics from concrete legacy
  values; existing v13 typography fields must not be overloaded.

Ownership analysis:
- Dart owns explicit requests, optional intent, constraints and structural placement.
- Natively owns consistent translation, fitting, caching and retained configuration.
- Native platform owns unspecified component metrics, shapes and interaction.
Platform requirement being satisfied: selected MDC styles supply their own metrics.
Why existing ownership is insufficient: absence is erased before native construction;
restore optional intent, rather than add coordination.

Flutter API verified: reused complete pinned **Flutter 3.47.2** button/Icon inventories.
Intentional deviations: native-owned unspecified hosted component metrics, unchanged
explicit size precedence/scaling, no new public API and no complete Flutter claim.
