# Rapid reopening and remaining acceptance — 4 November 2026

**Approved R1 is implemented. The reproduced framework rejection is corrected; the complete menu slice is not commit-ready. Phase15 remains open.** F1 remains rejected and was not implemented. F2 remains unapproved. The existing fitting, doubled-background, contrast and live-avatar corrections remain intact.

## Cause and bounded correction

A real short-tap activation reached the native button, ordinary Dart callback, MenuController.open and native command while UIKit was dismissing the previous menu. Natively rejected it because its retained presentation was still awaiting the old animation completion. Matched independent UIKit accepted a new presentation in that interval. This was an overly broad framework admission check, not an appearance complaint or an assumed UIKit defect.

The existing configured UIButton now reports matching dismissal **start**, beside its existing configured/displayed/completed hooks. The existing host permits fresh explicit intent only for the same retained, visible17.4+ button/item/source/association during its matching dismissal. Every existing publication, enabled, ownership, search and current-descriptor check remains. UIKit may accept or refuse the request; Natively neither retains nor retries it. Accepted native configuration identity replaces the old identity. An older completion cannot close that replacement. Refusal preserves the previous completion's authority.

Controller observation remains completion-based: accepted overlap stays continuously open, without an artificial close/open pair. Final matching completion closes once. Native removal/reset still disposes through the existing owner, without calling disposed application callbacks. No timer, debounce, synthetic production input, replay, queue, coordinator, renderer, ABI, dependency, public signature or structural layout change was added. `setMenuActive` is internal rather than private only to permit deterministic @testable admission testing.

Owner approval is the explicit **“Approve R1”** reply, recorded in [the bounded decision](lifecycle-decision.md) and [ADR-0047](../../../../adr/0047-appbar-application-native-menus.md). The proposal is not treated as its own approval.

## Before/after and independent interaction

| Evidence | Result and limit |
| --- | --- |
| Actual recorded-before26.4 | Matching willEnd1793801929.956364; input .988804; native command1793801930.006397 rejected with one retained presentation; old completion1793801931.162594. [Received events](evidence/received-before.log), [film](evidence/application-before.mp4). |
| Deterministic regression before R1 | One test, **four failed assertions**: fresh request never reaches native configuration, older completion closes the expected replacement, completed reopen count consequently wrong. [Failure](evidence/native-before-owner-summary.log). |
| Same regression after R1 | **One passed**, including refusal/acceptance, duplicate/current/foreign configuration, owner mismatch, disabled state, retained item/button identity, delayed completion and reset. [Pass](evidence/native-after-summary.log). No assertions removed. |
| Actual application26.4 | Four short-contact cycles per icon/avatar. **All eight received requests in the dismissal window** produced a new configuration/display before the older completion. [Native](evidence/r1-triple26-rapid-native.log), [Dart](evidence/r1-triple26-rapid-dart.log). |
| Actual application27.0 | Eight coordinate cycles passed. Two icon requests were received during dismissal and accepted before old completion. Avatar cycles opened/dismissed, but do **not** establish avatar sub-completion admission on27: contacts were consumed or arrived after completion. [Native](evidence/r1-coordinate27-rapid-native.log), [Dart](evidence/r1-coordinate27-rapid-dart.log). |
| Independent UIKit26.4 | Same public UIButton mapping, toolbar/content/rows/light runtime, request deferred one main-queue turn to match asynchronous callback delivery. Four cycles each; **eight accepted overlap windows**. No Natively imports. [Source](sources/independent-reference-current.swift.txt), [events](evidence/reference-r1-triple26-native.log). |

Representative timestamps (seconds since epoch; configured/display events identify real UIKit acceptance):

| Run | Old dismissal starts | Received input | Explicit native request | New menu displayed | Old completion |
| --- | --- | --- | --- | --- | --- |
| Application26.4 icon | 1793804001.970801 | 1793804002.000566 | 1793804002.017304 | 1793804002.036130 | 1793804003.125360 |
| Application26.4 avatar | 1793804022.120437 | 1793804022.234088 | 1793804022.240937 | 1793804022.260566 | 1793804023.345961 |
| Application27.0 icon | 1793804266.555199 | 1793804266.584991 | 1793804266.601662 | 1793804266.620420 | 1793804267.464759 |
| Independent26.4 icon | 1793804102.703608 | 1793804102.750914 | 1793804102.754377 | 1793804102.765629 | 1793804103.858141 |
| Independent26.4 avatar | 1793804122.236893 | 1793804122.284267 | 1793804122.287426 | 1793804122.299125 | 1793804123.359809 |

