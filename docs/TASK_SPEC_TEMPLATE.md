# Task Specification Template

Copy this file for substantial framework work.

## Title

`<short semantic task>`

## Goal

Describe the observable behaviour that should become true.

## Owning module

`<one primary module>`

## Required reading

- `AGENTS.md`
- `<relevant spec>`
- `<relevant ADR>`

## Existing abstractions to inspect

- `<type/file>`
- `<type/file>`

## Semantic requirements

1. ...
2. ...
3. ...

## Invariants affected

- `LAYOUT-...`
- `RECON-...`
- `ABI-...`

## Non-goals

- ...
- ...

## Public API changes

None / describe precisely.

## API fidelity audit

Required whenever this task touches a Flutter-like public API. If not applicable, write `Not applicable` and explain why.

```text
Flutter class/constructor:
Flutter library/source:
Pinned Flutter version:
Constructor/signature verified:
```

Audit the **complete relevant pinned-baseline surface before implementation**. Do not list only the parameters intended for this task.

| Flutter parameter/property | Classification | Native mapping / named deferred owner / not-admitted reason |
| --- | --- | --- |
| ... | admitted now / deferred / not admitted | ... |

Completion gate:

- [ ] Every constructor parameter and relevant public property is classified.
- [ ] Every `admitted now` entry has implementation and tests.
- [ ] Every `deferred` entry names a later subsystem/phase and a concrete native implementation route.
- [ ] Every `not admitted` entry explains the native-capability boundary.
- [ ] The audit was repeated after implementation before claiming completion.

## Architecture changes

None.

If non-none, link required ADR.

## Edge cases

- ...
- ...

## Required tests

### Unit

- ...

### Property/invariant

- ...

### Conformance

- ...

### Native integration

- ...

## Expected files to change

- ...

## Forbidden implementation shortcuts

- ...

## Definition of done

Use `docs/DEFINITION_OF_DONE.md` plus:

- ...
