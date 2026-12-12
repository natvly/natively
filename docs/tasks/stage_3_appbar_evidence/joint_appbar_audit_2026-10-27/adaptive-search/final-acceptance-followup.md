> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Adaptive search: traversal and application lifecycle follow-up

28 October 2026. **Not ready for an unqualified complete-search commit.**
The actual TalkBack traversal gap and Android full-Dart focused-result-removal gap
are resolved in the bounded tests below. The formerly failing iOS opening-time
removal is now corrected under the owner-approved removal-only handoff: **29
focused native tests and ten actual Dart page/sheet cases pass per runtime**.
[Current implementation, transition samples and exact limits](search-removal-handoff.md).
Historical failure evidence below is retained and explicitly superseded. VoiceOver,
declared legacy-runtime execution and complete matched-motion acceptance remain
unverified. This is not acceptance of those limitations.

## Source, scope and ownership

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch
`phase/15-android-page-transition`, with the pre-existing adaptive-search/ABI-8
working changes. The original traversal round retained no production correction;
the subsequent approved handoff and presentation-root invalidation correction are
identified separately in the [current inventory](search-removal-handoff.md#exact-correction).
The preceding immutable exit-manifest correction and approved ABI-8 restrictions
are preserved. No publication admission, protocol or keyboard policy was expanded. Only the
subsequently owner-approved removal-specific navigation start semantics changed.

Dart owns intent, controller/results State, keys, constraints and structural
layout. Natively owns configuration translation, coherent publication, retained
association and current event authority. UIKit/MDC own editing, IME, focus,
accessibility, native placement and transitions. Existing abstractions inspected:
`NativelyAppBarSearch` on both platforms; the search/editor theme replacement and
teardown paths; existing route `projectPreparation`; Scaffold keyboard exclusion;
ABI-8 publication; and the native Control/application acceptance harnesses.
**Reason a new abstraction is necessary: none established.** Tests extend the
existing owners; no replay, timer, queue or coordinator was added to production.

Platform requirement being satisfied: usable accessible native results and safe
search/page teardown. Existing ownership is sufficient for the passing checks.
The earlier iOS failure crossed search presentation and route removal. The
approved correction keeps the ordinary transition guard and uses the existing
transaction/search owners to wait for UIKit dismissal completion. It does not
remove the guard. The shared local results-root invalidation correction fixes an
independently reproduced resizing error without changing keyboard policy.

## Owner verification: originating page

The owner verified that `Scaffold.resizeToAvoidBottomInset: false` resolves the
originating ListView viewport-resize concern. This verifies the **existing
configurable Scaffold policy**, not a new search exception. Its default is
unchanged; there is no search-specific keyboard compensation. The earlier
[UIKit comparison](originating-page-search-geometry.md) and
[software-keyboard geometry](remaining-acceptance-followup.md#ios-originating-page-appbar-and-listview-separately)
remain the evidence for native AppBar collapse/restore and accompanying native
list-offset adjustment. Those native movements remain intact.

## Acceptance matrix

All fresh executions here are Debug simulator/emulator checks, not physical-device
or performance evidence. Explicit Android target: Pixel_9_Pro_Fold emulator,
API 37.2, MDC **1.14.0**, Expressive light theme with the project's search overlay.
Both independent and Natively TalkBack fixtures use identical content, window,
result buttons, native entry, keyboard-dismissed state and native configuration.

| Requirement | Status / evidence | Boundary |
| --- | --- | --- |
| TalkBack actual traversal | **Fresh pass**, independent MDC 1 test / 23.377 s; Natively owner 1 / 23.158 s. [Reference](final-talkback-true.log.txt), [Natively](final-talkback-false.log.txt). | Real emulator touchscreen exploration, traversal swipes and double taps, not accessibility-focus actions. Reaches editor, enabled and disabled results; enabled activation exactly once; focused native result removal; dismissal restores entry focus. |
| Earlier TalkBack failure cause | **Resolved test driver**. Ordinary shell-injected swipes failed against independent MDC too. | A previous swipe also exceeded the 1080-pixel display width. Valid coordinates alone did not fix the shell injection path. Public emulator-console touch-screen events reach TalkBack correctly in both fixtures. No framework accessibility fix was justified. |
| Android application page/sheet removal | **Fresh pass**, 1 instrumentation test / 43.263 s, **8 cases**. [Excerpt](final-android-dart-lifecycle.log.txt). | Real Dart router/bootstrap: page and sheet × settled removal, theme-and-removal, opening/theme/removal, closing/theme/removal. Actual results root retained through search-only reconstruction; current callback once; all 8 results State instances disposed once; registry returns to zero. No visible orphan SearchView or remaining IME; underlying page accessible. |
| Android keyboard-dismissed reconstruction | **Fresh pass** in the application lifecycle test. | Wait for actual IME acquisition, dismiss with Back, then theme change. SHOWN occurs before MDC's delayed keyboard request: an earlier hidden snapshot incorrectly assumed opening had completed. Corrected test verifies keyboard stays dismissed after replacement. No production keyboard workaround retained. |
| iOS settled page/sheet removal | **Reused historical pass**, superseded by the ten-case run below: 27.0 1 test / 61.163 s; 26.4 1 / 57.454 s. [27.0](final-ios27-dart-lifecycle.log.txt), [26.4](final-ios26-dart-lifecycle.log.txt). | Four actual Dart cases/runtime: page/sheet × removal/theme-and-removal after search settles. Explicit query styling is applied/cleared, current result callback fires once, home becomes hittable, no remaining search field/keyboard. Not interrupted-opening proof. |
| iOS opening/closing, editing and theme-time page/sheet removal | **Fresh pass after approved correction**, 26.4: 1 / 123.167 s; 27.0: 1 / 122.822 s; **ten cases/runtime**, plus 29 native tests/runtime. [Evidence](search-removal-handoff.md). | Existing transaction waits for exact search transition/dismissal completion before removal; no orphan editor/keyboard and surviving Home hittable. Earlier [guard failure](final-ios27-opening-removal-failure.log.txt) is superseded. Programmatic/coordinator cancellation tested; not every real interactive gesture. |
| Independent UIKit immediate removal while opening | **Reused historical failed comparison**, 27.0 scene-backed mounted app. [Log](final-ios27-native-pop.log.txt), [source](FinalSearchPopUIKit.swift.txt). | `transitionCoordinator.to === UISearchController` is true. `popViewController(animated:true)` returns the page, but the page/search remains visible and didPresent still names that page. Earlier headless probes never acquired presentation and are excluded from this conclusion. This does not prove every UIKit configuration behaves identically. |
| Independent immediate dismissal then pop | **Reused historical failed comparison**, 27.0: 1 test, two modes, 4 assertion failures / 35.489 s. [Log](final-ios27-dismiss-before-pop.log.txt), [source](FinalSearchDismissUIKit.swift.txt), [driver](FinalSearchDismissControl.swift.txt). | Both `search.isActive = false` and `search.dismiss(animated:false)` before pop leave the acquired presentation coordinator active. The requested home is not shown. This rejects an immediate-dismissal shortcut; it does not establish that completion-driven dismissal is impossible. |
| Independent completion-driven UIKit dismissal then removal | **Fresh pass**, 26.4: 1 / 30.381 s; 27.0: 1 / 36.664 s. [Source/events](search-removal-handoff.md#confirmed-cause-and-native-boundary). | Four bounded sequences; exact completion-driven handoff succeeds where immediate-pop shortcuts failed. Not universal UIKit configuration or gesture proof. |
| Actual IME composition/candidate + selection | **Reused pass**, [preceding checkpoint](remaining-acceptance-followup.md). | English and actual Japanese candidate input; documented composition-session restart preserves text/valid selection, no duplicate activity/edit events. Native-owner checks, not every application/IME combination. |
| System Back / predictive cancellation | **Reused pass**, [preceding checkpoint](remaining-acceptance-followup.md). | Acquired native progress then cancellation, subsequent dismissal, retired editor/animation inertness. Android API 36 native Back smoke check also passes; not complete API 23–35 execution. |
| Full application async results + ABI 8 | **Reused pass**, [publication report](retained-exit-publication-followup.md). | Loading/populated/fewer/add-remove/empty/restored results, stale completions, current callbacks, close/reopen/removal: Android 1 / 11.505 s; 27.0 1 / 38.602 s; 26.4 1 / 38.419 s. No new publication expansion. |
| Focused-result removal through full Dart async path | **Fresh Android pass**, 1 / 21.858 s; **iOS unverified**. [Actual touch/events](search-removal-handoff.md#independent-android-accessibility-progress). | TalkBack traversal/activation triggers actual asynchronous Dart removal and entry; retained sibling/root identity, disabled discovery, current callback and native dismissal focus checked. Actual VoiceOver remains open. |
| VoiceOver traversal, activation and focus restoration | **Unverified**. | No executable VoiceOver setup was available in these Simulator runs; no physical-device operations authorized. Accessibility tree/actions do not substitute for actual traversal. |
| iPad | **Reused bounded pass**, 27.0 1 / 42.472 s. | Actual asynchronous application results/input and teardown, not VoiceOver or comprehensive adaptive visual acceptance. |
| Legacy compatibility | **Unverified required execution**. | Installed iOS 26.4/27.x, no iOS 16–25; installed Android API 36/37.2, no API 23–35. API 36 Back coverage is not full editing/results/submission/dismissal compatibility. Version-condition tests are not execution. |
| Matched settled native visuals | **Fresh bounded pass**, [side-by-side](final-talkback-comparison.jpg). | Identical light, keyboard-dismissed native content: entry/editor surface, enabled/disabled result geometry and TalkBack target match visually. Not a full dark/text-scale/style/motion matrix or owner visual acceptance. |
| Complete native motion / explicit styling acceptance | **Incomplete**. | Reuse existing native theme/style clearing tests, real-input theme evidence and recorded iOS transitions. Equivalent-content entry/edit/populated/empty/dismiss/cancel/theme sequences with matched keyboard/geometry are not all freshly verified. Settled match is insufficient. |
| Normal/generated integration | **Fresh normal unsigned profile build**, 42.2 s / 15.5 MB; **reused** generated source-inclusion pass. [Log and limits](search-removal-handoff.md#integration-restoration-and-remaining-gates). | Owner target compiles after restoring fixtures; permanent Swift registration preserved, no install. No fresh full generated-application execution. |

### TalkBack reproduction

Permanent matched test:
`examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SearchAccessibilityAcceptanceTest.kt`.
The retained host driver (`dart run tool/evidence/talkback.dart EMULATOR OUTPUT search`) responds to `SEARCH_A11Y`
steps through the emulator's **public console** `event mouse` command. It reads
the local console authentication token without retaining or printing it; no
private Android API is used. Configure TalkBack on the emulator, build/install
the example and instrumentation APK, then run the driver with `true` (independent)
and `false` (Natively), using the explicit emulator serial/console port. The
recorded 1080 × 2424 coordinates are fixture-specific; adapt them if display
geometry changes. Restore prior accessibility settings after use.

The native fixture and shell-negative diagnostic branch are permanent regression
coverage. The expected traversal includes independently supplied enabled/disabled
result labels, one activation, no removed-result focus authority and restoration
to the native search entry. No expected result comes from Natively's focus
implementation. Exact announcements/order beyond the tested reachable nodes are
not claimed.

### Application lifecycle reproduction

Separate permanent fixture:
`examples/counter/lib/search_lifecycle_acceptance.dart`; it does not edit the
owner's example. Android:
`SearchDartLifecycleAcceptanceTest.pageAndSheetRemovalThroughDart` after building
with that target. [Retained Dart source](FinalSearchLifecycle.dart.txt) and
[original complete iOS driver](FinalSearchLifecycleControl.swift.txt) preserve the
interrupted-opening failure as well as settled cases. The earlier retained driver preserves the failure as history. Current permanent
Control runs all ten page/sheet cases, including actual keyboard-visible editing,
opening and closing. The fixture’s 80 ms delayed operations deliberately hit
transitions; they are **test input only**, not a production timer or solution.
The formerly observed small closing-sheet viewport diagnostics were investigated;
a distinct layout-less-ancestor invalidation exception was reproduced and fixed
in the existing presentation root. [Fail-before regression and bounds](search-removal-handoff.md#fresh-regression-and-application-validation).
No claim of polished results acceptance follows from these lifecycle assertions.

## Removal lifecycle decision — approved and implemented

The owner approved ADR-0044’s exact removal-only handoff on 28 October 2026.
The existing transaction is reserved, its BEGIN waits for owned search dismissal
completion, and the ordinary route/sheet removal then runs with the transition
guard intact. Native cancellation does not silently cancel authorized removal;
retired/duplicate completion and teardown are bounded by existing recovery.
[Current implementation and validation](search-removal-handoff.md).
The earlier immediate-pop failures are preserved above as evidence of why the
completion boundary matters, not as an unresolved production blocker or an
accepted native-platform impossibility.

No further removal handoff approval is pending. Complete adaptive search remains
not commit-ready because actual VoiceOver, legacy execution and complete matched
native-motion/visual acceptance remain unverified. No new queue, timer, general
transition waiting or publication admission is authorized by this implementation.

## Protected files, validation and restoration

[Manifest](final-local-artifacts.json) identifies local raw results (not included
in Git). Initial example hash
`807b3283ee21caab20771264fb60f3d0459aee59597e4e549edb5edf2ec46990`;
concurrent owner changes were observed and **not restored or overwritten**.
Xcode project hash remains
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`;
permanent search source registration is retained. No claim that the externally
edited example is byte-identical to its initial snapshot.

Temporary UIKit AppDelegate and diagnostic production logging were restored;
only reproducible probe text remains. The scene-backed probe test is retained as
text because normal Control does not install its disposable root. Permanent
TalkBack/application acceptance tests and their separate Dart fixture remain.
The original four-case settled driver and failing interrupted driver remain
historical evidence. The subsequent permanent ten-case test passes after the
approved correction; the failed run is not relabeled. Current protected hashes
and diagnostic restoration are recorded in the handoff report. No raw recording/build product
is added. No staging, commit, push, physical-device
operation or Phase-15 completion. The accepted iOS 26.4 native navigation-title
legibility limitation and native-default policy remain unchanged.

Flutter API verified: prior ADR-0044 audit reused; no new public API in this
follow-up. Flutter baseline: pinned 3.47.2. Intentional deviations: approved native
adaptive search and Android construction-theme native-editor replacement; no
claim of full Flutter SearchBar fidelity.


## 29 October remaining-acceptance checkpoint

[Updated acceptance matrix, fresh native comparisons, unsuccessful attempts and
restoration](acceptance-2026-10-29.md). The reviewed removal timing gap remains
closed. Four Android MDC/owner light/dark larger-text comparisons and final
full-Dart iOS 26.4/27.0 realistic-results runs pass within their stated bounds.
API 36 adds native-owner essential editing/results/back input, not full legacy
application acceptance. No new production correction was retained.

Actual VoiceOver is unavailable on Simulator under Apple's documented testing
requirements; no physical-device operation was authorized. Supported legacy
runtime execution and fully matched remaining visual/motion cases are still
missing. The initial iOS 26.4 interaction failure remains unexplained despite
successful reruns. These are not silently converted into acceptance. Complete
adaptive search remains not commit-ready; Phase 15 stays open. Owner verification
of `resizeToAvoidBottomInset: false` confirms existing Scaffold policy, without a
new search-specific geometry change.
