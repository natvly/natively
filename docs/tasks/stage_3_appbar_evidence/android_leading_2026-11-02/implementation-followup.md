# Android rich leading — implemented approved native sibling mapping

2026-11-02, baseline `d8bf40b`. Owner approved ADR-0041's scoped sibling-row
mapping before implementation. **Leading placement correction implemented and
focused application checks passed.** General avatar/composed-widget support and
Phase 15 completion are not claimed. No public API, capability or wire change.

## Cause and correction

A Toolbar START custom child is not its navigation slot: its custom-child pass
can place rich leading after the title, including incorrect remaining allocation
in RTL collapsing bars. Inserting at child index zero does not change that native
slot contract. The existing independent reference and the new failing-before
`configuredLeadingPrecedesTheTitleInBothDirectionsAndAllBarSizes` establish the
failure (RTL leading x=482…578, title x=582…624 in the baseline test).

The approved native assembly now retains a horizontal native row, its actual
configured leading Button/MaterialButton first and the retained MaterialToolbar
weighted second. Android owns logical ordering and remaining-width allocation.
Compatible drawable-only IconButton and automatic up remain Toolbar navigation
items. Explicit-leading callbacks do not acquire navigation behavior.

Medium/large CollapsingToolbarLayout identifies the nested Toolbar through public
XML `toolbarId`, pins the row, and retains its native title/subtitle and motion.
The AppBar-owned themed surface covers both siblings. The row is an internal
native leaf assembly, not a Dart Row or a second structural-layout implementation.
Intrinsic measurement and mounted association use `setLeadingControl` on the
same assembly, preserving the existing button construction/fitting/state owners.

Two integration defects were found and corrected before the final checks:

- CTL inserts a MATCH_PARENT title anchor in Toolbar. Measuring the new row
  against the entire expanded height let that anchor expand the pinned row,
  put controls into the status area and remove collapse range. The row now
  measures native content intrinsically and applies its parent's height constraint
  in a second native measure. No fixed cap or substitute dimension is used;
  independently tested larger explicit leading heights remain effective.
- An integrated search entry attached after the first CTL measurement followed
  that anchor and received zero width. Insert the actual SearchBar before the
  anchor using public child order. The focused regression fails without that
  insertion; real full-Dart search entry input passes afterward. Native fitting,
  styling and SearchView transition paths remain unchanged.

## Change inventory

| File | Responsibility |
| --- | --- |
| `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt` | Persistent native row, intrinsic row measurement, native surface, nested Toolbar resource, retained leading association and integrated-entry ordering |
| `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt` | Associate rich leading with AppBar owner; preserve native nav/up and existing fitted explicit requests |
| `native/android/src/main/kotlin/com/natively/android/NativelyMeasurementHost.kt` | Use the same association in detached measurement |
| `native/android/src/main/res/layout/natively_appbar_{medium,large}.xml`, `values/natively_appbar_ids.xml` | Public styled CTL attributes and canonical nested Toolbar ID; no copied native design sizes |
| `examples/counter/android/app/build.gradle.kts` | Include canonical native resources in the example source set |
| `packages/natively_cli/test/create_test.dart` | Verify generated SDK resource copying/source-set path and XML IDs through existing packaging |
| `examples/counter/android/app/src/test/kotlin/com/natively/android/{NativelyAndroidHostTest,StaticAppBarMeasurementTest,AppBarSearchTest}.kt` | Placement, identity, nav transitions, independent measurement, row-height and late integrated-search regression coverage |
| ADR-0041 and `docs/SUPPORTED_SURFACE.md` | Approved mapping, tradeoffs and bounded verification |
| This evidence directory | Independent native reproduction, actual Dart fixture/driver, compact images and concise run records |

No changes to Dart production composition, ABI, iOS, scrolling, button inheritance,
search lifecycle/publication or native button styling algorithms.

[Exact focused commands and test names](validation-results.txt).

## Fresh verification

Environment: existing Pixel_9_Pro emulator, Android 16/API 36 ARM64, MDC **1.14.0**,
`Theme.Material3Expressive.DayNight.NoActionBar`, JDK 17, AGP 9.1.1, Gradle 9.3.1,
debug builds. 1280×2856 px, density 3 (426.667 dp); additional 960×2142 px
(320 dp) viewport. Hardware GPU: host Metal/Apple M1 Max, not a CPU renderer.
No performance claim. Font scale, night setting and viewport override were restored.

