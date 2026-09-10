# Quality Bar

Natively is infrastructure. Framework code has a higher quality bar than ordinary application code.

## Perfect means semantically reliable

The goal is not maximal API count or a perfect demo screenshot.

The target is a framework humans can trust:

```text
real native components
correct declarative semantics
deterministic layout
stable identity
clear module ownership
safe native interop
reproducible tests
honest unsupported surface
```

## Priority order

When priorities conflict, use this order:

1. semantic correctness
2. deterministic behaviour
3. maintainability
4. debuggability
5. testability
6. platform fidelity
7. performance
8. API breadth
9. convenience

## Correctness before breadth

Do not grow the public widget catalogue faster than the conformance suite.

A smaller framework with reliable semantics is more valuable than a large surface full of approximations.

## No pretend support

An API that exists but ignores arguments is worse than an API that does not exist.

If a parameter is not implemented:

- do not expose it, or
- mark the API experimental and throw a clear unsupported error when the parameter is used

## No magic layout fixes

The following are prohibited unless defined by an explicit semantic rule:

- arbitrary `+ 4`, `+ 8`, or multiplier corrections
- hard-coded fallback widget sizes
- device-width substitution for unbounded constraints
- text-width heuristics used to imitate native typography
- platform-specific offsets inserted to make screenshots line up

## Independent verification

A test is only useful if its expected behaviour comes from something independent of the implementation being tested.

## Human readability

A maintainer should be able to answer these questions within minutes:

- Which module owns this behaviour?
- Which module may call this module?
- What invariant is being enforced?
- Where is the public behaviour specified?
- Which test proves it?
- Which ADR explains the architectural decision?

If those answers are difficult to find, the design needs improvement.

## Complexity budget

New abstractions require justification.

A new abstraction should:

- remove duplicated ownership
- enforce a real invariant
- define a stable boundary
- isolate volatility
- materially improve testability

It should not exist merely to make a diagram look layered.

## Compatibility claims

Use precise language:

- "same class name" is not compatibility
- "looks similar" is not compatibility
- "works in the sample" is not compatibility
- "passes the defined conformance suite for this behaviour" is compatibility within that tested scope

## Review standard

Framework PRs should be reviewed for:

- semantic correctness
- dependency direction
- lifecycle correctness
- invalidation correctness
- ownership
- memory safety at native boundaries
- API permanence
- test independence
- platform asymmetry
- unsupported edge cases


## API correctness

A Flutter-looking API that is not actually written like Flutter is a correctness failure when compatibility is claimed.

Documentation examples are part of the public contract.

Before accepting a Flutter-compatible API:

- verify the pinned Flutter public signature
- document unsupported parameters
- document intentional deviations
- add conformance tests

Do not optimise API shape for implementation convenience.
