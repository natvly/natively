# Rapid reopening and implicit tonal AppBar fitting — 4 November 2026

Owner-approved **R2 and T1 are implemented** through the existing iOS owners. No new public API, ABI, dependency, presenter, queue, timer, retry or synthetic production activation was added. F1 remains rejected; F2 remains unapproved and unimplemented. Phase15 remains open.

## Causes and correction

**Received rapid opening was blocked by Natively.** `setMenuActive` treated every retained presentation record as an interactive menu. UIKit had already announced dismissal, but its animation completion could arrive over a second later. A different button's received Dart `open()` request was refused in that interval. This differs from a pointer contact consumed by the native popup before it reaches an ordinary button callback.

R2 allows a fresh explicit request to reach the existing public UIButton opener when **all** earlier records are closing modern button menus. An active menu still blocks another owner. Current association, publication, enabled, visibility, search/navigation and nonempty-content checks remain. UIKit can refuse the request; nothing is retained for replay. Existing configuration identity and completion authority prevent an old A completion from closing a newer A or changing B. Each controller can remain open during its own exit while another reports entry; this is asynchronous observation, not two interactive menus.

**Implicit filled-tonal used standalone fitting in an AppBar.** The previous [contextual-fitting correction](../content-only-fitting-2026-11-04/README.md) deliberately excluded tonal. The existing [outer-background correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/outer-background-correction.md) correctly suppressed a duplicate surface around that standalone factory, but could not make its short oval into toolbar-fitted content. The defect affected equivalent ordinary and menu-associated buttons; body-anchor support and menu association were not its cause.

T1 extends `ButtonConfiguration.usesToolbarContentOnlyIcon` to **implicit** profile3 on iOS26+. Measurement and construction consume that same policy. The existing bar-item owner gives eligible tonal controls one isolated toolbar background. Explicit factories, geometry, palette, control size, corners, sharing and requested action grouping retain their mapping. A requested group may legitimately have a shared capsule. Body fitting and pre-iOS26 behavior are unchanged. No fixed dimensions or offsets were introduced; the same UIButton survives association and style changes.

A new retained-update regression also exposed stale background policy when **only the parent AppBar grouping changed**. The existing configuration transaction now includes retained buttons whose parent/leading/group context changed. Clearing restores the contextual default. Existing prominent-glass suppression, singleton partitioning, foreground contrast and live subtree allocation remain intact.

## Matched visual evidence

![Matched iOS27 before, after and independent UIKit](evidence/application-native-matched-27.png)

Rows are labelled; columns are leading menu, action menu and ordinary action. Same implicit tonal constructor, regular-weight ellipsis, toolbar context, native window theme and Dart brightness. The reference imports no Natively code and retains UIButton custom views. Crops are uniformly scaled, with no geometry/color alteration. Native differences between26.4 and27.0 are preserved.

Painted bounds are measured from screenshot pixels, independently of native frame or tap-target assertions. On26.4, all three after-controls measure132×132px at3× in both themes; light glass uses its four-axis bright rim because dark-pixel thresholding alone sees only the glyph. On27.0 they measure132×132px dark and136×133px light (native halo/antialiasing), **the same bounds as the independent reference**. The three controls align on the same center line. Before frames visibly show shorter standalone ovals; after frames show one circular native toolbar surface. No ordinary simple-icon representation was changed to make a comparison pass.

[26.4 comparison](evidence/application-native-matched-26.png), [native opening/dismissal frames](evidence/menu-transition-comparison.png) and the retained [application motion](evidence/application-opening-dismissal-27.mp4) / [independent UIKit motion](evidence/uikit-opening-dismissal-27.mp4) accompany this report. The transition board samples idle, native pressed feedback, opening, settled and dismissed phases independently; it is not a frame-synchronized animation benchmark. The reference has different body content and consequently different blur beneath the menu. Inspecting settled properties alone is not counted as visual acceptance. Explicit configurations and body controls retain legitimate different native surfaces. Decorative avatar color/clipping remains application content, separate from the button/toolbar background.

## Input and lifecycle evidence

The protected Counter source at task start was copied byte-for-byte into an isolated normal generated application. Its body icon/text callbacks explicitly call `MenuController.open()`. Diagnostic logging was added only to that disposable SDK copy; production hosts contain none of it.

