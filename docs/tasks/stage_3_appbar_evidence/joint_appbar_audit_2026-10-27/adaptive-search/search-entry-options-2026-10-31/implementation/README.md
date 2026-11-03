> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Search-entry implementation — 2026-10-31

> **Superseded in part (2026-11-01):** results here for the iOS appBar+field
> title-view entry describe a mapping that has since been retired; iOS now maps
> that combination to the separate-row field. See the ADR-0044 amendment
> "Retire the iOS inline search field". Other results are unaffected.


Status: approved implementation delivered; focused simulator/emulator acceptance passed as identified below. **Not complete adaptive-search or Phase 15 acceptance, and not owner visual acceptance.** No physical-device operations, staging, commits or pushes. Older-runtime execution remains owner-deferred; Live Dev is outside this task.

## Contract and public use

The owner approved ADR-0044's three scoped decisions before implementation: additive entry choice and all sixteen mappings; independent entry capability 1 and NATM/NATR v18; durable direct-presentation association. ABI 8, native publication validation, navigation removal handoff, results disposal/retention and query-builder semantics remain unchanged.

`AppBarSearchEntry.adaptive` is the default. Existing omitted-entry calls emit no new mounted entry property and retain their existing placement behavior. `entry` is construction-only on a mounted search owner: equal values work in every phase; changing or clearing it requires deliberate teardown/remount. Validation precedes widget installation, callback replacement, child configuration and results release flags. Native complete-batch prevalidation rejects a changed entry before effects.

```dart
// Existing adaptive behavior (also the default when omitted).
AppBarSearch(controller: controller,
  entry: AppBarSearchEntry.adaptive,
  resultsBuilder: (context, query) => DocumentResults(query: query))

// Native toolbar search item. Placement remains a separate choice.
AppBarSearch(controller: controller,
  placement: AppBarSearchPlacement.appBar,
  entry: AppBarSearchEntry.icon,
  resultsBuilder: (context, query) => DocumentResults(query: query))

// Persistent native separate row; ordinary headings remain supported.
AppBar(title: const Text('Documents'), search: AppBarSearch(
  controller: controller, entry: AppBarSearchEntry.field,
  placement: AppBarSearchPlacement.automatic,
  resultsBuilder: (context, query) => DocumentResults(query: query)))

// Native inline idle field: UIKit requires no title/subtitle.
AppBar(search: AppBarSearch(controller: controller,
  entry: AppBarSearchEntry.field, placement: AppBarSearchPlacement.appBar,
  resultsBuilder: (context, query) => DocumentResults(query: query)))

// Application-positioned trigger, with no extra built-in entry.
AppBar(leading: IconButton(onPressed: controller.open, icon: searchIcon),
  search: AppBarSearch(controller: controller,
    entry: AppBarSearchEntry.none, retainResultsOnClose: true,
    resultsBuilder: (context, query) => DocumentResults(query: query)))
```

`DocumentResults` is an application widget class receiving query configuration. An ordinary trigger may instead be in actions or body. Builder invocation does not create a new lifetime; normal reconciliation preserves compatible State. Default completed dismissal disposes results; retained hidden results suspend only framework-managed query delivery, not application-owned subscriptions or work. Neither policy implicitly clears application data or controllers.

| Platform | Placement | Entry | Idle / active mapping |
|---|---|---|---|
| Android | automatic | adaptive | Existing connected SearchBar row / contained connected SearchView |
| Android | appBar | adaptive | Existing integrated connected SearchBar / contained connected SearchView |
| Android | automatic | icon | IF_ROOM Toolbar search item / standalone contained SearchView |
| Android | appBar | icon | Same ordinary item / standalone contained SearchView |
| Android | automatic | field | Connected separate SearchBar row / connected SearchView |
| Android | appBar | field | Connected primary-toolbar SearchBar / connected SearchView |
| Android | automatic | none | No entry / application trigger opens standalone SearchView |
| Android | appBar | none | No entry / same standalone presentation |
| UIKit | automatic | adaptive | Existing automatic preference / managed UISearchController |
| UIKit | appBar | adaptive | Existing integrated preference / managed UISearchController |
| UIKit | automatic | icon | Managed integratedButton, toolbar integration allowed on 26+ / managed controller |
| UIKit | appBar | icon | Managed integratedButton, toolbar integration disabled on 26+ / managed controller |
| UIKit | automatic | field | Persistent separate stacked search row / managed controller |
| UIKit | appBar | field | Separate UISearchBar in titleView / directly presented retained controller |
| UIKit | automatic | none | No entry / directly presented retained controller |
| UIKit | appBar | none | No entry / same direct presentation |

