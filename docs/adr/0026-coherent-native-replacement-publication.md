# ADR-0026: Coherent Native Replacement Publication

- **Status:** accepted by explicit project-owner approval on 2026-10-03
- **Date:** 2026-10-03
- **Scope:** Phase 14B initial presentation and native subtree publication
- **Implementation:** not started; subject to the proof and stop conditions below
- **Related:** ADR-0001, ADR-0003, ADR-0023, ADR-0025

## Context and verified gap

The Android profile run recorded in [Phase 14B acceptance](../tasks/phase_14b_scoped_retirement_acceptance.md) and its [recreated-A recording](../tasks/phase_14b_evidence/android_recreated_a_blank_20261003.mp4) shows this order:

1. `A retired` is visible while B is live.
2. Dart replaces the old A child with a new Navigator A. The old Element is deactivated; the new Element is current logical state.
3. Ordinary parent materialization removes `A retired` and publishes the new A region. B and `Remove A` are visible.
4. A's initial route has not finished mounting, measurement and preparation. At least two captured frames show an empty A region.
5. The route becomes content-ready and `Push A detail` appears.

The first-page forward-slide policy and Android modal presenter continuity are already corrected. Synchronous Fragment attachment did not fix the blank frame and was reverted. Hiding only the new Navigator container until `contentReady` also failed and was reverted: the parent had already published the old child's removal and new slot geometry. Neither lower-level intervention can restore that earlier visible projection.

`Element.updateChild` replaces an incompatible child immediately. The native root materializer traverses current native Elements; `NativeDiffer` compares the resulting snapshot with the last successfully committed snapshot. `NativelyEngine` commits every valid batch and advances its committed snapshot on success. This distinction protects failed commits but does not hold a valid, visually incomplete parent update. The native ABI validates a whole mutation batch and applies it on the UI thread; it cannot prevent a blank interval between two separately valid batches.

The ADR-0025 retirement lease preserves a removed Navigator's Element branch because a native presentation still owns it until terminal release. Its retained snapshot is keyed by that leased branch. It is not an ordinary visual replacement hold.

Existing abstractions inspected:

- `Element.updateChild`, `ComponentElement`, the root's node registry/materializer, `NativeTreeSnapshot`, `NativeDiffer` and engine commit;
- `NavigationMountedHost`, `NavigationTransactions`, measured generations, `NavigationTransactionCommit.contentReady`, presentation roots and the native batch;
- ADR-0025 retirement, focus/editing ownership, runtime reset and iOS/Android presentation adapters.

Reason a new abstraction is necessary:

- None represents an old **native visual projection** after its Element ceases to be logical state while a new logical child prepares. Extending the single publication/materialization path with a bounded visual hold is narrower than retaining old Dart State or introducing another renderer.

## Task-scoped framework and platform evidence

