# Acknowledged native focus effects — probe result and implementation decision

7 November 2026. **Historical probe and proposal; subsequently approved and implemented.**
Current implementation and fresh regressions: [ACKNOWLEDGED_FOCUS.md](ACKNOWLEDGED_FOCUS.md).
The microtask candidate below remains withdrawn; historical evidence is unchanged.
This completes the bounded investigation authorized in
[NON_IDLE_FOCUS_DECISION.md](NON_IDLE_FOCUS_DECISION.md). It does not complete
keyboard acceptance or the original Chat goal.

## What the actual application establishes

The same retained Chat editor requests its ordinary FocusNode.unfocus after a
real native key adds `q`. The disposable consumer applies configuration through
the original consumer, then applies the original focus mutation after configuration
acknowledgement while the engine is idle. It introduces no keyboard animator,
duration, geometry replay, polling, retry or synthetic application input.

Both actual iOS 27 application drivers pass their visible-keyboard, draft and
reopening assertions: newest 34.908 seconds; older-history 30.503 seconds. Read-only
presentation observations show an exact two-point keyboard-guide/editor gap across
the captured opening, commit-requested dismissal and reopening. The viewport moves
with the editor. Each run retains one editor identity and the complete multiline
draft. The native resign stack occurs through the original FFI consumer, from the
probe's idle microtask rather than an active engine commit. The older-position
recording and extracted motion frames were inspected. Native-only probes are not
being substituted for these actual Natively application checks.

The keyboard guide's **model** immediately becomes the endpoint; its presentation
layer and the editor's presentation layer move together. Comparing the editor
against model geometry would incorrectly report a lag. The read-only observer
records both separately.

The first attempts did not reach the native key: Device Hub's software keyboard
was disabled. The unchanged normal application also failed that prerequisite.
After enabling the native software-keyboard setting, the normal visible-keyboard
prerequisite passed, followed by the two probe runs. Earlier failed prerequisites
are excluded from motion acceptance and retained with their provenance.

## Why the disposable microtask is not the production correction

Eight focused ordering assertions pass: configuration first, idle effect, no
duplicate on an unrelated revision, superseded different value dropped, removed
node dropped, and configuration-failure barriers. Two additional adversarial
checks expose defects in that candidate:

- false → true → false before its microtasks run applies **two** false effects.
  Comparing only the latest value cannot distinguish the superseded request.
- Clearing the focus property applies **zero** effects, because absent snapshot
  property and NativeNullValue are compared incorrectly.

An effect failure also lies outside the configuration commit's acknowledgement.
The earlier log's printed limitation is not an executed effect-failure test.
No production consumer, engine, runtime or focus implementation was changed.
The candidate is withdrawn, not a proposed queue or retry mechanism.

## Exact smallest production correction proposed for approval

Reuse the existing materialization result and engine commit owner. Add one optional
internal callback, `NativeMaterializationResult.afterCommit`, default null. It runs
synchronously once after successful configuration acknowledgement, after the
transaction has ended and the engine is idle, and after already-deferred native
observations have been delivered. It also covers a successful empty configuration
batch. It is never scheduled as a microtask and is never retained for a later frame.
Configuration failure, failed publication or teardown must not invoke it.

The existing bootstrap/materialization composition separates only current ordinary
editor focus intents from the existing canonical batch. Its afterCommit closure
applies those original mutations through the **same** existing MutationConsumer.
It consumes the closure before invoking native code; no queue, timer, second
transport, new opcode or new native host function is added. Existing observation
and mounted/route eligibility owners must validate the current editor/request
before application, including removal and clearing. Native observations are
authoritative; a stale desired value must not be replayed over them. Publication
staging remains unchanged and must not apply an unpublished editor's focus.

The callback can synchronously enter the already-approved keyboard-guide layout
callback. That callback may use the idle-only existing frame handoff after its
environment callbacks return. The outer configuration commit has already ended;
there is no recursive unacknowledged commit or relaxation of the idle guard.

Acknowledgement/error contract: the configuration snapshot acknowledges desired
configuration, not a guarantee that UIKit granted first responder. Existing native
focus observations continue reporting the actual result. If the afterCommit
consumer throws, surface that error synchronously to the flush caller; do not undo
the acknowledged configuration, call its rollback hook, silently retry the effect,
or schedule a stale request again. A fresh explicit request is separate work. Tests
must establish this error path rather than claiming the current configuration-
failure barrier also covers post-acknowledgement effects.

This changes internal acknowledgement/effect timing. Before implementation, amend
ADR-0036's non-idle-focus stop condition and ADR-0022's focus observation/commit
ordering with the approved sequence and error semantics. Keep ordinary mutations,
navigation publication, reload/restart and native event ownership unchanged.
This document is a concrete proposal, **not** an accepted ADR amendment.

### Exact ownership and surface

- `packages/natively_engine/lib/src/materializer.dart`: optional internal result
  callback, no Flutter-facing API.
- `packages/natively_engine/lib/src/engine.dart`: one synchronous successful-commit
  callback point after idle/event acknowledgement, no scheduling mechanism.
- `packages/natively/lib/src/bootstrap.dart`: existing producer/consumer composition
  selects current focus effects and forwards them through the existing transport.
- Existing TextField/FocusNode observation and eligibility owners validate current
  intent; UIKit/Android retain first responder, editing, selection and keyboard motion.
- Dev and FFI use the same platform-neutral sequence; no alternate renderer.

Existing abstractions inspected: NativeMaterializationResult's buildCommitBatch,
onCommitSuccess/onCommitFailure; NativelyEngine acknowledgement/deferred events;
RuntimeSession.afterFlush and flushPendingNow; root pending mutations/observation
acknowledgement; TextField native focus observations; original MutationConsumer.

Reason an additional callback is necessary: onCommitSuccess runs while committing;
RuntimeSession.afterFlush is runtime-specific and does not cover every direct engine
commit. Neither is the synchronous engine-owned post-acknowledgement point required
here. A scheduled wrapper creates the demonstrated stale/duplicate window.

Ownership analysis:
- Dart owns current application focus intent.
- Natively owns configuration acknowledgement and applying a current native effect once.
- Native platform owns actual first responder, selection and keyboard interaction.

Platform requirement being satisfied: first-responder changes can synchronously
start UIKit layout; retained frames need an idle canonical engine when that happens.
The current owner applies the effect inside the unacknowledged configuration commit.

### Acceptance required if approved

Add focused engine/runtime/bootstrap tests first: configuration and effect order;
empty batch; deferred authoritative observations; false/true/false and clearing;
removal, inactive route, failed/staged publication, teardown; effect/configuration
failures; direct and scheduled flushes; Dev/FFI parity; no duplicate or implicit
retry. Preserve existing reload/restart and native-input conformance.

Then verify actual Android and iOS opening, commit-requested hide, interactive hide,
reopening, end/history reader positions, retained editor/draft/selection/composition,
and incoming/send behavior. The real held-gesture cancellation/reversal prerequisite
remains separately open. The probe's motion success does not waive that acceptance.

Flutter API verified: no new Flutter constructor/property proposed; reuse the
existing complete TextField/FocusNode audits and native-authoritative editing contract.
Flutter baseline: pinned 3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviation: proposed internal effect ordering; no claimed Flutter
implementation parity. TextField.tapTargetSize remains an explicitly documented
Natively extension from the separate approved sizing task.
