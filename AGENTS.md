# AGENTS.md

This file defines mandatory operating rules for AI coding agents working on Natively.

These rules are part of the architecture.

## Required reading order

Before modifying framework code, read:

1. `README.md`
2. `ARCHITECTURE.md`
3. `QUALITY_BAR.md`
4. `docs/MODULE_BOUNDARIES.md`
5. `docs/NODE_MODEL.md`
5. `docs/RECONCILIATION.md`
6. `docs/LAYOUT.md`
7. `docs/FFI_ABI.md`
8. `docs/NATIVE_HOSTS.md`
9. `docs/TESTING.md`
10. `docs/COMPATIBILITY.md`
11. `docs/SUPPORTED_SURFACE.md`
12. every ADR relevant to the task

For a scoped task, also read the task specification before editing code.

## Pre-implementation hard gate

Before creating production framework code, read `docs/PRE_IMPLEMENTATION_GATE.md`.

The Flutter Zero spike under `spikes/flutter_zero/` MUST be completed first.

If `spikes/flutter_zero/RESULTS.md` does not contain `GATE: PASSED` or `GATE: PASSED WITH ACCEPTED LIMITATIONS`, do not implement production Natively framework code.

The spike is disposable evidence. Do not treat its implementation as production architecture.

## Prime directive

Do not optimise for the screenshot.

Optimise for the framework contract.

A patch that visually fixes one example while violating layout, reconciliation, ABI, module, or lifecycle invariants is incorrect.

## Before adding anything

Before creating a new:

- class
- interface
- package
- service
- bridge
- transport
- abstraction
- widget
- layout primitive
- native view type
- mutation opcode

you MUST search the repository for an existing abstraction that already owns that responsibility.

The task report must include:

```text
Existing abstractions inspected:
- ...
- ...

Reason a new abstraction is necessary:
- ...
```

If an existing abstraction can be extended cleanly, do that instead.

## Architecture changes

An AI agent MUST NOT silently change architecture.

The following require a new or updated ADR before implementation:

- dependency direction
- package boundaries
- layout ownership
- runtime threading model
- ABI shape
- native measurement ownership
- reconciliation identity rules
- mutation semantics
- plugin loading model
- runtime foundation
- public compatibility promises
- new third-party framework dependency

The agent may draft an ADR, but it must not treat its own ADR as automatic approval.

## Forbidden shortcuts

Never:

- make layout depend on FFI
- make layout depend on UIKit, Android Views, Swift, Kotlin, JNI, or platform channels
- implement Row/Column/Flex semantics with UIKit Auto Layout or Android LinearLayout
- add Yoga unless an approved ADR reverses ADR-0001
- use a second rendering path for development mode
- make the development bridge interpret widgets differently from the FFI path
- add public widgets that silently ignore parameters
- expose a public widget before conformance tests exist
- claim "matches Flutter" without a conformance test
- hide invalid layout behind fallback sizes
- return arbitrary default geometry when constraints are invalid
- swallow layout exceptions to keep an example running
- combine Element identity, layout state, native view state, and transport state in one object
- pass ephemeral pointers to asynchronous callbacks
- create a second text-measurement algorithm in Dart when native text measurement is required
- copy proprietary third-party implementation code
- infer proprietary behaviour from reverse engineering and reproduce it
- introduce a new dependency merely because it makes a single task easier

## Layout rules

The authoritative specification is `docs/LAYOUT.md`.

The short form is:

```text
Constraints go down.
Sizes go up.
Parents set positions.
Native leaf measurement provides intrinsic information only.
Native layout systems do not own Natively structural layout.
```

Every successful child size must satisfy the constraints given to that child.

Unbounded constraints must be handled intentionally. They must never accidentally turn into zero, a magic constant, or the device size.

## Reconciliation rules

The authoritative specification is `docs/RECONCILIATION.md`.

Important invariants:

- Widgets are immutable configuration.
- Elements persist identity.
- Compatible widget updates replace `element.widget` before rebuilding.
- State persists across compatible updates.
- State sees the latest widget before `didUpdateWidget` and rebuild.
- Native identity is preserved when semantic identity is preserved.
- Rebuild, relayout, and native synchronisation are separate invalidation domains.
- `setState` marks work. It does not directly mutate native views.


## Runtime/tooling rules

Flutter Zero is Natively's initial runtime/tooling substrate.

AI agents MUST:

- access Flutter Zero-specific behaviour through the runtime adapter
- keep framework/layout/native-model packages independent of Flutter Zero internals
- treat hot reload as framework reassembly, not application reset
- preserve compatible State and native identity during hot reload
- treat hot restart as a full Dart application reset plus Natively native-host reset
- add lifecycle tests when changing reload/restart behaviour

AI agents MUST NOT:

- import Flutter Zero engine/runtime internals throughout framework packages
- put Natively layout semantics into the runtime adapter
- recreate Flutter build/device/debug tooling inside Natively without an approved ADR
- assume Dart hot reload reloads Swift, Kotlin, Objective-C, Java, C, or C++ code


