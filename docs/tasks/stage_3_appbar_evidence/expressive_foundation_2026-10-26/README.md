# Expressive foundation migration — 2026-10-26

**In progress; not Phase 15 completion or complete visual acceptance.**
The owner approved the MDC dependency/theme migration and subsequently excluded
arbitrary Android button-shape overrides. The owner subsequently approved static
AppBar intrinsic fitting on 2026-10-27; it is implemented and independently tested.
[Fresh results and remaining limits](static-fitting.md) supplement the earlier
foundation evidence below.

## Source and environment

- Base commit: `7f87e52`, branch `phase/15-android-page-transition`, with the
  existing uncommitted migration and owner changes. This evidence describes that
  working source, not a new commit.
- Android Views MDC **1.14.0**,
  `Theme.Material3Expressive.DayNight.NoActionBar`; API 24 project minimum retained.
  MDC's published minimum is API 23. No Android minimum/tooling migration was
  needed for this dependency in the existing project.
- Pixel_9_Pro_Fold, explicitly `emulator-5554`, Android 17 / API 37,
  1080 × 2424, density 2.4375. All results here are **debug emulator** results;
  these are functional/native-animation observations, not device performance.
- App builds use the pinned Flutter Zero runtime ending
  `f98b486b54eb4fa6237be0c29842fd0ef5c76412`, Java 17. No physical devices used.