UIKit direct idle/active fields are deliberately separate native views. Inline idle placement does not promise inline active editing: inspected iPhone controllers put the active editor at the bottom. iPad uses its own native adaptation. Managed search-item ordering is still deferred. Existing Android native fitting and subtitle-only restrictions remain; UIKit titleless inline validation is not imposed on other entries/platforms. Older UIKit icon uses the approved ordinary native item/direct presentation fallback; row and existing placement fallbacks are unchanged. Source/availability coverage is not execution acceptance of those older systems.

## Corrections and existing owners

1. **Direct results appearance:** the first full-Dart direct flow opened a native editor but mounted zero results because managed search-controller delegate appearance was not delivered. Reused the retained results controller's native appearance callbacks to feed the existing internal results-required/completed-activity owners. Red/green excerpts are retained; no new public activity meaning or lifecycle coordinator.
2. **Direct presentation on iPad:** presenting from the child page left the editor beneath navigation chrome. The independent native reference and Natively input checks establish presenting from that page's navigation controller (or page when uncontained). The existing exact route/search binding remains authority; nil presenter alone grants nothing. This fixes actual tappability rather than accepting positive frames.
3. **Native typography context:** a fresh global UISearchBar font could carry the application's accessibility XXX-large size into an active editor whose UIKit traits bounded that category. Reused each editor's native font text-style descriptor with its own trait collection, then applied supported explicit partial overrides. Window-backed regressions independently compare native font resolution, explicit size and clearing without replacing editors. Actual final application captures show the corrected active editor on both runtimes. This is not a new palette, size token or font-scaling algorithm.

Existing abstractions inspected:
- AppBar/AppBarSearch NativeControl Elements, projection preflight, controller/editor event paths and ordinary child reconciliation.
- IntrinsicMeasurementContext/request/cache, FfiMeasurementService, existing NATM/NATR encoder/decoder and native detached fitting factories.
- Android NativelyAppBarSearch, MaterialToolbar/SearchBar/SearchView, Activity Back owner and construction-theme replacement.
- UIKit NativelyAppBarSearch, retained UISearchController/results controller, route binding, removal transaction and exact retired-child release authority.

Reason a new abstraction is necessary: none. The approved enum, independent capability and one measurement byte extend existing owners. No renderer, width allocator, coordinator, scheduler, timer or replay queue was introduced.

Ownership analysis:
- Dart owns application composition, explicit intent, constraints, results State and lifetime reconciliation.
- Natively owns validation, translation, cache/transport, exact route/search/root association and approved cleanup/navigation handoff.
- UIKit/MDC own fitting, appearance, editor traits, native motion, editing, keyboard, dismissal and accessibility interaction.
- Platform requirement being satisfied: idle entry and active presentation can use different native views/containment; direct presentation loses its presenter after dismissal while exact retired results still require cleanup.
- Why existing ownership was insufficient: the old managed-only association and appearance condition did not express direct presentation. The existing owner now validates the exact live registry/route/controller/root association and captures one-use retired-child authority, rather than deriving authority from nil presenter.

## Measurement and compatibility

Entry capability 1 is independent of search, placement, results lifecycle, cleanup, subtitle/alignment, button typography and icon metrics. Nondefault entry requires it before feature effects. It does not upgrade another capability. NATM/NATR v18 retains the entire v17 AppBar body and appends exactly one entry byte within the declared record length; nested button records keep their existing v14 format and independent capability rules. Presence/entry validation, unknown values, truncated/trailing/nested bounds, response version/context and failed-batch behavior remain checked. Entry intent and capability participate in measurement cache identity. Adaptive calls continue their previous version selection.

OS availability and incompatible host protocol are separate. Older native API absence follows the accepted fallback/no-op contracts; missing required transport capability rejects before effects. No Live Dev execution claim is made.

Flutter API verified: the existing complete pinned AppBar audit is reused; this addition does not change audited Flutter AppBar parameter classifications. Flutter baseline: **3.47.2**. Intentional deviations: AppBarSearch/placement/entry, resultsBuilder and retention are documented experimental Natively extensions, not Flutter SearchDelegate/showSearch or rendering/navigation equivalence.

## Fresh validation

