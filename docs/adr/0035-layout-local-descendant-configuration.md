# ADR-0035: Layout-local descendant configuration

- **Status:** Accepted — explicit project-owner approval, 2026-10-10
- **Date:** 2026-10-10
- **Scope:** Measured generic Scaffold app-bar height delivered to retained body
  media before body layout; bounded implementation authorised by the owner.
- **Clarifies:** [runtime ordering](../RUNTIME_LIFECYCLE.md)
  inside the existing layout step, not a new framework transaction phase.
- **Preserves:** [ADR-0001](0001-layout-in-dart-no-yoga.md),
  [ADR-0003](0003-single-mutation-pipeline.md),
  [ADR-0014](0014-stack-layout-and-parent-data.md),
  [ADR-0016](0016-environment-viewport-insets-and-directionality.md) and
  [ADR-0023](0023-native-navigation-and-routing.md).

## Context

[Phase 15D Sections 4–5](../tasks/phase_15d_body_extension_preimplementation.md)
propose `Scaffold.extendBodyBehindAppBar = false`. When true, the current measured
outer app-bar height T must become body `MediaQuery.padding.top` before body
layout. Body constraints can remain identical while T changes. An identical or
const body still needs its deep inherited dependents rebuilt with current data.
The public member and inset arithmetic were approved on 2026-10-10, but admission
still requires acceptance; this ADR does not admit
native chrome, bottom extension or a general-purpose LayoutBuilder.

Existing abstractions inspected:

| Existing source/owner | Actual extension point and current limitation |
|---|---|
| [MultiChildLayoutElement](../../packages/natively_widgets/lib/src/multi_child_layout_widget.dart) | `mount`, `update`, `_updateChildren`, `updateChild`, `_syncLayoutNodeChildren`, `attachLayoutChild`. Child reconciliation and node attachment already belong here; no fixed-slot configuration hook exists. |
| [LayoutElement](../../packages/natively_widgets/lib/src/layout_element.dart) | Layout attachment and `markNativeStructureChanged`/`markNativeGeometryChanged`; retain these invalidation paths. |
| [LayoutNode](../../packages/natively_layout/lib/src/layout_node.dart), [LayoutOwner](../../packages/natively_layout/lib/src/layout_owner.dart) | `layout`/`performLayout`, child layout, depth/FIFO boundary queue and failed-boundary restoration. A previously clean node failing under new constraints is not currently made dirty before retry. |
| [Element](../../packages/natively_framework/lib/src/element.dart), [ComponentElement](../../packages/natively_framework/lib/src/component_element.dart) | `updateChild` preserves compatible identity and skips identical widgets; `rebuild` restores dirty state on error but does not itself enqueue a directly updated failing descendant. Lifecycle state is private to Element; mounted includes inactive Elements. |
| [InheritedElement](../../packages/natively_framework/lib/src/inherited_element.dart), InheritedModel, [MediaQuery](../../packages/natively_widgets/lib/src/media_query.dart) | Compatible provider update and aspect notification already exist. Notifications queue dependents; a throwing immediate State dependency callback can interrupt fan-out after the provider configuration has advanced. |
| [ElementScheduler](../../packages/natively_framework/lib/src/scheduler.dart), [ProductionDirtyQueue](../../packages/natively_engine/lib/src/dirty_queue.dart) | Scheduler interface currently only schedules builds. Production queue owns depth/FIFO, deduplication, reentrancy rejection and rebuild-error restoration; its limit check currently occurs after removing a record, outside that restoration path. |
| [NativelyEngine](../../packages/natively_engine/lib/src/engine.dart) | `flush`: dirty queue → LayoutOwner → pending-layout check → materialisation/diff → commit. No pending-build check follows layout. Failed framework/layout work already bypasses native materialisation and commit. |
| [LazyScrollLayoutNode](../../packages/natively_layout/lib/src/lazy_scroll_layout_node.dart), [LazyScrollViewElement](../../packages/natively_widgets/lib/src/lazy_viewport.dart) | Layout callbacks already invoke widget-side child reconciliation before child layout, with bounded refinement. This proves the adapter boundary exists; it does not prove synchronous inherited-dependent completion. ADR-0018 remains Proposed. |

Reason a new abstraction is necessary: one private measured-slot composition
node/Element adapter is needed for sibling overlap and measurement ordering.
Dependency completion extends the existing scheduler and queue; it does not
create another scheduler, dependency graph or layout owner. Extracted composition
uses dedicated private widget classes under AGENTS; the existing body/action and
bar widgets retain their responsibilities.

