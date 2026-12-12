# Acknowledging an observed rollback after a framework failure

**Status** · Accepted on 2026-11-18 by the coordinating reviewer under
the owner's delegated approval. ADR-0035 records the bounded exception.

ADR-0023 requires the Navigator to acknowledge a verified restoration before
the host releases the failed destination. Dart then disposes its retained
Elements and State. ADR-0035 currently withholds all new native commits while
a build failure is unresolved. During a failed push, those two rules can keep
each other waiting indefinitely. The destination cannot resolve by removal
until release, and the acknowledgement cannot reach the host until resolution.

The deterministic repro drives the existing native event bridge with two
measured generations and a valid rollback settlement. Before the change,
the destination threw twice. The home transaction was the only transaction
acknowledged. After adding diagnostic correlation, the destination threw once
and the rollback still lacked an acknowledgement.

## Proposed scope

Allow the existing settlement acknowledgement command for a verified
rollback of a failed destination to use the existing command-only commit
shape against the last acknowledged snapshot. No new route content, geometry,
readiness, focus effect, or unrelated command may be included in that batch.
The ordinary publication barrier remains in force until release removes or
fresh input resolves the failed subtree. Rejecting the acknowledgement
preserves the queued command and the retained projection for recovery.

## Ownership

- Dart owns the result Future, application configuration and State.
- Natively verifies settlement, correlates the failed destination, sends the
  acknowledgement and disposes the exit on release proof.
- UIKit or Android owns actual restoration, detachment and release.

Existing abstractions inspected include the runtime flush, dirty queue,
canonical mutation commit, mounted Navigator, and command-only acknowledgement
for a retiring Navigator. The proposal extends these owners because release
cannot be proved by rebuilding the destination or by a successful empty frame.

The acceptance test must observe a command-only acknowledgement of the valid
rollback, no false readiness, no partial publication, release before disposal,
and a subsequent successful push. Independent navigation failures must continue
to observe their own settlement rules.