See [execution excerpts](logs/focused-excerpts.txt) and [Android selected test names](logs/android-unit-selection.txt). Full logs, result bundles and raw recordings named below are local artifacts, **not included in Git**.

| Check | Execution and result | Scope/qualification |
|---|---|---|
| Dart widget/controller | 27 tests passed | Defaults, explicit entries, capability rejection, titleless validation, construction-only rejection before partial changes, remount, results lifecycle/current callbacks |
| Dart measurement wire | 9 passed | Independent v18 framing, malformed/bounds/version cases and existing records |
| Measurement cache | 7 passed | Entry/capability identity, hits/misses and failure behavior |
| Measurement service | 6 passed | Approved service/transport path |
| Android native unit selection | 9 search + 16 fitting + 1 host preflight = 26 passed | Final repository XML selection; whole-batch rejection before effects, all entries, fitting/native defaults |
| UIKit native search selection | 15 passed on each of 26.4 and 27.0 | Exact binding/release, retained controls, defaults, entry and window-backed typography tests |
| UIKit navigation / cleanup | 2 removal checks on each runtime; focused host preflight and hidden release passed | Existing guards/transaction; direct binding and nil-presenter release |
| Android full Dart FFI | All 8 entry/placement pairs passed on API 37 | Actual Gboard Search, Submitted 1 report, result activation once, Back/dismiss/reopen and page removal |
| Android extra application flows | Passed | Leading/actions/body triggers, theme/style clearing, async loading/error/empty/populated, retained/disposed counts, sheet removal |
| iPhone 26.4 FFI | Five managed + three direct pairs passed | Actual software Search, observed query/callback, result activation, dismissal/reopen/removal |
| iPhone 27.0 FFI | All 8 pairs passed; final direct/extra flows passed | Visible software keyboard captures retained, mandatory Search action/callback; not inferred from typing or hierarchy |
| iPad 27.0 FFI | Six initial pairs + remaining direct/inline checks passed | Final inline test completed, with actual tappable editor, visible keyboard Search, result interaction and reopening |
| RTL / larger text / dark | Both iOS runtimes; matched native and final Dart samples inspected | Native active text-size context preserved; neighbor/action/application-result content differences labeled |
| Final font-corrected application | Both runtimes passed mandatory submission, activation and close | Final-matched26/27; 26.4 additionally passed matched Home/New toolbar variant and recorded motion |
| Lifecycle reuse | Prior accepted disposal, coalesced reopening, theme reconstruction, publication/Column and timing-gap evidence reused | No ABI 8 or publication-admission change in this slice; not all old combinations rerun |

Native implementation/runtime: MDC **1.14.0 Views**, Theme.Material3Expressive.DayNight.NoActionBar, AppBarWithSearch overlay and documented SearchBar/contained SearchView styles. Android API 37 emulator uses **host GPU**, not a software CPU graphics renderer (the emulator still necessarily uses CPU for application work). UIKit iPhone simulators **26.4 / 27.0**, iPad simulator **27.0**. Application acceptance used Flutter Zero Debug/FFI builds; these are correctness/input/visual checks, not release performance measurements.

### Failures retained and classified

- Direct zero-results and iPad occluded-editor failures above were production mapping defects, corrected with focused red/green and actual input evidence.
- A broad accidental native selection reached six existing ABI 7/8 golden mismatches. The focused selections do not establish a fully green repository; unrelated golden repair was not included.
- A later **additional** iOS 27 Home/New toolbar comparison (`reference-matched27`, then `reference-matched27-visible`) failed before keyboard submission. The recording shows no on-screen keyboard; the focused hierarchy reports it at y=1000 beyond the 956-point viewport. The driver originally accepted hierarchy presence, which was insufficient. Requiring on-screen geometry and a hittable Search key correctly leaves this attempt failed. Retapping the editor did not resolve that attempt; the underlying simulator/input condition remains unexplained. Do not call a rerun a diagnosis or treat this failure as a new product regression without evidence. Earlier **final-matched27** and all-eight software-keyboard executions remain valid independent evidence and are used for the 27.0 visual/submission claims. The 27.0 card therefore retains the stress Open-leading toolbar, while 26.4 uses matched Home/New controls; this difference is labeled rather than hidden.

## Visual and transition evidence

[Capture manifest](manifest.json) records source hashes, local artifact locations and retained image hashes. The compact JPEG comparisons are derived visual evidence; raw movies and .xcresult bundles remain local outside Git. Inspect full-size cards rather than the contact sheet alone.

