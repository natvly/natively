# Android rich leading placement — native feasibility and approval boundary

2026-11-02. Baseline `d8bf40b`. This retains the **pre-implementation feasibility
evidence**. The owner subsequently approved ADR-0041's scoped sibling mapping;
see the [implemented correction and focused verification](implementation-followup.md).
The comparisons below are independent native evidence, not general composed-widget
admission. Statements about pending implementation describe that earlier probe stage.

## Confirmed cause

`NativelyAndroidHost.applyAppBarNavigation` places a configured leading `Button`
at index zero inside `Toolbar`; `NativelyMeasurementHost.measureAppBar` also adds
configured leading to that Toolbar. The latter can measure successfully while
still selecting the wrong native slot. Index zero does not make a Toolbar custom
child its navigation child. The comment asserting START custom-view child order
is incomplete for RTL and does not account for title layout.

The already-retained independent `AppBarDirectionReferenceTest` and ADR-0041
establish the standard/RTL collapsing failure. Those settled tests were reused,
not rerun. This investigation tests the remaining native-sibling alternative.

| Public native facility | Assessment for existing rich leading |
| --- | --- |
| Toolbar navigation icon | Correct native start slot; drawable-only representation cannot preserve admitted text, outline or MaterialButton fill. Keep for compatible existing icon/up cases. |
| Toolbar logo | ImageView content, not the admitted interactive button. |
| Toolbar custom child | Retains configured control but not its required placement before title. |
| Native horizontal sibling row | Feasible ordering while retaining the actual button and Toolbar; changes bar-chrome composition and needs approval. |
| Custom title view / overlays / positional correction | Not proposed; would displace native title ownership or hit/layout contracts. |

