> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Explicit AppBar search placement — implementation and bounded acceptance

30 October 2026. Experimental implementation under the owner-approved ADR-0044
amendment. This report supersedes the parent reports' pending-approval status,
not their retained native observations. No staging, commit, push or physical-device
operation was performed. Phase 15 and broader adaptive-search acceptance remain open.

## Implemented contract

Existing calls and explicit `AppBarSearchPlacement.automatic` preserve the prior
mapping. Developers opt into integrated entry placement:

```dart
AppBar(
  title: const Text('Documents'),
  subtitle: const Text('Workspace'),
  search: AppBarSearch(
    controller: controller,
    placement: AppBarSearchPlacement.appBar,
    resultsBuilder: (context, query) => DocumentResults(query: query),
    onSubmitted: submit,
  ),
)
```

`DocumentResults` is a dedicated application widget receiving query configuration.
Use `placement: AppBarSearchPlacement.automatic` or omit the property to retain
Android's separate search-entry row and UIKit's automatic placement. Placement
is independent of `retainResultsOnClose`, whose default remains false.

- **Android:** MDC 1.14.0 Expressive AppBarWithSearch assembly overlay, direct
  primary Toolbar SearchBar, native leading/IF_ROOM actions, contained SearchView
  and MDC motion. Mounted and detached fitting use the existing assembly owner.
  Omitted native metrics/colors remain native-owned; parent layout attributes
  come from the native style, not copied design tokens.
- **iOS 26+:** existing UINavigationItem receives `.integrated` and
  `searchBarPlacementAllowsToolbarIntegration = false`. UIKit chooses a field or
  button. Clearing restores `.automatic` and integration true. Same search and
  navigation objects; no forced close/open.
- **iOS 16–25:** explicit placement maps to native `.stacked` without invoking
  unavailable integration APIs. Execution is owner-deferred; this report does not
  certify that runtime behavior from source or newer-runtime tests.
- **Host contract:** independent `appBarSearchPlacement: 1`, optional FFI capability
  export and existing generic mounted property `searchPlacement: "appBar"`.
  Explicit requests on incompatible hosts reject before partial feature effects.
  Android NATM/NATR v17 kind 3 appends one placement byte to the complete v16
  record. Nested buttons remain v14; default requests retain existing version
  selection. Placement participates in equality, cache identity and negotiation.
  ABI 8 publication bytes/rules and results/navigation events are unchanged.

Compact Android title/subtitle content is forwarded, but native fitting may give
it zero width. This is the accepted explicit-option limitation, not a universal
heading no-op. Use automatic for the existing separate row. Only **integrated
medium/large subtitle-only** configurations are rejected. Standard subtitle-only,
combined headings and unrelated presentation modes are not rejected by this rule.
No restriction is transferred to iOS.

## Corrections found during implementation

1. **Android retained theme surface — framework defect fixed.** Search controls
   refreshed but the primary Toolbar/enclosing AppBar retained the prior surface.
   The existing `applyAssemblyStyle` and `styleSearchHost` now apply the background
   of a freshly constructed, independently themed native component to the retained
   views. No manual palette, observer or control replacement was added. The native
   reference regression fails before this correction and passes afterward; mounted
   full-Dart light/dark checks also pass.
2. **Overbroad exclusion — validation defect fixed.** A check based on presentation
   being nonzero also excluded presentation 3. It now checks precisely medium/large
   values 1/2. A six-test layout suite demonstrates the failure before and success
   after; explicit pre-effect widget/native checks retain the bounded exclusion.
3. **Static fixture inset — fixture defect fixed.** The first fixture placed the
   bar manually inside the full-viewport body. Its static standard capture was
   under the status bar. The fixture now selects Scaffold's existing static slot
   with a zero-padding wrapper around the AppBar, retaining Scaffold's once-only
   inset handling. The final static run passes and its medium capture clears the
   status bar. No framework geometry change or compensating padding was made.
4. **Driver corrections, not production workarounds.** Initial UIKit assertions
   assumed query retention after a platform clear/cancel, contrary to the existing
   query contract. Initial Android collapse diagnostics required the wrapper to
   have height although the native collapsing envelope owns that content. Fold
   screenshots initially read the inactive display; the final driver captures
   the active display and validates its dimensions. Failed local evidence remains
   retained. Successful reruns are attributed to these specific corrections.

## Fresh validation

All application checks use a separate generated acceptance project/package,
`com.natively.acceptance.searchacceptance`, with the dedicated repository fixture
`examples/counter/lib/search_placement_acceptance.dart`. The owner example and
Counter Xcode project were not edited by this task. Android uses hardware-backed
host/Metal graphics, not software CPU rendering; ordinary app CPU work is not
claimed absent. Android app builds are debug, API 37 / Android 17, MDC 1.14.0.
iOS application builds are simulator debug on iPhone 17 Pro Max 26.4/27.0 and
an iPad 27.0. These are behavioral/visual checks, not performance measurements.

