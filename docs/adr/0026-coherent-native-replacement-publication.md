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

### Accepted amendment — nested ordinary entries during coupled removal (2026-10-28)

**Status: Accepted — owner approval, 2026-10-28; implementation and acceptance in progress.** The owner approved this bounded extension, preserving every restriction below. Unchanged ABI 7 framing is conditional on demonstrating that incompatible older validators reject the new batches before effects. If that proof fails, implementation must stop for a protocol decision.

**Reproduction and scope.** The actual application bootstrap, runtime drain,
materializer and publication resolver reject a search-results update that removes
`Text('Searching documents…')` and populates an already-mounted `ListView` in the
same completed layout. In the recorded reproduction the physical boundary is
ordinary results root **4**, the removed loading root is **6**, and retained
`UIScrollView` **7** keeps parent **4** but changes children from `[]` to fresh
ordinary text roots **[8, 9]**. These are diagnostic IDs, not contract constants.
`_captureCoupledRemovalGeometry.visit` rejects node 7 before a native batch is
sent. The October 18 exception does not apply: the boundary is not itself a lazy
scroll host, and the entries are nested under a retained scroll descendant.

This is a restriction in the shared publication admission model, not a SearchView
or UISearchController rendering failure. Search merely exposes it through ordinary
application content. See the [application-equivalent regression and trace](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/android-theme-amendment.md#separate-application-results-integration-blocker).

**Approved extension.** In an existing no-slot removal
(`candidateRootId=0`), admit fresh ordinary entry subtrees under an existing,
retained scroll descendant of the already selected physical boundary. The loading
root's removal, retained reflow and those entries publish in the same canonical
handoff. This is not permission to widen the boundary, admit arbitrary changed
structure or reconstruct results. Every condition below is mandatory:

1. The existing boundary and every retained ancestor/scroll host retain ID, view
   type and physical parent. Removing the held old root and excluding admitted
   fresh entries must leave each retained child sequence unchanged. This amendment
   does **not** admit retained exits, reordering or reparenting; those need their
   existing separately admitted removal/replacement path.
2. Each entry root is absent from the published, held, staged, leased and retiring
   sets, belongs to the current materialized generation, and attaches directly to
   a retained scroll host's existing content container. Entries may be inserted
   before, between or after retained children without changing retained order.
   Nested *retained scroll owners* are permitted; an entry subtree cannot contain
   a navigation/presentation owner, publication boundary, lease or staged content.
3. Boundary, retained geometry/scroll extents, entry frames and final child order
   all come from the same completed Dart layout. The ordinary input/layout
   validation still applies. No estimates, placeholder frame, second layout,
   predicted offset or new readiness signal is admitted.
4. The entire affected projection fits the existing physical boundary. All
   outside ancestry and unrelated siblings remain unchanged. Coupled non-layout
   changes to the boundary itself remain forbidden. Native focus, scroll offsets
   and active interactions retain their accepted owners.

**Held and published projections.** Extend the existing scoped projection, not
Dart State lifetime: until PUBLISH retain the previous boundary's edges, geometry
and ordinary native pixels, omit new entries, and keep old logical callbacks
retired under the current protocol. STAGE remains candidate-only. The canonical
PUBLISH diff contains the old-root removal, entry CREATE/SET_FRAME/SET_PROPERTY/
REGISTER_EVENT/INSERT_CHILD and retained layout updates. Both native validators
must establish freshness, parent/index scope, retained order and absence of
presentation-owned nodes against the complete shadow registry **before effects**.
The existing synchronous main/UI-thread handoff exposes one complete projection.
Only exact PUBLISHED promotes the scoped baseline; failure/abort keeps the prior
published projection and does not orphan new nodes. Overlapping or nested pending
publications are not newly admitted by this amendment.

**Approved protocol treatment, conditional on rejection evidence.** No new opcode, field,
phase or binary framing is introduced. Reuse the current exact-version mutation
ABI **7** and matched-source deployment rule, following the October 18 precedent:
older implementations reject the newly admitted batch explicitly; they must not
partially apply it. This is nevertheless a **mutation-admission semantic change**,
not implied approval from search capability 1. The implementation must confirm
both hosts' before-effect rejection and complete validation. If that cannot be
shown, return for a protocol decision rather than weakening validation or adding
an implicit capability. No codec change is authorized by this amendment.

**Phase 14 audit (task-scoped).**

| Question | Answer |
| --- | --- |
| 1. Observable requirement | Loading removal and already-laid-out result entries become visible together, with retained results State and native identities. |
| 2. Platform requirement | Native display must not observe a half-applied hierarchy; neither platform requires fresh entries to be direct children of the outer publication boundary. |
| 3. Public semantics | Ordinary application content can replace loading with results. No Flutter equivalence claim or new search-results route follows. |
| 4. Natively-created restriction | The fixed retained-child comparison and direct-boundary lazy suffix exception exclude this otherwise ordinary diff. |
| 5. Native lifecycle | Existing synchronous native batch attachment; scrolling/editing/presentation remain native-owned. |
| 6. Material precedent | The render/commit/mount separation already cited above explains current logical state versus published projection; no further framework mechanism is needed. |
| 7. Owners | Dart: current content and layout. Natively: scoped proof/hold/publication. UIKit/Android: native attachment, interaction and display. |
| 8. Simplification | Extend the existing bounded admission and validators; do not add a results coordinator, route, queue, timer or replay. |
| 9. Remaining uncertainty | Prove nested parent/index validation and one atomic handoff on both hosts, including rejection before any side effect and failed-batch baseline retention. |
| 10. Test meaning | Keep existing out-of-scope structure rejection tests. Add this exact bootstrap path; native tests independently verify observable hierarchy/identity, not a copied admission algorithm. |

**Classification:** keep coherent-publication guard and exact-PUBLISHED baseline;
**simplify the overly narrow admission** only as specified. No additional lifecycle
mechanism is proposed.

Existing abstractions inspected: `NativeControlRootElement` admission/held
projection, bootstrap pending-PUBLISHED proof, `NativeDiffer`, both native PUBLISH
validators and existing scroll content containers. Reason a new abstraction is
necessary: none; these existing owners implement the approved extension.

**Required validation before acceptance:**

- Reproduce the real bootstrap failure with both Android and iOS contexts, and an
  ordinary non-search content owner, then demonstrate the approved coherent diff.
  Widget-only materialization is insufficient.
- Loading → populated/empty results; later result updates/removals through the
  existing removal protocol; rapid queries with application-rejected stale async
  completions; interactive results; close/reopen and teardown. Preserve retained
  State, registry/native IDs, callbacks and scroll view identity.
- Inspect the held projection, exact PUBLISH contents and exact-PUBLISHED baseline;
  reject stale entries, foreign parents, retained exits/reorders/reparenting,
  leased/staged/navigation content and boundary escape before host effects.
- Both host validators and mounted application flows must pass, including batch
  failure/abort without a partially changed old projection. Native visual evidence
  must cover the handoff; passing settled assertions alone are insufficient.

**Owner decision — 2026-10-28:** approved within these restrictions. Both native validators and the existing scoped projection must enforce the same boundary; exact PUBLISHED remains the only promotion proof. No broader navigation, identity, scheduling or interaction change is approved. Acceptance remains open pending the validation above.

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

**Implementation checkpoint — 2026-10-28.** The three full-bootstrap reproductions now pass through normal publication resolution. Both validators admit only fresh nested ordinary entries and reject foreign/stale structure, reorder/reparent, boundary escape, presentation owners and overlapping publications before effects. Failed/aborted handoffs retain the old native hierarchy without fresh-node orphans; only exact PUBLISHED promotes Dart's held baseline. The incompatible pre-extension validators were temporarily restored independently and rejected the same valid new batch before any effects (Android and iOS 27.0); the approved validators were then restored. ABI 7 framing is unchanged. This establishes the required bounded compatibility evidence, not universal acceptance of historical hosts.

Live initial loading → results, result activation and close/reopen work on API 37, iOS 26.4 and 27.0. A subsequent results update removes retained rows together with the loading label and remains rejected under restriction 1. Two full-bootstrap negative tests preserve that restriction and the prior published projection. Complete asynchronous-results acceptance is **not achieved**; retained exits require a separate decision. No guard has been weakened to make that flow pass. [Fresh results, excerpts, sources and limitations](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/nested-publication-followup.md).

### Approved amendment — ordinary retained exits under retained scroll descendants (2026-10-28)

**Status: scoped semantic amendment and narrow mutation ABI 8 OPEN manifest
approved by the owner, 2026-10-28; implementation and acceptance in progress.** This supersedes the earlier draft-only
authorization. The owner approved ordinary retained exits under the restrictions
below, required before-effect rejection by both immediately preceding validators
as a condition of unchanged ABI 7, and required removed logical controls to lose
native interaction and accessibility authority while their old pixels are held.
It does not approve a wider boundary, reordering, reparenting, overlapping
publications, bypassing active-interaction release, or an unreviewed wire change.

**Observed requirement.** The actual asynchronous-results fixture first publishes
six ordinary result roots under a retained scroll view. A later query removes five
of those published roots while removing an ordinary loading label outside that
scroll view, in the same completed layout. The existing no-slot publication is
for the loading root; the additional exits violate the accepted retained-child
comparison. Android API 37 and iOS 26.4/27.0 do not converge to the new results.
Two full-bootstrap negative regressions preserve this rejection before another
native batch is sent. [Fixture, traces and exact limits](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/nested-publication-followup.md).

Here **retained exit** means a node present in the prior published projection
that leaves the current logical subtree. It does not mean retaining that node's
Element or State after logical removal. Surviving keyed rows, their State and
native identity must remain unchanged.

**Approved bounded admission.** Extend only an already selected no-slot removal
(`candidateRootId=0`), using its existing physical boundary and canonical differ:

1. An additional exit root must be a previously published ordinary child of a
   retained scroll descendant inside that boundary. Its entire published subtree
   must be absent from the desired projection. A moved node is not an exit. No ID
   in the exiting subtree may reappear under another parent, including outside
   the boundary. Partial subtree removal is represented by an independently
   eligible ordinary exit root, not by absorbing a changed retained owner.
2. The existing boundary, its ancestry and every surviving scroll/content owner
   retain ID, type and parent. No exit may be the boundary, an ancestor of the
   held loading root or a surviving node, or a scroll/navigation/presentation
   owner. An exit subtree may contain ordinary controls, but no publication
   boundary, Navigator, route/sheet/search presentation owner, retirement lease,
   staged branch or content participating in another pending publication. Existing
   native-interaction release requirements still apply; this admission must not
   dispose an active presentation or bypass editor/IME release.
3. Exit roots are maximal, disjoint published subtrees. They are disjoint from
   the held original removal, fresh entries and surviving IDs. For every surviving
   parent, remove the original held root and eligible exit roots from its old
   child sequence, and remove eligible fresh entries from its desired sequence:
   the remaining sequences must be identical. Reordering, reparenting, foreign or
   stale IDs and unrelated structural changes still fail. Fresh entries retain
   every restriction in the accepted amendment; this proposal does not expand
   where they may attach.
4. All exit edges, surviving geometry/scroll extent, new entry frames and final
   child order derive from one completed existing Dart layout. No extra layout,
   predicted offset, widened boundary, readiness signal or native structural
   layout is introduced. Outside ancestry/siblings and non-layout boundary
   properties remain subject to the existing unchanged-scope checks. Ordinary
   retained updates continue through their existing path.

**Held projection and application authority.** Extend the existing immutable
scoped projection to hold the original removal and additional exit descriptors,
edges and published geometry together until PUBLISH. Do not resurrect disposed
Elements, State or callbacks. Removed logical controls lose application event
and accessibility authority under this ADR's existing inert-hold rules. Live
surviving results and their native scrolling/editing keep the existing owners;
this amendment supplies no interaction replay or scroll-position correction.
If those existing release/inertness rules cannot be satisfied for an exit,
reject it rather than adding a new coordination mechanism.

**Atomic handoff, failure and promotion.** One canonical PUBLISH removes the held
original root and eligible exit subtrees, inserts admitted fresh entries and
applies the completed coupled geometry/order. Both native validators must prove
the full shadow projection, exit ancestry/membership, disjointness, retained
identity/order and all existing restrictions **before effects**. STAGE remains
candidate-only and cannot remove exits or change the visible retained hierarchy.
Only matching exact PUBLISHED promotes the scoped baseline, including all exits;
a wrong revision or stale terminal cannot release it. Rejection, failure or abort
leaves the previous published native projection intact and creates no orphan fresh
nodes. It never rolls Dart application truth back or reactivates removed actions.
Existing failure reporting/recovery and teardown remain mandatory. Concurrent,
nested or overlapping publications are not newly admitted.

**Conditional ABI 7 treatment.** As with the fresh-entry amendment, using ABI 7 requires
a separate demonstration that the incompatible current validators reject a
newly valid retained-exit batch before any registry, hierarchy, frame, event or
publication effect. The fresh-entry rejection proof does not establish that
property for exits. Test both hosts with the prior validators temporarily restored
and the same independent before/after oracle, then restore them. If this cannot
be proved, return for an explicit capability/version decision before implementing
or admitting the extension. Do not infer permission from search capability 1 or
length/version heuristics.

**Implementation finding — OPEN cannot identify the additional held exits.**
ABI 7 OPEN carries one `oldRootId`. Both native owners make only that branch
inert at OPEN, before any later input/accessibility traversal. The other result
rows are deliberately still live siblings. Their later PUBLISH deletion commands
cannot inform the host that those rows already left logical truth during OPEN /
STAGE / DRAWABLE. Removing Dart callbacks does not disable native hit testing,
focus or accessibility; blocking the whole boundary would disable surviving live
results. Neither is admitted by this ADR. Existing ABORT keeps the protective
hold, so waiting for a successful PUBLISH is also insufficient on failure.

The owner subsequently approved the narrow ABI 8 OPEN manifest below to resolve
this conflict before widening native validation or Dart admission. Before-effect
rejection of an ABI 7 exit batch and pre-PUBLISH inertness are independent
requirements; a passing rejection proof cannot establish inertness.

**Approved minimal protocol decision — owner, 2026-10-28.** Extend the existing
publication OPEN model with an immutable manifest of additional exit-root IDs,
using mutation ABI **8** (approved for this scoped implementation). Do not add an
opcode, coordinator, event kind, queue, epoch or scheduling stage:

- Retain the existing OPEN body prefix: five `u64` identity fields (40 bytes),
  `oldRootId:u64`, `scopeKind:u8`. In ABI 8 append
  `additionalExitRootCount:u16` followed by that many `u64` root IDs. Body length
  is exactly `51 + 8 * count`; ABI 7 remains exactly 49 bytes and cannot express
  additional exits. Count zero is required for existing non-exit uses of ABI 8.
  Canonical encoding uses ascending unique nonzero IDs. Reject length/count
  mismatch, duplicate IDs and any root overlapping the original held removal or
  another declared root before effects. No length-based version inference.
- Reuse mutation-version negotiation. A producer requires exact matching advertised ABI 8
  for this extension; an older host receives no widened OPEN. Incompatible old
  decoders must reject an ABI 8 packet at the version boundary before effects.
  Measurement versions, search capability and editor operations do not upgrade.
  The same immutable manifest and validations apply in Dev and FFI.
- Validate the full manifest against the already published native hierarchy,
  approved ordinary nested-scroll ancestry, disjointness, ownership, overlap and
  existing active-interaction release rules before installing any hold. Extend
  the existing hold's per-root hit/accessibility/focus suppression to precisely
  these roots; leave surviving sibling controls and scroll owners live. Do not
  alter held frames, parent/child order or supported native interactions.
- Bind the manifest to the existing publication identity and idempotence proof.
  STAGE cannot alter it. PUBLISH must remove exactly the declared additional
  subtrees and satisfy the approved retained-order/parent proof before effects.
  Reject undeclared exits, missing declared exits and changing a manifest on an
  idempotent retry. An aborted/failed hold keeps its previously retired branches
  inert; a successor must validate and cover those same branches before any
  additional exit roots are admitted. Do not reactivate disposed logical controls.
- Existing exact-PUBLISHED promotion, terminal evidence, failure recovery,
  teardown and fresh-node cleanup remain. The only new data is the root set
  needed by the existing native hold owner before the handoff. Codec malformed
  tests, older-decoder rejection, native authority tests and the full-bootstrap
  sequences are prerequisites to admission, not implied by this proposal.

The owner explicitly approved this ABI-shape decision after the separate request
under AGENTS.md. No broader publication or search architecture is approved.

**Implementation/acceptance requirements recorded at approval** (executed checkpoint below distinguishes fresh passes from remaining coverage):

- Extend the actual full-bootstrap reproductions without bypassing publication
  resolution: loading → populated → fewer/changed rows → empty → restored results,
  with retained keyed State/native identity, subsequent removal, current callbacks,
  rapid queries with application-rejected stale completions, close/reopen and
  teardown. Run Android and iOS contexts plus ordinary non-search content.
- Inspect held snapshots, complete PUBLISH diffs, wrong-revision handling and exact
  PUBLISHED promotion. Verify that the last published projection survives failed
  and aborted handoffs without orphaned fresh IDs; a subsequent valid handoff must
  still succeed. No assertion may derive expected hierarchy from the admission
  implementation itself.
- Both native validators must reject stale/foreign exits, exits outside a retained
  scroll descendant, partial retained-owner changes, reparent/reorder, boundary
  escape, overlapping exits/publications, and leased/staged/presentation or active
  interaction content outside existing release rules, before effects. Keep all
  existing rejection tests except the precisely newly admitted cases.
- Repeat the unchanged real asynchronous fixture on Android and iOS 26.4/27.0;
  inspect the handoff as well as final state and actual result input. Preserve the
  actual results-root view and scroll ownership. Passing native-only or settled
  assertions cannot stand in for complete application acceptance.

**Phase 14 audit (scoped to this proposed extension).**

| Question | Answer |
| --- | --- |
| 1. Observable requirement | Remove obsolete ordinary results and loading content in the same coherent handoff while preserving surviving rows. |
| 2. Platform requirement | Native attachment/display must see a valid complete hierarchy; neither platform requires each ordinary exit to be a separate publication. |
| 3. Public semantics | Application asynchronous content may remove as well as add rows; no new Flutter API or results route follows. |
| 4. Natively-created restriction | The approved no-slot removal admits only one old root plus fresh nested entries; additional published exits fail its retained-child proof. |
| 5. Native lifecycle | Existing validated UI-thread batch and release/teardown paths; native scrolling, editing and search presentation remain authoritative. |
| 6. Material precedent | The render/commit/mount distinction already established in this ADR applies; it does not justify another coordinator or logical tree. |
| 7. Owners | Dart: application truth/layout. Natively: bounded projection proof and exact publication. UIKit/Android: attachment, interaction and display. |
| 8. Simplification | Extend the existing allowed diff subset only; retain the guard, terminal proof and all unrelated rejections. |
| 9. Remaining uncertainty | Demonstrate before-effect compatibility rejection, inert/release correctness and failure-safe complete handoff for additional ordinary exits. |
| 10. Test meaning | Current retained-exit negatives correctly enforce today's contract. Only approved in-scope cases would become positives; out-of-scope negatives remain. |

**Historical recommendation, superseded by owner approval and implementation below:** the OPEN manifest resolves pre-PUBLISH authority for the approved exits.
Classification: **keep** the coherent-publication guard and exact-PUBLISHED
baseline; **simplify** only its admitted ordinary diff subset. The scoped protocol decision is now approved; keep all unrelated admission guards and do not special-case search or suppress loading/removal to avoid them.

Existing abstractions inspected: `NativeControlRootElement` no-slot capture/held
projection, canonical `NativeDiffer`, bootstrap exact-PUBLISHED promotion, both
native shadow validators, and existing inert-hold/interaction release paths.
Reason a new abstraction is necessary: **none proposed**. An extra exit set is
bounded projection data under the existing publication owner, not a second
logical tree, queue, epoch or scheduling state machine.


### Executed checkpoint — ABI 8 ordinary-exit manifest, 2026-10-28

The owner's separate ABI 8 approval is implemented through the existing OPEN
model/codec, scoped projection/differ and both native hold/shadow validators.
The complete manifest validates before effects; removed logical controls become
native-inert at OPEN, surviving siblings remain live, and exact matching PUBLISHED
alone promotes the baseline. Failure/abort and valid successor tests preserve the
prior projection without leaked fresh registry nodes. Existing active-interaction
release checks apply to every additional root. No new coordinator or scheduling
stage is introduced.

Fresh: wire 15; selected actual bootstrap 6 (both search contexts, ordinary
non-search and exact publication); final Android manifest regression 1; nested
and exit iOS regressions 2 each on 26.4/27.0. The iOS highlighted-control negative
fails before the active-interaction check and passes afterward. Immediately
preceding Android/Swift ABI-7 decoders reject ABI-8 CREATE+OPEN at version decode
before application effects; this replaces the conditional unchanged-ABI-7 premise
for retained exits. The earlier fresh-entry ABI-7 compatibility proof remains
historical evidence for that narrower change only.

Actual asynchronous results/input acceptance passes on API37, 26.4 and 27.0,
including fewer/empty/restored, stale application completions and close/reopen.
Full suite and per-display-frame guarantees are not claimed. See
[exact checks, retained sources, authority/failure assertions and remaining search gaps](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/retained-exit-publication-followup.md).
Search/Phase 15 remains open. No navigation boundary expansion or broader
retained reorder/reparent/interaction exception is approved.


### Immutable OPEN value checkpoint — 2026-10-28

The existing ABI-8 additional-exit manifest is copied into an unmodifiable list
at mutation construction. A caller-owned list cannot subsequently alter value
equality, hashing or encoding. A failing-before/passing-after regression and 45
affected wire/engine checks establish that boundary. The constructor is no longer
const; this is an internal construction consequence, not an ABI/admission change.
No publication expansion or native-validator change is part of this follow-up.
See [acceptance and remaining limitations](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/remaining-acceptance-followup.md).


### Accepted amendment — unopened ordinary same-slot replacement (2026-10-29)

**Status: approved by the owner — 2026-10-29.** Approval is limited to normalizing
one eligible pending removal/refill of the original ordinary reconciliation slot
before OPEN, and using the existing transparent DecoratedBox as its per-results-
lifetime UIView envelope. ABI 8, native validators, publication guards, exact-
PUBLISHED promotion and navigation/release guarantees remain unchanged. Already-
open supersession, broader entry/exit admission and new scheduling are not admitted.
This is separate from the unresolved historical asynchronous-reload investigation.

#### Demonstrated requirement and exact boundary

ADR-0044 now requires disposal after completed native search dismissal and fresh
application results State on reopening. Its approved pending-release fact must
survive `searchResultsRequired=00,01` before one framework rebuild. Normal child
reconciliation therefore detaches the old branch, then mounts a fresh branch in
the **same retained presentation-root child slot**, even with unchanged keys and
bounds. The old State is not retained or revived.

The two actual-bootstrap regressions named `bootstrap results completed-close
boundary survives coalesced reopening on platform 1/2` reach normal materialization
and publication resolution. Before the approved correction, both failed at `_captureLazyEntries` with `Coupled
removal changed retained native structure.` The first removal recorded a pending
no-candidate admission. Ordinary insertion does not replace that admission; the
resolver consequently sees a new direct child outside the approved scroll-entry
subset. This is a deterministic scheduling requirement of the newly approved
lifetime contract, not evidence that the historical reload failure was diagnosed.
No native OPEN has been issued for the admission being normalized here.

Implementation checkpoint: the two regressions now pass, as do nine focused
ordinary-slot checks. This establishes Dart admission, not successful native
publication of detached search cleanup. The separate proposal below records the
newly demonstrated native boundary; existing validators remain unchanged.

#### Approved decision: normalize one unopened admission, not a live publication

Before constructing OPEN, the existing root publication owner may replace **one
pending no-slot admission** with an ordinary old-root/new-root replacement only
when all of these conditions are established:

1. The admission has never left the pending set: no OPEN identity or native hold,
   STAGE, drawable evidence, publishing revision, terminal acknowledgement,
   successor or supersession is associated with it. Already-open publications
   continue to follow their existing rules and cannot use this amendment.
2. The original reconciliation owner and single child slot are still live and
   identical. Removal and refill occurred through ordinary `updateChild`, not
   arbitrary selection of a new node whose rectangle happens to match. Capture
   that slot provenance in the existing pending admission while its original
   child is still attached. It is bounded admission metadata, not a new lifecycle
   queue, generation, global registry or publication owner.
3. The original old root is the sole previously published native child of that
   slot. The new branch supplies exactly one fresh ordinary `UIView` root in the
   same physical parent and index. The last exact-PUBLISHED baseline, retained
   boundary identity, properties and geometry are unchanged. The boundary is an
   existing admissible ordinary view boundary, not a scroll-content replacement
   boundary, native bar-item owner or navigation/presentation-owner replacement.
4. Every candidate ID is fresh and disjoint from the old projection and all
   other held/staged/leased content. No surviving State/native node is moved into
   the new lifetime. Candidate descendants stay inside the new root; no unrelated
   retained sibling, ancestor or boundary is changed.
5. There is no additional exit manifest, coupled retained reflow, retained
   reordering/reparenting, overlapping/nested publication, lease, or active
   interaction requiring a release outside the existing admission contract.
   Existing validation and release requirements apply without exception.

Normalize once in the existing admission/resolution path, before any native
publication command is produced. Preserve the old root and baseline, record the
fresh candidate branch, and construct one normal nonzero-candidate publication.
An ordinary removal that stays empty remains a no-slot removal when its
physical boundary is stable. Initial mounting without a published old branch
remains an ordinary insertion. An eligible refill
is not sent as a separate delete/insert batch and does not create a successor.
If any proof fails, preserve the current explicit rejection; do not fall back to
an unvalidated ordinary diff or widen the boundary.

#### Ordinary removal with retained ancestor reflow

A single ordinary child removal may change the sizes or layout properties of
retained ancestors above its direct native parent. A shrink-wrapped painted
panel within a lazy scroll view demonstrates this in both normal
reconciliation and hot reload. The direct native parent is still the ABI slot
for a hold. The completed Dart layout may cross that slot even though there is
no candidate awaiting readiness and the host has no state to release.

After resolving any same-slot refill, the existing publication owner may
discard a provisional no-slot admission when all of the following are true:

- The ordinary reconciliation owner is still active against the same committed
  baseline. The admission is the only pending admission. It has never
  constructed OPEN and has no abandoned route to release, open or successor
  publication, or native retirement lease.
- The current materialized tree removes exactly the old ordinary subtree.
  Retained nodes keep their native identity, type, parent and child order apart
  from the deletion. Lazy entry and exit manifests, fresh replacements and
  simultaneous structural edits are outside this path.
- Application and detached presentation roots remain the same. Neither the
  deletion nor its reflow changes a navigation owner, detached presentation
  root, native search owner or system-managed item.

The existing ordinary native commit publishes deletion, affected frames and
layout properties together and promotes the snapshot only after success. The
normal failed-commit retry still diffs from the last acknowledged snapshot.
A change that fails the proof retains the physical-boundary rejection.
Stable no-slot publications and publications that already issued OPEN keep
their exact native PUBLISHED requirements. The wire ABI and native
interaction owners are unchanged.

For a UIKit no-slot removal, the logical boundary is still the registered
native node. The host resolves its physical child owner through the same
container used for ordinary insertion. A Liquid Glass view hosts children
in its public `contentView`, and an older UIKit glass material hosts them in
its foreground view. OPEN, STAGE, drawable evidence and PUBLISH use that
owner consistently. The logical parent, index and identity checks continue
to apply. The rule does not admit new candidate replacements or change the
wire.

The same ordinary-removal proof applies when reassembly changes a property
or event registration on the surviving direct parent in the frame that deletes
its child. In that case a geometry-only hold cannot represent the completed
update, even when all ancestors retain their frames. Before OPEN, the ordinary
differ can deliver both changes atomically. Once OPEN exists, the native hold
and its existing validation remain authoritative.

#### Ordinary removal from a retained, non-presented subtree

Approved on 4 December 2026. Before OPEN, reuse the ordinary-removal
proof for a single ordinary subtree under an already covered retained
page. The operation applies the deletion and completed reflow together
against the acknowledged snapshot. It uses one optional synchronous
guarded commit with the ordinary mutation bytes and the old subtree root
ID. Hosts without the entry point retain existing admission behavior.

The native page owner validates that the exact page is still retained
below the committed top, physically detached, and outside a transition,
retirement or active native interaction. A detached window alone is
insufficient. The host checks the exact removed subtree and unchanged
retained hierarchy before effects. Existing focus, gesture and scope
restrictions apply. A rejected guard leaves the baseline and pending
admission intact. The initial implementation admits the verified UIKit
page path. Other platform and presentation owners keep existing behavior
until they can independently prove the same conditions.

#### Reuse the existing ordinary UIView candidate contract

Both current native STAGE validators require the initial candidate root to be a
new `UIView`. Arbitrary application results do not guarantee that: the bootstrap
probe's direct native root is a `TextButton`, and a composition may expose several
native roots. Merely changing `candidateRootId` would not be a complete solution.

Use one transparent **per-results-lifetime** envelope using the existing
`DecoratedBox(decoration: const BoxDecoration(), child: results)` owner. This
already projects an ordinary `UIView` with no decoration properties and uses the
existing proxy layout. No new widget class, native view type, size fallback,
clipping, padding, renderer or measurement path is proposed. The envelope adds
one ordinary native view for each mounted results lifetime; its child can still
be any admitted application composition. Validate that it adds no accessibility
or focus target and preserves layout, fitting and result hit testing.

The search control, results container and measured `NativePresentationRoot`
Element/native ID remain retained. Only this child envelope and its application
branch are fresh after completed close. The envelope is disposed with that branch
and cannot retain the old State. Reusing the retained presentation root itself as
the candidate would violate its identity contract. No envelope is created while
hidden, and geometry notifications cannot authorize one.

This envelope is part of the approved mapping.
It gives the ordinary publication owner a concrete old/candidate pair without
special-casing search in native validators. The pending-admission rule is expressed
in terms of an ordinary single child slot, rather than native search events.
Existing navigation presentations and their readiness/lease gates are unchanged.

#### Wire, authority and failure semantics

Reuse existing ABI 8 OPEN/STAGE/PUBLISH/ABORT framing and native admission exactly:
`candidateRootId` names the fresh UIView, `oldRootId` names the published lifetime
envelope, `scopeKind=0`, and `additionalExitRootIds=[]`. Existing STAGE contains
only the candidate and descendants, obtains normal drawable evidence, and keeps
them inert until the validated handoff. Existing OPEN makes the retired old
branch inert; its retained pixels cannot regain callbacks or accessibility.
PUBLISH exchanges the roots in the same slot. **Only exact matching PUBLISHED**
promotes the baseline. There is no new results-ready acknowledgement.

No mutation opcode, capability, native-validator relaxation or wire-version
change is proposed. Prove the generated batch satisfies the current contract on
both platforms, including the immediately preceding validators, and that all
out-of-scope batches still reject before effects. If that cannot be established,
stop and present the specific protocol decision; do not silently expand ABI 8.

Failure or abort retains the prior published projection under existing inertness
and recovery rules; it never resurrects disposed Dart State. Fresh staged IDs
must be cleaned up without orphans, and a subsequent valid update must succeed.
No fake PUBLISHED, ignored failure, timer retry or delayed replay is admitted.
Native availability/drawability, owner teardown and cancellation remain governed
by existing publication/navigation owners, not inferred from search activity.

#### Implementation inventory and acceptance gate

- `packages/natively_widgets/lib/src/native_control.dart`: retain bounded slot
  provenance with the pending admission; normalize only the eligible unopened
  removal/refill; reuse existing candidate staging, differ and terminal handling.
- `packages/natively_widgets/lib/src/app_bar_search.dart`: reuse existing
  `DecoratedBox` for the per-lifetime ordinary root; preserve the approved empty
  retained root, pending release, current controller and native lifecycle signal.
- `packages/natively/test/bootstrap_test.dart`: make the two retained positive
  regressions pass through the actual resolver, not a widget-only harness. Add an
  ordinary non-search single-slot case, both close-only and coalesced reopen,
  unchanged keys/bounds, exactly-once disposal/listener removal, fresh descendants
  and retained root identity. Observe complete OPEN/STAGE/PUBLISH and exact proof.
- Existing widget/engine tests: reject wrong slot, foreign/stale candidate,
  changed boundary geometry/properties, multiple roots, reorder/reparent,
  overlapping or already-open admissions, additional exits and interaction/lease
  escape. Failure/abort, wrong/stale PUBLISHED and valid recovery must preserve
  the prior projection with no orphaned fresh IDs. No existing negative becomes
  positive except the precisely described unopened same-slot case.
- Both native suites: independently validate the generated existing-protocol
  batch and held/new hierarchy, current callbacks, inert old content, drawable
  scope, failure cleanup and preceding-validator behavior. Do not implement a
  new native rule simply to make these pass.
- Actual Dart application on Android and iOS 26.4/27.0: completed close/reopen
  before a rebuild, native-field and controller activation, unchanged bounds,
  async loading/populated/empty results, cancellation, owner teardown and theme
  reconstruction. Inspect transition output, native root/descendant identity and
  counts; settled assertions alone do not establish usable reopening.

The direct-Column loading/removal rejection retained in the lifecycle evidence is
also not declared fixed. This proposal must not grow into arbitrary ordinary
entry admission or an already-open supersession policy to make that flow pass.
Any remaining concrete restriction is reported separately.

#### Ownership and architecture assessment

Existing abstractions inspected:
- `Element.updateChild`, `NativeControlRootElement` pending admission/resolver,
  `_PublicationAdmission`, `NativeTreeSnapshot`, `NativeDiffer`, exact-PUBLISHED
  promotion and existing native hold/staging validators.
- `NativePresentationRoot`, `DecoratedBox`/proxy layout, search results-lifecycle
  ingress and the approved pending-release reconciliation.
Reason a new abstraction is necessary:
- No new class, coordinator, native type or transport is needed. Bounded metadata
  and normalization in the existing pending admission are necessary because it
  currently represents a removal even when that same slot has been refilled
  before publication. The existing UIView envelope supplies its candidate form.

Ownership analysis:
- Dart owns: application results State, configuration/controllers and structural
  constraints; ordinary reconciliation disposes the old lifetime before fresh State.
- Natively owns: scoped projection proof, pending-admission normalization,
  candidate publication, retained identity and exact terminal-baseline promotion.
- Native platform owns: search dismissal, editing, accessibility, input and
  native presentation/drawability; this proposal does not alter those lifecycles.
Platform requirement being satisfied: content stays coherent and removed logical
controls stay inert during the existing native handoff. The fresh-State/coalescing
requirement is the owner's public lifecycle contract, not a new UIKit/MDC rule.
Why existing ownership is insufficient: it records the first ordinary removal
but cannot represent the same unopened slot's refill. Correct that representation
rather than add a scheduler or claim general supersession is necessary.

Classification: **keep** the publication guard, native UIView staging contract,
release rules and exact-PUBLISHED baseline; **simplify** only this unopened pending
representation. Owner approval is limited to that normalization and the
per-lifetime envelope. Historical supersession, ABI expansion and broader entry,
exit or navigation admission remain unapproved. Phase 15 remains open.


### Accepted amendment — completed hidden search-results cleanup (2026-10-29)

**Status: owner approved (2026-10-29), limited to the release-only admission and
independently negotiated capability specified below.** This is separate from the
accepted unopened same-slot replacement. ABI 8 bytes and ordinary publication
restrictions remain unchanged; this does not approve general detached publication
or already-open replacement/supersession.

#### Demonstrated failure and requirement

In the full Dart application on iOS 26.4, completed dismissal delivered release,
normal reconciliation invoked results `dispose` once and removed its listener.
The subsequent native cleanup OPEN failed with `publicationPlatformUnavailable`
(-28). Both iOS 26.4 and 27.0 opening-reversal application runs also disposed once,
then failed cleanup with the same error. The earlier missing displayed disposal
counter was therefore not evidence of missing Dart disposal: the following batch
could not update the native UI after the cleanup rejection.

UIKit detaches the retained results controller/root after dismissal. Current
`NativelyIosHost.openPublication` requires a foreground window on the boundary;
`stagePublication` and `currentPublicationDrawableEvidence` additionally require
its attachment beneath the presentation controller. Those checks precede the
no-candidate special case. Positive cached measured bounds do not establish
attachment or drawability. The approved empty retained root and ordinary lifetime
envelope do not change that fact.

The requirement is to remove the already-disposed lifetime's native descendants
while retaining the measured search results root and native search component.
It is not to publish a visible candidate without drawability, or to claim that a
hidden root is drawable. See the [application traces and limitations](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle-implementation.md).

#### Approved bounded admission

Extend the existing native publication hold owner with a **release-only proof**
for a no-candidate cleanup. Keep normal attachment/drawability admission for all
other publications. Admit this proof only when all of the following hold:

1. The boundary is the exact retained results-root view currently registered by
   the live search owner, with its existing node ID, parent associations and
   measured geometry. An arbitrary detached view, a route root, a replacement
   search owner or a merely hidden ancestor is insufficient.
2. The current native search owner has actually completed dismissal and reported
   the existing internal results-release outcome. A default `false` value before
   any presentation, a close request, keyboard disappearance, public activity,
   bounds notification or elapsed time is not release authority. Establish this
   fact in the existing search completion owner; do not add another observer or
   lifecycle coordinator. Cancelled dismissal that remains presented supplies no
   such authority. Android construction-theme replacement is not a dismissal.
3. OPEN names the exact last-published ordinary lifetime envelope directly under
   that root, `candidateRootId=0`, `scopeKind=0`, and an empty additional-exit
   manifest. Its subtree is exclusively owned there, with unchanged retained
   parent/order/baseline. Existing lease, interaction, overlap and authority
   restrictions still apply. No stale or foreign old root can qualify.
4. STAGE has no candidate, mutations or route requirements. PUBLISH may only
   unregister, detach and delete that old lifetime subtree through the existing
   removal/differ path. It cannot create content, change retained geometry,
   reorder/reparent survivors, remove the results root or alter navigation.
5. Existing OPEN inertness applies to the old logical controls even when no
   pixels are visible. The hold records exact owner/root/old-subtree identities
   and baseline. All phases revalidate those identities, release authority and
   existing phase/revision rules before effects. A release-only proof must never
   be usable as drawable evidence for a later candidate revision.

The existing phases and acknowledgements remain. The native proof distinguishes
non-presented removal from drawable replacement; do not fabricate window IDs or
reuse stale drawable evidence. Exact matching PUBLISHED alone promotes the empty
baseline. Abort/failure retains the prior native projection under existing
inertness/recovery rules, never reviving disposed Dart State or callbacks.
Teardown/association loss terminates through existing failure/cleanup owners.
No timer, retry, results-ready event, queue or new scheduling stage is proposed.

#### Reopening and overlap: explicit limits of this proposal

A refill **before OPEN** uses the separately approved same-slot normalization;
it must still satisfy the unchanged nonzero-candidate drawability contract.
This proposal does not permit a replacement candidate under a detached root.

For a release-only hold already opened, a later reopen cannot redirect its old
root or change it into a replacement. Reattachment alone need not invalidate
cleanup of that exact retired old subtree, but an implementation must prove that
all effects remain confined to it and that it cannot delete fresh descendants or
consume a later lifetime's dismissal. Owner/root association changes do invalidate
it. The existing native search owner and publication hold must supply that proof;
no public activity epoch or general supersession is authorized.

**Required proof before calling this a complete implementation design:** exercise
reopen between OPEN, STAGE and PUBLISH through ordinary framework scheduling.
If the existing resolver cannot compose that case with its current successor and
failure rules, retain the rejection and return the exact additional decision.
Do not introduce waiting for results readiness, defer activation, revive State,
or silently widen already-open replacement semantics. This hidden-cleanup
proposal does not claim to solve that separate possible race by itself.

#### Approved protocol compatibility decision

Use an independently advertised `searchResultsReleasePublication` capability
1, exported through the existing native capability service and Dev metadata;
the FFI symbol is
`natively_search_results_release_publication_capability`. Missing means 0.
This is distinct from search availability and the results-lifecycle event
capability. Hosts must not infer it from OS version, search support or ABI 8.

Under this amendment, ABI 8 mutation bytes, framing and events remain unchanged;
only admission semantics and the capability metadata change. A disposal-enabled
search projection must require both its existing lifecycle capability and this
release-publication capability before mounting/registering the feature. Dev and
FFI must enforce the same condition. Capability absence is an incompatible host
protocol for this lifecycle, not a reason to reject an older OS whose host
implements the approved native mapping.

The owner approved this capability and native semantic extension on 2026-10-29.
Do not claim unchanged
bytes alone establish safe compatibility: test missing/zero/unsupported values,
old host combinations and rejection before feature effects. If the existing
capability mechanism cannot prevent an incompatible pairing, propose the precise
version change instead. This is not the earlier ABI-7 exit-manifest proof.

#### Implementation and acceptance inventory

- Existing native search owners: expose the exact current results-root association
  and completed-release fact; preserve activity deduplication, native transitions,
  theme reconstruction, callback retirement and removal handoff.
- Existing native publication validators/holds on both platforms: bounded
  release-only proof at OPEN/STAGE/PUBLISH, exact identity/revision checks,
  abort/teardown cleanup; ordinary detached-boundary negatives remain negative.
- Existing capability bindings, metadata/service and search admission: independent
  negotiation, Dev/FFI parity, no measurement record or mutation framing change.
- Actual bootstrap/native tests: normal hidden close; wrong/foreign/stale root;
  no completed dismissal; cancelled presentation; nonempty candidate/STAGE or
  extra exits; changed boundary; overlap/lease; duplicate/stale acknowledgements;
  abort/failure preserving the prior baseline; valid retry without orphaned IDs.
- Full Dart applications on Android and iOS 26.4/27.0: native-field and controller
  opening, normal close and opening reversal, identical bounds reopen, per-phase
  rapid reopen, async results, controller/theme changes and owner teardown.
  Observe one dispose/listener cleanup, retained root/fresh descendants, actual
  native descendant deletion and usable transition output. Unit disposal counts
  and settled screenshots alone are insufficient.

The original ordinary-Column loading/removal restriction and historical automated
publication failure are separate. No broader entry/exit admission or supersession
is proposed here. Complete adaptive search and Phase 15 remain open.

Existing abstractions inspected:
- Native search completion/results-root association, publication holds and phase
  validators, ordinary differ/removal, capability service and exact-PUBLISHED owner.
Reason a new abstraction is necessary:
- No new coordinator or lifecycle service is justified. A bounded proof inside
  the existing hold is proposed because its drawable-only evidence cannot
  represent removal after UIKit has legitimately detached the presentation.
Ownership analysis:
- Dart owns: results State, normal disposal, application data/controllers and layout.
- Natively owns: coherent removal, capability admission, identity/authority proofs
  and exact publication settlement.
- Native platform owns: presentation completion, detachment, editing/accessibility.
Platform requirement being satisfied: allow resource cleanup after legitimate
native detachment without attempting to keep UIKit's dismissed view attached.
Why existing ownership is insufficient: native publication currently requires a
visible/drawable boundary even for an empty cleanup after completed dismissal.
Correct that precise proof boundary rather than fight native presentation.


Implementation checkpoint — 2026-10-29: the approved hidden release proof and
independent capability 1 are implemented in both hosts. ABI 8 bytes are unchanged.
Reopening after OPEN does not supersede that publication or stage fresh content:
the existing admission owner keeps fresh projection outside the old release until
exact PUBLISHED, then ordinary reconciliation publishes it. Full-bootstrap phase
regressions and native release tests cover both reopening intervals, repeated
cycles, later dismissal authority, active-control rejection, abort/recovery,
association loss, teardown, stale revisions and invalid extra effects. Full Dart
Android/iOS 26.4/27.0 applications pass disposal/listener cleanup and usable reopen.
The [implementation report](../tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle-implementation.md)
separates application coverage from deterministic phase checks and remaining gaps.
Release tokens weakly capture descendants; the registry/hold remain their lifetime
owners until removal, and consuming a token clears its capture. A later unconsumed
proof cannot retain descendants already deleted by an earlier exact cleanup.
No historical publication or ordinary-Column restriction is declared resolved.
