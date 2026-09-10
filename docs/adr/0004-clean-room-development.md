# ADR-0004: Clean-Room Development

**Status:** Accepted

## Context

Other frameworks may pursue similar goals, including proprietary frameworks.

Natively must be independently maintainable and legally clean.

## Decision

Natively is developed from:

- public specifications
- official documentation
- observable behaviour
- compatible open-source dependencies
- independently designed architecture

Natively must not copy proprietary implementation code.

A proprietary repository, binary, or product may not be used as a source of implementation text.

Public APIs and observable behaviour may inspire questions, but implementation decisions must be independently specified.

## Consequences

- architectural documentation is especially important
- behavioural conformance should rely on public observable semantics
- contributors must preserve third-party licence notices
- questionable provenance should be rejected rather than rationalised

## Reversal conditions

None. This is a permanent project integrity rule.
