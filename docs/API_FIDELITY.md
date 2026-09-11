# API Fidelity

## Purpose

Natively aims for Flutter-like and, where explicitly claimed, Flutter-compatible Dart APIs.

This creates a strict rule:

> Natively must not invent Flutter-looking APIs and then describe them as Flutter-compatible.

## Two kinds of examples

Every code example in Natively documentation must be treated as one of two categories.

### 1. Public API example

A public API example is intended to show code a Natively developer may actually write.

If the API is described as Flutter-compatible, its:

- class name
- constructor shape
- named parameters
- parameter ownership
- default behaviour
- relevant type relationships

must be verified against the pinned Flutter compatibility baseline.

Example of valid Flutter structure:

```dart
Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
  ),
)
```

`borderRadius` is a property of `BoxDecoration`, not a direct `Container` constructor parameter.

A public example must never use convenient shorthand that changes the API shape.

### 2. Conceptual pseudocode

Conceptual pseudocode explains architecture rather than public API.

It must be labelled clearly, for example:

```text
Conceptual:
LayoutNode -> NativeNode -> PlatformObject
```

or:

```text
Pseudo-API, not public:
measure(request) -> metrics
```

Conceptual pseudocode must not be placed in a Dart code fence if doing so could make an AI or human reader believe it is a real public Dart API.

## Source of truth for Flutter-compatible APIs

When Natively claims compatibility, use this order:

1. pinned Flutter public API documentation
2. observable behaviour from the pinned Flutter SDK
3. Natively conformance fixtures
4. Natively specification

Do not derive public API shape from:

- memory
- another framework
- an old prototype
- AI-generated shorthand
- proprietary third-party implementation
- screenshots
- convenient internal representation

## Compatibility baseline

The current initial baseline is defined in:

`docs/COMPATIBILITY_BASELINE.md`

Every compatibility-sensitive task must use the exact pinned Flutter/Dart versions documented there.

## Public API admission

Before adding a Flutter-compatible public API, record:

```text
Flutter class:
Flutter library:
Flutter constructor/signature checked:
Flutter version:
Parameters intentionally supported:
Parameters intentionally unsupported:
Natively semantic differences:
Conformance fixtures:
```

## Partial compatibility

Natively may intentionally support only part of a Flutter API.

If so, document it precisely.

Good:

```text
Natively supports Container.padding, alignment, constraints and decoration.
foregroundDecoration is currently unsupported.
```

Bad:

```text
Container is supported.
```

when important parameters are silently ignored.

## API shape versus implementation

Natively may use a radically different internal implementation while retaining compatible public syntax.

For example:

```text
Flutter implementation:
RenderObject / painting stack

Natively implementation:
Element / Dart layout / NativeNode / UIKit or Android View
```

That is acceptable.

Compatibility is about the documented public contract, not copying Flutter internals.

## No false convenience parameters

Do not add parameters merely because they make native implementation easier.

For example, if Flutter expresses rounded Container corners through:

```dart
decoration: BoxDecoration(
  borderRadius: ...,
)
```

Natively must not casually introduce:

```dart
Container(
  borderRadius: ...,
)
```

and still call that API Flutter-compatible.

A Natively-specific convenience API may exist only if:

- it is deliberately designed
- it is clearly documented as Natively-specific
- it does not masquerade as Flutter source compatibility
- an API design review accepts it

## Verification rule for AI agents

Before implementing or documenting a Flutter-compatible widget, an AI agent MUST verify the actual public Flutter API for the pinned baseline.

The task report must include:

```text
Flutter API verified: yes
Flutter baseline:
Source/API class inspected:
Intentional deviations:
```

If verification is unavailable, the agent must not guess.

## Examples are normative

For public API docs, examples are part of the contract.

An incorrect example is considered a documentation bug and must be fixed.

## Internal APIs

Internal Natively types do not need to copy Flutter internal class structures.

Types such as:

```text
NativeNode
MutationBatch
RuntimeAdapter
```

are Natively architecture concepts and should be designed for Natively rather than made artificially Flutter-shaped.

## Clean-room rule

API fidelity does not authorise copying implementation code.

Natively can match public APIs and observable semantics while maintaining an independently designed implementation.
