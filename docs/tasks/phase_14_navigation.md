# Phase 14 navigation implementation and acceptance plan

Gate status (2026-10-08): Phase 14A **COMPLETE**; Phase 14B **COMPLETE** with
project-owner approval on 2026-10-05; Phase 14C **COMPLETE** with project-owner
approval on 2026-10-06; Phase 14D **COMPLETE** with project-owner approval on
2026-10-07; Phase 14E **COMPLETE** under ADR-0032 with explicit project-owner
completion approval on 2026-10-08.
Phase 14 overall is **COMPLETE** by project-owner approval on 2026-10-08.
ADR-0034's configuration-only
transaction and the W04/R05 queued-`go` repair are implemented under explicit
8 October project-owner approval.
The permanent core navigation smoke
gate below remains required for later Phase 14 native-navigation changes.
For Phase 14E, the affected permanent Android mounted gate passed 10/10
separate API 36 executions on 8 October across page, predictive Back, sheet,
modal and nested fixtures. The affected iOS application smoke passed 5/5 on
the iPhone 17 Pro / iOS 26 simulator, with the previously accepted interactive
Back evidence retained. The current Debug Android query-only `ACTION_VIEW`
regression passed 1/1; Profile and repaired Release AOT app runs displayed the
cold/warm query update. A further iOS simulator SceneDelegate callback test
passed 1/1 for query-only presenter retention, linked Product presentation,
programmatic UIKit Back and the revealed Store control action. See the
[runtime record](phase_14e_temporary_link_runtime_evidence.md#affected-production-runtime-and-aot-follow-up--8-october-2026)
for fixture names, counts and limitations. This clears the affected ordinary
navigation gate but does not close the remaining Phase 14E acceptance matrix.
After an emulator restart, Fragment 1.9.1 passed the newly affected Android
predictive page/sheet gate **1/1 each**, and the warm URI overlap passed
**1/1** for genuine `ACTION_VIEW` cancellation and **1/1** for callback-origin
commit. A stricter cancel-then-restart synthetic gesture remains unresolved
under W04/R06; see the [reconciliation](phase_14e_evidence_reconciliation.md#emulator-restart-and-androidx-fragment-follow-up--8-october-2026).
Focused warm-link guarded Premium plus terminal native sheet tests also passed
1/1 each on iOS 26 simulator and Android API 36, closing P02 and R16 at the
mounted callback/presenter boundary.
For Phase 14E, the project owner approved deferring normal physical-device iOS
Universal Link association and OS selection against a production sample app's
real domain. This is recorded as **DEFERRED — OWNER APPROVED** in the
[Phase 14E reconciliation](phase_14e_evidence_reconciliation.md), with a narrow
[accepted ADR-0033](../adr/0033-deferred-physical-ios-universal-link-association.md)
on 2026-10-08. Framework URI callback and routing verification remains
required now; the production sample app must later prove signed identity,
Associated Domains, AASA, normal physical selection, cold/warm navigation and
native interaction on its production domain.
ADR-0031 Phase 14D architecture was accepted by explicit project-owner approval
on 2026-10-06; its nullable-string guard API and direct `NativeRouteState`
parameter were explicitly corrected on 2026-10-06. Phase 14D implementation is
authorised and began on 2026-10-06. The project owner explicitly accepted
the `refreshListenable` amendment on 2026-10-06, and implementation resumed.
On 2026-10-07 the project owner corrected ADR-0031 so refresh and explicit
reevaluation automatically retry a valid original redirected intent; the
public continuation token/getter/resume method were removed.
The 2026-10-07 deferred-result amendment keeps a redirected typed push/replace
caller pending until the intended destination commits and owns its route result;
redirect routes never own that caller result. Abandonment settles it with null
after the abandoning transaction commits.
Phase 14D's reconciled technical acceptance, affected iOS and Android runtime
evidence, resolved same-process iOS sheet-test ordering issue and complete
repository verification gate were accepted by the project owner on 2026-10-07.
The admitted public policy surface remains experimental. Implementation and
native-runtime evidence is recorded in the
[Phase 14D acceptance record](phase_14d_policy_implementation_acceptance.md).

Initial production authorization (2026-09-26): Architecture amended by explicit
approval: Android modals use full-screen AndroidX Fragment; iOS uses
`viewIsAppearing` preparation.
The fourteen-check native composition gate is cleared by the project owner.
Production Phase 14 integration is approved under ADR-0023, including the narrow
native scrim/outside-target ownership boundary. Work proceeds incrementally;
capability evidence is not production acceptance. Negative controls remain intact.
See the [native capability audit](phase_14_platform_capabilities.md).
No public API is admitted by this file.

## Existing abstractions inspected

- NativeControlRootElement: native IDs, focus arbitration, dirty sets, staged
  command callbacks and observed editing state.
- NativeHostElement, NativeMaterializer, NativeTreeSnapshot and NativeDiffer:
  ordinary element-to-native projection and minimal structural changes.
- NativelyEngine: transactional transport consumption and deferred event dispatch.
- BuildContext inherited scopes, keyed Elements and State: lookup and retention.
- FocusNode/FocusClient and native editors: input, selection and composing ownership.
- NativelySession and counter platform scaffolds: boot, environment and reset.

Reason a new abstraction is necessary: none of these owns a route stack, route
result lifetime, location policy or native controller presentation. Extend their
existing integration points rather than duplicating their responsibilities.

## Initial implementation sequence after architecture acceptance — 26 September 2026

This sequence records the initial plan. Current gate status is recorded above.

1. Complete the Flutter 3.47.2 / Dart 3.13.2 API-fidelity inventory before adding
   any Flutter-like public class. Audit every constructor parameter and relevant
   public property for Navigator, NavigatorState, Page, Route and any other reused
   Flutter name. Classify admitted, deferred or not admitted with native mapping
   and evidence. Resolve the roadmap's custom `Router`/route-definition naming
   explicitly; do not imply Flutter Router compatibility. Freeze exact dependency
   pins and platform requirements, the byte protocol, and route-metrics contract.
2. Add independent state-machine tests for route identity, typed results, ordered
   operations, shared-prefix reconciliation, failed acceptance, async settlement,
   native cancel/commit, stale/duplicate events and disposal after native release.
   Implement the widgets-owned Navigator and inherited scope using existing
   element/layout/materialization contracts.
3. Extend native-model commands, both transport codecs and full-batch host
   validation together. Verify byte fixtures, malformed batches, event deferral,
   navigation revision/epoch checks and rollback. A protocol-only implementation
   does not admit public native navigation.
4. Integrate real UIKit controller containment and Android fragment/dialog/sheet
   ownership into existing hosts/scaffolds. Add route-local viewport reporting,
   transition serialization and back ownership. Verify both platform adapters
   before building policy atop them.
5. Integrate route activity with existing focus traversal, editor ownership,
   selection, accessibility and autofill. Verify focused push/removal, reveal,
   cancelled gestures, composition termination and zero accepted-edit echo.
6. Implement the public router driver and built-in matcher: nested paths, names,
   path/query values, hierarchy reconciliation, guards, redirects, generation
   races, reevaluation and private redirected-intent retry. Prove an alternative router works through
   exported APIs and direct Navigator use works without the built-in Router.
7. Add NativeApp.router and cold/warm URI ingress to existing bootstraps. Verify
   reload retains compatible identity and restart rejects old callbacks. Update
   generated app scaffolds and test their dependency/host integration.
8. Run verification below; repeat the full API audit. Only then update supported
   surface and completion status. Keep Phase 15 and deferred capabilities separate.

## Required evidence matrix

| Contract | Required evidence |
| --- | --- |
| Core operations and typed results | Push/pop/replace/remove/canPop tests, type errors, one settlement per lifetime |
| Scope | Nearest/root/missing lookup tests with more than one scope |
| Identity | Identical, append, remove, replace-tail, shared-prefix and multi-page updates retaining element/native IDs |
| Native ownership | Start leaves stack unchanged; cancel preserves it; commit removes once; duplicate/stale callbacks cannot remove another entry |
| Presentation | Real iOS page/modal/sheet and Android page/modal-Fragment/bottom-sheet integration tests |
| Predictive back | Real Android start/progress/cancel/commit, plus ordinary back on applicable platform levels |
| Failure | Invalid whole batch has no side effects; rejected/failed transition keeps state coherent or explicitly faults |
| Lifecycle | Ordered insertion/presentation/coverage/reveal/removal/disposal and safe reentrant actions |
| Editing | Focused exit, keyboard/IME, composition, selection, autofill and cancelled native interaction tests |
| Router | Static/nested matching, inherited parameters, repeated query values, names, encoding, malformed/unmatched routes |
| Policy | Ancestor ordering, nullable allow/redirect results, redirect chains/loops, policy failures, explicit reevaluation and stale async result rejection; accepted Router-scoped `refreshListenable` contract is tracked in the Phase 14D audit |
| Redirected intent | Navigator privately retains the original intent and any unbound typed caller result; refresh retries policy, while committed departure or dismissal abandons it exactly once |
| Deep links | Cold and warm native delivery through actual bootstrap; later intent supersedes pending earlier routing |
| Extensibility | Alternative driver importing public API only; independent imperative Navigator |
| Runtime | Compatible reload retains stack and IDs; restart resets native ownership and rejects old epochs |
| Minimality | No-op emits no presentation command; retained prefix/controllers survive; no pop echo or progress chatter |
| Compatibility | Complete pinned-baseline parameter/property classifications and independent conformance evidence |

## Verification order

Format changed Dart sources; targeted Navigator tests; Router tests; reconciliation
and invariant tests; Phase 13 integration; iOS native tests; Android native tests;
affected framework regressions; repository-required conformance and broader gates.
Record exact commands/results and platform versions. Native mocks alone cannot
verify UIKit interaction or Android predictive-back behavior.

## Phase 14 core navigation smoke gate

Run this compact production-path gate before accepting a later Phase 14 native
navigation change. Ordinary application navigation is a prerequisite for the
advanced lifecycle matrix: a failure in page visibility, Back, sheet presenter
continuity, or modal presenter continuity makes the gate **RED** even when
retirement or publication tests pass. Use the existing mounted application
fixtures and native hosts; a screenshot alone cannot establish continuity.

| Platform and ordinary path | Durable regression | Required observation |
| --- | --- | --- |
| Android first route, page push/pop, system Back | `MountedNavigationRuntimeTest.firstRoutePushPop`, `pageForwardKeepsPresenterDrawable` | Real initial root and retained presenter; on each eligible forward pre-draw at least one of outgoing/incoming pages is visible; the outgoing view remains drawable until the incoming opaque viewport covers it and AndroidX completes the effect. Settled opaque predecessors reject traversal and new input. Predictive Back draws the same predecessor and Back returns to the identical Home root. |
| Android page predictive Back cancel/commit | `MountedNavigationRuntimeTest.pagePredictiveCancellationAndCommitThroughRuntime` | FragmentManager owns start/progress/terminal, cancellation retains the page, commit releases once. |
| Android Material sheet and presenter | `MountedNavigationRuntimeTest.sheetPresenterRemainsAttachedBehindDialog`, `overlayRoutePushPop` with `sheet=true,nativeDrag=true` | The same presenter/root/parent stays attached, shown and alpha 1 behind the translucent dialog and native scrim; drag reaches Material's terminal dismissal and restores that presenter. |
| Android Material predictive Back | `MountedNavigationRuntimeTest.sheetPredictiveCancellationAndCommitThroughRuntime` | Material owns the visual interaction; cancel retains the sheet, commit dismisses once. |
| Android full-screen modal | `MountedNavigationRuntimeTest.overlayRoutePushPop` with `sheet=false`; `scopedRetirementDuringFullScreenModalPush/Pop` for transition overlap | The real page presenter remains and the full-screen Fragment presents/dismisses through its native owner. |
| Android nested Navigator | `MountedNavigationRuntimeTest.nestedParentRetirementReleasesChildBeforeParentThroughRuntime` | Child remains in its parent owner, independently operates, then releases before parent. |
| iOS first route, public FormScreen push and native pop | `RunnerTests.testPublicNavigationApplicationRuntime` with `navigation_public_main.dart`; `NavigationPageTests.testInitialDidShowBeforePreparationBeginSettlesAndAdmitsNextPush` for the early UIKit completion order | One visible initial UIKit page must become committed before its first public action; FormScreen is the real second page; native pop restores the same Home controller/button and releases detail. An early initial `didShow` must remain pending until `begin` succeeds after content layout. |
| iOS interactive Back cancel/commit | `ControlTests.testNativelyPublicFormVerticalDragAndInteractiveBack` against the public `natively run` FormScreen example; `RunnerTests.testPublicNativeSwipeCommitAndCancellation` only with delivered external input | A real native gesture cancels without releasing detail and commits once through the admitted UIKit path. Gesture admission alone, or an opt-in test skipped for lack of input, is not a completed swipe test. |
| iOS modal and sheet presenter | `RunnerTests.testNativeOverlayApplicationRuntime` with each overlay fixture; `testSheetContentTracksNativeDetentResize` for sheet geometry | The same presenter remains under the presented controller; ordinary dismiss restores it; real sheet content follows UIKit detent geometry. |
| iOS nested Navigator | `RunnerTests.testNestedNavigatorUsesItsRouteAsUIKitContainmentParent`, `testMountedNestedParentRetiresChildNativeOwnerFirst` | Child controller is contained in its route owner and releases before parent. |

Each opt-in mounted test must run with its matching example entry point and
instrumentation arguments; a skipped test is not a pass. Record device/OS,
fixture, executed and failed counts, and any external-input requirement in the
current acceptance record. Reuse accepted iOS results until directly affected
production code changes. After an Android shared-navigation change, rerun page
continuity, ordinary and predictive Back, sheet presenter/dismissal/predictive
Back, modal presenter and the affected nested path. Preserve the structural
pre-draw and presenter-identity assertions; visual recordings only supplement
them. The accepted Phase 14B results and historical open evidence are tracked in
[scoped retirement acceptance](phase_14b_scoped_retirement_acceptance.md).

## Initial production evidence and limitations — 26 September 2026

This section records the initial Phase 14 production state and is retained as
historical evidence. Current gate status is recorded at the top of this document.

Architecture approval was explicitly received on 2026-09-26. The initial
[API inventory](phase_14_api_audit.md) and
[platform capability audit](phase_14_platform_capabilities.md) record subsequent
preflight work. The Android candidate dependency graph resolves in isolation.
The real UIKit viewIsAppearing preparation probe passes through the ordinary Dart
pipeline. Android Fragment/sheet preparation passes on API 35/36 in gesture and
three-button modes; the approved Material callback also passes with actual Dart
content on API 35. The subsequent fourteen-check composition matrix, including actual Dart-backed
editing and rotated route-local insets, cleared the native capability gate.
Production protocol and end-to-end acceptance remain required.

Production integration is in progress. The exact intended public signatures and
concrete wire schema must be recorded before their respective implementation.
No public navigation API or Phase 14 completion is claimed yet.

Flutter API verified: pinned Navigator/State, Page, Route/Settings and Router
declarations inventoried; no Flutter-compatible navigation API added or admitted.

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2 per COMPATIBILITY_BASELINE.md.

Intentional deviations: proposed native presentation and built-in path Router
policy; exact public deviations must be classified before implementation.

Deferred: restoration, shell/tab stacks, nested modal Navigators, adaptive
presentation and Phase 15 chrome. Not admitted: Dart-painted navigation transitions
or a second native logical router. Required Phase 14 capabilities are not deferred
merely because platform work remains.


## Production progress: internal transaction core (2026-09-26)

Owner: `natively_widgets`. The internal, unexported
`lib/src/navigation/transaction.dart` implements logical staging and adoption;
it does not yet connect to native presentation or admit a public Navigator API.

Existing abstractions inspected:

- `NativeControlRootElement` staged mutations, commit callbacks and event dispatch.
- `NativelyEngine` ordinary materialization, snapshot/differ and deferred events.
- Foundation `Key` and `FrameworkError`; existing `MediaQueryData` environments.
- Existing focus/editor ownership and runtime session bridge entry points.

Reason a new abstraction is necessary:

- No existing owner stores committed route lifetimes, typed pending route results,
  queued navigation intents or transaction-correlated native release. The new core
  owns only these logical responsibilities. Recoverable operation failures use a
  separate exception from foundation's invariant-violation `FrameworkError`.
- Route-local measurements reuse `MediaQueryData`; the core neither measures nor
  traverses/layouts content. Attachment success must come from the ordinary pipeline.

Implemented internally: immutable committed/staged entry lists; stable keys;
monotonic lifetime/presentation identities; transaction/revision correlation;
enqueue operation IDs and source revisions; target-bound FIFO operations;
shared-prefix reconciliation; typed results; presentation replacement retaining
logical lifetime; native cancel/commit without a second command; exact ordered native projection and release
validation before disposal; superseded router generations; verified rollback;
and resource retention on unproven divergence. Native and Dart transaction IDs
currently occupy even and odd sequences respectively within this internal core;
the concrete ABI specification must freeze the cross-platform encoding before
transport implementation.

Preparation tracks measured environment generations separately for every incoming
presentation. New metrics invalidate content readiness; stale attachment commits
cannot authorize begin. These are state-machine checks, not evidence that the
production platform adapters meet the first-visible-frame boundary yet.

Verification on the available Dart 3.12.2 SDK (not the pinned 3.13.2 oracle):

- Focused transaction suite: 28 tests passed.
- Widgets regression suite: 383 tests passed.
- Targeted static analysis: no issues.
- Architecture boundary validator: 12 packages, 0 violations.
- `git diff --check`: passed.

Remaining required integration, not deferred: public Navigator/driver signatures
and full admission audit, native-model commands/events and both codecs, host batch
validation, ordinary element/materialization attachment and route environments,
UIKit and Android production adapters, route lifecycle/input/autofill handoff,
Router policy, ingress, scaffolds and end-to-end acceptance. No native production
presentation was tested by this internal core suite. Canonical SDK verification
also remains required before phase completion.

Deferred: the previously listed restoration/shell/chrome subsystems only.
Not admitted: Dart-driven transitions, sheet motion, or duplicated native routing.
Flutter API verified / Flutter baseline / Intentional deviations: unchanged from
the inventory above; this slice adds no Flutter-like public widget API.

## Production progress: navigation wire boundary (2026-09-26)

Owners: `natively_native_model` for immutable command/event records,
`natively_ffi` for binary encoding, and the existing native host decoders for
bounded command decoding. ABI v4 reserves opcode `0x0c`; the normative framing,
identity, delta ordering, settlement and event tables are in `docs/FFI_ABI.md`.

Existing abstractions inspected:

- `NativeMutation`, `MutationBatch` and the existing binary encoder/decoder.
- `NativeEnvironmentSnapshot` and its NATE v2 environment codec.
- Both native host validation/application passes and existing event dispatch.

Reason a new abstraction is necessary:

- Navigation requires transaction-correlated records that ordinary node property
  mutations cannot express. `NavigationMutation` extends the existing batch;
  it does not introduce another transport or renderer.
- The existing environment value moved into native-model so navigation events can
  reuse it without reversing package dependencies. Its FFI export is preserved.

Current verification: five Dart navigation codec tests pass, including independent
begin/event byte fixtures and malformed/truncated input. The Android decoder
suite passes with the same literal begin batch. The Swift fixture test passes on
macOS (one test); this does not establish UIKit presentation behavior. A targeted
Android host test proves an unavailable navigation adapter rejects the entire
batch before a preceding create-node mutation has side effects.

Native hosts currently return `navigationUnavailable` during validation. This is
an explicit intermediate integration state, not a completed navigation adapter.
Both native wire modules now serialize the seven specified event kinds, reusing
the existing environment encoder for metrics. Their canonical began event matches
the independent Dart fixture. Negative tests cover duplicate release identities
and cancelled settlement revision changes. Full event cross-language coverage
remains required alongside stateful adapter validation, actual presentation,
runtime attachment and all remaining Phase 14 integration above.
No new Flutter-like public surface is admitted by this transport work.

The existing `NavigationTransaction` now projects preparation deltas directly to
the native-model command: removals descend before incoming edits ascend, retained
presentations are omitted, and presentation replacement retains logical lifetime.
The caller supplies materialized root IDs; this path neither allocates nodes nor
walks/layouts route content. A sheet/modal descriptor references its valid base
presenter. Native-origin transactions reject preparation replay. Existing owners
inspected were `NavigationTransaction`, `NativeNavigationCommand` and the node
materialization boundary; no additional abstraction was introduced. The focused
transaction suite now passes 30 tests on the available Dart 3.12.2 SDK.

Boundary regression verification after the ABI v4 migration:

- Dart engine, ffi and native-model suites: 173 tests passed (Dart 3.12.2).
- Android JVM native suite: 111 tests, zero failures/errors/skips.
- Swift package suite on macOS: 69 tests passed. UIKit-conditional bodies are not
  device coverage; production iOS presentation still requires simulator/device tests.
- Eleven literal Swift golden headers were updated from v3 to v4 while preserving
  their payloads. An explicit test verifies that a v3 host packet is rejected.

The transaction core now has a typed native settlement ingress that checks the
complete projection against materialized roots, logical lifetimes, presentation
IDs, presentation kinds and presenters before invoking logical adoption. Duplicate
terminal events do not repeat root lookup or acknowledgement. Five additional
tests prove rejection of mismatched ownership and exactly-once adoption with
disposal delayed until release (35 focused tests total; targeted analysis clean).
This extends the existing transaction owner and event record; no new abstraction
was needed. The runtime must still connect this ingress to the deferred event
dispatcher and supply roots from the existing materializer.

Bootstrap now decodes navigation bytes inside the existing engine event guard,
after the FFI bridge has copied borrowed payload memory. The wire identity must
match the dispatch target's Navigator node ID. A malformed or missing payload is
delivered as a `FormatException` to the owning control, which must fault its active
transaction rather than interpreting it as a terminal observation. This reuses
`FfiEventBridge`, `NativelyEngine.dispatchEvent` and `NativeControlRootElement`
callback dispatch; no alternate event bridge was introduced. A bootstrap probe
verifies typed delivery, wrong-target rejection and missing-payload failure;
bootstrap plus navigation codec suites pass 35 tests. A production Navigator
control must still bind these callbacks to the transaction core.

Both native command models now apply decoded preparation deltas to a copied
projection, validating the committed revision, exact removed identities,
replacement lifetime/root retention, fresh ownership on logical insertion,
registry root availability, uniqueness and final base-page/terminal-overlay
topology. Existing command/descriptor records own this validation; no native
logical router was added. Focused native tests cover valid page-to-sheet
presentation replacement and stale revision, changed root, missing root and
invalid presenter rejection. These helpers still require connection to the
host's active transaction and registry ownership validation before presentation.

The existing iOS environment sampler now accepts a presentation container, sharing
the application's safe-area, keyboard coordinate conversion and trait calculations
without replacing the application root or changing its environment cache. A
focused macOS host test proves a 400-by-300 sheet receives its own bounds and safe
area while the 400-by-800 application root and cache remain unchanged (1 test,
0 failures). This is not UIKit device or first-frame evidence; wiring the sampler
to the approved controller preparation boundary remains outstanding.

Existing abstractions inspected: `NativelyIosHost.sampleEnvironment`, root mounting,
environment deduplication and `NativelyEnvironmentSnapshot`. No new abstraction
was necessary; the host's existing sampler owns coordinate conversion.

Android's existing environment sampler likewise accepts a presentation view,
reusing the approved window-edge intersection mapping without swapping the
application root. A focused Android host unit test passes for separate sheet
bounds and unchanged root/cache. This extends `NativelyAndroidHost.sampleEnvironment`;
no additional metrics abstraction was needed. Native controller attachment and
device verification of the production preparation handshake remain outstanding.

The counter application's production Android activity now extends the approved
`FragmentActivity`, preserving the existing single engine/root startup and teardown.
Activity 1.10.1 and Fragment 1.8.9 are production dependencies rather than
debug-only probe dependencies. Both `app:compileDebugKotlin` and
`app:compileReleaseKotlin` pass. This establishes the real FragmentManager host;
it does not yet establish page push/pop or native settlement.

Existing abstractions inspected: `MainActivity`, `NativelyAndroidHost`, root
mounting and the two-phase mutation validator. The existing activity was extended;
no additional application host or engine was introduced.

`NativelyRouteFragment` now implements the native container preparation boundary:
postponed entry, measured route metrics through the existing event dispatcher,
generation-correlated content attachment, geometry revalidation before release,
and view destruction that detaches but does not dispose registry content. Its
focused Robolectric test passes for unmeasured rejection, resized generation
invalidation, stale identity rejection, draw gating and registry identity
retention. This directly exercises the boundary, not a FragmentManager transition
or device first-frame acceptance. The Fragment is not yet installed by production
navigation commands; transaction acceptance, native completion observation,
restoration/session binding and Dart driver wiring remain required.

Existing abstractions inspected: `NativelyViewGroup`, `NativelyAndroidHost` registry,
environment/event dispatch and AndroidX `Fragment`. A route Fragment subclass is
necessary to own AndroidX lifecycle and postponed entry; it reuses the existing
view container and has no child layout algorithm or logical navigation stack.

The Fragment boundary now also has a Robolectric FragmentActivity/FragmentManager
lifecycle test: add the real route Fragment, publish measured metrics, attach the
registered content, release postponed entry, remove through FragmentManager and
verify that the content remains in the registry after view destruction. Both
Fragment tests pass. This strengthens native lifecycle evidence but does not
prove production command wiring, animated settlement or device first-frame timing.

The Android adapter now has a captured native transaction record for readiness,
observed terminal ownership, acknowledgement and exact release. It retains the
accepted before/desired projections, invalidates readiness on newer metrics,
rejects mismatched actual roots before settlement and emits release only after
the acknowledged owner set is relinquished. Three focused unit tests pass for
push readiness, pop/cancel release differences, duplicate settlement and invalid
observations. This record still requires host command/Fragment callback wiring.

Existing abstractions inspected: decoded navigation commands/events, their pure
projection validator and the Dart transaction core. A native transaction record
is necessary to retain native preparation/terminal state across asynchronous
Fragment callbacks; it does not resolve routes, enqueue logical operations or
replace Dart stack authority.

Route Fragments now report measured generations and successful root attachment
into the shared native transaction record. A Fragment cannot release postponed
entry until that record has begun, and the record cannot begin until every
incoming presentation has current content. The combined six-test Fragment and
transaction suites pass, including a two-page preparation case. Host command
acceptance and terminal Fragment transition observation are still unconnected.

The production Fragment preparation boundary now consumes ordinary pending work
through the existing runtime frame event after metrics dispatch unwinds. Postponed
entry also waits for attachment-triggered Android layout requests to complete;
content-ready alone cannot release a stale native layout. All six focused tests
still pass, with an explicit requested-layout negative control before the first
permitted draw. Real Dart/Fragment command integration and device timing evidence
remain outstanding.

Native begin-command acceptance is now distinct from the emitted began event.
The Android transaction remains preparatory until every incoming root has both
current content and a completed native layout pass. A resize after begin acceptance
therefore still invalidates readiness and accepts a newer metrics generation;
the began event is emitted once at the measured pre-draw boundary. The six focused
tests pass, including this post-acceptance resize case. This refines the existing
ADR handshake without changing wire shape or transferring layout ownership.

`NativelyPageNavigation` now connects the transaction record to FragmentManager
for initial page, single-page push and pop projections. It uses AndroidX Slide,
retains covered content, and observes the actual attached roots plus the desired
top's resumed lifecycle before settlement. Android documents that resumed follows
completed entry effects: https://developer.android.com/guide/fragments/lifecycle.
Acknowledgement cannot release an exit whose Fragment view remains alive.

Seven focused tests pass, including installation through the adapter into a real
Robolectric FragmentManager and rejection of concurrent preparation/premature ack.
This does not yet prove animated push/pop settlement. The adapter is deliberately
not registered with host command acceptance while native-initiated back,
full-batch ownership validation, rollback, duplicate handling and session teardown
remain unfinished. Multi-entry reconciliation and modal/sheet adapters remain
required, as does real Dart/device integration.

Existing abstractions inspected: `NativelyAndroidHost`, its command validator,
`NativelyNavigationTransaction` and `NativelyRouteFragment`. The page adapter is
needed to coordinate FragmentManager operations and lifecycle observations; it
projects accepted descriptors and contains no route resolution or Dart layout.
AndroidX Transition 1.5.1 is now a production dependency under ADR-0023.

The native page lifecycle regression now exercises initial entry, animated push,
pop, and acknowledgement through Robolectric FragmentManager. Eight focused
transaction/Fragment/page tests pass. The push exposed a window-wide draw veto
from an already prepared retained page; preparation now stops gating drawing
after entry is released, while continuing to report measured environments.
View destruction removes the listener from the current live observer as well as
the original observer. The regression verifies exactly one settlement per
operation, retained home content/parent identity, and detached popped content
before acknowledgement. This is native unit evidence, not device or Dart-driven
end-to-end acceptance. Host registration and the outstanding requirements above
remain incomplete.

The page adapter now observes AndroidX's public back-stack callbacks to capture
native-origin pops with even transaction IDs. It does not register a back callback
or issue a second pop. Ordinary system back passes through the real Activity
dispatcher and FragmentManager in a new regression, with one start/began/settled
event and acknowledgement-driven release. All nine focused tests pass. Predictive
cancellation observation has been added but is not yet verified; cancellation
requires the original observed projection and resumed top before settlement.
Concurrent native input during an outstanding acknowledgement, session observer
teardown, and predictive gesture tests remain required before host activation.
Public callback ordering reference:
https://developer.android.com/reference/kotlin/androidx/fragment/app/FragmentManager.OnBackStackChangedListener

Existing abstractions inspected: the existing page adapter, native transaction
record, Fragment lifecycle observer, and disposable back capability probe.
Reason a new abstraction is necessary: none; native back extends the page adapter
and uses the existing transaction/event protocol.

Predictive page cancellation and commit now have Robolectric regressions driven
through AndroidX's public start/progress/cancel/invoke dispatcher methods. The
cancellation test retains the identical Fragment and content parent, native
editor text/selection/focus, and committed revision, acknowledges cancellation,
then completes another back transaction with the next native identity. The commit
test verifies one start, began, settlement and release. Eleven focused tests pass.
The editor fixture has explicit native bounds and focusability; it is not a
Dart-backed editor, so Phase 13 integration/device acceptance remains unproven.
These tests add no production abstractions and do not change public API status.

The page adapter retains completed acknowledgement identities: an identical
duplicate is accepted without emitting another release, while a conflicting
outcome/revision is rejected. Status queries report active phase, released, or
unknown for the exact identity and reject another epoch/Navigator. All five page
lifecycle tests pass with duplicate/conflicting acknowledgement and status-query
checks added to imperative, ordinary-back and predictive paths. This extends the
existing adapter and protocol; no new abstraction is introduced. Host Phase A
still rejects navigation until full-batch admission and session teardown are
implemented; these checks do not claim transport integration.

Preparation acceptance now retains the original command per Dart transaction ID.
An exact replay is a no-op during preparation or after release; changing its
revision or delta is rejected before FragmentManager work. A different concurrent
transaction remains rejected. All five page lifecycle regressions pass with
completed-command replay and identity-reuse negative controls, including rejection
of a stale begin. Existing adapter state owns these session records; no new
abstraction or public API was added. Session cleanup remains outstanding.

Activity destruction now closes page navigation ingress, unregisters the
FragmentManager observer and route pre-draw observers, clears session transaction
records, and rejects subsequent commands without emitting events. FragmentManager
still owns native view destruction; closing observation does not manufacture a
successful settlement or release acknowledgement. All eleven focused tests pass,
including command rejection after Activity destruction. Existing Activity lifecycle,
page adapter and route Fragment abstractions own this change; no new abstraction
is necessary. Hot restart while the Activity survives still needs coordinated
native presentation removal and host reset integration.

Page preparation admission is now separate from execution and accepts the host's
shadow root-existence/ownership predicates. The regression admits a root that
exists only in shadow state, verifies repeated validation creates no Fragment or
event and consumes no transaction identity, rejects missing/owned incoming roots,
then executes the same command after materialization. All six page tests pass.
The existing adapter and canonical command projection own validation; no new
abstraction was added. Content-ready/begin admission and cross-command ownership
checks must still be integrated before enabling host navigation commands.

The existing route Fragment now provides read-only content-ready handshake
validation. It compares the captured metrics generation and current measured
environment without dispatching a metrics event, attaching a root or changing
transaction readiness. Regression checks prove repeated validation is inert and
a resize invalidates admission before another metrics publication. All twelve
focused page/Fragment/transaction tests pass. No new abstraction or public API was
introduced; host-wide admission/ownership integration remains outstanding.

Read-only control admission now covers content-ready, begin (including readiness
validated earlier in a batch), terminal acknowledgement and status queries.
Transaction begin-request eligibility and Fragment readiness remain owned by
their existing abstractions. Tests exercise valid/stale generation admission,
inert validation, same-batch ready/begin eligibility and mismatched terminal
acknowledgements across page paths. All twelve focused tests pass. Root ownership
and whole-batch command sequencing still belong to the pending host integration;
control admission alone does not activate navigation transport.

The page adapter now exposes reserved root IDs from its existing captured
transaction and committed projection, plus the roots releasable by a validated
acknowledgement. Tests verify staged roots are reserved immediately, detached
exits remain reserved until acknowledgement, cancellation releases no retained
root, and duplicate acknowledgement cannot release twice. All six page tests pass.
These are ownership inputs for the host shadow validator, not a second node
registry; ordinary mutation rejection still needs host integration.

The existing Android host Phase A validator now reads root reservations from its
registered page adapters and rejects ordinary delete/insert/remove/move operations
on those roots. Adapter registration is removed on Activity destruction. Page
regressions send actual ABI batches: a detached exit cannot be deleted or
reparented before acknowledgement, a prior frame mutation in a rejected batch
stays unapplied, and deletion succeeds after release. The page and existing host
suites passed; all six page tests also passed after adding the post-release
negative control. Navigation opcodes remain unavailable pending command execution
and surviving-Activity reset integration.

Existing abstractions inspected: host registry, shadow parent/child validation,
page adapter ownership and Activity cleanup. No new class is necessary. The host's
Navigator-ID adapter map locates existing presentation owners; it stores no
duplicate node or logical route state.

Registered page adapters now receive navigation opcodes through the host's normal
two-phase mutation application. Phase A projects preparations against shadow
nodes/parents, reserves incoming roots, checks control identity/readiness, and
releases shadow reservations only for validated acknowledgements. Phase B invokes
the existing adapter. Unregistered Navigators still return navigation-unavailable.
The initial/push/pop, ordinary-back and predictive cancel/commit regressions now
send preparation/readiness/begin/ack through encoded ABI batches. A valid prepare
followed by an invalid deletion rejects the entire batch without creating a
Fragment or reserving the transaction; the same preparation then succeeds.
Page, route Fragment, transaction and existing host suites pass.

This connects the native ABI path but does not install an adapter in Counter or
provide the missing Dart public navigation integration. Native-input serialization
while awaiting acknowledgement, reset with a surviving Activity, multi-operation
navigation batches, generalized projections, modals/sheets and device acceptance
remain incomplete. Current batch admission permits one prepare/begin/ack state
transition per Navigator, with readiness records before begin; broader sequencing
requires a navigation shadow transaction rather than weakening whole-batch checks.

Page regressions now send content-ready and begin in one ABI batch. A new
negative control cancels predictive back, withholds acknowledgement, then invokes
back again. AndroidX can proceed with that second native pop; the adapter now
faults once, refuses acknowledgement/mutation controls, and retains all captured
root reservations instead of silently accepting a divergent projection. Status
queries on the faulted adapter report the fault. All seven page tests pass.
This is failure containment, not proof of native-input serialization: preventing
the overlapping operation within the approved AndroidX ownership boundary remains
required before app activation. No competing callback or custom motion was added.

### Production blocker: Android page back admission (2026-09-26)

The overlap regression now also asserts the native back-stack count becomes zero
and the detail content detaches after the second back input, while cancellation
acknowledgement is still withheld. This proves actual presentation divergence,
not merely an unexpected notification. The page, route Fragment and transaction
suites pass: 13 tests, zero failures/errors/skips. The passing negative control
proves fault containment; it does not clear this production blocker.

Inspection of the pinned Fragment 1.8.9 public signatures (`javap -public`) finds
no FragmentManager back-admission veto or public handle for disabling its back
callback. Its back-stack listener callbacks return void. The official
[FragmentManager reference](https://developer.android.com/reference/androidx/fragment/app/FragmentManager)
documents `enablePredictiveBack` as a feature switch to set before fragment
transactions, not a transaction admission lock. It does not block ordinary back.
The public [dispatcher callback ordering](https://developer.android.com/reference/androidx/activity/OnBackPressedDispatcher)
permits a later enabled callback to consume input, but doing that introduces the
additional callback prohibited by ADR-0023's page ownership decision.

The conflict is between retaining the transaction slot through Dart acknowledgement
and observing FragmentManager without any input-admission owner. Prompt scheduling
of acknowledgement reduces the window but cannot guarantee correctness if Dart is
delayed. Changing fragment lifecycle or primary navigation to suppress back would
also require proving unchanged focus, IME and platform fallback behavior; it is not
an established solution. No production ownership expansion is implemented.

Proposed decision for owner review, not an accepted ADR amendment: authorize a
disposable native probe of a temporary public AndroidX input gate while a settled
page transaction awaits acknowledgement. The gate would consume additional back
attempts without popping, forwarding gesture progress, or animating anything.
FragmentManager would continue to own all admitted page transitions. The probe
must establish safe gesture-boundary registration, ordinary/predictive back,
cancellation, delayed acknowledgement, IME priority, release/reset, and restoration
of normal dispatch. A second registered callback would be an explicit narrow
exception to the current page rule; this proposal does not change the approved
single-callback Material sheet composition. Broader busy/preparation windows must
also be resolved before production activation. Production integration stops at
this architectural decision per the project owner's instruction.

Existing abstractions inspected: FragmentManager public API, AndroidX back
dispatcher, NativelyPageNavigation observer and NativelyNavigationTransaction.
Reason a new abstraction is necessary: none is added in this investigation.

### Disposable page guard result (2026-09-26)

The owner subsequently approved only a disposable acknowledgement-pending guard
probe. Its final device run has four passing tests and one failure: removing the
guard on acknowledgement while a blocked gesture is still held lets that same
gesture's release reach FragmentManager and pop another page. Production remains
blocked; ADR-0023 is not amended for this guard. See the
[callback trace, required-check matrix and limitations](phase_14_evidence/page_back_guard/README.md).

The owner then approved retaining an enabled guard through the terminal callback
of an already-started guarded interaction when acknowledgement arrives meanwhile.
ADR-0023 records this narrow committed-page-back exception. The updated disposable
probe passes six device tests, including acknowledgement during both commit and
cancellation of the blocked gesture. The report preserves the initial failure and
adds the passing trace. Production integration and its remaining runtime checks
are not complete; cancelled-transition acknowledgement admission is outside this
amendment and remains unresolved.

### Production committed-back guard integration (2026-09-26)

The owner approved production integration after accepting the amended disposable
guard. `NativelyPageNavigation` now owns one temporary public AndroidX callback
after a committed native back settles and before its settlement event is emitted.
Registration before emission covers synchronous acknowledgement. Only even/native
transaction identities with a committed outcome install it; Dart-commanded pops
and native cancellations do not. The callback consumes extra input without
navigation, progress forwarding or animation. Acknowledgement removes an idle
guard immediately, or retains an already-started guarded interaction until its
cancel/invoke callback. New preparations cannot start while that retained input
interaction is outstanding. FragmentManager still owns accepted transitions.

Cleanup clears the callback reference before AndroidX removal because removal can
synchronously cancel. Adapter fault/destruction removes it; host reset now closes
registered page adapters before resetting node resources. This closes their event
observers and guard even when the Activity survives. It does not claim complete
FragmentManager projection teardown or successful navigation bootstrap after hot
restart; those remain required before activation.

Validation: the production Robolectric suites pass 83 tests: page adapter 11,
route Fragment 3, transaction 3, host 66, with zero failures/errors/skips.
Four added production tests cover repeated ordinary input while acknowledgement
is withheld, acknowledgement during guarded commit/cancel, and host reset during
a guarded interaction. Tests drive the real AndroidX dispatcher/FragmentManager
and production ABI host; they are not disposable fixtures. No new probe was made.

The existing `unacknowledgedNativeOverlapFaultsWithoutReleasingRoots` negative
control was rerun unchanged against this integration. After predictive cancellation
settles, a second back before cancellation acknowledgement still removes the
detail page (native back-stack count zero and detached content). The adapter emits
one fault, rejects acknowledgement and retains both root reservations. The test
passes because it verifies fault containment, not successful serialization.
The approved committed-back guard deliberately does not cover this cancellation
window. Production activation remains blocked on that exact admission conflict;
no ownership expansion has been made. Device IME/visual acceptance and actual
Dart restart/result delivery remain deferred, separate from these unit results.

Reproduction:
`example/counter/android/gradlew -p example/counter/android testDebugUnitTest
--tests com.natively.android.NativelyAndroidHostTest
--tests com.natively.android.NativelyPageNavigationTest
--tests com.natively.android.NativelyRouteFragmentTest
--tests com.natively.android.NativelyNavigationTransactionTest`.

Existing abstractions inspected:
- NativelyPageNavigation transaction observer and acknowledgement admission.
- NativelyNavigationTransaction settlement/release validation.
- NativelyAndroidHost reset and NativelyRouteFragment session cleanup.
- Existing production ABI test fixture and AndroidX back dispatcher.

Reason a new abstraction is necessary:
- None. The existing page adapter owns the callback and its two input-lifetime
  flags; host reset reuses adapter cleanup. No public Flutter-like API changed.

### Production cancellation acknowledgement guard — approved extension

The subsequent owner approval covers both committed and cancelled native page
back outcomes. The previous cancellation-window blocker above is resolved; it is
retained as historical negative-control evidence, not an active production stop.
The production observer installs the guard at FragmentManager's terminal
commit/cancel callback, before settlement publication. Waiting until visual
settlement was insufficient: an additional ordinary back could otherwise remove
a second page after the commit callback but before animations finished. The
production regression now exercises that interval explicitly.

The amended cancellation-overlap test verifies no additional navigation event or
page removal, identical Fragment/editor/parent, unchanged text/selection/focus,
and retained root reservations until acknowledgement. Acknowledgement during a
guarded interaction also permits a queued Dart preparation without letting the
old guarded interaction pop the newly prepared page. The callback is retained
only until that guarded interaction ends.

Verification: 85 targeted Android host/navigation tests pass (host 66, page 13,
route 3, transaction 3). These are production-adapter Robolectric/ABI tests;
physical IME priority and visual gesture acceptance remain separate runtime work.
No additional disposable probe was created. Phase 14 production work resumed.

Existing abstractions inspected:
- FragmentManager terminal callbacks, existing page guard and acknowledgement slot.
- Host whole-batch validation and route-root reservations.
- Existing cancellation-overlap fixture and editor identity assertions.

Reason a new abstraction is necessary:
- None for the guard; the existing adapter owns the narrow extension.

### Production UIKit page adapter — initial ABI integration

The iOS native host now uses the existing navigation codec, registry, event
callback, route-local environment sampling and reset pipeline with a contained
UINavigationController adapter. Its native transaction state tracks measured
content generations, begin, terminal projection, acknowledgement and exact
release. UIKit preparation is scheduled after the admitting mutation commit
returns; viewIsAppearing publishes actual geometry and invokes the existing idle
runtime frame hook before content may enter its transition. No route renderer,
engine, layout traversal or gesture animation is introduced.

Ten simulator tests pass against the production Swift sources: page preparation,
push/native pop/acknowledgement, full-batch rejection with no scheduled side
effects, queued-preparation teardown, release-before-disposal and duplicate
acknowledgement, missing-readiness fault/resource retention, plus transaction
and wire tests. The page test uses the real
host ABI and UIKit containment, with a test receiver standing in for the Dart
runtime frame. It does not yet prove actual Dart layout, interactive swipe
cancellation, first-frame containment on preparation failure, focus/autofill
handoff, modals or sheets. Production application
activation and those acceptance checks remain required.

Reproduce with `IOS_SIMULATOR_ID=<UUID> tool/test_ios_navigation.sh`. This compiles
repository sources directly in a focused XCTest package because the general
Swift test target currently includes macOS-only shim helpers that do not compile
against UIKit. It is a production test runner, not a capability probe.

Existing abstractions inspected:
- NativelyNavigationCommand/Events and the C event dispatcher.
- NativelyIosHost registry, semantic batch validation, sampleEnvironment and reset.
- Existing runtime idle-frame callback and native mutation pipeline.
- Android transaction adapter as the cross-platform protocol counterpart.

Reason a new abstraction is necessary:
- No existing iOS object owns navigation transaction/UIViewController lifetime.
  The two internal native classes supply those responsibilities; routing remains
  in Dart and the existing host continues to materialize all content.

No public Flutter-like API is admitted by this slice. Deferred/not-admitted
surface classifications remain in the Phase 14 API audit. Phase 14 is incomplete.

Additional verification: the 74-test macOS Swift suite and six CLI scaffold
tests pass. CLI tests used the installed Dart 3.12.2; this is not pinned-baseline
Flutter conformance evidence. `git diff --check` passes.


### Follow-up patch: application-root mount respects route ownership

Status: applied and verified by the project owner on 2026-09-26. The iOS
navigation suite passed 10 tests with zero failures; the targeted Android
host/navigation regression command reported `BUILD SUCCESSFUL`. No tests, builds
or compiler checks were run by the original patch preparer. The subsequent
owner verification covers the targeted patch checks, not Phase 14 completion.

The explicit `mountContentRoot` entry point was outside the navigation ownership
checks already used by mutation validation. A route root has no ordinary logical
parent edge, so this entry point could remove its view from its presentation owner
or mount a detached-but-unreleased exit as the application root.

Both native hosts now consult the existing page adapters' `ownedRoots` before
changing the mounted-root record or either native hierarchy. A reserved node
returns the existing invalid-parent error (-9); no new ABI or ownership rule is
introduced. Reservations cover staging, committed/covered pages and exits awaiting
release. Once the adapter acknowledges and releases an exiting root, normal
mounting is allowed again if the existing mount preconditions are satisfied.

Existing production UIKit and Android page-lifecycle tests have additional
assertions for rejected mounts before preparation, after attachment, after
commit/coverage, and before exiting-root release. They check that the original
application content and page parent remain unchanged, and that rejection emits
no navigation events. The UIKit rollback path and Android cancellation path also
retain the reservation; the Android check preserves native editor state. The
post-release positive control mounts the released node normally.

Existing abstractions inspected: NativelyIosHost/NativelyAndroidHost root mounting,
page adapters' ownedRoots, acknowledgement/release handling, and the existing
production page-lifecycle fixtures. No new abstraction is necessary.

Flutter API verified: no Flutter-like public API changed. Flutter baseline and
intentional deviations remain unchanged. This is not application-runtime,
performance, hot-restart or Phase 14 acceptance evidence. All previously remaining
integration work remains required; no capability has been promoted.

### Android foreground session teardown (2026-09-26)

Owner: the existing native Android page adapter. A new reset assertion first
failed because closing the adapter removed its callback but left the base
Fragment attached. Close now drains accepted additions with event delivery
disabled, removes its recorded FragmentManager back-stack entries and remaining
owned Fragments through public AndroidX operations, then drops its reservations.
It refuses to pop a suffix containing another owner's transaction. Activity
destruction continues to let FragmentManager perform its own destruction.

Existing abstractions inspected: NativelyAndroidHost.reset, page-adapter close
and transaction admission, NativelyRouteFragment.closeSession/onDestroyView,
and the production page lifecycle regression fixture. No new abstraction is
necessary; session-scoped entry names record which back-stack entries this adapter
created. There is no ABI, public API or transition-ownership amendment.

Verification: the four targeted Android suites pass (87 tests: host 66, page 15,
route 3, transaction 3). A subsequent page-suite run passes all 15 tests after
adding immediate-return assertions. Tests cover queued preparation, committed
back-stack teardown, acknowledgement-pending guard cleanup, an empty native
container before reset returns, and fresh-epoch preparation on the same Activity.
The existing cancellation-overlap and root-mount regressions remain passing.

Follow-up verification: reset during an accepted predictive gesture initially
left one back-stack entry despite removing the Fragments. FragmentManager restores
an interrupted predictive pop with a new transaction ID. Ownership now uses the
existing public back-stack entry name, scoped by epoch/navigator/presentation,
and reads the current native ID only when removing that entry. No gesture callback,
progress forwarding or transition emulation was added. The production regression
starts and progresses predictive back, resets synchronously, checks an empty native
projection, and prepares a fresh epoch on the same Activity. All four targeted
suites pass: 88 tests (host 66, page 16, route 3, transaction 3), zero failures.

Remaining required acceptance: device-level reset during native interaction,
background/saved-state restart coordination, real Dart hot restart,
and complete application activation. A live saved-state FragmentManager currently
rejects reset before teardown instead of silently losing state. These unit checks
do not admit those remaining runtime cases or complete Phase 14.

Flutter API verified: no Flutter-like public surface touched. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Presentation roots in the existing snapshot (2026-09-26)

Owner: `natively_native_model`; the existing engine differ remains unchanged.
`NativeTreeSnapshot` now explicitly declares detached presentation content roots
in the same registry as the application root, implementing ADR-0023's native
presentation-parent boundary. Ordinary child edges cannot acquire these roots.
Updates preserve declarations by default; changing declarations triggers full
validation, while ordinary localized updates retain incremental validation.
Declaring content does not prepare a native presentation or authorize disposal.

Existing abstractions inspected:
- NativeTreeSnapshot full/incremental validation and persistent node map.
- NativeDiffer full/incremental mutation ordering and ancestor-depth calculation.
- NativeControlRoot materialization and ADR-0023's presentation-root handshake.

Reason a new abstraction is necessary: none. Existing snapshot metadata and
validation are extended; no second registry, renderer or traversal is introduced.

Tests use independently specified root/child edges and mutation order. Six model
cases cover explicit roots, invalid parentage, missing roots, localized updates,
atomic declaration/removal and undeclared detached nodes. Four engine cases cover
full/incremental creation and descendant-first deletion without an application
attachment. The combined engine/model suites pass 126 tests. This is foundation
evidence only: the materializer/runtime still needs to supply these declarations,
and native release remains enforced by navigation rather than snapshot metadata.

Flutter API verified: no Flutter-like API changed. Flutter baseline: 3.47.2 / Dart
3.13.2 unchanged. Intentional deviations: unchanged. Phase 14 remains incomplete.

### Presentation boundary materialization (2026-09-26)

Owner: `natively_widgets`, using `NativeHostElement` and `NativeControlRootElement`.
An internal, lifetime-fixed `isPresentationRoot` role now feeds the snapshot's
explicit presentation-root declarations. The normal materializer excludes those
roots from ancestor child lists and emits root-local zero-origin frames. Native
children retain their ordinary parent/frame edges. Full and incremental paths
share the same frame computation. Stack's existing native-host implementation
explicitly retains its ordinary-container role; its public API is unchanged.

Existing abstractions inspected: NativeHostElement, NativeControlElement,
NativeControlRootElement's full/incremental materializer and event dispatcher,
LayoutElement attachment, and StackElement's native-host implementation.
Reason a new abstraction is necessary: none; the existing internal host contract
and materializer are extended without a second traversal or per-route root.

Verification: the widgets suite passed 392 tests after the implementation. An
additional multi-presentation test then passed with the two focused geometry/
identity tests (3/3); analysis reports no issues. Coverage includes an ordinary
native ancestor, virtual offsets, local descendant frames, identity-preserving
geometry updates, full/incremental equality, and shared event dispatch for two
presentation roots. Fixtures mark internal native controls as presentation roots;
they do not establish measured native preparation or public Navigator behavior.
Runtime activation, measured route layout and release-before-disposal integration
remain required. No capability or Phase 14 completion is claimed.

Flutter API verified: no Flutter-like public API added or changed. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Decoded navigation observations (2026-09-26)

Owner: the existing widget-side NavigationTransactions core. Its new internal
handleNativeEvent entry point routes decoded metrics/start/began/settled/released/
fault/status observations through the existing identity and phase checks. Fresh
metrics return a layout-needed signal; they do not mark content ready or begin
presentation. Stale faults cannot affect a different epoch/transaction. Status
alone cannot commit state, replay commands or prove native release.

Existing abstractions inspected: NavigationTransactions observation methods,
NativeNavigationEvent/Codec, bootstrap's deferred navigation dispatch and native
environment conversion. Reason a new abstraction is necessary: none. The existing
conversion function moved to widget-side native_environment.dart for reuse by
application and route metrics; bootstrap retains its forwarding function. No new
transport, state authority or Flutter-like API was introduced.

Verification: transaction/bootstrap suites pass 68 tests. New tests cover full
route metric mapping and duplicate generation, readiness remaining false until
content commit, exactly-once decoded settlement acknowledgement, stale faults,
non-authoritative status, decoded native cancellation and late events after
release. Analysis of natively_widgets and natively reports no issues. These are
Dart integration checks, not real platform transition evidence. The production
Navigator element still needs to bind this callback, schedule route layout, and
queue correlated content-ready/begin/acknowledgement commands through the existing
commit pipeline. Phase 14 remains incomplete.

Flutter API verified: no Flutter-like public API touched. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Empty reservation to measured route content (2026-09-26)

Owner: `natively_widgets`. Internal `NavigationPresentationRoot` stages an empty
native container before route measurement, then hosts content under route-local
MediaQuery and Directionality using the same element/native ID. The empty stage
contains no route content and no inferred route environment; its zero extent is
an explicit empty reservation, not a fallback viewport. Native preparation still
owns visibility and must not release presentation before content readiness.
Measured content uses existing SizedBox layout. A small layout-node subclass
rejects incompatible parent constraints before delegating, preventing silent
clamping of authoritative native bounds. There is no new layout traversal.

Existing abstractions inspected:
- NativeControl/NativeControlElement and NativeHostElement presentation roles.
- SizedBoxLayoutNode, Stack/Positioned constraints and LayoutElement attachment.
- MediaQuery/Directionality inheritance and the shared native materializer.

Reason a new abstraction is necessary: generic native controls do not distinguish
an unmeasured empty reservation from measured presentation content, nor enforce
that a parent cannot replace the measured bounds. The internal widget, element
role and contract-checking SizedBox subclass isolate that responsibility while
reusing existing lifecycle, layout, registry and materialization mechanisms.

Verification: all 400 widget tests pass; widget analysis reports no issues. Four
new cases cover empty reservation, measured environment/directionality, later
metric updates retaining native identities, invalid content/environment pairs,
and rejected parent geometry followed by rejected materialization. The production
native adapters and runtime are not connected by this change; it is not evidence
for first-visible-frame or focus ownership acceptance. No public Navigator API or
supported capability is admitted, and Phase 14 remains incomplete.

Flutter API verified: no Flutter-like public API added or modified. Flutter
baseline: 3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Queued native command revalidation (2026-09-26)

Owner: `natively_widgets`, in the existing NativeControlRootElement commit queue.
Queued mutations can now carry a side-effect-free eligibility predicate, checked
after ordinary materialization when staging and again after a failed attempt is
retried. A superseded command and its callbacks are discarded together. Commands
already staged retain their captured outcome; additional queued work waits for
the next batch. Success/failure callbacks stay attached to their own mutation.

Existing abstractions inspected:
- NativeControlRootElement pending/staged mutations and commit callbacks.
- Bootstrap materialization, acknowledgement and rollback callbacks.
- NavigationTransactions metrics generations and content readiness.

Reason a new abstraction is necessary: no new queue, transport or navigation
authority is needed. A private record replaces parallel callback lists in the
existing queue so filtering cannot acknowledge a discarded command.

Verification: the widget and bootstrap regression suites pass 433 tests, including
three new command-queue cases. Widget analysis reports no issues. Tests cover
superseded readiness, retry revalidation with retained callback association, and
an immutable staged batch while later work is queued. These checks exercise the
queue with navigation commands; the production navigation binding does not yet
supply the predicates or dispatch those commands. Runtime activation and native
first-visible-frame acceptance remain outstanding. Phase 14 remains incomplete.

Flutter API verified: no Flutter-like public API added or modified. Flutter
baseline: 3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Transaction-to-commit binding (2026-09-26)

Owner: `natively_widgets`. Internal NavigationTransactionCommit binds one logical
transaction to NativeControlRootElement's existing queue. It queues preparation
after root IDs are available, current-generation content readiness after ordinary
materialization, begin following readiness for all incoming content, and the exact
settlement outcome/revision acknowledgement. Begin eligibility captures each
incoming metrics generation, preventing an old queued begin from becoming valid
again when newer content becomes ready. Native interactions cannot replay prepare
or content commands through this binding. Transport acceptance does not adopt
logical state, fabricate a began event, or permit disposal before native release.

Existing abstractions inspected:
- NavigationTransactions preparation/readiness/settlement/release state machine.
- NativeControlRootElement's revalidated commit queue and rollback callbacks.
- Bootstrap's ordinary materializer and deferred native event dispatch.

Reason a new abstraction is necessary: the logical transaction core must not own
widget materialization, and the generic application queue must not own navigation
phases. This internal per-transaction binding translates between those existing
owners without a second queue, transport, registry or renderer.

Verification: five binding tests pass, and the combined widget/bootstrap suites
pass 438 tests. Analysis is clean. Tests cover the staged commit sequence, exact
metrics generations across supersession/retry, multiple incoming roots, pops with
no incoming roots, native cancellation without replay, late binding calls and
release-before-disposal. They exercise real Dart transaction/queue code, not a
native runtime. The owning Navigator element still needs to instantiate this
binding alongside measured presentation roots and register the native adapters.
No public API/capability is admitted and Phase 14 remains incomplete.

Flutter API verified: no Flutter-like public API added or modified. Flutter
baseline: 3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### First-frame commit ordering correction (2026-09-26)

Inspection of UIKit's production viewIsAppearing boundary and RuntimeSession's
single flushPendingNow exposed a binding defect: queueing begin only from the
content commit success callback postponed it beyond the required synchronous
frame boundary. The existing native ABI and both host validators already admit
content-ready followed by begin in one fully validated batch. The binding now
uses that ordering after ordinary materialization. Dart readiness remains false
until the batch succeeds; native began events remain deferred until after commit
acknowledgement. No extra flush loop, native transition owner or protocol change
was introduced.

Begin captures every incoming measured generation. Superseded/failed batches
revalidate before retry. Once begin is accepted, later pre-frame metrics can
update content readiness without submitting a second begin request. Transactions
with no incoming roots continue to queue begin after preparation acceptance.

Existing abstractions inspected: NavigationTransactionCommit, NativeControlRoot
staging, NativelyEngine event deferral, RuntimeSession.flushPendingNow, UIKit
viewIsAppearing and both native hosts' ready-in-batch validation.
Reason a new abstraction is necessary: none; this corrects the existing binding.

Verification: five updated binding tests plus a new engine integration test pass.
The combined widget/bootstrap suites pass 439 tests; widget analysis is clean.
The engine test uses actual layout/materialization/diff/commit code and a recording
consumer to assert frame mutations precede content-ready/begin in one flush and
began delivery follows readiness acknowledgement. It is not an actual UIKit or
Android run. Existing native tests were inspected for the matching command order;
no fresh native runtime result is claimed. Navigator/runtime activation remains
unfinished and Phase 14 remains active.

Flutter API verified: no Flutter-like public API changed. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Explicit native presentation owner binding (2026-09-26)

The iOS application controller now explicitly supplies itself to NativelyIosHost.
The page adapter obtains its parent from that weak host reference and rejects an
absent owner or a container outside its loaded view hierarchy before registering
or changing containment. Owner replacement is rejected while adapters exist;
reset closes adapters but retains the application controller for the next Dart
session. No responder-chain discovery is used.

Android's page adapter now uses the FragmentActivity explicitly supplied by the
existing host context provider, rather than accepting an independent activity.
It rejects a missing FragmentActivity or a container not present as a ViewGroup
in that activity before registration or callback installation. The existing
FragmentManager transition ownership and acknowledgement guard are unchanged.

Owning modules: native iOS/Android hosts and application host bootstrap.
Existing abstractions inspected: NativelyIosHost, NativelyAndroidHost.context,
NativelyPageNavigation on both platforms, NativelyViewController, MainActivity,
and CLI scaffold copying of the counter application's platform directories.
Reason a new abstraction is necessary: none; existing hosts now provide the
presentation owner used by their existing adapters.

Verification: iOS simulator navigation suite passed 11 tests, zero failures.
Android targeted host/page/route/transaction suite passed 89 tests, zero failures
or errors (66/17/3/3), including the production cancellation-overlap and reset
negative controls. CLI create suite passed six tests. The initial Android test
compile caught a duplicated new test declaration; it was removed before the
successful rerun. The root-mount ownership patch and its checks remain intact.

Deferred: runtime adapter activation, session identity bootstrap, full public
Navigator/Router integration, modal/sheet production adapters, and remaining
Phase 14 acceptance requirements. These tests do not establish end-to-end runtime
activation or Phase 14 completion. Not admitted: no new capability is admitted
by this slice; ownership boundaries and unsupported surface remain unchanged.
Flutter API verified: no Flutter-like public API changed. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.

### Presentation-lifetime environment reporting (2026-09-26)

Runtime activation inspection found that Dart accepted metrics only before begin,
although both native containers continue reporting their measured environment
under the original preparation identity. That rejected all subsequent route
rotation/inset updates after begin or transaction release. The widgets-owned
NavigationTransactions now retains the preparation origin and latest environment
per owned presentation until its exact native release proof. Metrics from another
session, Navigator, transaction origin, retired presentation or nonincreasing
generation cannot update that environment. Direction from the native packet is
retained alongside MediaQueryData.

Initial handshake metrics still invalidate content readiness before begin.
Later metrics update only the presentation environment and request ordinary work;
they do not reset first-frame readiness, adopt a stack, replay begin or send a
contentReady command. A retained page continues to accept its own origin during
another transaction or native cancellation. Retired and rolled-back presentation
metrics are discarded after release; presentation replacement preserves the
logical lifetime while retiring only the old presentation's environment.

Existing abstractions inspected: NavigationTransactions, NavigationTransactionCommit,
NavigationPresentationRoot, NativelyEngine's ordinary layout/materializer/differ,
NativelyRouteViewController.publishMetrics, NativelyRouteFragment.publishMetrics,
and the existing navigation event codec and environment converter.
Reason a new abstraction is necessary: none; this extends the existing logical
owner and documents the already-used native metrics identity. ABI bytes, native
transition ownership and public Flutter-like APIs are unchanged.

Verification: six new environment-lifetime tests and an extended real-engine
layout/commit test pass; the combined widget/bootstrap suites pass 445 tests.
Widget analysis and git diff --check pass. The engine test verifies resized frames
with retained node/child IDs and no create/delete or navigation mutations after
settlement. Both native suites also pass with added assertions that post-release
container resize reports the original preparation identity and newer generation
without another begin: iOS 11 tests, Android 89 tests (66/17/3/3), zero failures.
These are production component tests, not a full Dart-to-device Navigator session
or physical rotation/IME acceptance result.

Deferred implementation remains runtime activation/session bootstrap, mounted
Navigator integration, public API/Router, modal/sheet adapters and the remaining
Phase 14 acceptance matrix. No required Phase 14 capability is moved out of scope.
Not admitted: no new public capability or ownership expansion in this slice.
Flutter API verified: no Flutter-like public API changed. Flutter baseline:
3.47.2 / Dart 3.13.2 unchanged. Intentional deviations: unchanged.


### Native session epoch bootstrap (2026-09-26)

The native hosts now allocate monotonically increasing positive signed-63-bit
session epochs from process-owned counters on creation and reset. Exhaustion
returns zero without wrapping. The required unreleased ABI 4 navigation-epoch
query exposes the current value on the platform thread through the existing C
ABI/JNI bindings. Bootstrap reads it after reset and rejects zero before mounting
or registering callbacks. The single NativeControlRoot retains that epoch for its
lifetime; runApp updates, environment changes and reassembly preserve it, while
hot restart obtains a new epoch and root. A root update cannot change its epoch.
ADR-0023 and FFI_ABI clarify this implementation of the approved restart identity
contract. Existing page adapters are still fixture-activated; automatic native
Navigator activation remains the next integration work.

Existing abstractions inspected:
- NativelyIosHost / NativelyAndroidHost reset and shared-host lifecycle
- NativelyAndroidBridge, existing C ABI/JNI and NativelyFfiBindings
- bootstrap, NativelySession and NativeControlRoot
Reason a new abstraction is necessary: none; these existing owners were extended.

Verification: 507 widget/bootstrap/measurement/FFI tests pass; analysis of the
changed Dart packages and git diff --check pass. iOS navigation integration passes
12 tests. Android targeted host/page/route/transaction regressions pass 90 tests
(66/18/3/3), and assembleDebug succeeds including C++ builds for arm64-v8a,
armeabi-v7a and x86_64. Native tests verify reset and host-replacement monotonicity;
Dart tests verify restart freshness, retained reload identity, invalid epoch
rejection and immutable root identity. These targeted checks do not establish
end-to-end public navigation or complete Phase 14.

Deferred: automatic native activation, mounted Navigator ownership, public
Navigator/Router API, modal/sheet production adapters and remaining acceptance
checks remain required within Phase 14. Not admitted: no public navigation API or
expanded native transition ownership in this slice.
Flutter API verified: no Flutter-like public API changed.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged.


### Command-driven native page adapter activation (2026-09-26)

The iOS and Android hosts now activate their existing page adapters on the first
valid prepare for an already-mounted, empty Navigator registry container. This
removes the requirement for fixture-side registration from the production command
path. Native session epoch, initial revision/projection, presentation kind and
root ownership are validated before activation. Android assigns the container a
platform view ID only after admission. UIKit uses the explicitly bound owning
controller; Android uses the host FragmentActivity. No responder discovery,
logical router, extra root or registration transport was added.

Whole-batch validation remains side-effect-free: a trailing invalid mutation or
wrong epoch leaves the adapter absent, incoming roots unallocated and native
controller/fragment state unchanged. Route roots can be created earlier in the
same prepare batch. An identical accepted prepare retains adapter identity.
Container/ancestor removal and deletion, and ordinary insertion into a Navigator
container, are rejected while reserved. Reset closes the existing adapters.

Existing abstractions inspected:
- both hosts' Phase A shadow registry validation and Phase B mutation application
- NativelyPageNavigation preparation projection, controller/Fragment ownership,
  registration and reset cleanup
- navigation command decoder/projector and registry node identity
Reason a new abstraction is necessary: none; existing host admission/commit paths
now instantiate the existing adapters.

Verification: iOS navigation integration passes 13 tests; targeted Android
host/page/route/transaction regression passes 91 tests (66/19/3/3). Added tests
exercise fresh command activation, trailing-invalid atomic rejection, stale
epoch rejection, same-batch root creation, repeated prepare identity and reset
cleanup without directly constructing an adapter. git diff --check passes.
These establish host command integration, not public Dart Navigator end-to-end
acceptance or new physical-device interactive-gesture evidence.

Deferred within Phase 14: mounted Dart Navigator ownership and bootstrap ordering,
Navigator scope retirement, broader reconciliation, public API/Router, modal/sheet
production integration and the remaining acceptance matrix. The mounted container
must commit before its first prepare; incoming route roots need not preexist that
prepare batch. Not admitted: no new public API or expanded transition ownership.
Flutter API verified: no Flutter-like public API changed.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged.


### Native mount readiness before navigation preparation (2026-09-26)

Mounted-owner integration identified a bootstrap ordering requirement: initial
native tree commit precedes mount_content_root. A successful node mutation alone
cannot authorize first navigation preparation. NativeControlRoot now retains the
successfully committed snapshot and supplies cancellable one-shot node readiness
notifications only after bootstrap confirms successful content-root mounting.
Eligibility follows the committed ordinary parent chain to the application root;
detached presentation roots and their descendants do not qualify. This is logical
mount eligibility, not a substitute for native route measurement or preparation.

The existing materializer commit-success callback supplies the captured snapshot;
failed commits never advance it. New nodes added after root mounting wait for
their own successful commit. Control unregister and root teardown discard pending
notifications. Notifications remove their registration before invoking callbacks,
and respect cancellation/removal by an earlier callback. NavigationTransactionCommit
adds prepareAfterMount using this gate and retains its transaction revalidation.
No synthetic mutation, new event transport, engine, root or layout traversal is
introduced. The mounted Navigator widget still needs to consume these mechanisms.

Existing abstractions inspected:
- bootstrap's initial engine flush, mount_content_root and failure cleanup
- NativeControlRoot registry, commit queue and captured NativeTreeSnapshot
- NavigationTransactionCommit and existing materializer success/failure callbacks
Reason a new abstraction is necessary: none; readiness is owned by the existing
application root and transaction binding.

Verification: 455 widget/bootstrap tests pass and analysis is clean. Six new
real-engine readiness tests cover commit-before-mount, failed commit/retry,
later-node commit, cancellation/removal/teardown, reentrant cancellation and
prepare ordering. Two bootstrap tests verify notification after successful native
mount and no notification after failed mount. git diff --check passes. No native
ABI or platform code changed in this slice, so earlier native adapter test evidence
is unchanged, not newly claimed as end-to-end Dart Navigator evidence.

Deferred within Phase 14: mounted Navigator/route ownership and scope retirement,
focus/editing handoff, public API/Router, complete native reconciliation and modal/
sheet integration, and the remaining acceptance matrix. Not admitted: no public
navigation surface promoted.
Flutter API verified: no Flutter-like public API changed.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged.

### Session teardown releases native ownership before Dart (2026-09-26)

The mounted-owner lifecycle review found the pre-navigation RuntimeSession close
order disposed Elements before resetting the native host. This contradicted
ADR-0023's native-release-before-disposal requirement. RuntimeSession now stops
scheduled work, closes ingress, resets the native host, then disposes Elements
and resets engine state. An exception from the reset callback retains Dart
resources in the stopped session; an explicit close can retry cleanup without
reopening ingress or scheduled work. Reentrant close is ignored during cleanup.
Errors from ingress/disposal still permit the remaining safe cleanup steps.

Bootstrap retains a stopped session after reset failure so runApp must finish
its cleanup before mounting another application. The direct runtime restart hook
also marks that application closed before reset. The pre-runtime bootstrap
failure path resets the host before disposing its owned tree. Compatible reload
is unchanged. This implements the accepted ownership rule, not new native
transition ownership or a new navigation protocol.

Existing abstractions inspected:
- RuntimeSession scheduling, restart hook and teardown callbacks
- NativelySession close, bootstrap failure cleanup and active-session ownership
- TextField Element unmount, FocusNode detach and root focus release
- iOS/Android host reset and existing page-adapter close implementations
Reason a new abstraction is necessary: none; existing runtime/composition owners
coordinate cleanup. No widget, transport, engine or native callback was added.

Verification: 463 runtime/bootstrap/widget tests pass; analysis and git diff
--check pass. Runtime tests first failed against the old disposal order. New
checks cover reset-before-dispose, reset failure retention/retry, reentrant close,
stale scheduled work, disposal failure and bootstrap restart failure preventing
new app mounting until cleanup succeeds. These are Dart callback-contract tests;
no new native runtime/device acceptance is claimed. The existing void native
reset ABI's platform failure reporting still requires review: a returning callback
alone does not prove an unreported JNI/platform error could not have occurred.

Deferred within Phase 14: native reset-failure reporting review, mounted Navigator
and scope retirement, focus/editing handoff, public API/Router, full reconciliation,
production modal/sheet integration and the remaining acceptance matrix.
Not admitted: no additional public navigation surface.
Flutter API verified: no Flutter-like public API changed.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged.

### Native reset completion through existing epoch query (2026-09-26)

The reset review confirmed an Android adapter can reject cleanup while
FragmentManager state is saved, and the existing C reset export returns void.
Both hosts now invalidate their epoch before cleanup and publish a fresh epoch
only after successful completion. Android JNI clears reset exceptions and keeps
its epoch query unavailable until a subsequent reset succeeds, including bridge
lookup/JNI availability failure. Bootstrap uses the existing query after every
owned reset and requires a positive advancing epoch before mounting or disposing
Dart content. A stale positive value is also rejected. This preserves ABI 4's
existing signatures and zero/unavailable contract; no reset opcode or second
cleanup protocol is added. ADR-0023 and FFI_ABI clarify the completion boundary.

Existing abstractions inspected:
- native host reset, epoch allocation/query and page-adapter close
- Android JNI reset/epoch exports and bridge lookup/error handling
- bootstrap reset callback and RuntimeSession retained cleanup retry
Reason a new abstraction is necessary: none; completion uses the existing epoch
capability and reset path.

Verification: 43 runtime/bootstrap tests pass; iOS navigation suite passes 13
with zero failures; Android targeted host/page/route/transaction suite passes 92
(66/20/3/3), with assembleDebug successful including JNI builds for all three
configured ABIs. Analysis and git diff --check pass. The new Android regression
uses actual FragmentActivity saved-state rejection, verifies epoch unavailable
and resources retained, resumes the Activity and verifies cleanup/recovery. New
bootstrap negative controls reject unavailable and unchanged epoch after a void
reset return, then verify explicit retry. JNI exception conversion is compiled
and inspected, not separately exercised through a physical-device FFI failure.

Deferred within Phase 14: mounted Navigator ownership/scope retirement, public
API audit/implementation, focus/editing integration, complete native navigation
reconciliation, modal/sheet production integration, Router/deep links and the
remaining acceptance matrix. Not admitted: no new public navigation API.
Flutter API verified: no Flutter-like public API changed.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged.

### Mounted application runtime first-route / push / pop (2026-09-26)

The reset-failure fix above is finished. Work then followed the owner's requested
path directly: mounted navigation owner -> application runtime -> first route ->
push/pop. `NavigationMountedHost` is an internal widget-package composition owner,
not an exported/admitted Navigator API. It connects the existing transaction and
commit objects to the root mount acknowledgement, reserves detached presentation
roots in the ordinary materializer, builds content only after native metrics,
handles copied navigation events, and retains outgoing Elements until native
release. Route content uses the existing layout traversal and mutation pipeline.

`example/counter/lib/navigation_runtime_main.dart` demonstrates home -> details ->
home with result `done` through ordinary `runApp`. Actions become available after
their route's commit future completes. The real Android instrumentation test uses
MainActivity and the application Dart entrypoint, not the disposable native probe
or a manually installed adapter. It verifies first-route presentation, push,
pop/result delivery, identical retained home Button, removed detail registry node,
and one final root with an empty FragmentManager back stack.

Two concrete integration failures were fixed:
- Both hosts rejected normal `navigation` event registration on the UIView
  Navigator container. They now admit that protocol event without installing a
  tap/gesture handler (including an iOS registration/unregistration regression).
- FragmentManager's viewport had no Dart registry frame in the native Navigator
  container. The existing Android LayoutParams now explicitly marks native
  presentation viewports to fill the container during normal measure/layout.
  This is set only by NativelyRouteFragment; all registry descendants retain
  their Dart frames. A resize regression verifies both viewport dimensions and
  unchanged content position/size. No transform inference or polling was added.

Existing abstractions inspected:
- NavigationTransactions, NavigationTransactionCommit, NavigationPresentationRoot
- NativeControlRootElement mount readiness, commit queue and event dispatch
- NativeTreeSnapshot / NativeDiffer and existing materialization/layout traversal
- StatefulWidget/NativeControl/MultiChildLayoutElement mounted composition
- NativelyRouteFragment, NativelyViewGroup.LayoutParams and both host event tables

Reason a new abstraction is necessary:
- The internal mounted owner supplies the Element lifetime and measured-content
  rebuild connection that the existing pure transaction/commit objects do not
  own. Its private layout node gives detached roots independent authoritative
  bounds in the same layout pass. No engine, renderer, transport, logical native
  router, public API or new protocol is introduced. Native viewport sizing
  extends the existing container parameters rather than adding another host.

Verification: 469 Dart runtime/bootstrap/widget tests pass; 93 targeted Android
host/page/route/transaction tests pass (66/20/4/3); 14 iOS navigation tests pass.
Android assembleDebug and instrumentation compilation pass. The mounted-runtime
instrumentation test passes on the API 35 emulator. Analysis of the new mounted
owner, bootstrap test and demo is clean. The Dart bootstrap test additionally
verifies no content before metrics, staged/committed separation, acknowledgement,
result and release through the real engine/encoded mutation path with fake host
responses. iOS evidence is native integration, not this end-to-end Dart demo.

Reproduce the Android application-runtime check:
```sh
example/counter/android/gradlew -p example/counter/android \
  -Ptarget=lib/navigation_runtime_main.dart assembleDebug assembleDebugAndroidTest
adb install -r -t example/counter/build/app/outputs/apk/debug/app-debug.apk
adb install -r -t example/counter/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb shell am instrument -w -e mountedNavigation true \
  -e class com.natively.android.MountedNavigationRuntimeTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Deferred within Phase 14: public Navigator/API audit, mounted scope retirement,
complete lifecycle/focus/editing integration, presentation replacement/reconcile,
production modal/sheet adapters, Router/guards/deep links, iOS application-runtime
demonstration and remaining acceptance scenarios. These are remaining phase work,
not additional prerequisites imposed on the demonstrated first-route path.
Not admitted: public Navigator/Router compatibility and full Phase 14 completion.
Flutter API verified: no Flutter-like public API added or promoted in this slice.
Flutter baseline: 3.47.2 / Dart 3.13.2 unchanged.
Intentional deviations: unchanged; the mounted composition remains internal.

### Public imperative application slice — 26 September 2026

The internal runtime fixture is preserved. The public-only entrypoint
`example/counter/lib/navigation_public_main.dart` now supplies ordinary route
builders and uses `Navigator.of(context).push<String>` / `pop<String>` with a
typed result. Framework code owns compatibility identity, mounting and commit
acknowledgements. The public wrapper belongs to natively_widgets; natively
exports the audited experimental subset.

Existing abstractions inspected:
- NavigationMountedHost, NavigationTransactions and NavigationTransactionCommit
- NavigationPresentationRoot and the existing engine/materializer/commit pipeline
- InheritedWidget/StatefulWidget scope and existing public package exports

Reason a new abstraction is necessary:
- Public Navigator/State and Route/Settings express application intent, context
  lookup and typed results without exposing internal protocol/lifetime objects.
  They delegate execution to the existing mounted transaction machinery.

Verification: 471 Dart bootstrap/runtime/widget tests pass. Both new public
bootstrap tests also pass on pinned Dart 3.13.2. Two independent public-behavior
oracle tests pass on Flutter 3.47.2. The actual Android application-runtime
instrumentation test passes with the public-only entrypoint (first page, push,
pop, typed result, retained home node and released detail). Its native readiness
wait remains inside the test, never in application code. Reproduce the prior
Android command with target `lib/navigation_public_main.dart`.

Flutter API verified: complete relevant Navigator/State, Route/Settings inventory
and implementation re-audit in phase_14_api_audit.md.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: explicit required initial-route factory, native transition
visuals/settlement timing, committed-only route queries, missing-scope StateError
and the explicitly partial public member surface.

Deferred within Phase 14: iOS public application-runtime demonstration, full
route lifecycle/focus/editing proof, scope retirement, replacement/reconciliation,
modal/sheet production integration, Router/guards/deep links and remaining ADR
acceptance scenarios.
Not admitted: arbitrary mounted Navigator removal, Flutter overlay/custom route
rendering, implicit initial-path hierarchy, full Navigator or Phase 14 completion.
The experimental subset does not complete the public Navigator milestone.

### iOS public application-runtime acceptance — 26 September 2026

`RunnerTests.testPublicNavigationApplicationRuntime` passes on the iOS 26
iPhone 17 Pro Max simulator: one test, zero failures (3.126 seconds). The real
Dart public example creates the first UIKit page; native button actions push
and pop; the typed `done` result updates the identical home UIButton; the
original UIViewController remains and the detail registry node is released.
No test-installed navigation adapter, manual commit acknowledgement or synthetic
settlement is used. The test waits for UIKit transition completion before tapping.

Existing abstractions inspected: RunnerTests, actual AppDelegate/runtime bootstrap,
NativelyIosHost registry and contained UINavigationController. No new abstraction
is necessary; the existing test class is extended. Its legacy fixture encoder now
explicitly rejects navigation commands to remain exhaustive; this acceptance test
uses the actual Dart encoder. Production code is unchanged in this verification.

Reproduce from repository root with an available simulator UUID:
```sh
xcodebuild test -workspace example/counter/ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=BE4D4887-638A-4E77-953C-390C16B6131A' \
  -only-testing:RunnerTests/RunnerTests/testPublicNavigationApplicationRuntime \
  FLUTTER_TARGET=lib/navigation_public_main.dart
```
The example uses Natively's configured managed Flutter Zero runtime. Developers
launch it with `natively run -t lib/navigation_public_main.dart`, not a bare
Flutter SDK command. This clears the earlier iOS public push/pop evidence gap;
interactive UIKit cancellation, lifecycle/focus and the other listed Phase 14
requirements remain open. No additional public API is admitted in this test slice.

### Public runtime native-origin pop — 26 September 2026

Extended the existing Android and iOS application-runtime tests with a second
public push followed by native-origin dismissal. Android sends platform KEYCODE_BACK
through the real activity/FragmentManager callback path. iOS calls the contained
UINavigationController's public popViewController(animated:) and observes the
production delegate protocol. Both original Dart push futures return null, the
same home content is retained, the detail registry content is released and the
native stack returns to one page. The first cycle still verifies the explicit
typed `done` result. No production mechanism or new abstraction was introduced.

Results: Android API 35 instrumentation: 1 test passed (4.317 seconds); iOS 26
simulator runtime: 1 test passed (5.138 seconds); Android application/test builds
succeeded; git diff --check clean. These tests use actual public Dart application
code and native event transport. They do not claim predictive/swipe cancellation
or exactly-once behavior under duplicate-event injection; existing transaction
negative controls remain necessary.

Existing abstractions inspected: both MountedNavigationRuntimeTest / RunnerTests
fixtures, production page adapters, committed transaction/result handling.
Reason a new abstraction is necessary: none; existing acceptance tests extended.
Flutter API verified: no public signature or classification changed. Baseline
3.47.2 / Dart 3.13.2; existing native timing deviations unchanged.

Remaining next implementation work includes general native page projections for
replace/remove/reconciliation: current adapters explicitly admit only single page
push/pop. Keep that restriction explicit until the native operations and retention
proof exist; do not expose wrappers that only reach a host rejection. All other
Phase 14 requirements remain as previously listed.

### UIKit retained-prefix removal — 26 September 2026

The iOS production page adapter now accepts removal of a nonempty page suffix
when the desired stack is an exact retained prefix. Preparation leaves UIKit
unchanged; begin calls public popToViewController(animated:), and UIKit's existing
delegate settlement publishes the entire resulting projection once. Exiting roots
remain reserved until the existing acknowledgement/release path completes.
Native-origin gestures still admit only their existing single-top-pop protocol.

Test-first evidence: testSuffixRemovalRetainsDestinationAndSettlesOnce failed on
the original adapter's invalidNavigation rejection, then passed after extending
admission and replacing the requested pop call. The complete iOS navigation
suite passes 15 tests with zero failures. The test builds three measured native
pages, removes two in one transaction, retains the exact destination controller
and content, verifies no removal during preparation, checks release of both exits
and verifies duplicate acknowledgement emits no duplicate release.

Existing abstractions inspected: NativelyPageNavigation projection validation,
NativelyNavigationTransaction, native command projection, UIKit containment and
existing NavigationPageTests preparation/metrics harness.
Reason a new abstraction is necessary: none. The native/ios adapter extends its
existing accepted transaction path using a public UIKit stack operation. No ABI,
renderer, route identity or ownership decision changes.

Flutter API verified: no public API changed; pinned baseline and deviations remain
unchanged. This is internal native reconciliation groundwork. Android multi-page
suffix removal, arbitrary addressed removal/replacement, incoming changed suffix
preparation and public reconciliation remain unfinished. No supported public
surface or Phase 14 completion status is promoted.

### Android retained-prefix removal — 26 September 2026

The Android production adapter now accepts an exact nonempty retained prefix,
matching the UIKit suffix-removal path. Begin asks FragmentManager to pop the
first exiting route's named entry inclusively. FragmentManager owns removal and
visual transitions; no new callback, progress handling or native logical router
is introduced. Preparation leaves all fragments/back-stack entries intact.

Test-first evidence: suffixRemovalRetainsDestinationAndSettlesOnce failed at the
original preparation admission, then passed with the implementation. Three pages
become one while retaining the original home Fragment and content parent; both
exit roots remain reserved until acknowledgement; duplicate acknowledgement
emits one release. The complete targeted Android regressions pass 94 tests:
66 host, 21 page (including cancellation/overlap guard controls), 4 route and
3 transaction, zero failures/errors. Public application-runtime instrumentation
also passes on API 35 (1 test, 4.023 seconds), covering single push/pop and native
back with typed/null results after this production change. Multi-page suffix
removal itself currently has Robolectric evidence, not on-device acceptance.

Existing abstractions inspected: FragmentManager-owned named entries,
NativelyPageNavigation preparation/begin/settlement, NativelyNavigationTransaction,
and the existing page test harness.
Reason a new abstraction is necessary: none; existing native projection extended.
Flutter API verified: no public signature changed. Baseline 3.47.2 / Dart 3.13.2
and prior intentional deviations unchanged. No public capability promoted.

Both adapters now support single pushes and exact retained-prefix removals.
Arbitrary addressed removal, logical replacement, changed incoming suffixes,
public reconciliation, modal/sheet integration and remaining Phase 14 work are
still unfinished.

### Multi-page removal through both application runtimes — 26 September 2026

Extended the existing internal mounted acceptance fixture with a suffix-removal
mode, selected by `lib/navigation_suffix_acceptance_main.dart`. It pushes home,
details and a third page through normal Dart transactions, then reconciles to
the identical home route. The public-only example remains separate and unchanged.
No app-facing internal protocol usage is admitted by this fixture.

Android API 35 production instrumentation passes (1 test, 3.325 seconds): both
FragmentManager entries disappear, both exiting buttons leave the native registry,
the same home button becomes visible and the adapter reserves only its home root.
iOS 26 application-runtime XCTest passes (1 test, 4.093 seconds): the same home
button is visible and both exiting buttons leave the registry/window. These tests
use the actual Dart runtime, encoder, materializer and native adapters. Dart
analysis and git diff --check are clean. The earlier component tests retain their
settlement-count, acknowledgement and controller-identity checks.

Reproduce Android using the prior build/install/runtime command with target
`lib/navigation_suffix_acceptance_main.dart` and instrumentation argument
`-e suffixRemoval true` in addition to `-e mountedNavigation true`. On iOS use
the prior xcodebuild command with that FLUTTER_TARGET and
`-only-testing:RunnerTests/RunnerTests/testSuffixRemovalApplicationRuntime`.

Existing abstractions inspected: internal navigation runtime fixture, mounted
owner/reconcile operation, existing Android/iOS runtime test classes.
Reason a new abstraction is necessary: none. A tiny alternate entrypoint selects
test configuration; no production abstraction is introduced.
Flutter API verified: no public API changed; baseline/deviations unchanged.
Arbitrary removal/replacement, changed incoming suffixes and the other required
Phase 14 features remain pending. This evidence does not complete public Navigator.

### Public route retirement hook — 26 September 2026

The existing mounted release callback now invokes Route.dispose() after removing
the retired route from the public owner's registry. The base hook clears navigator
association; overrides call super. Settlement still completes the result without
disposing native-owned resources. Duplicate releases cannot invoke cleanup twice.

Test-first compilation failed because Route.dispose did not exist. The public
bootstrap test then passed with zero cleanup before release, one afterward,
duplicate release ignored and correct owner association before/after super.
The two pinned Flutter oracle tests pass with matching shared disposal ordering.
Affected bootstrap/runtime/widgets suites: 471 tests passed. Targeted analysis
and git diff --check are clean. No native implementation or ABI changed.

Existing abstractions inspected:
- Route and NavigatorState's route registry.
- NavigationMountedHost.onReleased and NavigationTransactions._release.
Reason a new abstraction is necessary:
- None; the existing Route gains its audited owner-invoked cleanup hook.

Flutter API verified: Route.dispose(), together with the existing complete Route
inventory in phase_14_api_audit.md.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: native release determines cleanup timing; no Overlay,
restoration scope or Flutter transition-disposal implementation is introduced.
General scope teardown/reset, full lifecycle delivery, focus coverage, remaining
native presentations and Router work remain pending. Phase 14 remains incomplete.

### Failed insertion release ownership — 26 September 2026

A public bootstrap regression exposed premature cleanup: the push result error
handler removed a rolled-back incoming route from the public registry before
native release, preventing its eventual disposal hook. It now retains routes
referenced by the active desired projection until the existing release callback.
Failed queued requests without native ownership retire through the same Route
hook immediately; already released routes cannot be disposed twice.

The regression failed with a null navigator before release. It now verifies
association retained until release, one disposal afterward, duplicate release
ignored and the original home retained. A native cancellation through the encoded
deferred event bridge also preserves the detail route, pending result and zero
disposal calls. All 471 affected Dart tests pass; targeted analysis and diff checks
are clean. These are Dart runtime/bridge ownership tests, not new device gesture
evidence. No ABI or native adapter changed.

Existing abstractions inspected: NavigatorState.push error channel, transaction
active desired projection, release callback and Route.dispose.
Reason a new abstraction is necessary: none.
Flutter API verified: no signature change; prior Route audit remains applicable.
Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: native rollback/release ordering is the approved Natively
transaction contract. General lifecycle and remaining Phase 14 work are pending.

### Committed coverage and reveal hooks — 26 September 2026

Route.didChangeNext and didPopNext now observe committed insertion/coverage and
pop reveal. The mounted deferred event ingress compares committed revision before
and after validated native handling; only a new adopted revision triggers delivery.
Transaction intent distinguishes pop from removal/reconciliation without adding
wire state. Queries already expose adopted state during callbacks. Cancellation,
rollback and duplicate settlement do not deliver these hooks; native release
continues to govern disposal separately.

Tests first failed on absent hooks, then passed. Public bootstrap assertions cover
initial next=null, push coverage, staged invisibility, cancellation, pop reveal,
rollback and duplicate settlement. All 471 affected Dart tests and both pinned
Flutter oracle tests pass; targeted analysis and diff checks are clean. Oracle
checks shared hook sequences, not identical transition timing. No native code or
ABI changed. didChangePrevious remains unexposed pending its public mutation paths.

Existing abstractions inspected: transaction before/desired/revision, operation
intent, mounted deferred event ingress, Route and NavigatorState registry.
Reason a new abstraction is necessary: none; existing owners extended.
Flutter API verified: complete existing Route inventory plus didChangeNext and
didPopNext signatures and shared sequences. Flutter baseline: 3.47.2 / Dart 3.13.2.
Intentional deviations: notifications follow native committed adoption rather than
Flutter's transition timing. Full lifecycle, focus coverage, teardown, native
modal/sheet and Router requirements remain unfinished; Phase 14 is not complete.

### Reentrant public lifecycle navigation — 26 September 2026

Extended the public bootstrap acceptance test with a push requested synchronously
from Route.didPopNext. The callback sees the retained home as current and the exit
as inactive but not disposed. Duplicate settlement invokes the callback once.
Pumping before native release emits no new preparation command. After release,
the queued push prepares against the updated committed revision, presents normally,
returns its typed result on a later pop and disposes once. This verifies the public
lifecycle-to-operation path through the mounted owner and encoded deferred native
events, not just the transaction core in isolation.

All 471 affected Dart tests pass; targeted analysis and diff checks are clean.
No production change was needed: the existing queue and release barrier already
satisfy this path. This is runtime/bridge test evidence, not new device testing.
Existing abstractions inspected: Route callbacks, NavigatorState.push, transaction
queue/revision revalidation and native release barrier.
Reason a new abstraction is necessary: none; existing acceptance fixture extended.
Flutter API verified: no API changes; prior full inventory remains authoritative.
Flutter baseline: 3.47.2 / Dart 3.13.2. Intentional deviations remain the documented
native-settlement timing. Remaining Phase 14 requirements are still incomplete.

### Public editor navigation runtime path — 26 September 2026

Added lib/navigation_editor_main.dart using only package:natively/natively.dart:
retained controller and FocusNode, username autofill hint, explicit focus, push,
then typed pop/native-back reveal. No internal transactions or acknowledgements.
The first launch exposed loose constraints on native leaves whose current runtime
path lacks intrinsic measurement. Explicit example control dimensions resolve
that fixture failure; framework geometry fallback was not introduced.

Launched through natively run on emulator-5554 with the verified managed runtime
0.1.0-851a7be53b09c99a7ca52a5f32e5b627592ba1de. Android UI hierarchy and runtime logs
show initial EditText, focus/IME request, cover page, then returned result and
retained text with revealed editor unfocused. This smoke check does not establish
native instance identity, composing/selection retention, hidden-route traversal or
autofill exclusion, nor predictive cancellation. Runtime emitted an Android back
manifest warning; predictive behavior was not exercised in this run. The run was
detached after inspection, leaving the example available on the emulator.

Inspection found no mounted route activity scope feeding TextField traversal or
autofill eligibility. That integration remains required; this example is its
concrete public runtime verification path. No production fix or capability
promotion is claimed here. Dart analysis and diff checks are clean.
Existing abstractions inspected: NativePageRoute, TextField/FocusClient,
AutofillClient, NavigationPresentationRoot and mounted committed state.
Reason a new abstraction is necessary: none for this example; it reuses existing
public widgets/state. Flutter API verified: no API changed; prior audited surface
and pinned baseline remain applicable. Phase 14 remains incomplete.

### Committed editor eligibility — 26 September 2026

The mounted owner now supplies an internal inherited NavigationActivity from its
committed top lifetime. A revision change schedules the existing rebuild path;
preparation and interactive start/cancellation do not switch eligibility.
TextField uses that scope to reject focus requests/traversal when inactive,
resign existing focus on coverage, disable native autofill eligibility and
unregister from its existing autofill group. Initial autofocus waits for first
activation and is not replayed on reveal. No controller value or selection is
rewritten by this change; composition termination remains native-observed.

The focused public bootstrap path verifies staging retains focus, committed
coverage resigns it, and covered focus requests fail. A component test verifies
initial inactive autofocus suppression, first activation, stable editor identity,
autofill property changes, retained text and no autofocus replay. It exposed a
missing property invalidation on activity change, fixed through the existing
markPropertyChanged path. All 472 affected Dart tests pass. This is not yet
on-device proof of native composition, selection, autofill service or accessibility
behavior. Late native focus events and platform cancellation remain to be verified.

Existing abstractions inspected: mounted transaction revision, presentation roots,
InheritedWidget, FocusClient/FocusNode, TextField and AutofillClient registration.
Reason a new abstraction is necessary: existing scopes carry geometry or autofill
group identity, not committed route eligibility. One internal inherited activity
scope distributes that existing state without a second traversal, router or focus
owner. It is not exported as public API. Change ownership: natively_widgets.
Flutter API verified: no public constructor/property added; existing TextField and
FocusNode surfaces remain unchanged. Baseline 3.47.2 / Dart 3.13.2. Intentional
navigation timing follows ADR-0023 committed adoption, not gesture progress.
No public capability promotion or Phase 14 completion claim is made.

### Late covered-route native focus — 26 September 2026

A regression test reproduced a covered editor reclaiming logical focus when a
native focusChange(true) arrived after coverage. TextField now rejects that
ineligible observation without claiming the root focus slot or changing FocusNode,
and queues isFocused=false through the existing native mutation pipeline. The
existing isCurrent predicate suppresses the command if the element unmounts or
route eligibility changes before staging. Ordinary active-route observations
continue through the native-authoritative Phase 13 path. This does not infer
editing state or replay text, selection or composition.

The test failed with hasFocus=true before the fix and now verifies logical focus
remains false plus an explicit native resignation command. All 472 affected Dart
tests pass; targeted analysis and diff checks are clean. Device-level late-event,
IME/composition and interactive cancellation evidence remains pending.
Existing abstractions inspected: native focus observation handler, committed
NavigationActivity, root focus slot and queueMutation.isCurrent.
Reason a new abstraction is necessary: none; existing owners extended.
Flutter API verified: no signature changes; prior inventories/baseline apply.
Intentional deviations: committed native route eligibility enforces ADR-0023.
Phase 14 remains incomplete.

### Editor lifecycle application-runtime check — 26 September 2026

The public editor fixture now passes MountedNavigationRuntimeTest with
mountedNavigation=true and editorNavigation=true on the Android emulator: one
instrumentation test, zero failures. The test waits for committed autofill
eligibility and a resumed Fragment before requesting focus. It verifies coverage
removes focus and applies native autofill exclusion; reveal retains the identical
EditText and text without restoring focus. Initial test failures exposed fixture
readiness and an incorrect expected exclusion constant, corrected to the host's
IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS mapping. This does not establish
IME composition, selection, service-level autofill or interactive cancellation.
Existing abstractions inspected: public editor fixture, mounted runtime test,
Fragment lifecycle and existing autofill property mapping. No new abstraction.
Flutter API verified: unchanged; previous pinned-baseline inventories apply.
Phase 14 remains incomplete. Next reported defect: public iOS native swipe-back.

### Phase 14E final-integration continuation — 8 October 2026

ADR-0033 and ADR-0034 are accepted. The owner deferred only physical iOS
Universal Link association and normal OS selection on the future production
sample-app domain. W06's configuration-only transaction and W04/R05's queued
warm `go` repair retain their existing native settlement owner and passing
cross-platform evidence. The Phase 14E reconciliation now classifies W06 and
N04 as verified on their own acceptance conditions, with editing/keyboard and
native overlap races assessed separately.

A focused cold native-read error fix reaches the existing application Zone
without presenting Home. The CLI now generates package-correct Android ingress
JNI symbols, and the generated app receives the narrow Release JNI keep rule.
The CLI create suite passed 6/6; a focused bootstrap error test passed 1/1;
and a fresh Counter Release APK launched and handled cold/warm explicit URI
delivery on API 36. These checks do not close the remaining Phase 14E race,
lifecycle, external-driver, input or performance requirements. Phase 14E and
Phase 14 remain **IN PROGRESS** pending final project-owner acceptance.

The subsequent Android API 36 repeated-URL mounted run passed **1/1** with
two identical actual `ACTION_VIEW` openings adding no native presentation
transaction before a retained query-only update. A held predictive page Back
plus warm `ACTION_VIEW` passed the commit variant **1/1** but failed the
cancellation variant **1/1** because FragmentManager emitted no terminal
callback after the OS reported cancellation. A direct `onNewIntent` callback
variant passed cancellation, and a no-ingress normally pushed page cancelled
successfully; a cold two-page baseline also failed cancellation without a
link. [The evidence record](phase_14e_evidence_reconciliation.md#8-october-mounted-identity-and-predictive-back-follow-up)
keeps these paths separate. The failing OS-delivered interaction prevents a
Phase 14E technical-completion or PR-ready claim.

The independent external-package RouterDriver mounted Android callback test
passed **1/1** for cold and warm explicit `ACTION_VIEW` ingress. The
imperative-only `NativeApp(home: …)` mounted Android callback test also passed
**1/1**: one application-Zone error, unchanged native Home presenter, a
responsive retained control and a working subsequent imperative push. These
close P04/R17 and P05/R18 at their stated callback boundaries. Phase 14E and
Phase 14 remain **IN PROGRESS**; the native Back cancellation failure and
remaining acceptance gaps are recorded in the reconciliation matrix.

### Phase 14E predictive Back repair and C05 continuation — 8 October 2026

The strict injected cancel-then-`ACTION_UP` diagnostic remains failed (the
original **4/4** plus a further **1/1**); its continuation reused a pointer
stream already terminated by the Activity-launch cancellation. The valid
replacement starts a new touch lifecycle. That independent second Back
revealed a real Android presenter settlement defect: FragmentManager 1.9.1
reported native commit and the retained Store as resumed, but omitted the
final stack callback in this API 36 run. `NativelyPageNavigation` now observes
the post-commit native projection through its existing transaction owner,
requiring matching route descriptors, page back-stack count and resumed top
before publishing settlement. It preserves transaction identity, revision,
exactly-once terminal/release evidence and retained Fragment identity.

Legitimate Activity interruption, independent second Back with warm ingress,
and the no-URI control passed **3/3**. Existing warm URI during predictive
cancel/commit plus ordinary accepted page push then warm URI passed **3/3**.
The affected permanent Android page/sheet gates passed **3/3 each**; focused
Android presenter and decoder JVM suites passed **45/45** and **29/29**; the
repository verifier passed. The native cold async policy-error fixture passed
**1/1** with one application-Zone report, zero prepared routes, no Home
fallback and an acknowledged initial envelope. Invalid warm URI retained the
same committed Store presenter (**1/1**). See the [Phase 14E reconciliation](phase_14e_evidence_reconciliation.md#predictive-back-classification-and-c05-native-policy-closure--8-october-2026)
for exact classifications and remaining IDs.

Phase 14E remains **IN PROGRESS**. Its current matrix is **25 current, 3
retained, 10 partial, 1 owner-approved deferred** out of 39; race evidence is
**10 current, 8 partial** out of 18. Mandatory partial IDs are W04, I01–I03,
P03, L01–L03, V01 and G03. N02 alone is deferred by approved ADR-0033.
Phase 14 overall remains **IN PROGRESS**; no Phase 15 work is authorized.

### Phase 14E Android sheet overlap follow-up — 8 October 2026

The existing Android presenter now handles ADR-0023's legal terminal-sheet
replacement by hiding the native sheet before reconciling the incoming page
and by leaving the sheet's child Fragment under its own manager. The mounted
Router fixture passed warm Store 99 ingress during genuine Material sheet
Back cancellation and commit **2/2** on API 36. The affected permanent sheet
predictive and drag checks passed **1/1 each**, focused presenter/decoder JVM
suites passed **45/45** and **29/29**, and the full repository verifier passed
in **62.86 s**. The initial `-20` admission and intermediate `-22` child
Fragment failures remain in the [runtime evidence](phase_14e_temporary_link_runtime_evidence.md#android-material-sheet-back-plus-warm-ingress--8-october-2026).
W04/R07 remain partial pending iOS native sheet overlap evidence. Phase 14E
and Phase 14 remain **IN PROGRESS**.

The mounted redirected-typed-caller versus warm-URI test passed **1/1**:
URI acknowledgement left the caller pending, and the linked native
settlement/release completed it once with null. With the retained Phase 14D
failed/cancelled competitor controls, this closes P03/R08 at their stated
boundary. The current Phase 14E matrix is **26 current, 3 retained, 9 partial,
1 owner-approved deferred** out of 39, with **11 current, 7 partial** races
out of 18. Mandatory partial IDs are W04, I01–I03, L01–L03, V01 and G03.
Phase 14E and Phase 14 remain **IN PROGRESS**.

### Phase 14E iOS committed-sheet replacement follow-up — 8 October 2026

A focused iOS 26 simulator browsing-activity test first failed when a warm
Home URI arrived after the guarded Premium page sheet had committed. The
existing iOS presenter rejected ADR-0023's legal overlay-to-page replacement.
It now dismisses the removed terminal sheet before staging the incoming
projection and restores the old page stack and sheet if preparation rolls
back. Native transaction begin, settlement, revision and release stay with
the existing owner. The same focused test passed **1/1** after repair; the
affected nested-page-plus-sheet test also passed **1/1**. A separate attempt
to prove URI arrival during an active iOS dismissal did not yield a valid
overlap result. W04/R07 remain partial. See the
[reconciliation record](phase_14e_evidence_reconciliation.md#ios-committed-sheet-replacement--8-october-2026)
for the failed and passing evidence. Phase 14E and Phase 14 remain
**IN PROGRESS**.

The affected iOS tests subsequently passed **2/2 together** after the
replacement test established its own Home starting route and the page
settlement path was restricted to Dart-owned replacement transactions. Two
separate identical Android `ACTION_VIEW` launches then reached Dart with the
same host incarnation and distinct sequences 1 and 2; each was acknowledged
once. This closes I01/R09 at the Activity-to-Dart boundary. The current
Phase 14E matrix is **27 current, 3 retained, 8 partial, 1 owner-approved
deferred** out of 39, with **12 current, 6 partial** races out of 18. The
mandatory partial IDs are W04, I02–I03, L01–L03, V01 and G03; N02 alone is
deferred under approved ADR-0033. Phase 14E and Phase 14 remain
**IN PROGRESS**.

The focused Android Profile/AOT traffic observation then found zero native
mutation batches for a warm identical location. A query-only URI updated the
visible tag with three small batches, five mutations total and no native node
creation or deletion; neither case produced continuing per-frame traffic in
the 2.5 second observation windows. This closes L03. V01 remains partial
because precise end-to-end content-ready latency was not measured. The
current matrix is **28 current, 3 retained, 7 partial, 1 owner-approved
deferred** out of 39, with **12 current, 6 partial** races out of 18.
Mandatory partial IDs are W04, I02–I03, L01–L02, V01 and G03. Phase 14E
and Phase 14 remain **IN PROGRESS**.

The focused Android URI-origin editor test passed **1/1** on the booted
API 36 emulator, including link-away and fresh-editor return. A warm query
change retained the native editor, page presenter, focus, text, selection
and composition; the first native Back dismissed the IME before page
navigation. The corresponding iOS simulator scene-callback test passed
**1/1**, then **1/1** with explicit selection assertions. UIKit retained
the same editor, first responder, marked text and selection through the
warm query change, then detached it on link-away and mounted a fresh editor
on return. This closes L01 at its framework/platform boundary.

A focused Android Profile/AOT test passed **1/1** on the booted API 36
emulator. The observed cold and warm intervals from explicit URI dispatch
to a Choreographer frame after destination labels mounted were **1,015 ms**
and **359 ms** respectively. These are upper bounds for this instrumented
sample, not exact first-pixel latency or a general startup-speed claim.
Together with the earlier no-op and query-only mutation traffic counts,
this closes V01 at its representative Profile/AOT boundary. The latest
39-row matrix is **30 current, 3 retained, 5 partial, 0 unverified,
0 blocked, 1 owner-approved deferred**. Mandatory partial IDs are
**W04, I02–I03, L02 and G03**; races remain **12 current, 6 partial**
out of 18, with **R07, R10, R12–R15** partial. N02 alone is deferred by
ADR-0033. Phase 14E and Phase 14 remain **IN PROGRESS**.

A focused replay of the same native ingress envelope ID initially invoked
`RouterDriver.resolve` twice. The existing session-owned ingress handler
now acknowledges the replay without another route resolution. The repaired
mounted test passed **1/1**; a separate same-URL, distinct-ID control
passed **1/1**; cold-ID replay after compatible reassembly was also
suppressed (**1/1**). With accepted native-store ack/rebind evidence, this
closes I02/R10 at the specified boundary. The latest Phase 14E matrix is
**31 current, 3 retained, 4 partial, 0 unverified, 0 blocked,
1 owner-approved deferred** out of 39. Remaining mandatory IDs are
**W04, I03, L02 and G03**; races are **13 current, 5 partial** out of 18,
with **R07, R12–R15** partial. Phase 14E and Phase 14 remain
**IN PROGRESS**.

### Android live runtime lifecycle and iOS selection boundary — 8 October 2026

The attached Debug Router sample on the running API 36 emulator accepted a
new warm URI after hot reload, returned to Home after hot restart without
replaying the old URI, then accepted a new URI. The mounted bridge tests
independently assert retained reload identity and rejection of an injected
old restart callback. The iOS simulator built and launched the sample, but
the temporary tunnel URL selected Safari and failed DNS resolution, yielding
no live iOS callback/reload observation. See the
[runtime evidence](phase_14e_temporary_link_runtime_evidence.md#live-reloadrestart-on-android-ios-os-selection-limit--8-october-2026).
**I03/L02 and R12–R14 remain partial**; counts and IN PROGRESS status are
unchanged.

### URI policy completion after root retirement — 8 October 2026

The mounted ingress regression delivered a warm URI into a pending guard,
retired the app root through restart, mounted a new Home root, then completed
the old guard. No old-epoch preparation or new-root route appeared; the
focused test passed **1/1**. **R15 is current** at this boundary. Races are
**14 current, 4 partial** of 18, with **R07 and R12–R14** partial. Requirement
counts remain **31 current, 3 retained, 4 partial, 1 deferred**. Phase 14E
and Phase 14 remain **IN PROGRESS**.

### Phase 14E final technical acceptance record — 8 October 2026

The [single final reconciliation](phase_14e_evidence_reconciliation.md#one-final-phase-14e-acceptance-reconciliation--8-october-2026)
classifies W04, I03, L02 and G03 current, and closes R07 and R12–R14 at
their stated evidence boundaries. The affected iOS simulator gate passed
**4/4**, including an observed URI arrival while UIKit owned a sheet dismissal.
The running iOS Router sample accepted a new callback after real hot reload,
returned Home without old-link replay after real hot restart, and accepted a
fresh callback then. Mounted identity/stale-envelope assertions remain distinct
from those live observations. The full repository verifier passed. Final
counts are **35 current, 3 retained, 1 owner-approved deferred** of 39
requirements and **18 verified** of 18 races, with no remaining mandatory
partial row. ADR-0033 defers only N02 physical production-domain iOS
association. Navigation stays experimental.

### Project-owner Phase 14 completion — 8 October 2026

The project owner formally accepted the final Phase 14E evidence and approved
**Phase 14E COMPLETE** and **Phase 14 COMPLETE** on 8 October 2026. The approval
retains N02 as **DEFERRED — OWNER APPROVED** for normal physical-device iOS
Universal Link association and OS selection on the future production sample
application domain. All Phase 14E framework ingress and navigation requirements
were mandatory for this acceptance. The admitted navigation surface remains
**experimental**; this approval does not start Phase 15.
