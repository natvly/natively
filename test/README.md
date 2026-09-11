# Natively Test Suite Conventions

Per `docs/TESTING.md` and `QUALITY_BAR.md`, Natively tests are organized by architectural layer and invariant domain.

## Test Pyramid and Directories

```text
test/
  unit/               Small deterministic components, scalar math, models
  invariants/         Property tests (e.g. constraints satisfaction invariants)
  lifecycle/          Framework Element/State lifecycle tests (Phase 1)
  reconciliation/     In-memory tree updates, element reuse, key movements (Phase 1/3)
  layout/             Structural layout algorithms with fake intrinsic measurement (Phase 2/7/8)
  conformance/        Flutter behavioral conformance fixture runners (Phase 2+)
  mutation/           Desired native state diffing and MutationBatch generation (Phase 3)
  abi/                Low-level C ABI transport, encoding, memory ownership tests (Phase 4/5)
  native_integration/ Live UIKit and Android Views host integration tests (Phase 4/5)
  architecture/       Machine-enforced module boundaries and clean-room hygiene
```

## Rules for Test Authors

1. **Independent expectations:** Never calculate expected values using the same algorithm or helper under test (`QUALITY_BAR.md`).
2. **Deterministic fake services:** Layout tests must use deterministic fake intrinsic measurement services rather than depending on real typography rendering.
3. **No native host required for framework tests:** Widget, Element, State, and layout tests must run purely in the Dart VM without booting iOS or Android hosts.
4. **Phase boundaries:** Only repository-health and architecture tests belong in Phase 0. Do not write tests for future framework code until that phase is active.