- [26.4 light inline](captures/ios26-light-inline.jpg): native idle/active/dismissed placement; application results and neighboring actions differ.
- [26.4 dark RTL larger text](captures/ios26-dark-rtl-large.jpg) and [27.0 counterpart](captures/ios27-dark-rtl-large.jpg): native editor/default font behavior, query and dismissal. The 27.0 neighboring toolbar stress content differs as explained above.
- [26.4 opening samples](captures/ios26-opening-samples.jpg) and [closing samples](captures/ios26-closing-samples.jpg): inspected intermediate frames from native and final font-corrected Dart recordings. The application results differ; timestamps are aligned by observed state, not a claim of equal duration. Native reference activates its result to dismiss; the Dart fixture uses Close after verifying result activation.
- [iPad actual input](captures/ipad27-inline-input.jpg): idle, visible software keyboard, submitted results, dismissed and reopened.
- Android [icon](captures/android-icon-light.jpg), [inline field](captures/android-field-light.jpg), [separate row](captures/android-row-light.jpg) and [standalone dark](captures/android-standalone-dark.jpg). Same native theme/query/entry, distinct application content. The Natively stress toolbar uses Open-leading/action/disabled controls; this is not a pixel-identical full-toolbar oracle. Native fitting owns the resulting available field width.

Observed: the UIKit inline idle field moves to the platform's active bottom editor on inspected iPhone contexts; connected Material entries expand into the contained SearchView, while standalone entries use native standalone presentation. Inspected transitions preserve results access and return usable controls. No forced top editing, custom glass, copied geometry, colors or motion was added. This evidence validates the labeled contexts; it does not prove every full-toolbar arrangement or certify owner visual acceptance.

## Remaining acceptance boundaries

| Item | Status / exact dependency |
|---|---|
| Entry-specific accessibility | **Android fresh:** actual TalkBack exploration/swipes/double-taps passed against independent MDC and Natively native-owner fixtures for icon, custom leading trigger (none), and inline field. Enabled/disabled discovery, activation once, focused-result removal, native focus return and reopening passed. These are native-owner integration checks, not a new full-Dart AT execution. Actual VoiceOver for the new entries remains unverified: it requires a physical device prohibited by this task; prior owner VoiceOver evidence covers the earlier mapping only. |
| Predictive Back progress/cancellation | **Fresh standalone icon and none passed:** system Back dismisses keyboard, edge progress/reversal leaves search active without duplicate activity, subsequent Back closes, interrupted opening/closing theme teardown retires old events. Native gesture injection and assertions use the existing owner; no connected-anchor morph guarantee is claimed. |
| Additional 27.0 matched Home/New software keyboard attempt | Failed as recorded above; no visible/hittable software Search key. Existing 27.0 all-entry and final font-corrected keyboard evidence passed. |
| Older supported runtimes | Explicitly owner-deferred; availability/source checks are not runtime acceptance. |
| iOS 26.4 navigation legibility | Existing accepted, unfixed native backdrop-dependent light transition limitation, independently reproduced without subtitles. No hard-edge workaround. |
| Complete adaptive search / Phase 15 | Still open. No universal accessibility, motion, platform or complete-suite claim. |

Verdict: the approved implementation and focused functional checks are delivered. The bounded experimental slice is reviewable, but it is **not fully accepted** while new-entry VoiceOver execution and the specifically failed additional keyboard comparison remain unresolved. No new architectural approval is needed for delivered changes; no broader publication semantics were admitted to clear acceptance.

## Reproduction and file inventory

