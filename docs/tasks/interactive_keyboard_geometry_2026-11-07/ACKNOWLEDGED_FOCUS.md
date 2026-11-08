# Synchronous acknowledged native focus

7 November 2026. Owner-approved bounded implementation is applied. The failed
microtask candidate remains withdrawn. Actual Chat acceptance and recordings are
[kept with the application](../chat_example_2026-11-07/ACKNOWLEDGED_FOCUS_VALIDATION.md).
Opening, commit-initiated dismissal, full interactive dismissal and reopening pass
fresh application checks. Owner-performed held reversal/cancellation at newest
and older-history positions now passes inspected actual-application recordings
and traces. User scrolling during reversal is distinct from incoming/prepend
reader-anchor retention; both evidence categories are linked from application acceptance.

## Root cause and existing owners

First-responder changes were consumed inside the configuration commit. UIKit could
synchronously deliver keyboard layout while the engine was committing; the idle
frame handoff correctly refused that reentry. Deferred layout then lost UIKit's
animation transaction. The guide model is the endpoint, not the visible keyboard.
Comparing presentation layers independently established the visible jump.

ADR-0022 and ADR-0036 were amended before implementation. The existing
NativeMaterializationResult has an optional afterCommit callback. Successful
configuration acknowledgement ends the transaction, returns the engine to idle,
delivers deferred observations, then invokes the callback synchronously. Empty
configuration follows the same ordering. Failed/unpublished commits and teardown
never apply the effect. Effect errors propagate without configuration rollback or
implicit retry. There is no microtask, timer, retry, second queue or transport.

Bootstrap's existing canonical batch builder separates ordinary editor focus from
configuration and forwards each current effect once through the original consumer.
Explicit requests reuse root.queueMutation, the existing command owner. Their
request identity prevents false→true→false from reviving an older equal value.
Queued action-key selection restoration follows its focus effect; ordinary editing
configuration is unchanged. Native focus observations invalidate old intent and
are adopted rather than replayed. Mounted state, active route, current FocusNode,
disposal, request identity and committed node are checked immediately before use.
The callback is consumed before entering native code. Navigation publication and
unpublished candidate focus remain unchanged.

Existing abstractions inspected:
- NativeMaterializationResult, canonical batch composition and success/failure hooks.
- Engine transaction state, deferred native events and RuntimeSession flushing.
- Existing root pending mutations, observations and native control lookup.
- TextField/FocusNode eligibility, traversal and original MutationConsumer.

Reason a new abstraction is necessary:
- One optional internal result callback supplies the synchronous engine-owned idle
  point. Existing onCommitSuccess is still inside the transaction; runtime-specific
  afterFlush does not cover direct engine commits. No new class/service is added.

Ownership analysis:
- Dart owns current explicit focus intent and controller references.
- Natively owns configuration acknowledgement and one current native effect.
- Native platform owns responder state, selection, composition and keyboard motion.

Platform requirement being satisfied: native responder changes can synchronously
start UIKit layout; retained frames must enter the existing idle native transaction.
Why existing ownership is insufficient: focus was applied before acknowledgement;
the correction moves that effect, without relaxing the idle guard or adding replay.

## Fresh regressions

[Logs and hashes](evidence/acknowledged-focus/PROVENANCE.json): six engine tests;
ten focused bootstrap cases; three additional editor lifecycle cases. The final
combined TextField/bootstrap/engine invocation passes 181 tests. An earlier broader
engine/runtime/TextField/Chat invocation passes 206; counts overlap and are not added.
Focused analysis reports no issues. Dart formatting was followed by visual review.
The initial RED log includes an API absence and a fixture compile error, and is not
represented as a clean failing behavioral regression.

Checks establish current-once ordering, successful empty configuration, deferred
authoritative observations, supersession/ABA/clearing, removed editor, replaced or
disposed FocusNode, covered/inactive route, root replacement, failure, no duplicate
or implicit retry, staged-publication isolation and existing editing/traversal.

Reproduce from repository root:

~~~sh
dart test packages/natively_widgets/test/text_field_test.dart \
  packages/natively/test/bootstrap_test.dart \
  packages/natively_engine/test/after_commit_test.dart
~~~

Flutter API verified: no new Flutter constructor/property. Existing TextField and
FocusNode audits remain applicable; no Flutter implementation equivalence claimed.
Flutter baseline: 3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: internal acknowledged-effect boundary; the separate optional
TextField.tapTargetSize remains a documented Natively extension.

## Later message-motion scope correction

The latest owner recording reopens message-content anchoring during viewport
changes. Previous cancellation acceptance establishes retained editor/draft/selection
and composer/viewport edge gaps, not every message's position. The approved geometry
and acknowledged-focus corrections remain intact. See the [fresh application motion
findings](../chat_example_2026-11-07/KEYBOARD_READER_MOTION.md) and [separate native scroll
resize amendment](../native_scroll_viewport_anchoring_2026-11-07/README.md), which is
awaiting decision and is not implemented. Historical evidence/hashes are unchanged.
