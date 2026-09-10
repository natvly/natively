# Open-Source Licence Decision

## Status

**DECISION REQUIRED BEFORE PUBLIC RELEASE OR EXTERNAL CONTRIBUTIONS**

This file intentionally does not choose the licence on the maintainer's behalf.

## Goal

Natively is intended to be an open-source Dart framework for building applications with **real native platform components and widgets**.

The project should have a licence that:

- clearly permits commercial and non-commercial application use
- supports broad framework adoption
- permits contributions and redistribution
- protects the project's open-source intent
- works cleanly with dependencies such as Flutter Zero and other permitted open-source components
- is understandable to companies considering Natively
- addresses patent concerns appropriately for a framework/runtime project

## Candidates to evaluate

Primary candidates worth reviewing:

```text
Apache License 2.0
BSD 3-Clause
MIT
```

Do not select merely because another project uses one.

Review:

- patent grant
- attribution requirements
- compatibility with dependencies
- contribution policy
- trademark/name considerations
- company adoption expectations

## Current architectural preference

The project documentation currently treats **Apache-2.0 as a strong candidate** because it is permissive and includes an explicit patent licence.

This is a recommendation, not a final legal decision.

## Required action

Before:

- announcing Natively as an open-source project
- accepting external pull requests
- publishing packages
- shipping downloadable native binaries

the maintainer must:

1. choose the licence
2. add root `LICENSE`
3. add required notices
4. document third-party licences
5. define contribution licensing terms
6. update `README.md`
7. update `CONTRIBUTING.md`

## AI rule

An AI coding agent MUST NOT:

- invent a final licence choice
- remove third-party copyright notices
- relicense third-party source
- assume dependency licence compatibility without checking it

Until this decision is complete, AI-generated public-facing text must describe Natively as:

```text
intended to be open source
```

rather than asserting a final licence identifier.