Dedicated Dart application: `examples/counter/lib/search_entry_acceptance.dart`. Use the normal generated/scratch project with that entrypoint; `--dart-define=ENTRY_REFERENCE=true` selects Home/New comparison controls, false preserves the stress/custom-trigger toolbar. Do not edit the owner's icon_button.dart. Android source/driver files are under [sources/android](sources/android); independent UIKit app, UI tests and project under [sources/ios](sources/ios). Supply an installed simulator destination and disposable derived-data path when running `xcodebuild -project sources/ios/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=<installed-simulator>' test`. UIKit UI tests expect the separate acceptance app installed under `com.natively.acceptance.searchacceptance`. Native probe scenarios and application test names are in the retained source; no temporary source registration in the owner project is required.

Task-specific implementation inventory (many files already contained uncommitted search work; only the entry/fitting/association/font portions are attributable to this task):

- `packages/natively_widgets/lib/src/app_bar_search.dart`, `app_bar.dart`; public export `packages/natively/lib/natively.dart`.
- `packages/natively_layout/lib/src/intrinsic_measurement.dart`; `packages/natively/lib/src/ffi_measurement_service.dart`.
- `packages/natively_ffi/lib/src/transport/bindings.dart`, `ffi_measurement_transport.dart`; `lib/src/wire/measurement_encoder.dart`, `measurement_decoder.dart`.
- `native/android/src/main/cpp/natively_android_jni.cpp`; `native/android/src/main/kotlin/com/natively/android/NativelyAppBarSearch.kt`, `NativelyAndroidHost.kt`, `NativelyMeasurementHost.kt`.
- `native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift`, `NativelyIosHost.swift`, `NativelyMeasurementHost.swift`.
- Dart regressions: `packages/natively_widgets/test/app_bar_search_test.dart`; `packages/natively_layout/test/static_app_bar_cache_test.dart`; `packages/natively_ffi/test/static_app_bar_measurement_test.dart`; measurement binding fakes in `packages/natively/test/bootstrap_test.dart`, `ffi_measurement_service_test.dart`.
- Android regressions: `examples/counter/android/app/src/test/kotlin/com/natively/android/AppBarSearchTest.kt`, `StaticAppBarMeasurementTest.kt`, `NativelyAndroidHostTest.kt`.
- UIKit regressions: `native/ios/Tests/NativelyIosTests/NativelyAppBarSearchTests.swift`, `NativelyIosTests.swift`, `NavigationPageTests.swift`.
- Android live harness updates: `SearchAccessibilityAcceptanceTest.kt` and `SearchThemeAcceptanceTest.kt` under `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/`; retained host TalkBack driver in this evidence directory.
- Dedicated fixture `examples/counter/lib/search_entry_acceptance.dart`; ADR-0044; `docs/FFI_ABI.md`, `PLATFORM_CAPABILITIES.md`, `COMPATIBILITY.md`, `SUPPORTED_SURFACE.md`; six-area `docs/reports/joint_appbar_capability_audit_2026-10-27.md`; this compact evidence directory.

Protected-file accounting:
- Owner example initial SHA256 `80315122abf31347fb9486f10aa207b9b83ad618626fecf098b5b421a8382b39`; changed externally during this task to `15c4bd9d9da1c51e674596699ce3e25c308a04f7edcee693393b4a9f5caabf3f`. Reported rather than restored; no agent write.
- Owner Xcode project initial/final SHA256 `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`; untouched.
- Existing unrelated changes, image assets, caches and earlier search/publication evidence were preserved. No delete/reset/checkout restoration over owner files.

## Final Android accessibility and Back addendum

Six matched TalkBack runs passed: independent MDC and Natively for each of icon,
none with an application leading trigger, and appBar+field. TalkBack was actually
bound with touch exploration enabled. The public emulator touchscreen supplied
exploration, right/left swipes and double-taps; logs correlate resulting focus.
Hierarchy inspection was used to observe those gestures, not replace them.
No human spoken-output certification is claimed. Native focus differs by mapping:
connected field returns to its SearchBar; standalone icon returns to the page title
then swipes reach Search; custom leading returns to that trigger. Each can reopen.
The tests retain the connected-anchor assertion and use the independently observed
standalone contract. [Visual support](captures/android-talkback.jpg),
[coordinate/focus diagnosis](logs/talkback-coordinate-and-focus-diagnosis.txt),
driver (`dart run tool/evidence/talkback.dart EMULATOR OUTPUT entry REFERENCE ENTRY PLACEMENT`). Full gesture logs are named
`logs/talkback-{reference}-{entry}-{placement}.txt`.

Two harness defects were corrected, with failed evidence retained: the test's bar
was placed at the decor root without system insets; the Fold emulator console then
mapped cover-display touch coordinates through the unfolded panel. Neither was a
production search defect. A third assertion incorrectly required standalone MDC
to restore focus to a connected anchor it does not have; an independent native
failure established the different behavior before the expectation changed.

Standalone icon and none additionally passed actual platform Back/edge cancellation
checks, including theme-interrupted opening/closing and retired-editor teardown.
These fresh native-owner checks supplement the earlier full-Dart keyboard, callback,
async results and removal flows; they do not claim all combinations were rerun.
TalkBack and device appearance settings were restored after testing.