| Check | Result / evidence |
| --- | --- |
| Focused Android JVM/native-host tests | **37 passed**: host 9, static measurement 17, search 11. XML suite counts have zero failures/errors. Placement regression fails on baseline and passes after correction. |
| Independent native intrinsic comparisons | Existing independent oracle updated to public nested-toolbar assembly: 32 plain and 32 mixed-control combinations (64 total) (260/600 dp, four native size mappings, scales 1/2, LTR/RTL), plus explicit typography/subtitle checks. Expected heights come from separately constructed MDC components, not the production factory. |
| Explicit leading height vs native compact row | Four cases: medium/large, 96/240 px requested controls. Expected row is max(independent Toolbar intrinsic height, public native compact minimum, explicit request), not expanded surface height. |
| Late integrated entry | Four medium/large × LTR/RTL cases after initial title measurement. Failed before correction; all pass afterward with usable entry width. |
| Affected Dart tests | **176 passed**, `icon_button_app_bar_test.dart` and `app_bar_envelope_test.dart`; existing constructor/admission/identity contracts reused. |
| Generated-project tests | **6 passed** in CLI `create_test.dart`, including canonical resource inclusion. |
| Generated normal build | Separate generated `LeadingAcceptance` built with normal `natively build apk --debug`, not dependent on owner Counter Dart/Xcode changes. Fixture analysis clean. Existing toolchain emits KGP/AGP future-support warnings; APK build succeeds. |
| Full Dart→native application | Four tests passed across the final combined run (three passing tests) and corrected isolated narrow run (one passing test). See run records below. Not reported as one all-green combined invocation. |

### Application checks and rendered evidence

The adjacent [Dart fixture](application/main.dart.txt) and [instrumentation driver](application/LeadingAcceptanceTest.kt)
use a separate generated application; no owner example modifications. Buttons are
actual current mounted targets, with pointer down/up input and visible-rect checks.
Native animated collapse uses public AppBarLayout completion/offset state.

![All seven constructors, actual application](application-variants.png)

- Button, TextButton, TextButton.icon, IconButton, filled, tonal and outlined:
  all seven leading callbacks once; then callback replacement produces only the
  new +10 callback. Separate Camera action invokes its own callback. Disabled
  leading cannot activate. Explicit foreground/background application and clearing
  retain compatible button identity.
- Standard/medium/large, RTL independently from LTR title text direction; updated
  title/subtitle; static medium/large; expanded/collapsed bars; automatic up →
  absent → explicit leading → automatic up. Explicit callback does not pop;
  automatic up does. Native Toolbar and leading retain identity across compatible
  updates and collapse. Standard↔expanded and static/envelope wrapper changes
  cross existing Dart Element structure and may remount; no new identity promise.

![Ordering, static fitting and constrained width](application-placement.png)

Measured actual application bounds (px, density 3), observations not constants:

| Case | Leading | Toolbar / row |
| --- | --- | --- |
| Medium LTR | x=0…274, 144 high | x=274…1280; row 1280×192 |
| Medium RTL | x=1006…1280, 144 high | x=0…1006; row 1280×192 |
| Larger text RTL | x=960…1280, 169 high | x=0…960; row 1280×192 |
| Integrated entry RTL | x=948…1268 | Toolbar x=12…948; native search-style row margins |
| 320 dp viewport | x=0…274 | Toolbar x=274…960; Camera visible, Save/Disabled in native overflow |
| Static medium / large | Same pinned control row | Complete content 411 / 458 px with this title/subtitle |

The row starts below the once-counted native system inset (y=156 px in these
captures). A moved collapsing AppBar wrapper itself can be 0×0: the existing
native envelope owns the actual CTL. Expanded Toolbar title TextView width may
be zero because CTL renders the expanded title; inspected screenshots/transition
samples, not that TextView frame alone, establish visible titles.

![Retained theme, large text, pressed leading and search](application-theme-search.png)

Same mounted Toolbar/leading across theme and text-scale updates. Current default
text color matches independently constructed MDC TextButton; explicit white remains
an explicit request and clearing restores the native default. Historical capture
filenames `retained-light`/`retained-dark` were captured at opposite visible system
states; contact-sheet labels describe inspected pixels, not those names.

Automatic and integrated search entry open through actual field taps, accept
`report`, and dismiss through native Back. Toolbar/leading stay retained. In the
integrated case the sibling remains outside Toolbar-child search animations,
as explicitly approved; it is not animated or hidden by a compensating mechanism.

![Actual application collapse transition samples](application-collapse-samples.png)