- Flutter's [`deferFirstFrame`](https://api.flutter.dev/flutter/widgets/WidgetsBinding/deferFirstFrame.html) withholds initial frames during asynchronous startup and has no effect after the first frame. First publication can wait; this is not a local replacement facility.
- React Native Fabric's [render/commit/mount pipeline](https://reactnative.dev/architecture/render-pipeline) distinguishes next and previously rendered trees, then applies host-view mutations on the UI thread. Logical work can be newer than the rendered projection. Its Shadow Tree, threads and layout implementation are not adopted.
- Android's [`OnPreDrawListener`](https://developer.android.com/reference/android/view/ViewTreeObserver.OnPreDrawListener) can cancel a draw traversal, and AndroidX [postponed Fragment transitions](https://developer.android.com/guide/fragments/animate) can wait for entering views to be laid out. Neither recreates parent content removed by an earlier Natively batch. Whole-tree pre-draw cancellation would stall unrelated siblings.
- Compose [`AnimatedContent`](https://developer.android.com/reference/kotlin/androidx/compose/animation/AnimatedContent.composable) retains outgoing content until a transition finishes. Its composition/animation lifetime is different from a Natively native-only visual hold.
- UIKit provides public local [view replacement transitions](https://developer.apple.com/documentation/uikit/uiview/transition%28from%3Ato%3Aduration%3Aoptions%3Acompletion%3A%29). That supports a local view handoff but does not establish asynchronous route readiness or change controller ownership.

These sources identify transferable boundaries, not proof that the accepted Natively handoff is already feasible. The recorded Natively runtime failure remains the deciding evidence.

## Decision

### Owner-approved coupled-removal clarification (2026-10-12)

The project owner's **Repair Coupled-Removal Publication and Finish Native
Acceptance** instruction approves correcting the existing no-slot handoff, not
replacing its protocol. The ordinary-view reproduction recorded in the
[TextButton implementation record](../tasks/stage_2_text_button_implementation.md)
removes a 50-unit child: its retained native parent shrinks from 100 to 50 and
the retained sibling moves from y=50 to y=0. Sessionless diffing succeeds;
session-bound publication currently rejects the measured parent change.

`NativeControlRootElement` must distinguish completed Dart layout from an
external modification of a prospective snapshot. For a no-slot removal whose
coupled changes fit its existing physical parent boundary, retain the committed
frames and layout-derived scroll extent properties of that boundary and its
compatible descendants until PUBLISH. Virtual Column ancestry is traced through
the existing materializer; no new native wrapper is admitted. Retained nodes
remain current Elements/State and keep their native IDs and objects.

The root's scoped projection and bootstrap's pending PUBLISHED proof must carry
these retained-node field changes along with the removed slot. The canonical
differ emits their existing SET_FRAME/SET_PROPERTY records only inside the
matching PUBLISH. Both host validators apply those records synchronously at the
existing handoff after validating their actual physical scope. STAGE remains
candidate-only; it cannot mutate retained geometry. Exact PUBLISHED alone
promotes the scoped committed snapshot. Failure leaves its prior baseline intact.

This correction does not admit changed retained structure, fabricated/stale
layout, another presentation owner, or coupled changes above the admitted
physical boundary. Such changes must fail explicitly rather than widening to an
unrelated route or recreating retained views. ABI v5, direct-child old/candidate
roots, publication phases and ADR-0025/0028 ownership remain unchanged.

For the demonstrated no-slot removal inside a ScrollView, the physical child
owner is the scroll host's existing `contentContainer`, exactly as in canonical
INSERT_CHILD/REMOVE_CHILD. The logical boundary ID still names the retained
scroll host. OPEN, DRAWABLE and PUBLISH must validate both that host identity and
the old child's parent/index in that same content container; the local input
hold belongs there. Retained scroll extent updates still target the host ID.
This admits no new container, scroll staging/replacement capability or wire
meaning. Nonzero-candidate publication retains its existing boundary admission.

### Proposed amendment: lazy-viewport entries in coupled removal (2026-10-18)

**Status: ACCEPTED by explicit project-owner approval on 2026-10-18, as
drafted, keeping ABI v5.** It narrowly amends the 2026-10-12 clarification above.
Every other form of changed retained structure still fails explicitly.

**Observed requirement.** A no-slot removal inside a lazy `ListView`/`GridView`
can shrink a retained item. Dart's existing lazy layout then builds a later entry
that now intersects the viewport (plus cache extent) in the same layout pass, as a
new direct child of the retained scroll boundary. `_captureCoupledRemovalGeometry`
correctly rejects this today (`Coupled removal changed retained native
structure.`). The failure is reproduced in Dart without a native host and is the
recorded Android H4 blocker in the
[TextButton implementation record](../tasks/stage_2_text_button_implementation.md#removal-discrepancy-isolated--2026-10-18).
Whether an entry appears depends on viewport height and scroll offset, so
deleting a row in an ordinary scrolled list fails on any platform. Flutter's observable
behaviour is that the frame showing the removal also shows the newly revealed
rows. No conformance claim is made by this amendment.

**Proposed decision.** For a session-bound no-slot removal
(`candidateRootId=0`) whose physical boundary is a lazy scroll host, admit
**lazy-viewport entry roots** into the same coupled PUBLISH as the retained
reflow. Their CREATE, SET_FRAME, SET_PROPERTY, REGISTER_EVENT and INSERT_CHILD
records are ordinary unstaged records in the canonical final diff, applied in
the same synchronous UI-thread handoff that removes the held old child and moves
retained siblings. Before PUBLISH, the published projection contains neither the
entries nor the reflow. Retained frames and scroll extent stay at their
committed values, and the trailing region the entries will occupy lies outside
the visible old geometry, so no blank or partially reflowed frame is exposed.

An entry root is admitted only when all of the following hold:

1. its ID is absent from the last published snapshot and from every held,
   staged, leased or retiring set, and was allocated by the current generation;
2. it is a direct child of the boundary's existing content container. Entry
   roots form one contiguous run after every retained child in canonical child
   order. The retained children, minus the removed old root, keep their exact
   prior relative order;
3. its subtree is ordinary native content: no Navigator, route or presentation
   root, ADR-0025 lease, native-owned item geometry, nested publication request
   or other node that would itself need STAGE/DRAWABLE proof;
4. every entry frame and property comes from the same completed Dart layout as
   the retained reflow. No estimate, placeholder or second layout pass is used.

Everything else stays rejected explicitly. That includes retained exits, reorders,
reparenting, entries before or between retained children, entries under a
non-lazy boundary, and coupled changes above the boundary. Native scroll-offset
clamping after the extent shrinks stays UIKit/Android-owned. Natively observes it
through the existing offset event, and the next ordinary frame materialises any
consequences; Dart does not predict it in the removal frame.

**Dart changes.** `_captureCoupledRemovalGeometry` admits the entry
suffix under rules 1–4 instead of throwing. The held projection excludes entry
nodes. The PUBLISH diff stays `NativeDiffer(lastPublished, desired)`, including
the entries. The bootstrap's pending PUBLISHED proof carries them so exact
PUBLISHED promotes them with the scoped baseline. Failure or abort leaves the
prior baseline intact; entries are then ordinary pending creates for the next
attempt, never orphaned published nodes.

**Host changes.** The iOS and Android PUBLISH validators accept
unstaged entry records only for `candidateRootId=0` on a scroll boundary. They
validate against the shadow registry before side effects: fresh unique IDs,
parent edges confined to the entry subtree or the boundary content container,
contiguous trailing insert indices and no navigation records. Anything else
keeps returning `-25`/`-23` before side effects. Entry event registrations become
live with the handoff, like retained input after the hold ends.

**ABI.** No opcode, field, phase, numeric tag or binary layout changes. This
re-admits the accepted ADR-0027 meaning that "unstaged creates remain ordinary
creates" inside the PUBLISH envelope, which the 2026-10-12 implementation
clarification had narrowed for no-slot removal. A v5 host without this change
rejects such a batch explicitly rather than misapplying it. Under the existing
exact-version, matched-source rule this proposal therefore keeps ABI v5.
The owner accepted keeping ABI v5 on 2026-10-18.

Existing abstractions inspected:

- `NativeControlRootElement` publication admission, `_captureCoupledRemovalGeometry`
  and the held/scoped projection.
- `LazyScrollLayoutNode` and the lazy viewport's entry materialisation.
- `NativeDiffer` and the canonical batch.
- ADR-0027 PUBLISH validation in `NativelyIosHost`/`NativelyAndroidHost`,
  including `retainedRemovalGeometry` and the scroll content-container mapping.

Reason a new abstraction is necessary: none. This widens one admission rule and
one validator rule. It adds no queue, state machine, scheduler, staging path or
container.

Ownership analysis:

- **Dart owns:** lazy entry selection, entry and retained layout, and logical removal.
- **Natively owns:** admitting entries into the scoped publication, keeping them
  out of the held projection, and including them in exact PUBLISHED promotion.
- **Native platform owns:** view creation and attachment within the synchronous
  handoff, scroll offset, clamping and display traversal.

Platform requirement being satisfied: neither UIKit nor Android runs a display
traversal inside one synchronous main/UI-thread batch, a fact already relied on by
the accepted handoff. The entries therefore become visible in the same traversal
as the reflow.

Why existing ownership is insufficient: the boundary's child list is
legitimately Dart-owned lazy output. Treating every entry as "changed retained
structure" forbids a coherent frame the canonical diff already describes.

**Acceptance gates.**

1. Dart: the 2026-10-18 reproduction publishes once with retained IDs, frames and
   objects preserved. Intermediate held snapshots exclude entries; exact PUBLISHED
   includes them. Negative cases reject exits, reorder, leading/interleaved entries,
   a Navigator in an entry and a non-lazy boundary.
2. iOS and Android host unit tests: validator acceptance plus each negative case
   rejecting before side effects.
3. Native runtime: the unchanged Android H4 public flow on the existing API 37 and
   API 36 devices, and the iOS H4 flow. Inspect the intermediate frames for no
   blank or partially reflowed frame.
4. No regression in the existing coupled-removal, ADR-0027 Gate E and Phase 14B
   publication suites.

**Stop conditions.** Stop and return for review if entries can require
drawability proof the ordinary path cannot give, if exits or leading entries occur
in the removal frame without a Dart offset change, or if either host cannot apply
the entries inside the same handoff without an asynchronous half-applied batch.

**Implementation and acceptance — 2026-10-19.** Implemented as specified; no stop
condition was reached. Dart: `_captureLazyEntries` in `NativeControlRootElement`
admits the trailing entry run (rules 1–4) and keeps entries out of the held
projection and STAGE. `publicationEntryNodes` carries them into the scoped PUBLISH
and bootstrap's exact-PUBLISHED promotion. Hosts: both PUBLISH validators accept
unstaged entry records only for `candidateRootId=0` on a scroll boundary. On iOS,
the scroll insertion path now positions a child after its preceding logical
sibling's view. Before this, the publication hold shield (a host-owned overlay in
the content container) offset the raw subview index and placed entries below
retained siblings.

| Gate | Result |
| --- | --- |
| 1. Dart | `coupled_removal_lazy_entry_test.dart`, 4 cases: the reproduction publishes once with retained IDs/frames, held snapshots exclude the entry, exact PUBLISHED includes it; navigation-owner entry, retained exit, reorder, leading/interleaved entries and a non-lazy boundary fail explicitly. `natively_widgets` 793/793, `natively` 105/105, engine/ffi/native_model green. |
| 2. Hosts | iOS `RunnerTests` (iPhone 18 Pro Max / iOS 27.0) and Android `NativelyAndroidHostTest` (Robolectric): acceptance plus leading, beyond-slot, unattached, navigation-event, entry-before-removal, retained-exit and reorder cases each rejected before side effects; non-scroll boundary rejected. Deleted views may be recycled as entry views; assertions check published slots, not object non-reuse. |
| 3. Runtime | Unchanged `nativeTitleIconPublicDemo`: Pixel_10_Pro API 37, 1/0, 20.8 s; Pixel_9_Pro API 36, 1/0, 21.4 s; both `PUBLIC_COMPLETE` including removal, restore and final 5/2, no coupled-removal error in logcat. iOS paired flow (iPhone 18 Pro Max / iOS 27.0): driver 1/0, 57.1 s; observer 1/0, 69.3 s, 3,412 frames, 6 phases. API 37 screen recording of a manual removal: the removal, sibling shift and newly revealed lazy row appear in one frame; no blank or partially reflowed frame. |
| 4. Regression | Existing coupled-removal, Gate E staging/recovery and retirement publication tests pass on iOS 27. Unrelated failures found during the regression runs, all with identical baselines without this change, were resolved; see the [task record](../tasks/stage_2_text_button_implementation.md#lazy-entry-amendment-implemented-and-h4-accepted--2026-10-19). |

### Authority and invariant

An ordinary committed logical replacement must not publish a native projection where the old coherent child and its geometry have disappeared while the new child cannot draw. Hold the last coherent projection at the smallest safe publication boundary until a complete replacement can become visible in one handoff. This constrains **publication**, not Dart reconciliation.

Distinguish (1) the current Dart Element/widget tree as application truth, (2) a prepared candidate derived from that tree, and (3) the last successfully published native projection. The old child has no `BuildContext`, State mutation authority, Navigator lookup, route membership or application callbacks even if its native pixels are temporarily visible. The native host never chooses Dart logical state. Navigation results and route semantics remain with the existing Navigator driver and ADR-0023 transaction protocol.

| Concern | Owner |
| --- | --- |
| Current widget/application truth, Navigator membership and results | Dart framework/Navigator |
| Candidate readiness, correlation and publication selection | Natively framework |
| Last coherent projection hold/release scheduling | Natively materializer and commit path |
| Native object lifetime and actual visibility | Native host |
| Route presentation, gestures and transition animation | Existing UIKit, AndroidX or Material owner |
| Focus, IME and in-flight native interaction terminal state | UIKit/Android, correlated by Natively |

Ownership analysis:

- **Dart owns:** immediate logical replacement and the new subtree's application state; the removed subtree is no longer addressable through public APIs.
- **Natively owns:** mapping a logical generation to a candidate and coherent published projection, gating only affected publication dependencies and disabling stale actions.
- **Native platform owns:** attached objects, drawing, focus/IME and accepted gestures/transitions until their terminal boundaries.

Platform requirement being satisfied: a route cannot display first content before its real native owner, measured environment and materialized content exist; the host can draw a prior parent update before those later events. Existing native batch atomicity and first-route gating do not retain the prior parent child or its geometry.

This invariant does **not** require previous pixels in every case. Fresh startup and insertion have no previous child projection. Sensitive-content revocation may forbid retaining an old visual; that case needs an explicitly approved coherent neutral state or a revised ADR, not silent stale display. A platform-owned active presentation follows ADR-0025 release rules first. No hold may reference a released native object or lack a stable host ancestor.

### Publication unit, layout and dependency ordering

The default unit is the **replaced native child slot plus the smallest native ancestry needed to preserve its geometry, clipping, ordering and presentation attachment**. A virtual/layout-only ancestor may lift this to the nearest stable native ancestor. If the child's new size moves siblings, those geometry-dependent nodes join the handoff. A local A replacement never blocks unrelated B merely because they share the root.

Independent A and B replacements have independent readiness and may publish in either order. Nested replacements form a dependency tree: a parent candidate cannot publish until its visible child dependencies are ready; a child cannot publish under an unpublished native ancestor. Parent text/buttons and B may update while A is held if their geometry/order can remain coherent with A's retained slot. If layout couples them, widen only to the coupled ancestor and children. A global-root hold is justified only if the root itself is the smallest coupled visibility boundary.

Retain old **published geometry** as well as pixels while held. Layout for the new candidate is computed by the existing Dart layout owner with its real prospective constraints; there is no second layout algorithm or traversal. A staged, noninteractive new container may occupy future bounds behind the old visual to obtain real native metrics. If this cannot be done without changing the visible parent projection, widen the boundary or revise the design. Hiding the new view alone does not preserve old geometry.

### Deterministic readiness and atomic handoff

Readiness is correlated to the current logical generation and requires all of:

1. a valid candidate structure and completed existing Dart layout;
2. unique allocated native IDs, required presentation roots and an attachable/preparable native owner;
3. real route-local bounds/environment measured for the current generation and matching materialized content whose existing `contentReady` command succeeded in the native batch;
4. all nested visible dependencies in this publication unit ready; and
5. a supported native publication boundary proving the next eligible display traversal can render the replacement without an exposed blank container.

For this ADR, **drawable** means that the required native owner, presentation and content roots, geometry, attachment state and current-generation materialized content are established so the next eligible native display traversal can render the replacement without exposing an empty replacement container. This is a deterministic publication-readiness condition, not proof that pixels have already appeared. Successful current-generation `contentReady` consumption remains necessary but is insufficient without these native attachment and drawability preconditions.

Production readiness must not be determined from screenshots, pixel inspection, transform sampling, arbitrary frame counts, elapsed time, sleep, polling, animation-duration guesses or a post-frame callback alone. The native publication boundary must use supported public platform mechanisms. Runtime screenshots or video may establish acceptance evidence that the resulting publication is visually coherent; they are not production readiness signals.

When ready, the canonical differ should transform the last published projection into the candidate: remove the held old branch, reveal the complete new branch and update coupled geometry/order as one valid UI-thread handoff. Existing batch validation and application are synchronous, but a navigation `begin` or Fragment attachment may finish asynchronously. Consequently, batch atomicity alone does **not** prove visual atomicity; the first post-handoff traversal must be tested. Publication readiness is separate from the animation of later accepted pushes/pops, modals or sheets.

### Minimal visual hold and event authority

The internal **projection hold** starts when logical replacement would otherwise remove a previously published coherent branch before its candidate is ready. It retains immutable old native node descriptors, native IDs, published frames/order, a stable ancestor reference and generation correlation. The host retains actual views. It does **not** retain the old Element, State, live layout node, `BuildContext`, inherited lookup, result authority or a second logical tree by default. It ends on a successfully committed coherent handoff or coherent removal/recovery; transport failure leaves the previous published projection as the diff baseline.

All application actions from held old nodes are disabled at logical removal: tap/click, scroll, Back, selection/edit commands and accessibility actions must not dispatch to the removed subtree. The framework's event-generation gate must take effect with logical removal; native hit-testing/accessibility/focus disabling must be installed before the held visual can receive another native input traversal. Dropping Dart callbacks alone is insufficient if a native view can still consume touch, retain focus, expose an accessibility action or initiate Back. Make held visuals non-hit-testable and absent from accessibility traversal/focus without blocking live siblings. Only native lifecycle/terminal cleanup callbacks for an already accepted platform interaction remain valid; they cannot resurrect application actions. Validate event descriptors against current logical generation, not just a still-existing native ID. Old scroll position may remain visibly frozen but is not user-scrollable.

For an old focused editor, stop its application editing authority immediately; coordinate native first-responder/IME/selection release with the platform and retain only inert appearance. Do not replay stale Dart selection or steal an in-flight native interaction. A new editor is not user-actionable/focused before publication. If native focus cannot end safely yet, respect that platform terminal boundary; ADR-0025 release-before-disposal takes precedence wherever it applies.

When the held old projection and preparing replacement represent distinct logical or native lifetimes, their native node IDs, presentation IDs, Navigator-owner identities and event-registration identities must remain distinct for as long as both may coexist. Do not recycle an ID while its old native object exists. This requirement does not change ordinary reconciliation identity: a compatible retained node in the same logical lifetime preserves its existing stable identity, even if publication is delayed. A projection hold must never turn an otherwise retained compatible subtree into a new lifetime. The existing `(sessionEpoch, navigatorNodeId)` semantics are unchanged. Detached presentation roots retain their navigation-command parent ownership; the visual hold does not attach them through ordinary child mutations. The current materializer requires live `_controls` for ADR-0025 leased nodes; it does **not** already support a visual-only branch after Element unregistering. A future implementation may share immutable snapshot composition/release mechanics with retirement, but not its entry condition, Dart State retention or terminal proof. Reject sharing that blurs those boundaries.

### No previous projection, failure and session changes

**Fresh first publication:** no old child can be retained. Keep the smallest containing visibility boundary unexposed until its required first-route dependencies can draw; the launch/root surface follows the existing startup lifecycle. Ready independent siblings may publish only if the parent geometry is coherent without the pending child. Do not publish an allocated empty Navigator slot as a ready page.

**Insertion into an empty slot:** keep the prior parent geometry/order without that child during preparation. Publish the insertion and any coupled reflow together. An explicit application-authored loading/empty widget is ordinary logical content, not a framework-generated blank placeholder.

**Supersession:** if B prepares behind old A and logical state changes to C, B immediately loses publication authority. Cancel/retire B through its existing native protocol; release its resources after required native proof. A stays visually inert while C prepares, then C may publish directly. Late B metrics/events cannot publish over C.

**Preparation failure:** never roll Dart logical state back to A. Report the existing explicit preparation/commit fault, retain A only as an inert last coherent visual during defined recovery or teardown, and release staged resources safely. Never silently wait forever or reactivate A. If the current fault contract cannot provide a deterministic recovery or terminal removal, settle that design gap before implementing a hold; do not invent a timeout.

**Removal while pending:** invalidate the candidate, release its native resources under the owning protocol, then publish the coherent no-slot parent with correct coupled geometry. Remove the held visual through the canonical path. Do not leave it indefinitely or settle a result for an unpublished route. A platform-owned old presentation still requires ADR-0025 terminal release.

**Hot reload:** compatible reassembly preserves Elements/IDs and starts no hold. A true structural replacement caused by reload uses the same generation-scoped rule. **Hot restart:** reset the old host/session and invalidate its holds/transactions before new `main()`; old-epoch pixels are not a new session's first-frame placeholder. Shutdown uses existing whole-session teardown.

### ADR-0025 relationship and ABI

ADR-0025 retirement begins when a Navigator has left logical ancestry but UIKit/Android/Material still owns its presentations. It retains the native-owned route-content **Element branch** until `navigatorReleased` proves terminal release. The ADR-0026 hold begins when ordinary logical replacement is newer than a still-visible coherent projection. It retains old **visual native state** only until a ready replacement publishes. Entry, purpose, authority and terminal condition differ. Visual readiness cannot bypass or end active retirement.

This decision adds no public Dart API and authorizes no new ABI opcode, event, dependency or native ownership role. Reuse the existing registry, snapshots, canonical mutations and navigation commands if they can prove staged preparation and coherent handoff. If a new first-draw signal, event-disabling operation, staging capability or wire record is required, specify and approve its ABI/versioned contract in an ADR amendment **before** implementation. Do not infer readiness from pixels/transforms or use private platform APIs.

## Implementation gate

1. Prove in the current runtime that a newly allocated nested Navigator can attach at real prospective bounds, measure and prepare while the old visual stays visible and inert. Identify the supported native drawability and publication boundary without requiring already-displayed pixels. Stop for an ADR amendment if supported host/ABI facilities cannot express it.
2. Test logical removal versus visual retention, generation/supersession, inert event/focus/accessibility behavior, unique IDs, dependency ordering and coupled layout geometry.
3. Extend the existing root materializer/commit path minimally to choose a coherent published projection. Preserve `NativeTreeSnapshot` validation, `NativeDiffer` equivalence, one canonical batch and failure rollback.
4. Verify actual Android and iOS first visible frames and native attachment order, then rerun relevant Phase 14B/ADR-0025 negative controls. Keep `ANDROID-INITIAL-PRESENTATION` open until these checks pass.

Required acceptance cases: recreated A (`A retired` directly to ready A), fresh startup, conditional and nested insertion without a blank slot; B remains visible/interactive and can update while A prepares; safe unrelated parent updates; independent, simultaneous and nested replacements; coupled-geometry reflow; preparation failure, supersession and slot removal; old focused editor/IME and accessibility have no stale action; later ordinary `Navigator.push` remains unchanged; modal/sheet behavior and ADR-0025 release remain unchanged; compatible hot reload and full hot restart; no global stall, duplicate ID/event, blank frame or second renderer. Tests must examine intermediate published snapshots and real native frames, not only final state.

## Alternatives considered

- **Gate only the new container or attach its Fragment synchronously:** already failed because the parent published removal/layout first.
- **Delay every flush or pre-draw until A is ready:** stalls B and unrelated parent changes instead of the smallest coupled boundary.
- **Use ADR-0025's Element lease as a general replacement cache:** retains old Dart State for the wrong reason and conflates visual handoff with platform-owned retirement.
- **Replay old widgets or add another renderer/router:** creates two logical authorities or pipelines contrary to ADR-0003/0023.
- **Synthesize an empty/loading child or wait for a timer:** changes visible semantics and does not prove readiness.

## Consequences, stop and reversal conditions

Dart logical truth may briefly be newer than the published native projection. That interval must be explicit, locally bounded and diagnostic; old visuals have no application authority. The design adds internal publication correlation and temporary native resources, not a second layout/render/route model.

Do not implement this decision if integration requires two authoritative Dart trees, actionable stale controls, global stalls for local replacements, duplicate navigation ownership, arbitrary delays/polling, private APIs, weakening ADR-0025 release-before-disposal, or a broad layout/ABI rewrite. Also stop if a staged route cannot obtain authoritative metrics while the old projection remains, or if a coherent native publication handoff cannot be proved using public APIs. Report the exact conflict for project-owner review and amend/reject this ADR rather than silently widening ownership.
