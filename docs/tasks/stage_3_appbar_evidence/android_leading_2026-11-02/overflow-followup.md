# Android overflow contrast — corrected before leading commit

2026-11-02. **The confirmed default-color defect is fixed.** The approved sibling
leading mapping remains intact. The bounded combined Android leading/overflow
slice is ready for commit review; no commit, staging or push was performed.
This is not Phase 15 or complete accessibility/platform acceptance.

## Confirmed cause, including baseline

`d8bf40b` already constructed `MaterialToolbar(ContextThemeWrapper(themed, 0))`.
Android's zero theme argument selects a default theme; it is not a transparent
wrapper. In this hierarchy it displaced the Expressive popup text appearance.
The ordinary assembly used the same zero-style pattern. In addition,
`refreshTheme` refreshed the retained Toolbar construction theme only for
integrated search, leaving ordinary popup presenters with stale defaults.
The leading sibling change exposed the problem, but did not introduce it.

The original [failed dark capture](application-overflow-observation.png) is
preserved. Its enabled Save is almost the same darkness as its popup. The
independent MDC control resolves readable native text without any Natively color
projection. Menu title construction is a plain semantic label; no unsolicited
foreground span is injected by this path. Button foreground/background overrides
are applied to the visible configured control through existing button owners,
not copied to the native overflow label.

