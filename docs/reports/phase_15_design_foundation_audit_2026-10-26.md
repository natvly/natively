# Phase 15 design-foundation audit — 26 October 2026

**Informational audit and correction proposal; not an amendment or implementation approval.**

Source reviewed: `7f87e52`, including accepted toolbar work `0060a72`, button
separation `10e5372` and image correction `7f87e52`. The owner's uncommitted
`examples/counter/lib/icon_button.dart` and Runner Xcode project were inspected as
context and left unchanged. No production code, normative specification or
accepted decision was changed. Phase 15 remains open.

## Verdict

**Phase 15 is not ready for Liquid Glass / Material 3 Expressive acceptance.**

- **Android has a confirmed foundation mismatch.** It ships MDC 1.13.0 with ordinary
  Material 3 themes and older top-app-bar styles. This is not an Expressive
  implementation. Current Android Views support provides a concrete migration
  path; Expressive is an original requirement, not an optional new ambition.
- **iOS has real, substantially validated UIKit Liquid Glass implementation**, not
  merely an approximation based on screenshots. The retained 26.4/27.0 evidence
  establishes particular button, toolbar, foreground and presentation behaviors.
  It does not establish complete Phase 15 accessibility, fallback, generated-app
  or surface acceptance.
- The minimum theme foundation is intentionally much smaller than the complete
  phase. Its approved deferrals are legitimate staging decisions. They cannot
  support a claim that the design-system foundation or the whole phase is done.

No new runtime probe was necessary for this audit: source, official availability
information and retained visuals resolve the implementation-relevant questions.
This report does not infer fresh test passes, physical-device performance or
owner visual acceptance from historical results.

## Authority and original intent

| Source | What it establishes | What it does not establish |
| --- | --- | --- |
| Original roadmap at `a6a4432`, `docs/ROADMAP.md:1020–1075`; current [roadmap](../ROADMAP.md), lines 1600–1698 | One Phase 15 owns the theme foundation, optional Scaffold, Android Material 3 Expressive and iOS Liquid Glass. Stage 3 includes native appearance, interaction, variants and feedback. | Ordinary Material 3 was not named as an equivalent end state. |
| [Stage 1 record](../tasks/phase_15a_theme_foundation_preimplementation.md), lines 31–109, 265, 326–345 | Approved finite theme tokens, explicit consumption, scalar text scaling and bounded environment signals; larger role/type/shape catalogues deferred. | Not approval of a full theme catalogue or system-wide design compliance. |
| [ADR-0037](../adr/0037-button-content-projection-and-native-fitting.md), native-first/button sections; [ADR-0038](../adr/0038-adaptive-native-icons.md), lines 709 onward | Native fitting, explicit iOS configuration, contextual toolbar defaults, shared button hosting, overflow and later visual corrections were progressively approved. | Passing one control matrix does not validate every native appearance or all of Phase 15. |
| [ADR-0042](../adr/0042-native-appbar-large-titles.md), lines 176 and 412–449 | Android Stage 2 uses MDC's collapsing envelope and nested scrolling. Its finite style scope explicitly retains MDC 1.13 and excludes an Expressive upgrade. | This is an approved slice limitation, not an owner waiver of the roadmap's Expressive foundation. Changing those styles now needs an amendment, rather than silently overriding this decision. |
| [Master task record](../tasks/stage_2_native_app_bar_api_preimplementation.md), checkpoints from lines 2848–3527 | Leading, large titles, geometry, hosting, shared styling, native overflow, dimming, separation and image work have separate evidence and limits. | Historical “acceptance complete” statements, such as the October 21 matrix near line 1411, are local to their recorded slice. |

Owner requirements are the roadmap foundations and recorded approvals. The
assumption “MaterialButton or Toolbar means Expressive” is not an approved
requirement or a valid acceptance argument. Equally, “every iOS surface must be
glass” is not an Apple requirement and is not proposed here.

## Official references and availability

References below were checked for this audit. Version-tagged MDC documentation
is used to distinguish the shipped library from current capabilities.