| Check | Fresh result and scope |
| --- | --- |
| FFI static AppBar wire suite | 8 passed in this implementation run: independent v17 bytes, framing/version/capability rejection and existing formats. Initial output was tool output, not a retained full log. |
| Search widget suite | 23 passed in this run: default/explicit placement, retained update/clear, capability and existing lifecycle/callback semantics. Initial output was tool output, not a retained full log. |
| Layout/cache suite | 6 passed; before-fix failure retained. Optional placement identity, narrow exclusion, cache/miss/failure behavior. |
| Android native unit suites | 8 AppBarSearchTest + 15 StaticAppBarMeasurementTest = 23 passed. Independent native assembly/surface expectations, active identity/events, detached fitting, styles/clearing. Surface regression fails before fix. |
| iOS focused native placement test | 1 passed on each 26.4 and 27.0: same navigation/search owner, apply and clear native preference. |
| Full-Dart Android entry/input | Passed: actual Gboard text and Search key, one submission, one result activation, disabled result, leading/action targets, both placements including active updates, style/clear, disposal and retained reopening; root/editor/Toolbar identity assertions. |
| Full-Dart Android theme/async | Targeted final run passed: mounted light → dark → light, current query/results root, loading/error/empty/populated states, activation/disposal. Earlier aggregate run failed stale surface; it is not relabeled green. |
| Android native fitting/application | Final corrected-fixture test passed: standard, medium, large, static/collapsing transitions and search interaction. Content-only native dimensions and Scaffold insets; no Dart replacement heights. |
| Android widths / RTL / text | Passed on Fold cover ~443 dp and inner ~852 dp; RTL with font scale 1.3, real leading/action/result input and disabled state. Final cover captures validate the active display. Native menu labels may clip under constrained RTL; no arbitrary-label-fit claim. |
| Android crowded IF_ROOM overflow | Passed actual native menu tap: leading=1, action=1, result=1; distinct targets. |
| Full-Dart iOS placement | Passed on 26.4 (52.465 s), 27.0 (44.707 s), iPad 27.0 (44.925 s). Real native field/button entry, software-keyboard Search submission=1, activation=1, disabled result, active placement/style updates, disposal=1 and retained reopening. |
| Full-Dart iOS mounted theme | Passed 26.4 (35.361 s), 27.0 (36.654 s): actual system and Dart light → dark → light, rendered surface settlement, error/empty/populated results, 3 distinct keyboard submissions, activation=1, disposal=1, explicit style and clearing. |
| Formatting / patch hygiene | Fixture format check and `git diff --check` passed; only documentation/evidence packaging followed the final behavior run. |

[Selected test output, native bounds and input markers](validation-excerpts.txt).
No full-repository green claim. Newly emitted capability/record semantics are
covered by the focused tests; unchanged publication/navigation suites were not
rerun merely because they are part of search history.

### Native geometry observed, not expected constants

At 1080 px cover width / density 2.4375, final static standard/medium/large AppBars
measured 156/334/373 px; the retained Toolbar measured 1060×156 px and the constrained
SearchBar 309×137 px. Its final global rect was (264,161)–(573,298), below the system
status area. Medium/large collapsing content lived in native AppBarLayouts measured
1080×486 and 1080×525; their empty Dart wrapper dimensions are not native component
heights. These are configured fixture observations, not production constants.
Earlier independent references at 360/840 dp establish native heading fitting;
they are not substituted for exact equal-width application measurements.

## Visual and native-reference assessment

The [independent Android reference](../android-integrated-followup/README.md) directly
constructs the documented MDC assembly, without Natively factories: 24 targeted
native cases, heading combinations, 360/840 dp, expanded/collapsed, light/dark/RTL
and real input. Its measured compact zero-width labels explain the admitted
visibility boundary. Its native styles and motion remain the design reference.
The [parent evidence](../README.md) retains independent UIKit integrated placement,
iPhone/iPad adaptation and transition samples.

Fresh Natively captures below show configured behavior, not independent references
or owner visual approval. Compare with the linked native captures; application
content and the 443/852 versus 360/840 dp widths differ, so these are composition
comparisons, not pixel-identical matches. No claim that all theme/scale/device
combinations were filmed. Complete matched visual acceptance remains bounded by
that evidence; exact matched larger-text iOS placement movies are not newly supplied.

![Android placements and results](android-placement.jpg)
![Android retained theme and corrected static inset](android-theme-static.jpg)
![Android overflow and RTL larger text](android-overflow-rtl.jpg)
![Natively iPhone 26.4 / iPhone 27.0 / iPad 27.0 adaptation](ios-phone-ipad.jpg)
![Mounted iOS 26.4 system/Dart theme and async states](ios26-theme.jpg)
![Mounted iOS 27.0 system/Dart theme and async states](ios27-theme.jpg)

The inspected Android movie includes opening, loading, actual query input,
keyboard-dismissed results, close and reopening. The iOS 26.4 samples show native
opening and closing; transient blur/overlap during dismissal resolves to the
originating page with disposal observed. No stale/stranded surface was observed
in these inspected intervals. This does not establish every interrupted transition.
Prior reviewed cancellation/removal handoff evidence is reused, not retested as a
new placement-specific cancellation matrix.

