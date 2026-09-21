# Definition of Done

A framework task is complete only when all applicable items below are true.

## Semantics

- [ ] Flutter-compatible API shape was verified against the pinned baseline.
- [ ] Every constructor parameter and relevant public property in the touched Flutter-like surface is classified as admitted now, deferred to a named later subsystem/phase, or not admitted with a native-capability reason.
- [ ] The API-fidelity audit was repeated after implementation before completion.

- [ ] Observable behaviour is specified.
- [ ] Invalid behaviour is specified.
- [ ] No public parameter is silently ignored.
- [ ] No magic fallback hides an invariant violation.

## Architecture

- [ ] Native-facing feature has a capability classification.
- [ ] Node/materialisation ownership follows `docs/NODE_MODEL.md`.

- [ ] The change belongs to the documented owning module.
- [ ] Dependency direction remains valid.
- [ ] No duplicate abstraction was introduced.
- [ ] Architecture changes have an approved ADR.
- [ ] Layout remains independent of transport/platform code.
- [ ] Transport remains independent of widget/layout semantics.
- [ ] Runtime-specific code is contained behind the runtime adapter.

## Lifecycle

- [ ] Hot reload/restart lifecycle is correct when affected.

- [ ] Identity rules are preserved.
- [ ] State lifecycle is correct.
- [ ] Rebuild, relayout, and native sync invalidation are correct.

## Testing

- [ ] Unit tests pass.
- [ ] Regression test exists for bug fixes.
- [ ] Property/invariant tests exist where applicable.
- [ ] Flutter conformance exists where compatibility is claimed.
- [ ] Expected values are independent of production implementation.
- [ ] Native integration tests exist where native behaviour changed.
- [ ] ABI tests exist where the ABI changed.

## Native safety

- [ ] Pointer ownership is documented.
- [ ] Threading is documented.
- [ ] Asynchronous payload lifetime is safe.
- [ ] Native handles are not reused unsafely.
- [ ] ABI version compatibility is maintained.

## Documentation

- [ ] Supported-surface status is accurate.
- [ ] Public docs do not overclaim compatibility.
- [ ] Relevant spec is updated.
- [ ] ADR is added/updated if necessary.

## Maintainability

- [ ] A human reviewer can identify the root cause and ownership.
- [ ] No unexplained constants were introduced.
- [ ] No broad "manager" or utility object accumulated unrelated responsibilities.
- [ ] The implementation is smaller or clearer than plausible alternatives.

## Final task report

The author/agent must provide:

```text
Root cause / goal:
Owning module:
Invariants:
Architecture change:
Tests:
Unsupported edge cases:
Follow-up work:
```