| Key | Primary source | Relevant boundary |
| --- | --- | --- |
| M1 | [MDC 1.13.0 release](https://github.com/material-components/material-components-android/releases/tag/1.13.0) | Expressive themes/styles moved to 1.14. Some new component classes in 1.13 do not make an ordinary Material 3 theme Expressive. |
| M2 | [MDC 1.14.0 release](https://github.com/material-components/material-components-android/releases/tag/1.14.0), [getting started](https://github.com/material-components/material-components-android/blob/1.14.0/docs/getting-started.md) | Stable Views Expressive implementation and Expressive theme entry points. Release minimum SDK is 23; Natively's resolved minimum 24 meets that floor, but that alone does not prove build/runtime compatibility. |
| M3 | [Views common buttons](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/CommonButton.md), [icon buttons](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/IconButton.md) | Expressive resources provide size/shape/state options and button grouping. These are supported native options, not a mandate to expose every option or group every button. |
| M4 | [Material app bars](https://m3.material.io/components/app-bars/), [Views top app bars](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/TopAppBar.md) | Expressive flexible medium/large variants replace deprecated older medium/large styles. Their geometry and title treatment require a real mapping review. |
| M5 | [Material motion](https://m3.material.io/styles/motion), [typography](https://m3.material.io/styles/typography/applying-type) | Expressive motion guidance is not identical to ordinary ripple feedback. Motion tokens' availability in Views does not mean they are integrated into Views components; Compose defaults must not be attributed to Views. |
| A1 | [Apple HIG materials](https://developer.apple.com/design/human-interface-guidelines/materials), [adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) | Glass belongs to the control/navigation layer over content. Standard controls adopt the new design with the current SDK, but interfering custom backgrounds and accessibility behavior still need review. |
| A2 | [WWDC25: Build a UIKit app with the new design](https://developer.apple.com/videos/play/wwdc2025/284/), [UIToolbar](https://developer.apple.com/documentation/uikit/uitoolbar) | UIKit has its own glass/button/bar APIs. SwiftUI modifiers are not a specification of a UIButton or UIBarButtonItem mapping. |
| A3 | [WWDC25: Design foundations](https://developer.apple.com/videos/play/wwdc2025/356/), [HIG color](https://developer.apple.com/design/human-interface-guidelines/color), [accessibility testing](https://developer.apple.com/documentation/accessibility/testing-system-accessibility-features-in-your-app) | Content/chrome separation, adaptive color and testing with system accessibility settings matter alongside resting screenshots. |

In particular, an absent Views equivalent is an availability limitation to
record, not permission to invent rendering or a new interaction engine. Conversely,
the existing Views Expressive theme/button/app-bar resources are available paths,
not Compose-only features to defer indefinitely.

## Shipped configuration and generated projects

| Area | Checkout evidence | Assessment |
| --- | --- | --- |
| Android dependency | `examples/counter/android/app/build.gradle.kts:91`: `com.google.android.material:material:1.13.0` | Confirmed ordinary-M3 baseline; M1/M2 distinguish it from current Expressive. |
| Android SDK/toolchain | App delegates SDK values to pinned Flutter Zero; its `FlutterExtension.kt` resolves compile/target 36, min 24. Example settings use AGP 9.1.1 and Kotlin 2.4.0. | Do not report an Expressive migration as a min-SDK blocker. Dependency integration still requires validation. |
| Window themes | `examples/counter/android/app/src/main/res/values/styles.xml` and `values-night/styles.xml`: platform Light/Black NoTitleBar, transparent system bars | These window themes alone neither enable nor disprove component styling: native factory contexts must also be audited. System-bar contrast needs separate acceptance. |
| Component themes | `NativelyMeasurementHost.kt:145,157`; `NativelyAndroidHost.kt:3122,3143,3222`: `Theme_Material3_DayNight_NoActionBar`, including an exact old text-button-resource assertion | Confirmed non-Expressive theme throughout the principal fitting, construction and AppBar paths. A root XML edit alone would be insufficient. |
| iOS SDK and targets | Xcode 27.1; `native/ios/Package.swift:7` declares iOS 16. Counter Runner deployment entries remain iOS 15 (`project.pbxproj:403,532,584`). New APIs are availability gated. No compatibility-design opt-out key was found. | Current SDK can expose Glass; availability gates do not prove older-OS acceptance. Align/document the effective minimum: the app/package metadata currently disagree. No iOS 15 runtime failure is asserted here. |
| Generated projects | `packages/natively_cli/lib/src/commands/create.dart:72–110` copies matching example iOS/Android and native sources, then adjusts project identity | The same dependency/theme foundation reaches generated projects. There is no independently enabled Expressive template. Fresh generated-app acceptance of the eventual migration remains necessary; source copying is not a runtime smoke test. |

Paths without a prefix above refer to
`native/android/src/main/kotlin/com/natively/android/`, except explicitly named
files. The owner’s working Xcode changes were not rewritten to resolve targets.

## Button inventory and defaults

The complete implemented constructor inventory is **seven**, not seven button
families: `Button`, `TextButton`, `TextButton.icon`, `IconButton`,
`IconButton.filled`, `IconButton.filledTonal`, `IconButton.outlined`.
There are no public `FilledButton`, `ElevatedButton` or `OutlinedButton` families
to audit as implemented. See [API_FIDELITY](../API_FIDELITY.md), lines 1229–1478
and 1880–1955, and [SUPPORTED_SURFACE](../SUPPORTED_SURFACE.md), lines 1245 onward.

| Constructor | Current native default and hosting | Foundation finding |
| --- | --- | --- |
| `Button` | Natively-specific foundational button; standalone Android path creates `android.widget.Button` (`NativelyAndroidHost.kt:4996`); shared configured hosting is available in bars. iOS uses its existing UIButton path. | Legacy standalone Android default is not an Expressive Material button. Its finite tight-size public contract must be preserved or explicitly revised during migration. |
| `TextButton`, `TextButton.icon` | Configured MaterialButton with old text-button style on Android. iOS standalone defaults remain distinct from toolbar content; hosted default image/text uses adaptive native toolbar foreground. | Android needs Expressive theme/resource mapping, not replacement with a filled variant. iOS recent corrections are scenario-verified. |
| Four IconButton constructors | Android selects ordinary/filled/tonal/outlined Material icon-button attributes. iOS standalone effective defaults use glass/prominent glass on 26+, with accepted native fallback; hosted simple filled uses semantic prominent bar items. | Preserve constructor distinctions. Android needs Expressive resources/states; iOS must retain circular compatible system hosting and configured fallbacks for genuinely requested features. |

The independent public widgets now reuse the existing shared internal owner
without `IconButton extends TextButton` (`10e5372`). None of the corrective work
below requires reopening that refactor.

### Compact Android audit matrix

Status meanings: **verified** is scoped to cited evidence; **implemented but
unverified** means broader acceptance is missing; **mismatch** is established by
source/guidance; **unavailable** names a native-stack gap; **explicitly deferred**
requires an actual recorded scope decision, not merely absence of code.

| Phase requirement / source | Official guidance/API | Current implementation/theme | Tests and visual evidence | Status | Smallest correction / decision |
| --- | --- | --- | --- | --- | --- |
| Expressive foundation — roadmap 1609,1654–1672 | M1/M2: 1.14 Expressive themes | 1.13 and ordinary M3 contexts, including measurement factory | Existing tests assert old resources; no Expressive acceptance fixture | **Mismatch** | Approve dependency/theme amendment; migrate all construction/fitting contexts and generated source together. |
| Seven constructors: shapes, size, typography, colors and states — Stage 3; ADR-0037/38 | M3 native button/icon resources and state behavior | MaterialButton profiles preserve variants, but `NativelyMeasurementHost.kt:181–245` explicitly assigns icon size, typeface, text size, padding and optional shape/colors. Legacy Button is a platform Button. | Native/unit and Fold seven-constructor hosting/interaction evidence; no reference comparison to Expressive resources | **Mismatch** for foundation; **implemented but unverified** for Expressive metrics/feedback | Review omitted vs explicit defaults before migration; preserve explicit configuration and matching measured/rendered metrics. Decide legacy Button's Material default without inventing new families. |
| AppBar leading/actions, large titles, collapse — ADR-0041/42, Stage 3 | M4 flexible app bars; native Toolbar menus | AppCompat Toolbar in ordinary M3 context; old medium/large attrs and 64/112/152 geometry (`NativelyAppBar.kt:40–85`). Native nested-scrolling envelope is approved. | Fold collapse, RTL, font scaling, leading/up and later crowded real-input evidence | **Mismatch** for Expressive appearance; existing collapse behavior **verified** within fixtures | ADR-0042 migration of style/metric mapping, including Dart body sizing guard. Retain accepted envelope/nested-scroll ownership; do not simply rename old bars “Expressive.” |
| Action order, grouping, overflow, current events — ADR-0038 | Native Toolbar placement and IF_ROOM; Expressive grouping is a separate component option | IF_ROOM and primary-callback menu state; iOS-only grouping does not become an Android connected-button group | `shared-styling-followup.md`: 320 dp LTR/RTL input closes demonstrated overlap/wrong-target defect | **Verified**, bounded; Expressive appearance **unverified** | Reuse crowded case after migration. Do not add aggregate allocation, force iOS grouping or expose optional native groups by implication. |
| Theme roles/type/shape/spacing and adaptive appearance — roadmap Stage 1 | M2/M3/M5; role and type hierarchy | Finite ThemeData; explicit tokens only. Native resource defaults coexist with explicit 14-point/scalar text contract | Stage 1 theme evidence, fontScale 2.0 AppBar checks; historical screenshots are not Expressive or exhaustive accessibility proof | **Explicitly deferred** catalogue; **implemented but unverified** complete phase | Specify finite remaining token/default policy and native mapping; retain approved explicit overrides. Text-scaling policy changes require approval, not an incidental theme upgrade. |
| Motion and interaction — roadmap 1667–1672 | M5: distinguish Views tokens from integrated component motion | Existing native ripple/state/nested-fling behavior; no verified phase-wide Expressive motion mapping | Touch/long-press/focus/collapse tests protect interactions, not Expressive spring acceptance | **Implemented but unverified** feedback; some automatic motion integration **unavailable in current Views components** | Validate what 1.14 supplies. List remaining interaction-specific gaps. Do not import Compose behavior or add a generic spring engine. |
| Scaffold, surfaces, insets and system bars — roadmap 1629; 15B–E | M4 native chrome plus Android window/inset APIs | Dart composition; explicit background → Theme token → no override. Native collapsing exception has stable Dart body dimensions. Window bars are transparent. | Scaffold/keyboard/rotation and envelope geometry evidence; current Expressive/system-bar contrast matrix absent | Existing finite composition **verified**; full design acceptance **implemented but unverified** | Preserve layout/insets, test generated host in light/dark and supported navigation modes, then specify surface defaults if missing. Do not paint glass or a Material component over every Scaffold. |

### Compact iOS audit matrix

| Phase requirement / source | Official guidance/API | Current implementation/theme | Tests and visual evidence | Status | Smallest correction / decision |
| --- | --- | --- | --- | --- | --- |
| Liquid Glass controls and variants — roadmap; ADR-0037/38 | A1/A2: UIKit button configurations, native sizes and feedback | `NativelyMeasurementHost.swift:139–145,225–317`: effective appearance, UIKit glass/prominent/clear variants under iOS 26 gate; native older fallbacks; explicit point-size/weight/state configuration | 26.4/27.0 variant, fitting, pressed/disabled and foreground regressions; retained visual comparisons | **Verified** for recorded cases; full phase **implemented but unverified** | Preserve mapping. Consolidate admitted defaults/explicit overrides and settings acceptance rather than redesign from SwiftUI screenshots. |
| Leading/actions, shared glass and prominence — ADR-0038/41 | A2 native items, custom configured content, grouping/overflow | Simple compatible filled icons use prominent system items; explicit styles may require configured hosting. Bar-owned vs button-owned surfaces remain distinct. | `filled-hosting-consistency-ios264.jpg`, dimming follow-up and reference sources; implicit/explicit circular house-item evidence | **Verified**, bounded | Preserve `0060a72` and later corrections. Recheck after relevant changes only; arbitrary composed labels/narrow large-text ink containment are not universally certified. |
| Foreground, theme changes, presentation and state — ADR-0038 precedence | A1/A3 adaptive materials/colors and native dimming | Hosted adaptive plain foreground; prominent input resolution; state palette and title/image transformers. Explicit shared foreground overrides independent content colors as approved. | `presentation-dimming-followup.md`: same-mounted light→dark→light and sheet/input flows on both runtimes with independent UIKit references | **Verified** for fixture; arbitrary explicit colors remain bounded | Retain native runtime differences. Exact image/title displayed RGB equality is not promised; do not normalize legitimate UIKit dimming. |
| Expanded/collapsed titles and content relationship — ADR-0042 | A1/A2 native large titles and scroll-edge treatment | UIKit navigation controller owns chrome; `NativelyPageNavigation.swift:161` retains native scroll-edge appearance rather than a custom glass imitation | Large-title direction/initial-layout/touch evidence on 26.4/27.0; title scaling is not fully certified at every accessibility size | **Verified** core behavior; broader accessibility **implemented but unverified** | Focus long-title, largest supported text and inset/scroll-edge acceptance. Preserve primary-scroll association and status-return corrections. |
| Scaffold, sheets and surfaces — roadmap Stage 2; ADR-0040/42 | A1/A3: content backgrounds vs glass navigation, native sheet geometry | Structural Scaffold; native system backgrounds, native sheets/detents and per-sheet navigation containment; no blanket glass background | Sheet chrome/dismissal/dimming and bounded recovery interruption evidence | **Verified** finite scope; recovery limits remain as recorded | No new navigation machinery. Retain documented interruption limits, confirm surface/inset behavior under accessibility appearance settings. |
| Accessibility and fallback — roadmap 1616–1624,1687; Stage 1; ADR-0038 | A1/A3: Reduce Transparency, Increase Contrast, Reduce Motion, Dynamic Type | Existing native controls plus contrast/motion signals; linear text scale is intentional. No Dart Reduce Transparency field is evidence of an absent signal, not proof UIKit ignores the setting. Explicit glass/grouping requires numeric iOS 26 capability; directional symbols 16–25 remain unverified. | Detailed visuals are 26.4/27.0; Stage 1 motion signal evidence is not a full live-settings sweep | **Implemented but unverified** accessibility/fallback; broader theme-role catalogue **explicitly deferred** | Run focused actual-setting transitions and older-OS acceptance where available. Document availability honestly; do not claim failing behavior without observation. Align effective deployment minimum. |

## Other Phase 15 scope: implemented versus deferred

`Scaffold` is an optional Dart composition widget, not a UIKit or MDC component.
Its generic appBar/bottomNavigationBar/FAB slots do not themselves admit a native
tab bar, navigation bar, navigation rail or FAB API. Phase 15C's floating placement
is not evidence of an Expressive FAB implementation. Do not add missing families
to the seven-constructor validation inventory.

The roadmap names loading/content, tab/bottom bars and other **admitted** adaptive
controls. Their absence must remain classified against the API inventories and
named later slices; not every optional M3 illustration is a Phase 15 requirement.
The remaining admission inventory itself is unfinished work before phase closure.

Navigation transitions/back correctness remain Phase 14 responsibilities
(`ROADMAP.md:1674–1677`); this audit does not demand new navigation coordination to
achieve a material aesthetic. Sheet chrome is relevant because it is admitted
Phase 15 presentation. ADR-0036's proposed keyboard-animation work is not silently
approved by this audit. ADR-0018/0043 scrolling scope, pending-coordinate mapping,
the viewport layout-boundary fix and image-cache correction are preserved.

## Evidence inspected and its limits

Retained visuals were opened, rather than relying only on pass summaries:

- [Presentation/dimming iOS 27 comparison](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/presentation-dimming-ios27.jpg): both slots, default and explicit inputs, sheet/appearance/state phases, separate UIKit references.
- [Filled hosting iOS 26.4 comparison](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/filled-hosting-consistency-ios264.jpg): compatible circular implicit/explicit prominent items and transitions.
- Earlier toolbar-context/variant montages and `android-crowded.png` in that folder were inspected as **superseded diagnostic evidence**, not as current accepted visuals. Later correction reports govern their disposition.
- [Stage 1 Android system-dark capture](../tasks/phase_15a_evidence/theme_demo/android-system-dark.png): explicit finite-theme fixture, not an Expressive acceptance oracle or proof of a current universal system-bar defect.

Reports reused include the [dimming follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/presentation-dimming-followup.md),
[shared styling/IF_ROOM follow-up](../tasks/stage_3_appbar_evidence/button_hosting_2026-10-25/shared-styling-followup.md),
[Android collapse evidence](../tasks/stage_3_appbar_evidence/android_collapse_stage2_2026-10-24/README.md)
and [Stage 1 theme evidence](../tasks/phase_15a_evidence/theme_demo/README.md).
The dimming record reports five focused native checks and a same-mounted
real-input flow on **each** iOS runtime. It expressly does not claim a fresh full
suite, Android or physical-device result. Earlier Android collapse limits must
be read alongside later closures: dark/live style checks were followed up, while
the fixture did not establish every IME, cutout, folded-posture, three-button or
predictive-back combination. Unsupported envelope compositions remain explicit
rejections, not unreported visual support.

No capture here proves universal ink containment, all accessibility settings,
release frame pacing or a generated project's runtime behavior. No unrelated
passing suite was rerun and no simulator, emulator or physical device operated
during this audit.

## Prioritized findings and bounded correction plan

### 1. Android foundation migration — confirmed mismatch, highest priority

**Owner decision required:** approve an ADR amendment for MDC 1.14.0 and the
appropriate Expressive native themes, in place of the finite 1.13 scope. A
third-party dependency change and any public default/metric change must be
explicitly recorded. Search/extend the current factories; do not introduce a
parallel renderer or theme engine.

Acceptance: measurement, native construction, AppBar/envelope and generated
projects use consistent approved resources. Characterize all seven constructors
with omitted versus explicit styling, selected/disabled/pressed/focus behavior,
light/dark transitions, RTL and text scaling. Compare native reference controls
at the actual dependency version. Preserve state, fitting, hit regions and event
identity; an updated resource-name assertion is not visual acceptance.

### 2. AppBar Expressive mapping — confirmed mismatch with approved old slice

**Owner decision required:** map `titleSize.standard/medium/large` to supported
Expressive Views bars and resolve changed native metrics through ADR-0042.
Old 64/112/152 allocations must not accidentally survive as new-design claims or
silently diverge between Dart and Android. Explicit title styling remains
meaningful; optional subtitles/search are not added by this migration.

Acceptance: independent expanded/collapsed measurements match the actual
Dart-requested body dimensions; retained body identity; one native title;
leading/up/actions and IF_ROOM overflow with correct targets/current callbacks;
RTL, long labels, large text and narrow viewport. Preserve approved native
nested-scroll ownership. No aggregate allocation or custom overflow subsystem.

### 3. Legacy Button and finite theme completion — source-established gaps

**Owner decisions required:** whether the legacy standalone Button acquires a
Material native default within its existing tight-constraint contract; and the
smallest remaining theme role/type/shape/spacing policy needed by the admitted
controls. Document semantic consequences rather than retaining platform Button
solely because its tests pass. Do not invent missing Flutter button families.

Acceptance: native defaults survive when not explicitly overridden; explicit
colors, content size/weight, state palettes and clearing remain effective.
Measurement/rendering share typography. Resolve future text-scaling semantics
separately if they change the accepted scalar contract. A full Flutter ThemeData
replica is neither required nor proposed.

### 4. iOS and cross-platform acceptance completion — missing validation

Retain the accepted UIKit mappings and existing visual evidence. Add focused
actual-setting tests for Reduce Transparency, contrast, motion and accessible
text sizes, including same-mounted changes, plain/prominent controls, sheet
presentation and scroll-edge chrome. Verify generated-project defaults once per
platform. Resolve the iOS 15/16 metadata discrepancy through an explicit minimum
support decision. Older-version behavior remains unverified where no runtime is
available; do not invent a failed fallback or claim its acceptance.

Acceptance: UIKit's own reference is the comparison for dimming, reduced effects
and press feedback. Native differences do not need artificial equalization.
Exercise Scaffold background/inset/system-bar composition without changing
structural ownership. Preserve recent circular hosting, foreground, overflow,
image and scrolling corrections.

### 5. Motion and remaining component classification — bounded follow-up

Separate native feedback supplied by Views/UIKit from unavailable automatic
Expressive motion integration. Before promising additional motion, identify an
actual interaction, its public native API and ownership; require a separate
decision for any new machinery. Inventory remaining Stage 3 controls as
implemented, deferred to a named slice or not admitted. Do not make optional
shape/grouping examples universal defaults or require a new component merely
because it appears on the design site.

## Claims requiring documentation correction after review

- `SUPPORTED_SURFACE.md:112,367,429` still globally calls Liquid Glass unsupported
  or deferred. Later accepted entries implement it. Replace those stale global
  summaries with scoped status and runtime limits; do not erase Stage 1's valid
  “not admitted by this slice” qualification near line 667.
- `ROADMAP.md:1602–1607` understates later approved Stage 2/3 work as proposals.
  Update the summary to index the later accepted slices while retaining **IN
  PROGRESS** and the unmet Expressive/acceptance gates.
- ADR-0042's explicit 1.13 style limit is accurate history and still binding;
  amend it upon owner approval, rather than retroactively calling old M3
  Expressive. Historical matrix completion and external-review commit counts
  are not phase-wide design acceptance.
- Keep the existing intentional Flutter deviations: native toolbar presentation,
  overflow menu appearance, finite label grammar, scalar scaling and
  platform-specific style precedence. Neither “matches Flutter” nor “native
  therefore compliant” is established by this audit.

Normative files were deliberately left unchanged pending review.

## Ownership, abstractions and API-fidelity report

Existing abstractions inspected:
- Theme/ThemeData, TextButtonTheme and root environment propagation.
- Shared button inputs, content projection, configuration, fitting and state/event owners.
- Android themed factories, NativelyAppBar, collapsing envelope and native menus.
- UIKit button configurations, system/custom bar-item hosting, grouping and menu representation.
- Scaffold layout/inset owners, native navigation chrome and generated-project copying.

Reason a new abstraction is necessary:
- None established. First correct dependency/resources and existing mappings;
  any additional component or motion owner needs its own demonstrated requirement.

Ownership analysis:
- Dart owns public requests, immutable configuration, semantic identity and
  structural layout except documented native chrome exceptions.
- Natively owns capability validation, consistent configuration/measurement
  translation, native identity and event routing.
- Native platform owns control internals, material compositing, active press/
  focus/dimming, toolbar placement/overflow and admitted native collapse.

Platform requirement being satisfied: selected native design resources and
their supported appearance/interaction must actually be active and validated;
the presence of native classes alone does not establish this.

Why existing ownership is insufficient: it is sufficient for the principal
corrections. Android's selected dependency/theme/default mapping is behind the
intended foundation. That does not justify new synchronization, layout or
rendering ownership.

Flutter API verified: reused the complete current Button/TextButton/IconButton,
AppBar, Scaffold and theme inventories, with source checks of the seven
constructors and the accepted independent public widget structure.
Flutter baseline: 3.47.2, `d3b14c876900e553bc736ca19295fc09e3853e8e` (Dart 3.13.2).
Intentional deviations: existing finite native semantics and Natively-specific
iOS/title/theme APIs remain as recorded. No new API, full Flutter design
compatibility claim or public capability is admitted by this report.

The next action is owner review of the migration/default decisions above, then
a bounded correction slice and its native-reference acceptance. This audit does
not authorize production implementation or Phase 15 closure.
