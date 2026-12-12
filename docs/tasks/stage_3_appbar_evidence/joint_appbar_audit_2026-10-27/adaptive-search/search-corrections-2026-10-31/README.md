# Focused search corrections — 31 October 2026

> **Follow-up:** [Approved keyboard choice, owner-example spacing and inline alignment](keyboard-spacing-alignment-followup.md) supersedes the historical interactive-option/spacing statements below. It records fresh validation and explicit remaining gaps.

This report covers the five-item owner request, not complete adaptive-search or
Phase 15 acceptance. No physical device, staging, commit or push was used.
All four supplied owner attachments were available and inspected. Their recordings
remain in their original local locations; selected contact sheets are retained here.

## Verdict by issue

| Issue | Finding and result |
| --- | --- |
| Retained results top space | The exact accumulating gap was **not reproduced** with the requested original `padding.top` / `viewInsets.bottom + padding.bottom`, large Chats/subtitle bar, `.appBar + .icon`, retention on/off and repeated scrolled reopening. A separate, confirmed stale local keyboard-inset defect was fixed. Do not equate that correction with proving the owner-specific top-space trigger resolved. |
| Drag keyboard dismissal | **Confirmed and fixed:** wire value 1 was mapped to UIKit `.interactive`; the admitted `.onDrag` request now maps to `.onDrag`. Actual results and ordinary-list drags dismiss the software keyboard on both iOS runtimes; Android's existing native behavior independently passed. Query survives; keyboard submission is observed separately. |
| Android dark search icon | **Confirmed and fixed:** the managed black drawable had no action tint. It now uses the current toolbar theme's `colorControlNormal` ColorStateList through MenuItemCompat. Both placements, retained menu identity, enabled/disabled colors and query-style clearing are covered. No replacement palette. |
| iOS transitions | **Verified bounded native behavior:** matched UIKit also overlaps/cross-fades originating content/results and collapses/restores navigation chrome. Inspected light/dark opening/closing and rapid reversal showed usable reopening, with no Natively-only stranded surface identified. This is not blanket acceptance of every frame in the owner's recording. No transition workaround added. |
| Entry/hot reload | Placement-only changes pass independently of entry. Unequal retained entry is deliberately rejected today, including hot reload. ADR-0044 now contains a **not-approved** narrow hidden-only reconfiguration/capability-2 proposal. No entry guard was removed. |

## Causes, changes and owners

Production corrections in this task (all other current checkout changes predate or
belong to the larger uncommitted search implementation):

- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: existing environment
  update refreshes attached search-local geometry before root snapshot dedup;
  `.onDrag` mapping corrected. Existing notifications remain the only source.
- `native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift`: existing local
  environment closure extracted into `refreshEnvironment()`, shared by results
  layout and host environment updates. Association/window/positive-bounds and
  byte-equality checks remain; teardown cannot emit.
- `native/android/src/main/kotlin/com/natively/android/NativelyAppBar.kt`:
  current theme owner exposes the native toolbar action tint state list.
- `native/android/src/main/kotlin/com/natively/android/NativelyAppBarSearch.kt`:
  apply that state list to the existing managed MenuItem. Native IF_ROOM,
  overflow, activation and editor reconstruction policy remain unchanged.

The local keyboard defect occurs because the full-screen results view can remain
440 × 956 while keyboard occlusion changes. Previously the search-local sample was
only refreshed by results layout, whereas the existing keyboard notification
refreshed the page/root environment. No bounds change meant stale local inset 0.
The correction samples the same existing environment owner on that update; it
does not create another keyboard policy or change Scaffold resize behavior.

Permanent regressions:

- `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`:
  `testSearchEnvironmentRefreshesKeyboardWithoutResultsRelayout` and
  `testOnDragKeyboardDismissalUsesImmediateNativeDragModeAndClears`.
- `examples/counter/android/app/src/test/kotlin/com/natively/android/AppBarSearchTest.kt`:
  `iconEntryUsesCurrentNativeActionTintAcrossThemesAndQueryStyleClearing`.
- `packages/natively_widgets/test/app_bar_search_test.dart`:
  icon placement updates/clearing through hidden, opening, active, dismissing and
  completed-hidden phases; equal IDs/root/current submission, unequal entry rejects.
  These injected lifecycle events characterize Dart admission, not native idle proof.

The text-input specification, supported surface, API audit and ADR-0017/0021 now
say `.onDrag`; ADR-0044 records the corrections and separate proposal.

Existing abstractions inspected:
- Host keyboard/environment sampling and search results layout/environment closure.
- Native scroll property application, Android toolbar theme/menu ownership.
- AppBarSearch update admission, controller/events and AppBar prevalidation.
- Existing search presentation, retained root, disposal/retention and release owners.

Reason a new abstraction is necessary: none for the corrections. Small methods on
existing owners share existing sampling/tint logic. The entry proposal changes a
contract, not an implemented owner or state machine.