| Evidence | Observation |
| --- | --- |
| Before, Counter copy26.4 | Icon117 willEnd at1793823874.122169; text118 native input.168035, Dart callback.168636, request.168986, native command.175361. No configuration/display for118. Old117 completes1793823875.325397. Four received cross-owner requests were refused. |
| After, same Counter copy26.4 |117 willEnd1793824937.659714;118 input.706903, command.712969, configuration.713481, display.729247;117 completes1793824938.863798. Reverse118→117 also displays117 before118 completion. Only each matching controller closes. |
| Independent UIKit26.4 | body0 willEnd1793823607.702587; body1 request.752204, display.760138; body0 completion1793823609.306951. Reverse request also accepted before completion. Public native API, no Natively import or retry. |
| Current generated application26.4/27.0 | Real pointer bursts across body icon/text/avatar and AppBar leading/action/avatar, direct opening, nested checked/disabled selection, current generation1 callbacks once, enabled/disabled whole triggers, declined callback, outside dismissal, reopening, live avatar badge/State retention, owner removal and continued AppBar selection. Two executed tests pass per runtime. |
| Deterministic native completion regression | A→B→A with held public animators; native refusal reports no opening; active/disabled targets refuse; old A cannot close new A or change B; B closes only B; current A completion closes A once; reset retires callback authority. Existing R1 tests retained. |

The application burst driver attempts six adjacent pairs and records contacts **and** actual received commands. Some reverse/cross-slot contacts are consumed by the native overlay or hit a visible row. They are not claimed as received `open()` calls. Body icon→text and text→avatar are observed during older dismissal in the new fixture; the byte-identical Counter flow establishes both directions during dismissal. AppBar completion isolation is established independently by the held-animator host test. No promise that every rapid physical contact opens a menu is made. No custom input forwarding was added.

Owner removal in the pointer fixture happens after explicit outside dismissal; removal while a presentation owns completion is covered by native lifecycle tests, not mislabelled pointer evidence. Live avatars show stable B1/B2 State identities after decoration changes. UIKit checked rows are native snapshots; Dart remains checked-state/callback authority on subsequent opening.

## Fresh validation and preserved failures

| Check | Result |
| --- | --- |
| Failing-before new regressions | Tonal policy4 failures; cross-owner completion/admission9 failures, against task-start production sources. |
| Intermediate real defects | First patch broke the existing explicit-prominent factory exclusion; corrected implicit-only eligibility. New parent-only grouping regression then failed3 assertions; corrected existing transaction invalidation. Both failed logs retained. |
| Native26.4 |37 focused fitting/navigation/background tests pass. |
| Native27.0 final |62 pass:21 fitting,31 navigation/menu,8 subtree and2 background/identity tests. |
| Generated application26.4 |2 executed tests pass,128.422s. |
| Generated application27.0 |2 executed tests pass,133.683s. |
| Independent native references |26.4 tonal and rapid tests pass;27.0 both pass, with additional recorded rapid and tonal motion runs. |
| Dart |22 native-menu widget tests pass; targeted controller analysis clean; formatting1 file/0 changes. |
| Android |5 native menu unit tests pass in the existing generated project; Android implementation unchanged. No adb target available for fresh input. |

All earlier failures remain externally under `/Users/binemmanuel/.codex/tmp/natively-menu-rapid-tonal-20261104/`. Compact native failure/pass excerpts, actual callback/command traces and Android XML are retained in [evidence](evidence/). Zero-executed runs are not acceptance. Fixture errors are distinct: initially route switching changed the already-captured initial route; light-mode fixture used dark Dart tokens; burst input legitimately selected rows before once-only counts were reset; owner-removal double-tap behind a popup did not invoke that button. Stale installed test runners repeated an older assertion on26.4; a fresh task-owned runner build/install produced the passing current suite. One failed result bundle never finalized; its full log/movie remain. No valid semantic assertion was removed to accommodate production behavior.

## Ownership and exact inventory

Existing abstractions inspected:
- Shared resolved button configuration, ordinary host selector and contextual hosted measurement.
- `ButtonConfiguration.usesToolbarContentOnlyIcon`, `configureNativeButton`, bar background ownership/singleton grouping and retained configuration transaction.
- MenuAnchor association/current token validation; `NativelyConfiguredButton` public hooks; `NativelyMenuPresentation`, `setMenuActive`, `observeMenu`, `finishMenu` and existing reset/search/publication guards.
- Existing Compose menu presenter and native subtree slot allocation (unchanged).

Reason a new abstraction is necessary: **none**.

Ownership analysis:
- Dart owns: application content, checked State, current callbacks and explicit open/close intent.
- Natively owns: contextual configuration, current association/selection validity, retained identity and per-configuration lifecycle observation.
- Native platform owns: fitting, painted surfaces, placement, animation, focus, accessibility, pointer interception and presentation acceptance/completion.

Platform requirement being satisfied: public UIKit can accept another button while an older menu exits. Why existing ownership is insufficient: the existing record lifetime incorrectly doubled as global admission ownership. R2 changes that guard; it does not create another coordinator. T1 corrects the existing contextual default.