Official [Toolbar documentation](https://developer.android.com/reference/androidx/appcompat/widget/Toolbar)
describes navigation/logo/title/custom/action ordering. Native weight allocation
uses [LinearLayout.LayoutParams](https://developer.android.com/reference/android/widget/LinearLayout.LayoutParams).
MDC 1.14.0's public [`toolbarId` attribute and nested Toolbar discovery](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/appbar/CollapsingToolbarLayout.java)
allow the row to be the direct pinned child while retaining MaterialToolbar's
native title/subtitle and action behavior. This is not a new title renderer.

## Independent comparison

The retained `probe/` app imports MDC, AndroidX and Android only: no Natively
factories, host or Dart. Both panels use identical native themes, titles,
subtitles, IF_ROOM actions and leading controls. Top is the existing custom-child
assembly; bottom is the proposed sibling assembly. Native drawable resources in
this small probe are illustrative; their icon colors are not a Natively color
acceptance claim.

![Ordering: standard LTR, standard RTL, large RTL collapsed](ordering-comparison.png)

![Centred compact title and native expanded title](centering-and-expanded-title.png)

The centred compact title belongs to the **remaining Toolbar region**, not the
whole bar. Expanded title placement continues to belong to CollapsingToolbarLayout.
Native subtitle truncation at constrained width is visible. No text is moved into
a custom title view. The candidate button is flush to the row's native edge:
Toolbar-specific leading insets do not automatically apply to its sibling.

![Native collapse samples; candidate panel only](native-collapse-samples.png)

Transition samples show native title cross-fade and a pinned leading control;
no Natively animation or position correction runs. These are samples of one
native collapse, not complete framework search/scroll transition acceptance.

### Environment and fresh checks

- Existing Pixel_9_Pro emulator (`emulator-5554`), Android 16 / API 36, ARM64,
  1280 × 2856 px, density 3, logical width 426.667 dp. Hardware renderer: host
  Metal / Apple M1 Max; no software GPU selected.
- MDC **1.14.0**, `Theme.Material3Expressive.DayNight.NoActionBar`, AGP 9.1.1,
  Java 17, debug native instrumentation. No timing/performance claim.
- WindowInsetsCompat applies/consumes native system-bar insets once at the probe
  activity root. No fixed status-bar padding. This independent app is not a
  validation of Natively's full inset path.
- Four instrumentation tests passed; one focused input/motion repeat passed.
  Exact output and geometry: [native-results.txt](native-results.txt).

| Fresh check | Evidence / limit |
| --- | --- |
| Mounted standard/medium/large, LTR/RTL | 6 expanded configurations; 4 medium/large collapsed configurations. Candidate logical leading precedes Toolbar in all; positive visible bounds and no horizontal clipping. Captures inspected. |
| Detached composition | 24 combinations: 3 sizes × 2 directions × 320/600 dp × text-only/image-and-text. Native sibling allocation is non-overlapping with nonzero Toolbar width. |
| Native styles | Plain/filled/tonal/outlined icon controls and text-only control, RTL, large bar, 1.5 font scale, cold dark context: placement assertions/captures. This does not establish retained theme updates, default color fidelity or all seven Natively constructors. |
| Native representation transitions | 6 cases (3 sizes × 2 directions): configured leading → native up → none → configured leading. Same Toolbar/button instances retained; no-leading gives Toolbar full row width. Pointer input: custom twice, native up once, no custom-to-navigation callback leakage. |
| Distinct targets and collapse | Actual injected pointer events: leading twice, Camera once in RTL large bar, exactly the asserted counters. Native animated collapse settled at its public offset callback; leading remained pinned. |
| Independent title direction | Probe sets opposing View text direction and bar layout direction; Natively's full Bidi projection remains post-approval coverage. |

Representative native outputs, **observations rather than production constants**:

| Geometry | Output |
| --- | --- |
| Mounted LTR image+text leading / Toolbar | x=0…280 / 280…1280 px |
| Mounted RTL image+text leading / Toolbar | x=1000…1280 / 0…1000 px |
| Configured image+text button | 93.333 × 48 dp |
| Compact native row | 64 dp in this theme/configuration |
| Expanded medium / large content | 137 / 152.667 dp with this title and subtitle |
| Large animated collapse | 0 → −266 px; leading visible rect unchanged |

Detached widths differ from the mounted viewport. These checks demonstrate
feasibility, **not exact Natively measurement/rendering equivalence**. Larger
requested leading heights and insufficient parent space still require focused
implementation validation; the probe's pinned row uses MDC's compact dimension.
It is not an approved production cap on configured leading height.

Two disposable harness mistakes were corrected before the final run: the initial
manifest lacked `supportsRtl`, and MATCH_PARENT height inside a WRAP_CONTENT
weighted row compressed the native Toolbar. The final Toolbar uses WRAP_CONTENT
height. Neither is a Natively production defect. No passing result is attributed
to those invalid setups.

### Reproduce

From the repository root, with Android SDK configured and JDK 17+:

```sh
examples/counter/android/gradlew -p docs/tasks/stage_3_appbar_evidence/android_leading_2026-11-02/probe :app:assembleDebug :app:assembleDebugAndroidTest
adb -s emulator-5554 install -r docs/tasks/stage_3_appbar_evidence/android_leading_2026-11-02/probe/app/build/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r docs/tasks/stage_3_appbar_evidence/android_leading_2026-11-02/probe/app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w -r dev.natively.leadingprobe.test/androidx.test.runner.AndroidJUnitRunner
```

Prefer copying `probe/` to a temporary directory before running to keep generated
outputs out of the repository. Use the installed SDK through ANDROID_HOME or a
local.properties file there. The package is separate from Counter. Full recordings
and intermediate captures remain outside Git; only cropped comparison images,
source and concise logs are retained here. No owner recordings were modified.

## Proposed implementation, contingent on ADR approval

Use one persistent native row inside the existing AppBar leaf. Configured leading
is its first WRAP_CONTENT child; the same Toolbar is its second weighted child.
No new public widget or native registry node is required. The row itself is not
an accessibility target. It is native component-internal chrome, not an
implementation of Dart Row/Column/Flex layout.

Keep native navigation icon/up/absent-leading paths inside Toolbar. Explicit
leading clears automatic up as today. Reuse the current configured button factory,
fitting resolver, event routing, label projection and identity. Do not project
rich content into a drawable. Both detached measurement and mounted construction
must call the same AppBar-owned association method.

For medium/large, pin the persistent row and identify the nested retained Toolbar
through MDC's public `toolbarId` XML attribute. There is no public equivalent
setter in the pinned release. Add minimal canonical Android resources through
the existing SDK/template packaging owner. For standard, the surrounding native
AppBar surface must cover both siblings through the existing AppBar assembly;
do not paint a manually chosen sibling background. Native row fitting must
account for supported requested control dimensions without clipping or a new
width allocator. Dart continues applying structural constraints.

Tradeoffs requiring explicit review:

1. Compact centring is relative to remaining Toolbar width. Expanded title remains
   in MDC's title area. The probe does not establish full-bar compact centring.
2. Toolbar-specific start insets and SearchView's Toolbar-child animations do not
   include a sibling automatically. Preserve native behavior rather than replaying
   offsets or inventing motion. Search coexistence requires application evidence.
3. This changes the native AppBar leaf's chrome assembly; it is not simply a child
   insertion-order fix. Button identity remains; the new row must persist across
   variant/leading/theme transitions so native collapse ownership stays coherent.

### Bounded post-approval validation

First add production regressions that fail on the existing mapping. Cover all
seven admitted constructors in both directions; default and explicit styles,
clearing, enabled/current callbacks, native identity; navigation/explicit/absent
leading transitions; standard and medium/large static/collapsing bars. Use
independent MDC expectations, not production measurement as its own oracle.

Then compare exact allocated widths and native measured/mounted heights at narrow
and wide sizes; independent title direction; subtitle/title updates; larger text,
light/dark retained updates; requested supported sizes and insufficient constraints.
Inspect rendered expansion/collapse and real target input. Check actions/overflow
and existing search mappings without changing their semantics. Confirm wrapper
accessibility neutrality, native button targets/order and generated-project
resource inclusion. Reuse unaffected iOS, publication, scrolling and search tests.

## Owners, compatibility and preservation

Existing abstractions inspected:
- Dart AppBar element slots and hosted button projection/configuration.
- NativelyAppBar native assembly, collapse envelope and search assembly.
- AndroidHost navigation association and existing event dispatch.
- MeasurementHost configured button fitting and AppBar detached construction.
- SDK/template resource packaging and independent MDC direction tests.

Reason a new abstraction is necessary:
- No new public abstraction is proposed. A small native internal row/resource is
  necessary only because Toolbar has no arbitrary-view leading slot before its
  title. It must remain owned by NativelyAppBar, not a new layout coordinator.

Ownership analysis:
- Dart owns: composition, button/label identity, explicit configuration, structural
  constraints and AppBar/body placement.
- Natively owns: native representation and association, common construction/fitting,
  internal AppBar assembly and existing event translation.
- Native platform owns: button content layout/state/interaction, sibling RTL/width
  distribution, Toolbar title/subtitle/actions/overflow, MDC collapse and motion.
- Platform requirement being satisfied: Toolbar's navigation slot cannot express
  the currently admitted configured controls; custom views follow native title
  ordering instead of occupying that slot.
- Why existing ownership is insufficient: placing the button inside Toolbar cannot
  produce the required start ordering in every supported configuration. Moving it
  outside changes chrome composition and requires the pending ADR approval.

Flutter API verified: existing complete AppBar and seven-constructor inventories
reused; no new API admitted by this proposal.
Flutter baseline: 3.47.2.
Intentional deviations: native title/collapse/overflow presentation; leadingWidth
remains rejected; arbitrary leading widgets/avatars remain outside admission.
No Flutter equivalence or Phase 15 completion claim.

Protected example SHA-256 before/after:
`4b7085b5c632a0b33b5c03d454913562ba17889ba03e4cfe2fa2322405944384`.
Protected Xcode project SHA-256 before/after:
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
Owner's untracked assessment, heap dump, asset and form page remain untouched.
No physical-device operations, staging, commits or pushes.