Primary API/source references: [Android ContextThemeWrapper](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/view/ContextThemeWrapper.java),
[Resources.Theme.setTo](https://developer.android.com/reference/android/content/res/Resources.Theme#setTo(android.content.res.Resources.Theme)),
[MDC 1.14.0 AppBar styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/res/values/styles.xml).
The cross-Resources theme-copy experiment lost AppCompat attributes and failed
menu inflation; it is not retained as the correction.

## Exact incremental production/test inventory

| File | Overflow follow-up responsibility |
| --- | --- |
| `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt` | Pass the actual Expressive context to MaterialToolbar; return the ordinary theme context without a zero-style wrapper; refresh retained popup context on existing brightness invalidation. Rebase and apply native theme/overlay style IDs within its Resources, including MaterialToolbar's public AppCompat overlay. |
| `examples/counter/android/app/src/test/kotlin/com/natively/android/StaticAppBarMeasurementTest.kt` | Two permanent regressions: independent cold-dark popup defaults and standard/medium/large retained light → dark → light native state-list equivalence, preserving Toolbar/menu/leading identity. |
| `overflow/application/main.dart.txt`, `OverflowAcceptanceTest.kt` | Dedicated full-Dart fixture and pointer-input driver for native overflow, explicit/partial/cleared visible styling, updates, disabled state and RTL. |
| `overflow/reference/*` | Minimal independently constructed MDC 1.14.0 controls, public theme update, actual native popup and input comparison; compact build/manifest/style configuration. |
| ADR-0041, `docs/SUPPORTED_SURFACE.md`, leading implementation report and this report | Correct the formerly unclassified observation and record the bounded evidence. |

Other working-tree production changes belong to the preceding approved leading
implementation; this correction does not change them. No Dart API, ABI, capability,
menu renderer, palette, event route or interaction owner is added. No changes to
iOS, scrolling, search lifecycle or native shape/animation configuration.

## Fresh validation and rendered findings

Pixel_9_Pro emulator, Android 16/API 36 ARM64, MDC **1.14.0**,
`Theme.Material3Expressive.DayNight.NoActionBar`; JDK 17, AGP 9.1.1,
Gradle 9.3.1, debug build. Density 3; narrow 960×2142 px (320 dp), wide
1600×2142 px for visible custom actions. Font scale 1. Native hardware GPU
uses host Metal/Apple M1 Max. This is not a CPU renderer or a performance claim.
No physical-device operation.

| Check | Fresh result |
| --- | --- |
| Permanent failure-before regression | `retainedOverflowResolvesCurrentNativeMenuDefaults` fails against the pre-correction theme path, then passes. [Failed excerpts](overflow/failed-check-excerpts.txt). |
| Affected native tests | **30 passed**: static measurement 19, search 11; zero failures/errors. Includes native menu ColorStateLists for enabled, disabled and pressed states, cold dark, and all three AppBar sizes through retained updates. |
| Full Dart → native generated application | **3 tests passed**, each separately invoked: narrow retained-theme/overflow/current callback/RTL flow (final 16.033 s); cold dark (3.505 s); wide explicit/partial/clear/disabled flow (5.139 s). These are not a claimed single combined run. |
| Independent MDC comparison | **1 test passed** (12.194 s): cold light/dark LTR/RTL; retained native Toolbar under actual system theme changes; open and reopened menus; separate Save and leading pointer activation once. |
| Normal generated build | Normal CLI debug APK includes final production fix and canonical SDK sources/resources. Final driver and independent reference builds succeed. |
| Evidence | [Run records](overflow/validation-results.txt), [application colors/geometry](overflow/application-colors.txt), [reproduction instructions](overflow/README.md). |

![Before / Natively after / independent native popup](overflow/comparison-dark.png)

Actual native light enabled/disabled text resolves `#FF1D1B20` / `#611D1B20`;
dark resolves `#FFE6E0E9` / `#61E6E0E9`, matching the independently constructed
popup. These are observations, not constants installed by Natively.
Screenshots were inspected, not merely asserted through resolved properties.
Flat dark popup RGB(33,31,38), enabled core ink RGB(230,224,233) gives **12.57:1**
contrast; the preserved bad image gives **1.05:1**. Measurement uses opaque core
pixels before image scaling, sRGB relative luminance and the ordinary 4.5:1 text
criterion. [Coordinates/method/limitations](overflow/README.md#contrast-sampling),
[raw sample values](overflow/contrast-samples.json). Disabled controls remain
intentionally native-dimmed and are exempt from this enabled-text criterion.
This is not a full accessibility or all-palette certification.

![Light and dark, constrained LTR/RTL native menus](overflow/comparison-light-rtl.png)

Native popup colors, label direction and disabled treatment agree. The reference
uses the same narrow width, theme and rich-leading/native IF_ROOM menu pattern;
it is a compact Toolbar menu oracle, **not** an expanded-title geometry oracle.
Application body content and expanded title areas legitimately differ. The
preceding leading report supplies the independent medium/large geometry and
transition comparisons.

![Supported visible styling and native restoration](overflow/comparison-styles.png)

Shared explicit foreground+background remains effective on the retained visible
Save control. Background-only restores native foreground; clearing both restores
the current native default; disabling afterward matches a fresh native disabled
control. The actual actionView identity is retained. In overflow, these same
styles intentionally use the already accepted semantic native-menu presentation,
not the visible button's custom colors or shape. No new styling restriction or
precedence change is introduced.

At 320 dp, leading and Save are separately hit-tested. Disabled produces no
callback; Save after callback replacement adds **10** once, and RTL Save adds
another **10** once. Leading initially adds **1** and its current callback adds
**10** once. Toolbar, leading and MenuItem remain the same objects. In RTL the
leading occupies x686…960 and Toolbar x0…686; title text remains independently
LTR. Camera's distinct narrow hit target was already verified in the preceding
leading application flow and is reused, not rerun as a new claim.

### Open menu during theme change

![Theme change and reopening](overflow/comparison-open-theme.png)

The tested full-Dart medium/collapsing bar initially still has the popup, then
its existing themed CTL reconstruction detaches/reparents the retained Toolbar
row and the native popup dismisses. The settled capture confirms dismissal;
reopening resolves current light colors. Toolbar, controls and MenuItem identities
survive. Natively does not replay colors into the old popup or reopen it.

The independent **continuously attached compact** Toolbar keeps the popup open
and its menu updates to current native colors when the system configuration and
native theme change. Both directions were observed. This difference reflects
container lifetime in the compared configurations; it is not proof that all
native menus retain construction colors, nor a promise that every open menu
survives a theme-driven collapsing-container reconstruction. No workaround,
custom popup or new coordination is introduced to force identical open-state
persistence. Menu reopening and readability pass.

## Failed/invalid checks retained and explained

- Early pointer checks used popup-root-relative visible rectangles as global
  coordinates or inspected clipped geometry before presentation settled. Final
  pointer targeting requires a fully visible target and uses `getLocationOnScreen`
  before genuine DOWN/UP; callbacks prove delivery. A requested tap alone was not
  treated as successful input.
- Early screenshots followed state predicates ahead of rendering. The driver now
  waits for UI idle and committed hardware frames, including popup windows.
- The first independent theme-switch reference changed only the style, leaving
  system Resources in the opposite uiMode. Its misleading screenshot is not native
  acceptance evidence. The corrected reference changes system uiMode, awaits its
  delivery, applies the supported native style, and checks actual rendering.
- An early test assumed an open popup must remain open. Final checks record the
  settled native outcome without imposing that assumption. The old cross-Resources
  theme-copy implementation also failed inflation and was replaced, not excused as
  a driver defect.
- A multi-method cold-launch run stalled on the emulator; its exact emulator cause
  was not established. Methods are retained as separately executed checks, with no
  claim that the stalled invocation passed. No production retry or delay was added.

Failed excerpts remain packaged; raw temporary build/run artifacts are not deleted.
The original low-contrast capture remains unchanged.

## Existing owners and compatibility

Existing abstractions inspected:
- `NativelyAppBar.create`, `assemblyContext`, `applyAssemblyStyle`, `refreshTheme`.
- Host `preparedItems`/MenuItem reconciliation, `applyBarItem`, `applyAppBarDefaults`,
  current event registration and native IF_ROOM placement.
- Shared configured-button factory/retained update and explicit style clearing.
- MDC MaterialThemeOverlay, MaterialToolbar and AppCompat popup-row inflation.

Reason a new abstraction is necessary: **none**. A small private theme-refresh
helper is inside the existing AppBar owner; it reuses native style identities.

Ownership analysis:
- Dart owns explicit application styling, labels, keys and callback intent.
- Natively owns configuration translation, retained theme refresh and menu
  association through existing mutation/event paths.
- Native platform owns omitted palette/state lists, popup layout, disabled/pressed
  feedback, accessibility and visibility/capacity.
- Platform requirement being satisfied: a retained popup presenter must resolve
  its current Material theme without a default-theme wrapper displacing it.
- Why existing ownership was insufficient: no new ownership boundary is needed;
  the existing ordinary theme refresh was incomplete and its context was wrong.

Flutter API verified: reuse the existing complete AppBar/seven-constructor audit;
no public signature or compatibility classification changes.
Flutter baseline: **3.47.2**.
Intentional deviations: native toolbar fitting/menu appearance and the accepted
rich-leading remaining-area centring; no new deviation.

## Reused evidence, limitations and commit verdict

Reuse preceding leading results: host suite 9, earlier full seven-constructor
application flows, independent sizing/expanded/collapsed transitions, affected
Dart tests 176 and generated-project tests 6. The fresh static/search suite above
covers the theme correction; broad unrelated suites were not repeated.

**Ready for the bounded combined Android leading/overflow commit review.** No
remaining overflow contrast defect was observed in these tested states. Genuine
native disabled dimming and native popup dismissal on container detachment are
preserved. New TalkBack traversal, older Android execution, physical devices,
iOS runs and exhaustive search acceptance were not performed by this task.
General avatars/arbitrary toolbar widgets and Phase 15 completion are not claimed.

Protected file tracking: Xcode remains SHA-256
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
The owner example changed externally during this task: initial
`62a75d075d9e7acdb9a0c35d4decf3201f7087be2d807247e35d6e570ee62b73`,
observed final `4b7085b5c632a0b33b5c03d454913562ba17889ba03e4cfe2fa2322405944384`.
Neither file was edited or restored by this work. Scoped diff checks excluding
protected files pass and the staging area remains empty. A whole-tree diff check
also sees trailing whitespace in the concurrent owner example; it was not repaired
or included as this task's failure. Unrelated files and the owner change are
preserved. No physical-device operations, staging, commits or pushes.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