Ordinary opening is **one short tap**. Rapid multi-contact driver sequences deliberately exercise overlap: an initial contact can select a row occupying the anchor's previous location, and another can activate the exposed button. They do not introduce an extra required activation. Event logs distinguish contacts from received button callbacks. UIKit may consume contacts during native transitions; no promise that every transition contact becomes an activation is made. The independent reference does not refresh its check visual after selection; it establishes interaction timing, not identical application-state snapshots. Apple's public hooks establish configuration/completion ownership, not a guaranteed millisecond reopening window; official references are in the decision.

## Inspected native visuals and motion

[Corrected icon film](evidence/r1-icon26.mp4), [corrected live-avatar film](evidence/r1-avatar26.mp4), [matched independent UIKit film](evidence/r1-reference26.mp4). Each is a nine-second crop of an actual native recording, not a generated mockup. Application films use the production R1 host with logging-only hooks in a disposable SDK copy. Final normal, **uninstrumented** generated builds were tested separately. Crops preserve full toolbar width; they show native press/blur/stretch, application menu, dismissal and one persistent toolbar surface. Avatar State remains2; composition is live, not a static menu projection.

![Application icon transition frames](evidence/icon26-sheet.png)

![Application avatar transition frames](evidence/avatar26-sheet.png)

![Independent UIKit transition frames](evidence/reference26-sheet.png)

The prior [painted-bound comparison and fitting evidence](../content-only-fitting-2026-11-04/README.md) is reused:32pt avatar paint, native symbol metrics, plain/filled/explicit glass, light/dark, RTL, text scale1.8, leading/actions, clearing and neighboring groups. Fresh transition inspection found no reintroduced doubled background.27.0 coordinate-run attachments and physical XS release idle/dark snapshots were also inspected. A27.0 recording attempt failed with resource-busy while this task's older recording was active; no nonexistent coordinate-run film is claimed.

![Physical XS18.7.11 release idle controls](evidence/xs-idle-small.png)

## Fresh checks and preserved failures

| Check | Fresh result |
| --- | --- |
| Focused iOS26.4 native | **59 passed**: navigation30, menu3, fitting18, subtree7, background1. |
| Focused iOS27.0 native | **23 passed**: new lifecycle1, menu3, fitting18, background1. Counts overlap26.4; do not sum as distinct tests. |
| Dart menu | **15 passed**; native_menu.dart analysis clean; formatter changed zero files. |
| Normal generated iOS26.4 | **3 passed**: repeated short opening/outside dismissal for icon/avatar, dark checked/disabled row and current generation callback once, programmatic open and owner removal, accessibility element-detection audit. |
| iOS27.0 coordinate application | **3 passed**, same focused cases plus overlap input. |
| Independent UIKit26.4 | **1 passed**, eight overlap cycles. |
| Authorized physical iPhone XS18.7.11 | Normal generated **release** app built/installed with existing signing assets; **3 passed**: icon/avatar short cycles, current callback once/selection/disabled row/controller/owner removal, element-detection audit. This is real physical input, not16–17.3 fallback execution or a traced sub-completion race. |
| Android API36 | Actual pointer opening, D-pad/Enter selection once, Back/reopening, whole-trigger disable, callback declining to open, retained updates; normal resident hot reload and hot restart observations. Native application source unchanged by R1. |
| Android automatic overflow | Actual AppCompat overflow entry activation invokes the ordinary callback and opens the Expressive application menu, then D-pad selection fires once. No conditional test counted as exercised coverage. |
| Android visible avatar and stale snapshot | Task-only avatar-pair fixture opens by pointer; onOpen updates checkbox callback to null. Still-enabled-looking frozen row is tapped: **calls stays0**, lifecycle1/1. Reopen shows native disabled row; disabled-row input does not invoke selection. Avatar State remains2. [Fixture](sources/snapshot-fixture.dart.txt). |

Android reload changed application text in184ms, retaining State/calls and native ActionMenuItemView identities `9a14bb2/c69a703`; selection advanced once. Restart205ms reset State/calls and produced new controls `a77c56c/ae2735`; Back/reopen/keyboard selection worked. Those are runtime observations, not a claim that native code hot reloads. [Reload](evidence/android-reload-input.log), [restart](evidence/android-restart-input.log), [guard input](evidence/android-guard-input.log).

