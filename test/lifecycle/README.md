# Lifecycle Tests (`test/lifecycle/`)

Validates Element and State lifecycle state machines without native platform hosts.

## Target Areas
- `Widget -> Element -> State -> initState -> didUpdateWidget -> dispose`
- In-memory dirty marking and deterministic rebuild scheduling
- Compatible versus incompatible widget replacement
- Key preservation across tree movements

Phase 1 lifecycle tests do not cover production frame scheduling, dirty queues, flush loops, engine coordination, or native commits; those remain later-phase responsibilities.