These frames were inspected alongside the independent [native collapse samples](native-collapse-samples.png).
Native title cross-fade and pinned leading are visible, with compact title after
leading. These are transition samples, not frame-time/hitch measurements. No raw
recording is added to Git.

At 320 dp, pointer input invokes leading once, Camera once, Disabled zero times,
and Save once: counters progress 0/0 → 1/0 → 1/1 → 1/2. The final combined run
initially asserted disabled state on the menu label's TextView rather than its
focusable menu row. That child is enabled while the containing menu item is
correctly disabled. Correcting the driver to inspect/tap the native item row makes
the focused run pass; no production enablement change was made. Preserve
[failed combined run](application-run-with-driver-failure.txt),
[corrected narrow run](application-narrow-corrected.txt), and
[geometry/counter log](application-geometry.txt).

**Overflow follow-up completed:** the original low-contrast Save
[capture](application-overflow-observation.png) remains as failed evidence. The
subsequent [focused correction and independent rendered comparison](overflow-followup.md)
establish a pre-existing wrong popup context and incomplete ordinary retained-theme
refresh. Native theme resolution is corrected without a replacement palette.
Fresh menu/style/input checks pass; enabled dark Save contrast is 12.57:1 in the
tested capture, matching the independent MDC control.

Other discarded driver assumptions: a retained control's construction Resources
need not change uiMode, so theme correctness is checked against current native
resolved colors/rendering instead. The normal CLI asset preparation is required;
a direct Flutter build omitting its generated font manifest was an invalid launch
setup, not evidence of a production leading defect.

## Ownership and reused abstractions

Existing abstractions inspected:
- `NativelyAppBar` and `NativelyAppBarEnvelope` native chrome/collapse owners.
- Host AppBar association, registry, native navigation callbacks and item fitting.
- `NativelyMeasurementHost` button factories, intrinsic AppBar measurement.
- MaterialToolbar navigation/title/menu/custom-child layout and MDC CTL toolbarId.
- Existing search entry and AppBar theme refresh paths.
- Canonical SDK resource copying and generated source-set rewriting.

Reason a new abstraction is necessary: no new service, renderer, public widget,
view type, coordinator or protocol is necessary. The approved persistent native
row is a small private implementation inside the existing AppBar owner. Two XML
layouts express public native attributes unavailable as retained public setters.

Ownership analysis:
- Dart owns widget/label configuration, State/keys, explicit constraints and
  structural placement. No Dart positions are assigned to toolbar items.
- Natively owns projection, native association, button configuration/fitting,
  canonical assembly and transport-independent events.
- Native platform owns the row's internal LTR/RTL order/allocation, title fitting,
  configured button interaction, overflow, and collapse/search motion.
- Platform requirement being satisfied: Toolbar custom-child placement is not a
  leading slot. Rich leading must stay before title while retaining its actual
  native control and supported styling.
- Why existing ownership was insufficient: direct insertion delegated to the wrong
  native slot. The owner-approved sibling leaf assembly changes that boundary
  without moving structural layout, navigation or interaction ownership into Dart.

Flutter API verified: reused the complete AppBar/seven-constructor audit from
ADR-0041 and accepted button-hosting records; no public signature change.
Flutter baseline: **3.47.2**.
Intentional deviations: native toolbar presentation/fitting/overflow, documented
unsupported parameters including `leadingWidth`, and the approved remaining-area
compact centring. No claim of complete Flutter compatibility.

## Limits and verdict

The scoped leading-order correction is verified on this Android 16 emulator,
including preserved native style distinctions and usable real input. Compact
centring uses remaining Toolbar space; Toolbar start insets do not include the
sibling; expanded titles keep their native full-area semantics. The independent
[feasibility report](README.md) documents these native tradeoffs.

No new TalkBack traversal, older Android execution, iOS run or exhaustive search
lifecycle matrix was performed: no corresponding production owners changed.
Fresh row assertions establish no extra focus/click target, not assistive-technology
acceptance. Extreme insufficient combined widths remain subject to existing
fitting/error contracts; no arbitrary control allocator/overflow is introduced.
The formerly unclassified overflow-contrast observation is resolved by the
[bounded follow-up](overflow-followup.md). This is not approval for avatars/arbitrary
leading widgets or Phase 15 completion.

Owner example and Xcode hashes remain unchanged (verified at final check); all
unrelated changes, personal assets and existing crash dump are preserved. No
physical-device operations, staging, commits or pushes.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