Ownership analysis:
- Dart owns application composition, requested padding, explicit styles and structural layout.
- Natively owns validated translation, presentation-local environment and event routing.
- UIKit/MDC own native appearance, safe area, editing, keyboard dismissal and search motion.
- Platform requirement: keyboard occlusion can change without results bounds changing;
  native onDrag differs from interactive; menu drawables need native themed action tint.
- Why existing ownership was insufficient: the owners were correct, but one notification
  path omitted local resampling and two property mappings were wrong. No extra owner needed.

## Geometry and input evidence

The dedicated source is [search_corrections_acceptance.dart.txt](sources/search_corrections_acceptance.dart.txt).
It uses a non-resizing results Scaffold and the requested MediaQuery list padding,
not the owner's subsequently edited vertical-20 padding. The owner example was
read only. It has a system-brightness Theme; the visible legacy “Theme” button's
unused fixture flag is not the theme test mechanism. Actual appearance was changed
at simulator/system level. The 80 ms reversal is deliberate matched **test input**,
not production transition timing or a remedy.

[26.4 correlated excerpt](excerpts/geometry-26.log) and
[27.0 correlated excerpt](excerpts/geometry-27.log) retain selected changes from
identified light runs, not every frame. Results bounds stay 440 × 956. Native safe
area top changes between approximately 187.33 and 116 as navigation chrome
expands/collapses. Dart receives that local safe area. Native list contentInset and
adjustedContentInset are zero: the application-requested padding is applied once.
Keyboard intersections of 345 (26.4) and 347 (27.0) reach the local Dart environment;
when occluded, padding.bottom becomes zero and viewInsets carries the keyboard.
The chosen retained scrolled run remains at y=276.6667 across reopening, without
an increasing inset or offset. Non-retention mounts fresh State and returns to the
fresh list position; native environment/root identity is not reset to manufacture
an event. Different drag sequences have different offsets and are not timing or
finger-latency measurements.

The first visible top area can change with native bar state, and a retained
scrolled list intentionally reopens at its retained offset. Those observations do
not prove that all space visible in the owner's recordings is explained. The
specific unexplained accumulating top gap remains unconfirmed; no arbitrary
padding/offset or geometry replay was introduced.

Software-key taps enter `Report` on iOS (native capitalization), then the actual
keyboard Search key delivers one application submission. Results drag dismisses
the keyboard while retaining the query; ordinary TextField/list drag also works.
Android real typing/IME Search delivers `report`; results and ordinary drags change
`mInputShown` true→false. [Compact Android evidence](excerpts/android-input.txt).
Managed icon activation and Back each produced one activity transition; public
activity is not treated as keyboard visibility or disposal completion.

## Matched UIKit visuals and inspected motion

The [independent source](sources/UIKitReference.swift) uses the same managed
UISearchController integrated-button placement, title/subtitle, native background,
scrolling origin, `.onDrag`, full-size results and retained results controller.
Its origin scroll view is registered as top content scroll view; the earlier plain
UIView origin was not an equivalent navigation-collapse reference and is excluded.
The scene inherits system appearance. Application rows/extra fixture buttons and
button metrics are not pixel-identical; they do not establish search-control
misconfiguration. No pixel-equivalence or precise transition-duration claim.

- [26.4 light settled](captures/origin26-review.jpg), [27.0 light settled](captures/origin27-review.jpg).
- [26.4 light opening](captures/transition26-opening.jpg), [closing](captures/transition26-closing.jpg).
- [27.0 light opening](captures/transition27-opening.jpg), [closing](captures/transition27-closing.jpg).
- [26.4 dark settled](captures/final-26-IntegratedDark.jpg), [27.0 dark settled](captures/final-27-IntegratedDark.jpg).
- [26.4 dark opening](captures/final-transition26-opening.jpg), [closing](captures/final-transition26-closing.jpg), [reversal](captures/final-transition26-reversal.jpg).
- [27.0 dark opening](captures/final-transition27-opening.jpg), [closing](captures/final-transition27-closing.jpg), [reversal](captures/final-transition27-reversal.jpg).
- [26.4 reversal/reopen](captures/final-26-RapidReversal.jpg), [27.0 reversal/reopen](captures/final-27-RapidReversal.jpg).
- Android automatic icon: [light](captures/android-auto-final-light.png), [dark](captures/android-auto-final-dark.png);
  appBar icon: [light](captures/android-system-light.png), [dark](captures/android-system-dark.png).

Motion sheets show Dart above UIKit; labels are absolute recording seconds. Frames
are aligned to logged input approximately, not exact animation phase: recording
creation timestamps have limited precision. Opening/closing content overlap and
native title collapse occur in both. Rapid reversal returns to usable origin and
reopens in both. Settled dark surfaces and native search appearance adapt on each
runtime. No Natively-only animation compensation was justified by these sequences.
These simulator observations are offered for review, not owner visual sign-off.