Ownership analysis:

- **Dart owns:** structural slot constraints/positions, derived body media and
  compatible Element/State identity.
- **Natively owns:** scoped dependency completion, layout invalidation and one
  final native projection through the existing canonical transaction.
- **Native platforms own:** intrinsic leaf measurement, controls, focus, IME,
  scrolling, gestures, navigation, presentation and native animation.
- **Platform requirement being satisfied:** do not publish obsolete structural
  geometry or recreate compatible controls. UIKit/Android do not demand this
  Scaffold parameter; the measured-media requirement comes from its proposed
  Dart public contract.
- **Why existing ownership is insufficient:** the owners are appropriate, but
  layout-time inherited notifications currently outlive the initial build drain.

### Verified Flutter precedent

Pinned Flutter **3.47.2 / Dart 3.13.2**, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`:

- [`_BodyBoxConstraints` and `_BodyBuilder`](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/scaffold.dart)
  carry measured app-bar/bottom/banner heights independently of ordinary box
  dimensions; those additional values participate in equality. `_BodyBuilder`
  uses a layout builder and replaces padding with the maximum of measured
  occupied height and existing padding on the extended edge.
- [`_LayoutBuilderElement` and layout-time callback](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/widgets/layout_builder.dart)
  use a scoped build owner. `_rebuildWithConstraints` enters `owner.buildScope`
  even when its builder callback need not run, so pending dependent work can
  complete before child layout.

Precedent establishes the ordering question, not an implementation to copy.
Natively will not import Flutter RenderObject/BuildOwner machinery, Material
ownership, error-widget fallback or a public layout-builder contract. All pinned
Scaffold constructor/property classifications remain in the Phase 15D audit.

## Accepted decision

Use **private layout-local child configuration plus bounded descendant completion
in ProductionDirtyQueue**, during the existing LayoutOwner step. A private
callback without queue completion is insufficient. A global additional rebuild
phase is unnecessary because bar measurement does not depend on the body.

The following describes the approved internal extension points, **not new
application APIs**. Partial implementation and the runtime admission blocker are
recorded below; architectural approval does not establish runtime acceptance:

1. In `multi_child_layout_widget.dart`, factor the child configurations used by
   both `mount` and `update` behind an overridable adapter hook, defaulting to
   `widget.children`. Add a fixed-slot configuration operation that uses normal
   `updateChild`, publishes the resulting Element, synchronises layout children
   and uses existing structure/geometry invalidation. Do not mutate the exposed
   child list from Scaffold or create another reconciliation path.
2. In `scaffold.dart`, a private composition widget/Element owns stable body,
   appBar and bottomNavigationBar slots for both flag values. The body slot has
   a stable private widget boundary above the actual `MediaQuery` provider and
   existing `_ScaffoldBody` (including its floating action). Bars are outside that
   boundary. Initially its child is a non-native empty layout placeholder;
   mount the actual body after the first bar measurement, through the same slot
   operation. No first-build provisional height is exposed to body consumers.
   Subsequent ordinary updates reconcile against the retained body/provider,
   using the last measured configuration until layout supplies the current T;
   this is interim rebuild configuration, never authority for the next native
   output. The current measurement must resolve before that output.
   Keep the body/action child Widget configuration identical during a media-only
   layout update; only ordinary application widget updates replace that input.
3. Add a private slot-layout node in `natively_layout`, with a synchronous
   measured-values callback installed by the widgets Element. The callback takes
   plain layout values, not Widget/Element/MediaQuery types. Layout remains
   independent of framework, engine, FFI and platform packages. Measure bars
   first, invoke the callback, then fetch the current body layout child and lay
   it out. Never retain a stale child-node reference across reconciliation.
4. Extend `ElementScheduler` with an internal synchronous operation such as
   `runLayoutConfiguration(scopeRoot, configure)`. The scope is the retained
   private body boundary, including an initially inserted provider. Framework
   defines the contract; ProductionDirtyQueue implements it using its existing
   records. DeterministicScheduler implements the same contract for mounted
   tests. Neither widgets nor framework imports engine. No application export
   or general builder API is proposed.
5. `NativelyEngine.flush` opens one queue transaction budget, performs its normal
   initial drain, permits scoped configuration only around its existing
   `LayoutOwner.flushLayout`, then closes that permission. Add a live-pending-
   build check beside the pending-layout check before materialisation; fail on
   unresolved work rather than run another global build/layout phase. Close all
   permissions/budget state in `finally`; count scoped queued rebuilds in the
   existing engine metrics.

The new private node is a composition algorithm using existing layout primitives
and parent data. Child measurement order is independent of native child order:
body/action remain below appBar/bottomNavigationBar in the native projection.
Both boolean values retain the same slot topology. No ABI, host, runtime-adapter,
navigation owner or native animation change is required.

### One canonical transaction

1. The ordinary engine dirty drain processes changed application configuration.
   App-bar widgets receive current inputs before measurement.
2. LayoutOwner reaches the private composition node with full finite incoming
   local constraints. Owner-approved keyboard-policy revision (2026-10-11)
   supersedes the earlier whole-composition exclusion and above-keyboard bottom
   placement: numeric K is the effective local bottom viewInset when resizing,
   otherwise zero. Measure with full H, anchor fitting bottom bars at H-D and
   end body/action allocation at max(0,H-max(K,D)). It measures
   the top SafeArea-wrapped bar and the supplied generic bottom child, obtaining
   current T and D. Owner-approved spacing revision (2026-10-10): the bottom
   child has no implicit SafeArea; its media removes only top padding. Resize
   false with nonzero bottom viewInset preserves bottom viewPadding as that
   child's bottom padding. A caller's explicit SafeArea contributes measured
   height once. This semantic correction
   changes neither the measured callback ordering nor dependency ownership.
3. The widgets callback removes padding for present bars from full local media,
   then removes bottom viewInsets only when resizing, then applies the existing
   measured top synthesis. This approved revision supersedes Phase 15D Section
   5's earlier Q/R ordering; independent overrides and appearance provenance
   remain intact. See the [exact fields and arithmetic](../tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md#3-exact-proposed-geometry-media-and-public-defaults).
   It enters the
   body scheduler scope and updates that slot's ordinary immutable MediaQuery
   configuration. The provider must be actual `MediaQuery`, not a subclass:
   inherited lookup keys currently use widget runtime type.
   Skip an equal-data provider replacement using existing MediaQueryData equality
   (including appearance provenance), but still complete queued scoped work.
4. Existing InheritedModel aspect selection notifies only affected dependents.
   Const/identical ancestors need not rebuild: deep notified consumers are
   queued individually. The same queue drains scoped live dirty records in
   depth/FIFO order, including work they schedule within the body. Compatible
   `updateChild` retains Element/State and native logical identity.
5. Once the body scope has no live pending builds, exit it and lay out the
   current body node using the measured slot rectangles. No body-dependent
   height feedback into the bars is allowed. The callback must complete scoped
   pending work even if media values are unchanged; equal body box constraints
   alone cannot suppress a changed T.
6. LayoutOwner completes its existing boundary queue. Only after both layout and
   build work are resolved does the engine materialise/diff and commit once.
   There is no native mutation during configuration; existing intrinsic native
   measurement remains allowed by the measurement service contract.

No appBar, false/default and absent-media cases follow the existing Section 5
rules. Do not invent an environment snapshot when none exists. A body that
requires MediaQuery still fails according to its existing lookup contract.

### Dependency, lifecycle and queue rules

- Scope membership follows active Element parent ancestry under the stable body
  boundary; it does not create a dependency registry. Add the minimum
  framework-internal lifecycle query/helper in Element; `mounted` alone is not
  sufficient for inactive or native-leased branches.
- Use the current depth buckets, original FIFO sequence, deduplication and
  depth-change handling. Remove clean/inactive/unmounted records without
  rebuilding them. No full descendant rebuild walk on success.
- Entry requires no live pending work outside the body. Newly scheduled outside
  work retains its ordinary queue record and marks scope escape; let the current
  notification/build callback unwind, then reject before further draining. Do not
  rebuild a measuring ancestor, sibling bar or another route while its layout
  is active. Reattempt through the next ordinary initial dirty drain.
- Scoped configuration and draining hold the existing queue's flushing guard;
  recursive `flush` or scope entry fails. Engine's existing guard rejects
  recursive engine commits. LayoutOwner must also reject recursive
  `flushLayout` entry with a guard restored in `finally`; it currently lacks
  that guard. Normal direct child `layout` is permitted.
- An inner Scaffold is measured during body layout after the outer scoped drain
  exits, so its scope executes sequentially. A builder must not initiate nested
  layout or asynchronous configuration from the scoped callback.
- One `maxRebuilds` allowance counts initial and all scoped queued rebuild
  attempts in the canonical engine transaction; it never resets per scope.
  Check the allowance before removing the next live record. Direct compatible
  update/mount uses existing synchronous reconciliation, not another drain loop.
  LayoutOwner retains its existing finite iteration allowance. No alternating
  global build/layout fixed-point loop is admitted.
- Suppress redundant build wake-ups for work consumed by the active scope;
  preserve ordinary wake-up/retry signalling for outside or failed work.
  Existing layout wake-up coalescing remains. A leftover coalesced wake-up may
  produce a clean no-op flush, never an additional native geometry commit.
- Keys, State `didUpdateWidget`, dependency registration and native IDs retain
  existing reconciliation semantics. Arbitrary user State side effects are not
  rolled back. Reload preserves compatible identities once this composition is
  installed; migrating a running old Column tree across changed parents is not
  claimed to retain State. Restart keeps the established full reset.

### Failure boundary and retry

The following are necessary corrections in existing owners, not independent
services or permission to broaden the lifecycle:

1. `InheritedElement.notifyClients` must finish the snapshot's aspect-filtered
   notifications even if a dependency callback throws, then rethrow the first
   error with its stack. StatefulElement currently calls the State callback
   immediately after scheduling itself. Without completed fan-out, a retry with
   the already advanced equal provider data could leave later consumers stale.
   Successful callback ordering/semantics stay unchanged.
2. Restore failed queue records with their original sequence, including limit
   failure. For synchronous compatible child-update failures outside a queued
   `rebuild`, an Element-owned failure-only traversal of the body boundary must
   enqueue active dirty retained descendants, even if already dirty. Do not
   use `markNeedsBuild` alone: its already-dirty early return misses such work.
   Unpublished initial-mount failures retain existing `inflateWidget` cleanup.
3. `LayoutNode.layout` must leave a failed node dirty even when it entered clean
   with new constraints. Use its existing `markNeedsLayout`/boundary scheduling
   on failure before rethrowing; LayoutOwner restores the failed boundary. This
   applies to failed body leaves as well as the private composition node.
   Never cache a failed measurement/configuration as successfully completed.
4. Exceptions, exhausted budgets, escaped scope work or unresolved final work
   abort before materialisation/diff/native commit. Keep the last committed
   snapshot unchanged; no ErrorWidget, fallback size or stale geometry batch.
   Retry starts with the ordinary dirty drain and remeasures current inputs.
   Native transport/commit-failure policy remains the existing separate policy.

These rules do not promise rollback of all Dart objects or termination of user
code that itself never returns. They guarantee no partial native publication
and finite framework-controlled draining/refinement. If tests reveal that safe
retry needs a new rollback owner, general rebuild phase or wider reconciliation
architecture, stop and keep `extendBodyBehindAppBar` deferred.

## Finite deterministic evidence required before production admission

Tests must use independently reasoned media/rectangles and materialiser/commit
observers, not expected values computed by the proposed implementation.

| Case family | Existing test layer; required observation |
|---|---|
| Current measurement | Widgets `scaffold_test.dart` and engine `engine_flush_test.dart`: first body build sees measured T; deep const retained padding consumer sees T=80 then T=104 with unchanged extended body constraints, before materialisation. No previous-frame geometry. |
| Dependency isolation | Framework `inherited_test.dart`, widgets `media_query_test.dart`: padding and whole-media consumers rebuild; size/DPR/appearance-only consumers do not for a padding-only change. Equal data does not cause redundant notification; already pending scoped work still completes. |
| Existing reconciliation | Widgets `stack_lifecycle_test.dart`, Scaffold/floating tests: flag/bar-height updates retain compatible State, editor/scroll/bar/action IDs, keys and projection order. New/removed descendants use ordinary reconciliation. |
| Queue ordering | Engine `dirty_queue_test.dart`, framework `deterministic_scheduler_test.dart`: depth/FIFO, deduplication, deeper work scheduled during rebuild, clean record removal and sequential nested scopes; one shared allowance, no recursive queue/engine/layout flush. |
| Escaped work / termination | Engine dirty-queue/flush tests: ancestor/sibling scheduling fails without losing its record; repeated scoped work hits the shared bound before dequeuing unprocessed work. No materialiser or transport call. |
| Dependency / build failure | Framework inherited/stateful lifecycle and engine tests: first dependency callback throws yet later affected consumers remain pending; directly updated retained child throws and remains queued. Corrected retry sees current media and commits once. |
| Layout failure | Layout `layout_node_test.dart` and engine flush tests: previously clean leaf fails on changed constraints and remains dirty; same-constraint retry remeasures. Last committed snapshot stays unchanged on failure. |
| Final boundary | Engine flush tests: unresolved build/layout prevents materialisation; successful initial+scoped work yields one batch and truthful rebuild metrics; existing lazy layout-time child materialisation remains valid under the final check. Existing reload/restart layer verifies only changed lifecycle responsibilities. |

These eight families are the architecture admission gate, not a device matrix.
Production public admission additionally requires the unchanged finite oracle,
public Dart demo, genuine iOS/Android and smaller-presentation checks in Phase
15D Section 6. No completed Phase 15A–15C programme is rerun for this ADR.

## Alternatives considered

- **Private provider update alone:** leaves deep retained dependencies queued
  after body layout; insufficient.
- **Walk/rebuild the body directly without its scheduler:** duplicates ordering,
  coalescing, failure recovery and limits; leaves stale canonical records.
- **Global build/layout repetition:** permits unrelated ancestor work to change
  the measured bars and expands the lifecycle for one parameter; unnecessary.
- **Public LayoutBuilder with its own build scope:** broader API and ownership
  than this slice needs. Flutter precedent does not compel its admission.
- **Post-frame height cache / second commit:** publishes stale geometry and
  creates feedback; violates the proposed same-transaction result.
- **Body replacement, second queue/environment channel or native layout:**
  violates accepted identity/ownership contracts.
- **Keep the parameter deferred:** preferred fallback if the bounded existing-
  owner mapping cannot meet the deterministic failure and isolation gate.

## Consequences, reversal conditions and approval

Risk is **moderate**: the composition is small, but scheduler-interface,
notification-failure and layout-retry changes affect shared owners. Their exact
behaviour needs the deterministic gate before any production admission. No new
native platform investigation or ABI amendment is needed for this mechanism.
Root NATE v3 remains 192 bytes, route NATE v2 176 bytes, mutation ABI v5 unchanged.

Project-owner approval received **2026-10-10** for this exact architecture,
shared-owner failure corrections, Phase 15D boolean/default and arithmetic, and
bounded production implementation. Approval is not acceptance evidence. All eight
deterministic families must pass before public admission, followed by the finite
public-runtime iOS/Android gates. No wider lifecycle or API is authorised.

Reject/defer the public slice if it requires ancestor rebuilds during active
measurement, another transaction phase/owner, or rollback beyond the existing
failure boundary. Revisit this ADR only for a separately approved capability
that demonstrates those additional needs. Native chrome and Stage 3 remain
outside scope.

## Historical implementation finding — root layout entry mapping

The initial bounded checkpoint reached the internal deterministic layer on 2026-10-10.
The finding below is historical; the separately approved addendum resolves it.
The queue, inherited notification, layout retry and widgets adapter extensions
use the owners above. `Scaffold.extendBodyBehindAppBar` has **not** been added.
The eight-family admission gate is **blocked**, despite passing isolated adapter
cases. See the [implementation evidence](../tasks/phase_15d_evidence/README.md).

The original mapping omitted two actual application entry points in
[bootstrap.dart](../../packages/natively/lib/src/bootstrap.dart):

- `runApp` mounts/attaches the root and calls `root.layoutNode.layout` with the
  initial viewport **before** `engine.flush`. A measured callback therefore runs
  outside the permitted queue transaction.
- `NativelySession.updateEnvironment` directly lays out changed root constraints
  **before** updating the root's inherited media/widget configuration and before
  requesting the runtime flush. Permitting the callback here would also allow
  it to read previous environment data.

The real canonical [bootstrap test](../../packages/natively/test/bootstrap_test.dart)
installs the internal measured-slot fixture and calls `runApp`. It observes
`StateError: Layout configuration outside permitted layout or reentrantly.`,
zero native apply/mount calls and no surviving active session. This is passing
**blocker characterisation**, not successful first-body admission. Isolated
widgets tests explicitly open a fixture layout permission for initial layout;
they cannot establish that the real application entry points satisfy the gate.

### Narrow root-layout addendum — accepted 2026-10-10

Explicit project-owner approval received **2026-10-10** for correcting the
handoff through the existing `LayoutOwner` and `NativelySession`:

1. Add a root-constraint staging operation to the existing `LayoutOwner` that
   queues current finite root constraints without executing `LayoutNode.layout`.
   Its flush selects staged constraints for that root, including its first
   layout when `LayoutNode.constraints` is still null. Retain the staged request
   until successful layout; failure must not fall back to earlier constraints.
2. Initial bootstrap attaches the root, stages the viewport and establishes the
   existing materialiser before its single engine flush; it does not lay out
   independently. Preserve native mount/readiness ordering after commit.
3. Environment delivery updates the ordinary root/media configuration first,
   stages new constraints and requests the existing coalesced runtime flush.
   The engine's initial drain delivers current inherited inputs; its owned
   LayoutOwner step measures/configures/layouts the body under the same budget.
4. Retain Rebuild → Layout → Materialise → Commit, existing intrinsic
   measurement, runtime adapter, queue and native commit owner. No independent
   bootstrap transaction, unrestricted scope, second global phase or commit.

This approved mapping extends the implementation to the omitted bootstrap owner.
`LayoutOwner.stageRootConstraints` stores the latest finite constraints on its
attached root and schedules that root without executing layout. `_flushLayout`
selects that request before the previously applied constraints, acknowledges only
the successfully applied request, and retains it and the queued boundary on
failure. Root replacement clears the old request. Staging during an active layout
flush is rejected; environment ingress requests a later ordinary runtime turn.
Bootstrap assigns `layoutOwner.rootNode`, stages the viewport, installs the
materialiser, then calls the canonical engine flush before native mounting.
`updateEnvironment` updates root configuration first, stages constraints, and
requests the existing coalesced flush; its initial dirty drain delivers media
before measurement. The boolean/default and inset arithmetic remain approved;
ABI and native hosts remain unchanged.

Before resuming public admission, prove genuine `runApp` initial measured-body
delivery and changed-viewport/media ordering through the existing bootstrap test
layer, failed staged-root retry without publication, coalesced repeated viewport
delivery, and affected reload/restart ordering. Combine those observations with
the eight existing families; retain prior passing internal evidence. If that
handoff needs wider lifecycle/ownership or rollback, keep the parameter deferred.


### Root-handoff admission evidence — passed 2026-10-10

The affected real-bootstrap/layout/adapter run passed 102 checks. Real `runApp`
observes current measured media before first native apply/mount. Latest staged
viewport and inherited inputs coalesce; same-size media updates also measure
current values. Failed staged layout leaves apply count/snapshot unchanged and
retains the latest request; retry emits one current commit. Reassembly preserves
State/IDs and restart resets. A further public extended-Scaffold lifecycle check
passes through those same entry points. All eight deterministic families are
satisfied, combining this evidence with unchanged queue/engine/inherited checks;
see the [evidence index](../tasks/phase_15d_evidence/README.md). No broader rollback,
transaction phase, native owner or ABI amendment was needed.

## Accepted amendment — input-driven recovery after build errors (2026-10-23)

**Status: Accepted by owner, 2026-10-23, with the whole-app behavior and
verification condition below.** This amendment supersedes automatic failed-build
retry in the earlier sections.

### Defect and existing responsibility

A failed `Element.rebuild` remains dirty; ProductionDirtyQueue restores its
record. A failed layout configuration also traverses retained dirty descendants
and calls `onWorkScheduled`. This preserves work after a synchronous compatible
child update throws, but schedules the same invalid configuration indefinitely.
An unsupported AppBar action `ios: IOSIconButtonStyle(...)` demonstrates the problem.

Existing abstractions inspected: Element, ElementScheduler,
DeterministicScheduler, ProductionDirtyQueue, LayoutOwner, NativelyEngine and
RuntimeSession. Extend their existing invalidation and transaction boundaries;
no additional scheduler, timer, retry counter, backoff or exception-message
classification is introduced.

### Precedent and decision

Flutter's documented [ComponentElement.performRebuild implementation](https://api.flutter.dev/flutter/widgets/ComponentElement/performRebuild.html)
reports a build error, clears the dirty flag and installs error content.
[Element.markNeedsBuild](https://api.flutter.dev/flutter/widgets/Element/markNeedsBuild.html)
schedules a later rebuild upon fresh invalidation. This supports input-driven
recovery, but is not evidence that Natively can simply clear dirty flags: Flutter
has successfully reconciled replacement error content; Natively explicitly does
not admit that fallback here. This investigation uses the published API source,
not a new pinned-baseline conformance claim.

Accepted contract:

- Propagate the original error and stack once per failed attempt. An exception
  from application build/configuration is not itself a retry request, regardless
  of exception type. No general transient-build-error category is established.
- Retain unresolved work without automatic frame requests. Do not mark the
  failed projection successful or allow an unrelated flush to publish partially
  reconciled state. Already queued callbacks must neither repeat the error nor
  acknowledge an unsuccessful frame as successful.
- A widget update, subtree State invalidation, affected dependency notification,
  reassembly or new measurement context permits another attempt. An already-dirty
  failed element must not suppress that input through markNeedsBuild's current
  early return. Removal of the failed subtree also permits recovery.
- Retain descendant recovery after direct compatible updates; distinguish
  preserving unresolved descendants from scheduling another attempt. Inherited
  notification must still finish snapshot fan-out before rethrowing.
- Preserve ordinary depth/FIFO ordering, outside-scope work, transaction bounds,
  layout invalidation and staged constraints. A failure does not consume them as
  successful work. Budget exhaustion is not evidence for automatic endless retry.
- Native commit rejection and its staged-mutation acknowledgement policy remain
  separate and unchanged. Existing explicit commit-retry tests remain valid.

Ownership analysis:

- Dart owns application configuration, State and dependency invalidation.
- Natively owns build eligibility, unresolved-work accounting, deferred scheduling
  and the prohibition on publication before successful build/layout.
- Native platforms retain the last successfully committed projection and own
  native interaction; they do not request repeated invalid Dart builds.
- Platform requirement: none requires automatic build retries. This change serves
  Natively's error reporting and live-edit recovery contract.
- Existing ownership is appropriate; the defect conflates retained failed work
  with immediately runnable work. Resolve that distinction in existing owners.

### Existing tests and required verification

`dirty_queue_test.dart`'s “failed rebuild remains dirty and scheduled for retry”
and `measured_configuration_test.dart`'s “direct retained update failure is queued
for ordinary retry” explicitly encode the previous policy: a closure flag is
changed, then flush is called without a new invalidation. Revise those cases to
supply a real recovery input; their no-publication and retained-identity assertions
remain required. Dependency-failure fan-out, changed-constraint layout recovery,
scoped escape, rebuild allowance and native commit retry protect independent
requirements and must not be discarded merely to make the new tests pass.

Before admission, test ordinary and layout-scoped build failures, including a
directly updated retained child; one report with no recurring frame requests;
already queued callbacks and unrelated input causing no partial publication;
recovery through each listed input and subtree removal; and the actual AppBar
wrong-ios-case failure. Verify that corrected input commits current state
without restarting. Run engine, framework, widgets and natively suites plus
analysis, and reproduce error-once/reload-recovery in the counter example.

### Owner approval

Owner approved on 2026-10-23, conditional on explicitly documenting and testing
the whole-app behavior below before implementation. This replaces the accepted automatic failed-build retry rule with the above
input-driven recovery contract. Implementation must amend RUNTIME_LIFECYCLE.md's
“next ordinary drain” wording at the same time. The behavior below is the
explicit condition of that approval; verification is recorded separately.

### Behavior while a build failure remains unresolved (approved condition)

All new native commits for that engine are withheld until the failure is
corrected or removed. Unrelated input may update Dart State and rebuild healthy
branches, but its native update does not commit; it is included after recovery.
The last committed projection is retained, not reported as a successful new
frame. Already queued callbacks do not re-report the same failed attempt.

This intentionally differs from Flutter's ErrorWidget replacement, which lets
other subtrees commit. Natively has neither an approved error-content fallback
nor independent subtree commit snapshots. Publishing a partially reconciled
whole-tree snapshot could delete or mix native identities. Whole-engine commit
withholding is the minimum safe contract, not Flutter error-UI compatibility.

UIKit/Android continue interactions they own on existing views (scrolling,
editing, gestures). Natively does not disable controls or replay old state.
Operations requiring new Dart layout, lazy entries, or navigation publication
wait for recovery; this does not promise every interaction can finish while
commits are withheld. Native observations continue through existing event paths.
Debug and release use the same policy; it is not assertion-dependent.
Tests must verify unrelated State changes are withheld and then published on
recovery, with retained identity and no repeated error or success acknowledgement.

### Implementation and verification — 2026-10-23

The existing Element retains failed-build eligibility separately from dirtiness;
ProductionDirtyQueue retains unresolved work without requesting another frame.
Direct configuration-callback failures retain the scope as well as failures from
child rebuilds. Scope escapes and rebuild-budget exhaustion remain scheduler
violations with their existing retained-work behavior, not application build
failure classification. The recursive-configuration guard still throws, and its
configuration scope now needs fresh input after correction.

NativelyEngine withholds publication while any retained failure is unresolved.
RuntimeSession does not send a successful afterFlush acknowledgement for such a
flush. New affected input re-enables the existing retained subtree; no additional
scheduler, timer, retry budget or native ownership change was introduced.

The AppBar regression verifies a healthy counter's State advances while its
native update is withheld, then commits with retained identities after correction.
Additional cases cover direct callback failure, already-dirty descendant input,
widget update, measurement context, removal and runtime reassembly. Existing
layout recovery, dependency fan-out, scope, budget and native-commit retry tests
pass. The counter simulator probe reports the error once, withholds the independent
counter update, then displays it after correction; hot reload preserves State.

[Evidence and validation](../tasks/stage_3_appbar_evidence/build_recovery_2026-10-23/README.md).
Live evidence is iOS 27.0 only; no release executable was run. Debug/release policy
is identical and outside assertions. Phase 15 remains incomplete.

## Accepted amendment — acknowledgement of verified failed-destination restoration

Accepted on 2026-11-18 by the coordinating reviewer under the owner's delegated
approval. This is a narrow exception to withholding all native commits during
an unresolved build or layout failure.

ADR-0023 requires native release proof before Dart may dispose the destination
after a rollback. The acknowledgement of verified restoration is the existing
command that enables release. After Dart validates a correlated rollback for a
destination whose build or layout failed during preparation, it may send only
that settlement acknowledgement in a command-only commit against the last
acknowledged native snapshot. The commit does not perform reconciliation,
layout or materialisation, advance the projection, or acknowledge a successful
frame. Failed submission retains the command and the original resource lease.
Stale or unrelated settlements cannot qualify. Native release still precedes
Dart disposal. The ordinary commit barrier continues to apply to every other
command and all new projection work.

[Reviewed rationale](../tasks/framework_error_reporting_2026-11-18/ROLLBACK_ACKNOWLEDGEMENT.md)

## Accepted amendment — public box LayoutBuilder, 2026-11-27

The coordinating reviewer approved this public mapping under the owner's
delegated authority. `LayoutBuilder` supplies actual incoming box constraints
to its callback within the existing layout-local scope. It reconciles one
retained Element child before laying out that child. It shares the existing
queue, failure and publication rules. The scope releases before child layout
so a nested LayoutBuilder or measured Scaffold can use its own scope in turn.

The callback first runs at layout, and runs again for changed constraints,
subscribed dependency changes, reassembly or a configuration update accepted
by `updateShouldRebuild`. The ordinary upper-level build may invalidate the
callback before layout. It does not build application content with provisional
constraints. The box adopts its child's constrained size. The transparent
wrapper adds no native view or host interaction.

`ListenableBuilder` and `ValueListenableBuilder` are also admitted as Dart
composition over the existing State and Listenable contracts. They subscribe
through State lifecycle, reuse a caller-supplied child, and participate in the
ordinary build step. The [API audit and verification plan](../tasks/notez_builders_2026-11-27.md)
record the pinned scope, extension limits, and independent regression tests for
all three builders.

## Accepted amendment — content-only Android sheet

An outer Scaffold in an Android sheet with a single content position uses
the existing measured slots under the route's loose finite height offer.
The measured body can return less than its available height. The slots
fit the resulting body and chrome within their incoming constraints, with
the same reservation for insets and overlap and the same descendant media
transform. There is no additional intrinsic layout. A body that expands
under the offer still uses its full available height. This amendment is
scoped to the existing presentation choice in
[ADR-0023](0023-native-navigation-and-routing.md#content-only-android-scaffold-and-sheet-surface--approved-in-coordinating-review).

## Accepted amendment — ordinary iOS AppBar body placement

For the [ordinary iOS AppBar page contract](0023-native-navigation-and-routing.md#accepted-amendment-resting-body-below-an-ordinary-ios-appbar),
the widgets adapter supplies the residual top safe inset as a measured body
obstruction. It uses the existing route-local scroll designation and removes
the consumed top padding from body media. If first layout mounts the designated
scroll, the existing bounded body refinement resolves the updated top offer
before materialisation. Scroll-selection, geometry invalidation and canonical
commit remain with their existing owners.

The same measured-slot refinement applies to the outer Scaffold in an
[iOS content-only sheet](0023-native-navigation-and-routing.md#content-only-ios-scaffold--approved-in-coordinating-review).
The native controller's finite loose-height offer lets the body return a
shorter extent. The layout consumes UIKit's top obstruction once for a
fitted body without a designated automatic scroll, using the existing
residual media and bounded layout configuration.
