# Pre-Implementation Gate

Natively production code MUST NOT begin until the Flutter Zero feasibility spike passes.

## Why this gate exists

Natively intends to rely on Flutter Zero for foundational capabilities that would otherwise be extremely expensive to recreate:

- Dart runtime integration
- debug/JIT execution
- AOT/release compilation
- Flutter tool compatibility
- application packaging
- device launch
- VM service/debugging
- hot reload infrastructure
- hot restart infrastructure
- platform-thread/bootstrap integration

These capabilities are assumptions until proven in Natively's intended use case.

## Required first task for every fresh implementation effort

The first AI coding task must be:

> Execute `spikes/flutter_zero/README.md` and complete its checklist. Do not create production Natively framework code.

## Gate enforcement

Before implementing anything under future production directories such as:

```text
packages/
native/
```

the agent must read:

```text
spikes/flutter_zero/RESULTS.md
```

and verify:

```text
GATE: PASSED
```

or:

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
```

If the status is absent, incomplete, or failed, stop.

## No contamination

The spike is evidence, not architecture.

Disposable spike code must not be copied into production merely because it worked.

Production code must be designed from Natively's specifications and ADRs.