![Visible avatar snapshot, rejected stale action and reopened disabled row](evidence/android-snapshot.png)

![AppCompat overflow followed by Expressive application menu](evidence/android-overflow-comparison.png)

Preserved failed attempts are distinguished from production defects:

- Initial deterministic fixtures used a non-UIButton tag, an incomplete wire shape, then a test hook overwritten by normal batch reconfiguration. They are not failing-before product evidence. `native-before-owner` is the valid four-assertion failure.
-27.0 triple-contact test failed because XCTest could not locate the obscured anchor before issuing the burst. Coordinate input corrected that driver issue; the original failure remains retained.
- XS debug application launched but crashed before test controls became available, including after owner approved automation. Its startup cause is **unestablished**. Release fixes neither diagnose nor erase that failure; normal release actual input passed. An initial unsigned driver could not install; a different-team existing runner was preserved and a uniquely named task runner used with existing profile/team. No owner's Xcode project or signing settings changed.
- First Android snapshot attempt reported a successful171ms hot reload but subsequent reopening still showed the old declaration; selection incremented once. That does not establish publication of the requested disabled declaration and is **inconclusive**, not a passing stale-action test. A subsequent VM evaluation was unavailable (no compilation service). The explicit application `onOpen` State update above independently validates stale disabled selection; it does not resolve every hot-reload combination.
- Managed Android dependency-upgrade warnings, compiler instruction-limit diagnostics and the iOS SDK `invalidDigitCount(94232)` message appear in successful runs. No unrelated upgrade/workaround was added.

## Accessibility, runtime limits and acceptance matrix