Primary sources: [MDC 1.14.0 release](https://github.com/material-components/material-components-android/releases/tag/1.14.0),
[setup and Expressive theme](https://github.com/material-components/material-components-android/blob/1.14.0/docs/getting-started.md),
[buttons](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Button.md),
[icon buttons](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/IconButton.md),
[top app bars](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/TopAppBar.md).
The original [design audit](../../../reports/phase_15_design_foundation_audit_2026-10-26.md)
remains the broader requirement/evidence inventory; native construction alone is
not proof of every Expressive design requirement.

## Implemented independent slice

Dependency, day/night themes, component style attributes, native construction and
native fitting now use the same Expressive foundation. The activity uses native
`colorSurface` for its root background. Generated projects copy the maintained
Android integration; source-generation tests and a built generated project check
that path. Existing edge-to-edge/inset owners remain unchanged. No new inset
allocation or system-bar ownership is introduced; this run does not establish
three-button navigation, cutout or every posture acceptance.

TextButton and all four IconButton constructors use official native component
styles. The legacy generic Button remains on its existing mapping pending the
separate public-API decision. Colors, stroke, supported size/style inputs,
callbacks and identity remain under the existing configuration paths.

### Native shape ownership and compatibility

Android `ButtonStyle.shape`, including component-theme, `styleFrom`, `copyWith`
and `merge` inputs, is explicitly **not admitted**. A non-null shape property is
rejected even when its state resolver currently returns null. Native property
and measurement paths reject shape overrides independently; the existing wire
shape/corner fields are reserved zero. iOS shape behavior is unchanged. Native
constructor/style/context distinctions remain; this does not force every variant
into a common shape.

The independent [MDC-only reproduction](ExpressiveShapeProbe.kt) shows why merely
reapplying a saved public `shapeAppearanceModel` is insufficient: the public
static setter replaces the stateful shape, and a saved/fresh public default
restores an outline but not the original state animation. The complete stateful
setter is library-restricted. [Observed API results](shape-public-api.log) and
[comparison capture](shape-roundtrip.png) are retained. This earlier restoration
experiment is superseded by the owner's native-shape-only policy, not accepted
as a static-shape workaround.

A Natively-specific cause also existed: ordinary updates copied a template's
static shape model even without an explicit shape request. That assignment is
removed. Native default shapes/state animations are retained on the same control;
no recreation, restricted setter, custom rendering or animation mechanism added.

The permanent `ExpressiveButtonShapeAcceptanceTest` independently constructs MDC
references for text plus four icon profiles, then compares changing silhouettes
during actual DOWN/UP input across default, color/stroke override, clear, repeat,
dark and light configuration phases. It samples eight frames 35 ms apart. Native
identity, background identity and focus are checked. Each profile receives six
enabled taps, each invoking the current callback once (aggregate counter 60); disabled controls show no activation or shape motion. Reference
shape-change counts are 3,764–3,856 pixels; configured controls remain in the same
observed range. These counts establish changing outlines in this fixture, not
identical motion timing or display-hitch performance. Diagnostic purple tint
isolates silhouettes from ripple; it is not default-palette acceptance.

[Native motion trace](native-shape-motion.log) ·
[Motion comparison capture](native-shape-motion.png).

These are mounted-control configuration-theme updates, not proof of every
Activity recreation path or constructor-profile transition's shape motion.

## Static AppBar fitting

The disposable [independent MDC/Natively comparison source](ExpressiveAppBarProbe.kt)
uses 600 dp width, single-line `Documents`, default text scale, LTR, no explicit
font and no inset dispatch. Both receive EXACT resource-minimum height specs.

| Presentation | Resource minimum after pixel rounding | Independent MDC measured height | Natively outer / inner height |
| --- | ---: | ---: | ---: |
| Medium | 112.000 dp | 116.513 dp | 112.000 / 116.513 dp |
| Large | 120.205 dp | 125.949 dp | 120.205 / 125.949 dp |

[Exact observations](appbar-fitting.log). These are fixture observations, not
replacement constants. The resource dimensions are minimum component heights.
The component's own native title metrics/margins enlarge its measured result;
its title margins are already included. System-inset contribution is **zero** in
this probe and must not be added again to these values.

The original affected configurations were static medium/large AppBars outside the
directly admitted collapsing Scaffold envelope, including wrapped bars. Dart then
allocated 112/120 dp there while MDC asked for more. The existing collapsing
envelope already owns native expanded height and is not the proposed new
measurement path. This probe's positive measurement assertions establish the
mismatch; they do not establish containment acceptance.

[Accepted ADR-0042 amendment](../../../adr/0042-native-appbar-large-titles.md#accepted-amendment--static-expressive-appbar-intrinsic-fitting-2026-10-27)
now implements a content-only native intrinsic result through the existing
cache-first synchronous measurement path. Capability 1 independently selects
v12 AppBar records without upgrading button mapping. No layout suspension,
withheld publication or new resumption mechanism was added. Public leadingWidth
remains rejected; existing nested min/max fields express resolved button sizing.
See [fresh static fitting evidence](static-fitting.md). The measurements above
remain the historical reproduction, not the new sizing constants.

## Earlier foundation validation (before the static fitting extension)

[Selected terminal results and retained failures](validation.excerpt.log).
Full build logs remain local under `/tmp/natively-expressive-*`; they are not
included in Git and are not durable evidence links.

| Check | Actual result |
| --- | --- |
| Shape-policy regressions before correction | 55 passed, 2 failed as expected |
| Focused shape-policy selection after correction | 57 passed |
| Full natively_widgets suite | 1,020 passed |
| Android host unit suite | 237 passed, zero failures/errors/skips in 10 result files |
| Native shape real-input comparison | 1 passed, 69.39 s |
| Hosted leading/actions acceptance | 2 passed, 45 s |
| Earlier AppBar live acceptance selection | **3 passed, 2 failed**; diagnosed below |
| Fresh AppBar acceptance after expectation/settlement corrections | **5 passed**, 60.872 s; rapid flicks and large RTL reached |
| Matched plain-MDC downward-input probes | **2 passed**; native and Natively both admit a finite stop above zero |
| Independent static fitting observation | 1 passed, 2.711 s; mismatch above |
| CLI generated-source tests | 6 passed |
| Generated app debug build | Passed, 24.5 s; managed-asset rebuild 3.5 s |
| Analyze changed widgets/CLI packages | No issues found |
| Root test/tool | 34 passed |

The hosted checks cover all seven existing constructors in both slots, current
callbacks, disabled state, RTL and native overflow at a 320 dp viewport. They
reuse unchanged toolbar semantics; no fresh iOS suite is claimed.

**Earlier failures retained with fresh diagnosis:**

1. `AppBarTitleAcceptanceTest.titleCallbacksDirectionAndImpliedUp`, line 58:
   expected the resource medium height (112 dp), observed about 116.513 dp. The
   independent native measurement confirms that the resource is not the complete
   title-containing height. This test exercises the **collapsing envelope**, not
   the defective static slot. It now compares with a separately constructed plain
   MDC component at the same width (insets excluded) and passes. The production static-slot mismatch was subsequently corrected by the approved
   intrinsic extension; its separate acceptance is linked above.
2. `AppBarCollapseAcceptanceTest.collapsesWithTheListLikeNativeAndroid`, line 165:
   a downward fling settles at 197.333 dp rather than the expected 0. Earlier drag
   and upward-fling assertions passed. The [matched-input follow-up](fling-followup.md)
   establishes that an arbitrary finite fling is not required to reach zero:
   plain MDC and Natively both settled at 397.1282 dp in the slower matched run.
   Actual input duration also differs from nominal requested duration. The test
   now observes settlement and asserts native child-first return/range behavior,
   while retaining its controlled-drag endpoint check. No production scrolling
   code changed. Fresh rapid-flick, large-title RTL/LTR, dark-mode, rotation,
   inset and navigation assertions all pass in the five-test selection. The exact
   earlier 197.333 dp endpoint was not reproduced and is not claimed as such.

### Generated project

The initial raw Flutter build omitted Natively's managed assets and produced
host error -12 on launch. Running the existing asset-sync path, rebuilding and
installing resolved that packaging omission. Real input then produced distinct
leading/action/system-Add callback counts **1 / 1 / 1**, with extras and variant
counts zero. [Generated application capture](generated-hosting.png).
The fixture's generic Button uses its deliberately retained legacy mapping;
this screenshot is integration evidence, not proof that generic Button has an
approved Expressive appearance. Build output warns about future Flutter AGP/Kotlin
support thresholds; no new build-tool migration was silently applied.

## Remaining decisions and acceptance

- Static AppBar capability 1 / v12 is now approved, implemented and verified by the
  fresh checks. This closes the specific static-slot sizing blocker, not complete
  Expressive visual acceptance.
- The downward-fling expectation is corrected with independent native evidence.
  This closes the two specific failed checks, not all AppBar visual/input acceptance.
- Generic public `Button` is exported and used by demo, navigation, forms and
  acceptance fixtures. Removing/internalizing it is source-breaking. Recommend a
  separately approved deprecation/caller migration before internalization; retain
  current semantics meanwhile, without inventing an Expressive default.
- Android default-palette follow-up now passes the bounded independent/native and
  generated-project comparisons in [the contrast report](dark-mode-contrast.md).
  The earlier dark capture forced a light local palette over dark surfaces; the
  separate fixture is corrected. Broader Activity theme recreation, posture,
  system-bar/accessibility and scaling acceptance is incomplete. Existing scoped
  passing evidence is reused, not a complete design-fidelity claim.
- Bounded iOS increased-contrast/large-text toolbar acceptance now passes on
  26.4 and 27.0. Fresh [Reduce Transparency/Motion mixed-toolbar flows](dark-mode-contrast.md#fresh-bounded-ios-accessibility-follow-up) also pass
  separately on both runtimes. Older iOS 16–25 runtime fallbacks and generated-iOS
  runtime acceptance remain unverified. Six CLI generator checks
  verify no legacy-appearance opt-in, not complete generated-iOS behavior.
  No iOS production behavior changed.

## Ownership and abstraction report

Existing abstractions inspected: shared button inputs/element/configuration,
Android button factory/fitting/state/events, native theme/component attributes,
NativelyAppBar and its envelope, IntrinsicMeasurementService/cache/transport,
AppBar element/Scaffold slot and engine publication, CLI project integration.
No new production abstraction is necessary for the implemented shape/theme slice.
The approved static capability extends existing measurement/cache/transport
owners. ADR-0012 supplies the existing synchronous miss semantics; the owner
approved the independent capability and wire extension on 2026-10-27. No new scheduler,
publication gate or scrolling abstraction is necessary.

Dart owns configuration, constraints, structural layout and semantic identity.
Natively owns faithful native configuration translation and explicit rejection.
Android/MDC owns component intrinsic information, native shapes/state animation,
internal toolbar placement, overflow and interactions. The platform requirement
is preserving the actual stateful Expressive configuration rather than replacing
it with a static outline. Existing shape-copying ownership was incorrect; removing
that assignment is sufficient, without additional coordination.

Flutter API verified: existing TextButton/IconButton/ButtonStyle inventories were
rechecked against pinned Flutter **3.47.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviation: Android arbitrary button shapes are explicitly unsupported;
iOS shape semantics and the existing Natively-specific platform configurations
remain. This is not a complete Flutter compatibility claim.

## Restoration and retained artifacts

Disposable probes are removed from compiled test sources; their small sources
are retained here for reproduction. Generated-project fixtures remain locally
ignored under `tmp/expressive-foundation/`; no generated SDK/build products or
raw recordings are included. The evidence folder whitelists logs by exact name.
No owner example edits are part of this change. The owner example and Xcode
changes remain uncommitted; the observed final SHA-1 values are respectively
`2a619e39b4dfd7c344a42865a87b03f482229938` and
`0c63324e31583c0b2e7dfd46d486633a47acbb59`.
No physical-device operation, staging, commit or push occurred. No XCTest devices
were created by these Android runs. Phase 15 remains open.


## Follow-up — native defaults, 27 October 2026

[Native default-sizing checkpoint](native-default-sizing.md) supersedes earlier
standard Dart-selected height and the capability-1-only description. Capability 2
adds standard and pinned-row intrinsic information without changing v12 framing;
capability 1 retains static medium/large. Independent sizing and fresh Android live
checks pass within the recorded scope.

[Button typography correction](button-native-typography.md) records the original
400-versus-native diagnosis separately from the owner-approved capability 1 / v13
implementation and fresh retained-control acceptance. Optional fields now preserve
native defaults; explicit overrides and clearing remain supported. This bounded
result does not settle generic Button policy or complete the migration.

[Native collapsing-title transition](native-title-transition.md) records removal
of the forced SCALE override and the independent MDC comparison, visual clip,
regression-before/after and real list-flow checks. The native theme owns this
animation; no new ABI or scrolling behavior is introduced by that correction.


[Native button icon-metrics correction](button-native-icon-metrics.md) records the
independent finding, owner-approved capability 1 / v14 implementation, regression
checks and fresh generated-project input. It preserves absent size/gap through
measurement and mounted updates. Historical v13 generation evidence remains
separate. This bounded result does not complete the migration or Phase 15.