## Fresh validation and exclusions

| Check | Fresh result |
| --- | --- |
| iOS native regressions | Both new tests fail on pre-correction code, pass on 26.4 and 27.0; final focused two-test runs have 0 failures on each. |
| Android native regression/class | New tint assertion fails without tint; a SearchBar-overlay-color candidate also fails the independent toolbar expectation. Final native toolbar theme path: 10 tests, 0 failures, Robolectric SDK 34, MDC 1.14.0. |
| Dart search tests | 28 pass, including placement/entry characterization. |
| iOS light full-Dart + independent UIKit | Two UI tests per runtime, 0 failures; real keys, Search submission, drag, retained reopen; Dart disposal/reopen and ordinary-list drag additionally covered. |
| iOS final dark + reversal | Two UI tests per runtime, 0 failures; 3 retained reopen cycles and 2 reversal/reopen cycles per application. Frames inspected, not just callbacks. |
| Android live | API 37 emulator, hardware GPU, debug FFI fixture: both icon placements, system light/dark, real typing/submission, results/ordinary drag and activation/Back. No Android production drag change. |

Test reports/excerpts are under [excerpts](excerpts). iOS simulator applications
are debug builds; no scrolling/performance or physical-device inference. No fresh
full-repository, VoiceOver, older-runtime or Live Dev claim. Existing disposal,
publication, navigation and accepted iOS 26.4 title-legibility evidence is reused;
these corrections do not reopen or resolve those separate contracts.

Failed/invalid setups remain local and are not silently converted into success:

- `matched26/27-origin-dark`: the Dart fixture was light while reference was dark.
- `system-dark26/27`: the independent scene still forced light. Scene inheritance
  was corrected, not production search colors.
- `matched-dark-final26/27`: settled tests passed but recorder output was empty;
  excluded from motion claims and replaced by final `dark-motion26/27` recordings.
- The red environment regression's diagnostic collection timed out after its
  recorded assertion failures; that is not a search transition timeout.
- Early Android typing before editor focus produced an empty query; later actual
  keyboard-visible input is the evidence used. Requested input alone is not proof.

## Reproduction and artifact ownership

Sources here are disposable reproductions, not production additions. Use the
existing separate search acceptance project with the Dart entry point above;
copy current native SDK sources, optionally apply `disposable-metrics.patch` there
only. The independent reference requires a scene-based UIKit target. Its driver
uses existing Control XCUITest infrastructure and app identifiers shown in source.
Run `testCorrectionsDart`, `testCorrectionsReference`,
`testCorrectionsIntegratedDark`, and `testCorrectionsRapidReversal` on the named
runtime, with software keyboard enabled. Dark tests require system dark on both
apps; the reference scene must inherit it. Restore appearance afterward.
Both iOS simulators were restored to light; Android returned to its initial dark
setting. No production instrumentation or native behavior timer was retained.

Raw movies, xcresults, full logs and builds are **local only**, not included in Git:
`/tmp/natively-search-corrections-20261031/`, including
`matched26-origin-light.mov`, `matched27-origin-light.mov`, `dark-motion26.mov`,
`dark-motion27.mov`, and their logs/results. Contact-sheet generation scripts and
exported attachments also remain there. Earlier raw runs are retained. The owner's
Downloads and temporary recordings were preserved. Only the five separately
approved rebuildable Build directories were removed for storage; no evidence was
deleted. The approved Runner DerivedData Build folder was subsequently regenerated
(150 MB observed at final review); it was left intact rather than disrupting a
concurrent build. Retained compact files have a SHA-256 manifest.

## Preservation, API audit and remaining decision

The protected example changed externally during this task:
initial `82a9f941082302e47a2cca8fc14fb21a57d3e6b09cd4536acdd0353900b40014`,
latest observed `f8004a80b7f82e141e746151a9d0b66f44936519e68405e3eaa73d43040b05d3`.
It was not restored or overwritten. Xcode project remains
`cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
No stage/commit/push. ABI 8, publication and navigation semantics are unchanged.
The index is empty. Scoped tracked diff checks pass; the global check also reports
trailing whitespace in the protected owner example at line 121, left untouched.
The compact package has no trailing whitespace outside its retained patch syntax.

Flutter API verified: existing complete pinned AppBar audit reused;
AppBarSearch/placement/entry are intentional Natively extensions. The touched
scroll request is `.onDrag`; native mapping corrected without admitting Flutter's
separate interactive option. Flutter baseline: 3.47.2. Intentional deviations:
native presentation/placement and existing declared supported surface; no new
Flutter equivalence claim. No new public API is implemented here.

Remaining decision: approve or reject ADR-0044's **proposed** hidden-only retained
entry reconfiguration and independent capability 2. The current construction-only
rule remains authoritative. Separately, the precise owner-specific accumulating
top-space trigger is not explained by this controlled reproduction. Broader
search visual/assistive/runtime acceptance and Phase 15 remain open.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