TalkBack17.0.0.889642762 was temporarily enabled with explicit owner approval. Its service bound and native accessibility focus visibly highlighted the first Expressive row. Injected keyboard shortcuts did not traverse/activate it. A scripted swipe/double-contact attempt selected a native row through pointer injection; it is **not** proof of recognized TalkBack gestures. TTS startup warnings were present and spoken output was not verified. Full traversal, spoken labels, activation, dismissal and focus restoration therefore remain unaccepted. TalkBack was restored to exactly disabled service/touch-exploration settings; [restoration evidence](evidence/android-ax-restored.txt). The other UiAutomation session was neither used nor stopped. [Official shortcut guide](https://support.google.com/accessibility/android/answer/6110948) informed only the attempted keys; documentation is not evidence that injected keys worked.

Actual controller-close while a native popup is active was not added by these short-cycle drivers; existing controller-close native/Dart coverage is reused, not represented as fresh application input.

UIKit `.elementDetection` audits and real native button/disabled-row inspection passed on26.4/27.0/XS18.7.11. They are **not VoiceOver traversal or spoken-feedback acceptance**.

| Requirement | Status/provenance |
| --- | --- |
| Reproduced lost explicit request | **Fixed**, valid before/after regression and matched real native evidence above. |
| Icon/avatar direct opening, selection, outside dismissal, reopen | **Fresh pass**26.4/27.0/XS release/Android; timing qualifications above. |
| Callback replacement, checked/disabled rows, decline-to-open | **Fresh pass**, application counts plus15 Dart tests. |
| Updates while open / stale action | **Fresh Android application pass** for explicit disabling onOpen; current-token/replacement/removal tests reused and rerun. Exhaustive open theme/snapshot combinations incomplete. |
| Current/old configuration completion; teardown/retained identity | **Fresh native regression pass**; normal application owner removal and avatar State; earlier full identity/style tests reused. |
| Native fitting/background/paint, explicit styling/clearing | **Reused matched fitting baseline**, fresh rapid-transition inspection; no style code changed by R1. |
| RTL/larger text/leading/light-dark/constrained AppBar | **Reused real application evidence** in fitting and initial implementation reports; fresh dark selection and overflow above. |
| Automatic overflow | **Fresh actual Android pass**; AppCompat presentation intentionally differs. UIKit More/fallback admission remains qualified. |
| Android keyboard/D-pad/Back | **Fresh input pass** without TalkBack. Full platform keyboard matrix not claimed. |
| TalkBack | Service/focus observation **partial**; full interaction unverified after bounded attempts; settings restored. |
| VoiceOver/iOS keyboard traversal | **Unverified**; element audit does not substitute. |
| iOS16–17.3 fallback | **Blocked by absent installed target**, owner confirmed none. XS18.7.11 does not cover this floor. The implemented wrapper's extra activation conflicts with later direct-opening requirement. No replacement mapping silently introduced. |
| Search coexistence / navigation interruption | Existing focused native/Dart guards **reused/passing**; no fresh combined application search/navigation interruption acceptance. |
| Android hot reload/restart | **Fresh pass** State/control retention/reset cases above; one open-snapshot hot-reload attempt inconclusive. |
| iOS application hot reload/restart | **Unverified in this follow-up**; native host-reset test is not actual VM execution. |
| Dev transport | No executable development transport present; **not tested**. Canonical wire/FFI evidence remains reused, no R1 wire change. |
| Generated-project/Counter checks | Fresh normal generated Android debug and iOS simulator/release builds. Existing approved integration/Counter shared-source build evidence reused; protected Counter Dart/Xcode untouched. |
| Costs | Reuse matched actual integration APK delta **770,420 bytes (+3.65%)**, before21,133,163/after21,903,583. **831,146 bytes is probe-only**. Five bounded launch/PSS samples reused, not first-frame, menu-open allocation, iOS profiling or leak measurements. [Exact settings/hashes/limits](../README.md#measured-integration-costs). No Android dependency change in R1. |

Remaining runtime/accessibility cases are not hidden behind green unit counts. No claim of complete menu admission or Phase15 acceptance is made. R1 is reviewable with focused passing evidence; the **whole menu slice is not commit-ready**.

## Existing owners, exact change inventory and compatibility

Existing abstractions inspected:

- Dart `_MenuAnchorScopeElement._request/_observe/_select`, controller attachment and current row token authority.
- `NativelyMenuPresentation`, current descriptor, configureMenuAnchor/setMenuActive/observeMenu/finishMenu and existing publication/action checks.
- `NativelyConfiguredButton` public UIButton configuration/display/end hooks, retained fitting and subtree hosts.
- Android NativelyAppBarMenu Compose popup/disposal owner, unchanged by R1.

Reason a new abstraction is necessary: **none**. The owning module is the existing iOS native presenter/button lifecycle boundary. The test-only HeldMenuAnimator implements UIKit's public animation protocol independently so completion delivery can be controlled without production delays.

Ownership analysis:

- Dart owns: explicit intent, current content/callbacks/check state and application State.
- Natively owns: association validity, current action authority, retained identity and faithful native lifecycle observations.
- Native platform owns: whether input is delivered/accepted, presentation, positioning, rendering, focus/accessibility, dismissal and animation completion.

Platform requirement being satisfied: UIKit can admit fresh explicit activation while an older exit animation still owns a completion. Why existing ownership is insufficient: a blanket bookkeeping-lifetime gate prevented native admission. Narrow the existing gate rather than creating synchronization machinery.

Exact R1 incremental inventory (the wider dirty-tree diff includes earlier authorized work and unrelated concurrent edits):

- `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`: matching dismissal-start callback beside existing end completion.
- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: match closing/configuration identity and narrow same-retained-button admission; internal test visibility.
- `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`: one independent controlled animator and lifecycle regression; existing assertions preserved.
- `packages/natively_widgets/lib/src/native_menu.dart`: documentation only for R1 asynchronous conditional admission.
- ADR-0047: explicit approval provenance and bounded accepted R1 contract.
- This task-owned report, decision, compact evidence/source/reproduction manifests; menu-only current summaries in SUPPORTED_SURFACE, ROADMAP and implementation README.

[Exact native increment](evidence/r1-native-increment.patch). Android production sources, public constructors, ABI, dependencies, Counter/sample Dart and owner Xcode configuration were not changed by R1. [Protected-file hashes](evidence/protected-files.json) retain starting/current values; no restoration over concurrent work.

Flutter API verified: reuse the complete MenuAnchor/MenuController/MenuItemButton/CheckboxMenuButton/IconButton classifications in [the bounded audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md); no signatures admitted or removed in R1.

Flutter baseline:3.47.2 / Dart3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`. Managed application runtime version is separately recorded in raw build logs; it is not substituted for the pinned compatibility oracle.

Intentional deviations: native asynchronous lifecycle/snapshot behavior, conditional platform request admission and the already-approved bounded declaration subset. Ordinary null-callback buttons remain disabled; no ordinary-button nativeMenu field exists. No full Flutter overlay/MenuAnchor compatibility claim.

[Reproduction and provenance](reproduce.md), [artifact manifest](artifact-manifest.json), [raw evidence manifest](evidence/raw-log-manifest.json). No staging, commits, pushes, Python, cross-chat messages, new devices or unauthorized physical device operations.