Changes in this follow-up (relative to task-start snapshots, not the entire dirty checkout):
- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: bounded R2 guard; tonal default sharing; parent-context invalidation.
- `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`: implicit tonal eligibility only.
- `native/ios/Tests/NativelyIosTests/ConfiguredButtonFittingTests.swift`: independent native fitting/exclusion/clearing regression.
- `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`: cross-owner admission/completion regression.
- `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`: leading icon/action avatar, ordinary neighbors, association/style/clearing/grouping/native identity regression.
- `packages/natively_widgets/lib/src/native_menu.dart`: controller observation documentation only.
- ADR-0047, SUPPORTED_SURFACE, ROADMAP and this task-owned report/fixtures/evidence: approved contract/provenance and limits.

No Counter source or Xcode change was made by this follow-up. The protected icon example changed concurrently during execution; it was not restored or overwritten. Its task-start hash and final observed hash are recorded separately from untouched Xcode/test/Form hashes. The acceptance fixture remains frozen to its declared source. Branch remains `phase/15-theme-adaptive-design`; no staging/commits/pushes, Python, new/physical devices or cross-chat messages.

## Reproduction and API boundary

Use existing authorized devices only, exact simulator IDs and `-parallel-testing-enabled NO` (no automatic clones). Full command selections are retained in evidence. Native tests run from `native/ios`, scheme `NativelyIos`. Dart runs from `packages/natively_widgets`: pinned `dart test test/app_bar_native_menu_test.dart`, `dart analyze lib/src/native_menu.dart`, and formatting check. The isolated Android generated project runs `:app:testDebugUnitTest --tests com.natively.android.NativeMenuTest` with its existing wrapper.

[Application fixture](sources/acceptance.dart.txt), [independent UIKit reference](sources/AppDelegate.swift.txt), [pointer/paint driver](sources/ControlTests.swift.txt) and [reproduction notes](sources/reproduction.md) preserve the exact configurations. The application fixture uses existing MenuAnchor/MenuController composition and normal production transport/hosts; diagnostic additions only log. It is not a new renderer or alternative implementation.

Flutter API verified: existing complete [MenuAnchor/controller/row audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md), button baseline audit and [submenu/body audit](../../body-submenus-2026-11-04/api-audit.md) reused; no constructor/property admission changed. Ordinary null-onPressed remains disabled, including association; no ordinary button nativeMenu API/configuration was restored.

Flutter baseline:3.47.2 / Dart3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native appearance/fitting and conditional native request acceptance; completion-based asynchronous `isOpen` observations, including R2's per-owner exit/entry overlap. Native snapshots and documented older-runtime boundaries remain explicit.

## Remaining acceptance / readiness

**The bounded R2/T1 corrections are ready for review; the whole native-menu slice is not fully accepted or commit-ready.** This report does not claim Phase15 completion.

Fresh input uses native button/menu accessibility labels and enabled/checked traits through XCTest pointer activation; it is not VoiceOver traversal/speech/focus-restoration acceptance. Reuse the [body audit/Escape comparison](../../body-submenus-2026-11-04/implementation-evidence/keyboard-and-audit.md): description/trait audit passed; injected Escape also failed to dismiss the independent native reference, so no Natively-specific cause is established. Full VoiceOver and hardware-keyboard acceptance remain open.

Android target5554 is absent (earlier emulator crash); no restart/new device or automation/settings change was attempted. Existing [Android input/reload/TalkBack evidence](../rapid-reopen-2026-11-04/README.md) remains valid only for its recorded flat-menu scope. Full TalkBack interaction and fresh nested-menu Android input remain open. Older iOS16–17.3 direct-opening contract/execution remains unresolved; no installed target, hidden floor increase or essential-action no-op was introduced. R2 does not extend that boundary.

No new search/overflow integration or actual iOS VM hot reload/restart acceptance is claimed; focused guards and native reset coverage are reused. Fresh fitting covers paired leading/actions, light/dark, RTL and1.8 text scale; exhaustive narrow-width/overflow/search/navigation interaction still remains under the broader acceptance plan. Explicit appearance transition screenshots supplement existing fitting tests rather than claiming every styling combination.

No dependency/build change occurred in this correction. Reuse the earlier matched **actual flat-menu integration** cost:770,420 APK bytes (+3.65%;21,133,163→21,903,583). The831,146-byte result is **probe-only evidence**. These are not fresh body/submenu-extension or R2/T1 release measurements. Earlier bounded launch/PSS samples retain their original tooling limits; no new startup, first-frame, allocation/leak or memory claim is made. Current full-slice release/performance acceptance remains open.