## Native boundary rules

The authoritative specification is `docs/FFI_ABI.md`.

The FFI layer is a transport, not a renderer.

Platform-neutral mutations are produced before transport selection.

Correct:

```text
Framework -> MutationBatch -> FFI transport -> native host
                           -> Dev transport
```

Incorrect:

```text
Framework -> FFI renderer
Framework -> Dev renderer with different behaviour
```

## Task execution process

For every non-trivial task:

1. Read the relevant specs.
2. Search for existing abstractions.
3. If the task adds, changes, or completes a Flutter-like public API, perform the mandatory API-fidelity audit from `docs/API_FIDELITY.md` before implementation.
4. State the module that owns the change.
5. Write or update tests first when practical.
6. Implement the smallest complete semantic slice.
7. Run unit tests.
8. Run invariant/property tests if layout or reconciliation changed.
9. Run conformance tests if public semantics changed.
10. Run ABI/native integration tests if the native boundary changed.
11. Repeat the API-fidelity audit before claiming the public surface or phase complete; every baseline parameter/property must be classified.
12. Update `docs/SUPPORTED_SURFACE.md` only after tests pass.
13. Update an ADR if architecture changed.
14. Report remaining deferred and not-admitted behaviour explicitly and separately.

## Definition of done

A task is not done because:

- the example compiles
- the screenshot looks correct
- one platform works
- a unit test written from the implementation passes
- the API exists
- the AI believes the behaviour is equivalent to Flutter

A task is done only when it satisfies `docs/DEFINITION_OF_DONE.md`.

## Tests must be independent

Expected values must not be produced by the same implementation under test.

Bad:

```dart
expect(actualWidth, RenderText.measureTextWidth(input));
```

when `actualWidth` also uses `RenderText.measureTextWidth`.

Prefer:

- externally recorded conformance fixtures
- manually reasoned invariants
- independent native measurement results
- Flutter oracle output for behaviour Natively claims to match
- property tests

## Comments

Comments must describe contracts or non-obvious reasoning.

Do not write comments such as:

```text
Exactly matches Flutter.
```

unless a linked conformance test proves the claim.

## Public API policy

A public API must be one of:

- `supported`
- `experimental`
- `unsupported`

The authoritative status is recorded in `docs/SUPPORTED_SURFACE.md`.

Unsupported parameters must fail loudly during development. They must not be silently ignored.

## Scope control

Prefer one complete vertical slice over ten partial APIs.

For example, implementing `Text` completely is better than adding `Text`, `RichText`, `SelectableText`, `EditableText`, and `TextField` with approximate semantics.

## Clean-room rule

Natively may study:

- public standards
- official Dart and Flutter documentation
- open-source software under compatible licences
- observable behaviour
- public API documentation

Natively must not copy proprietary source or implementation details obtained through unauthorised reverse engineering.

When in doubt, stop and document the uncertainty.


## Additional required specifications

Read these whenever the task touches the relevant domain:

- `docs/RUNTIME_LIFECYCLE.md` for events, scheduling, reentrancy, reload/restart
- `docs/PLATFORM_CAPABILITIES.md` before introducing a public UI capability
- `docs/TEXT_INPUT.md` before text editing/focus/IME work
- `docs/ANIMATIONS.md` before animation work
- `docs/COMPATIBILITY_BASELINE.md` before Flutter conformance work
- `docs/LICENSE_DECISION.md` before publishing/licensing/contribution setup


## API fidelity rules

Read `docs/API_FIDELITY.md` before adding or documenting any Flutter-like public API.

If compatibility is claimed, verify the actual API against the pinned Flutter baseline.

For every Flutter-like class or constructor touched by a task, audit the complete pinned-baseline public surface rather than only the parameters requested in the prompt. Every constructor parameter and relevant public property must be recorded as one of:

- **admitted now** — implemented with a verified native/platform mapping,
- **deferred** — a concrete native implementation path exists but belongs to an explicitly named later subsystem/phase, or
- **not admitted** — no approved native mapping exists, or matching Flutter semantics would require Natively-owned emulation/custom rendering or interaction.

A phase must not be marked complete while unaudited Flutter parameters remain. Missing from Natively is never evidence by itself that a Flutter API is unsupported.

Never invent Flutter-looking convenience parameters from memory.

Never use architectural pseudocode as evidence of the desired public Dart API.

For compatibility-sensitive tasks, the final task report must state:

```text
Flutter API verified:
Flutter baseline:
Intentional deviations:
```


## Research document authority

Documents under `docs/research/` are informational background only.

They may explain history, alternatives, and reasoning, but they are not normative.

If research conflicts with:

1. `AGENTS.md`
2. `ARCHITECTURE.md`
3. an accepted ADR
4. a normative domain specification under `docs/`

the higher-authority document wins.

Do not implement exploratory research ideas merely because they appear in a research report.
