# ADR-0001: Structural Layout Lives in Dart, No Yoga

**Status:** Accepted

## Context

Natively aims to expose Flutter-like layout semantics while rendering real native controls.

Yoga implements Flexbox semantics. Flutter's box layout is based on parent-to-child constraints, child-to-parent sizes, and parent positioning.

Mapping Flutter-like APIs onto Flexbox would introduce semantic translation and edge-case drift.

Delegating structural layout independently to UIKit Auto Layout and Android layout classes would produce two layout engines with platform-specific behaviour.

## Decision

Natively owns structural layout in Dart.

Natively does not use Yoga.

Core rule:

```text
Constraints go down.
Sizes go up.
Parents set positions.
```

Native hosts may provide intrinsic measurement for leaf controls.

Native hosts do not own Natively Row, Column, Flex, Padding, Align, Stack, or SizedBox semantics.

## Consequences

Positive:

- one cross-platform layout semantics
- stronger Flutter conformance potential
- deterministic unit testing
- no Yoga dependency
- layout can run without a native host when fake measurements are supplied

Cost:

- Natively must implement and maintain layout algorithms carefully
- intrinsic measurement requires explicit host contracts
- conformance testing becomes essential

## Reversal conditions

Reverse only if evidence shows Dart-owned layout cannot meet correctness/performance goals and a replacement can satisfy Natively's compatibility requirements without fragmenting semantics.

A reversal requires a new ADR.
