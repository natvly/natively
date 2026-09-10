# ADR-0003: One Canonical Mutation Pipeline

**Status:** Accepted

## Context

Development tooling often tempts frameworks to create a JSON/live path that implements behaviour separately from production FFI.

Separate semantic paths inevitably drift.

## Decision

Natively produces one platform-neutral `MutationBatch`.

All transports consume that batch.

```text
Framework/Engine
      |
      v
MutationBatch
   +--+--+
   |     |
   v     v
 FFI    Dev
```

Transports may encode differently but may not reinterpret widget or layout semantics.

## Consequences

- development and production behaviour stay aligned
- mutation generation can be tested without native hosts
- transport bugs are easier to isolate
- debug tooling must adapt to the canonical mutation model

## Reversal conditions

None anticipated. Any exception requires a new ADR.