![Android transition contact sheet](android-motion.jpg)
![iOS 26.4 opening samples](ios26-opening.jpg)
![iOS 26.4 closing samples](ios26-closing.jpg)

## Reproduction and artifact boundaries

- Repository fixture: `examples/counter/lib/search_placement_acceptance.dart`.
- [Android driver](SearchPlacementAcceptanceTest.kt.txt),
  [UIKit application driver](ControlTests.swift.txt),
  simulator appearance helper (`dart run tool/evidence/appearance.dart SIMULATOR`),
  [crowded-fixture variation](crowded-fixture.patch).
- Copy the fixture into the separate generated acceptance project. Run Android
  instrumentation with `-Ptarget=lib/search_placement_acceptance.dart`; omitting
  target accidentally builds the other fixture. The driver is compiled in the
  native host package and reads its existing shared registry; no replacement
  Activity or renderer is required. Use AndroidJUnitRunner with AndroidX runner
  1.6.2 and JUnit 4.13.2, as in the generated-project instrumentation setup.
  Apply the crowded variation only for the crowd/overflow case.
- UIKit driver targets that separate bundle. The appearance helper changes the
  currently booted simulator via `simctl`; use one target simulator at a time.
  Tests require the actual software keyboard and its Search button; submission is
  mandatory, not replaced by result activation.
- [Capture index](capture-index.json) maps original attachments to runtime/timestamp;
  the UUID-named originals remain local. Compact montages are included here.
- Full build logs, xcresults, original captures and raw movies remain **local,
  outside Git** in `/tmp/natively-placement-implementation-20261030/`. In particular
  `android-final-motion.mp4` (~100.27 s) and `ios26-placement-theme.mov` (~208.31 s)
  are not repository artifacts. iOS inspected intervals: opening 172–176 s,
  closing 192–195 s. Android contact sheet: 26–40 s at 3 fps.
- Failed runs and superseded captures remain local, including stale surface,
  wrong-display, initial fixture inset and incorrect driver assumptions. They
  were not deleted or represented as final acceptance.
- Emulator locale/text scale/keyboard selection/light appearance were restored
  after the targeted variants. No physical device was accessed.

## Ownership, abstractions and compatibility audit

Existing abstractions inspected:
- AppBarSearch immutable configuration/controller/projection and native attach/apply.
- AppBar association, assembly, native fitting/service/cache and context invalidation.
- Generic capability/property transport, optional FFI exports, NATM/NATR codec.
- Existing results builder/lifecycle, publication/release and navigation handoff.

Reason a new abstraction is necessary: only the public two-value placement enum
and independently negotiated intent were missing. No new rendering owner,
coordinator, scheduler, measurement algorithm or lifecycle owner was introduced.

Ownership analysis:
- Dart owns: application placement intent, query/results configuration, constraints
  and structural layout; supported explicit styling.
- Natively owns: validation, capability negotiation, native translation, matching
  mounted/fitting configuration and cache identity.
- Native platform owns: intrinsic component design dimensions, internal placement,
  appearance, editing/IME, actual activity, accessibility, transitions and overflow.

Platform requirement being satisfied: explicit app-bar entry using each native
platform's supported configuration, preserving adaptive native active presentation.
Why existing ownership is insufficient: ownership was sufficient; existing public
configuration could not express this independent placement choice.

Flutter API verified: existing full AppBar audit reused; relevant search composition
was previously audited. Flutter baseline: 3.47.2. Intentional deviations: this is
Natively's native search/placement extension, not a Flutter placement API or a
claim of Flutter rendering/navigation equivalence. No other public support admitted.

## Remaining acceptance and verdict

The approved placement feature is implemented with focused behavioral/native input
verification. It is experimental, not a claim of complete adaptive search or Phase
15 acceptance. No additional architectural decision was needed.

- Prior actual VoiceOver/TalkBack, removal-only navigation handoff, interrupted
  opening, disposal/retention and ABI 8 publication evidence is reused for unchanged
  paths. No new actual assistive-technology session or placement-specific owner
  removal session was run. Fresh checks cover native entry/disabled targets/input.
- Older runtime execution is owner-deferred, including iOS stacked fallback. Native
  API availability and host protocol compatibility remain separate.
- Live Dev is excluded by the owner. This report makes no live transport claim.
- Accepted iOS 26.4 navigation title/subtitle legibility failure remains an unfixed
  native limitation; independent UIKit also reproduces it. No hard-edge workaround.
- Native compact heading loss, constrained menu-label clipping and adaptive iPhone
  search-button/iPad-field presentation are recorded, not concealed by custom sizing.
- No new already-open publication supersession, results retention change or scrolling
  correction belongs to this placement slice. Historical search observations retain
  their previously recorded status.

The owner example changed externally during this task and was never restored or
edited by the agent. Its initial and final observed hashes, unchanged Xcode hash,
and implementation inventory are recorded in the manifest. All concurrent work
remains in place. Nothing is staged, committed or pushed.
