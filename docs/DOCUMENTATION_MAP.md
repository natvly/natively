# Documentation Map

- [Application developer guide](DEVELOPER_GUIDE.md): application startup,
  subsystem guides, ownership, experimental API status and generated reference.

- [NavigationBar guide](NAVIGATION_BAR.md) covers ordinary Scaffold bodies,
  IndexedStack, controlled selection and paired navigation.

- [Developer documentation website](../docs-site/README.md) serves app guides,
  platform reference topics, and generated Dart API docs in a local preview.

## Start here

```text
README.md
AGENTS.md
ARCHITECTURE.md
QUALITY_BAR.md
```

## Before any implementation

```text
docs/PRE_IMPLEMENTATION_GATE.md
spikes/flutter_zero/README.md
spikes/flutter_zero/CHECKLIST.md
spikes/flutter_zero/RESULTS.md
```

## Framework architecture

```text
docs/MODULE_BOUNDARIES.md
docs/NODE_MODEL.md
docs/RECONCILIATION.md
docs/RUNTIME_LIFECYCLE.md
docs/LAYOUT.md
docs/PERFORMANCE_ARCHITECTURE.md
```

## Native integration

```text
docs/PLATFORM_CAPABILITIES.md
docs/NATIVE_HOSTS.md
docs/FFI_ABI.md
docs/MUTATION_ORDERING.md
docs/PLUGIN_SYSTEM.md
```

## Specialised subsystems

```text
docs/TEXT_INPUT.md
docs/ANIMATIONS.md
```

## Compatibility and quality

```text
docs/COMPATIBILITY.md
docs/TOOLCHAIN.md
docs/API_FIDELITY.md
docs/COMPATIBILITY_BASELINE.md
docs/TESTING.md
docs/SUPPORTED_SURFACE.md
docs/DEFINITION_OF_DONE.md
```

## AI development

```text
AI_WORKFLOW.md
docs/TASK_SPEC_TEMPLATE.md
docs/FEATURE_ADMISSION_TEMPLATE.md
```

## Project governance

```text
CONTRIBUTING.md
docs/LICENSE_DECISION.md
docs/ROADMAP.md
docs/adr/
```

## Rule

If a feature has no owning specification and does not fit an existing one, do not implement it immediately.

First decide whether:

- an existing spec should be extended
- a specialised spec is required
- an ADR is required


## Background research

```text
docs/research/natively-framework-research.md
```

Research is informational only and has lower authority than architecture, ADRs, and normative specifications.

## Native modal sheet usage

[NATIVE_SHEETS.md](NATIVE_SHEETS.md) documents the shared routed/imperative sheet
API, native defaults, platform options, typed results, availability and migration.
