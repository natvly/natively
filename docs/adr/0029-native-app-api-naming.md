# ADR-0029: NativeApp application API naming

- **Status**: Accepted by explicit project-owner approval on 2026-10-05
- **Date**: 2026-10-05
- **Phase**: 14C
- **Amends**: [ADR-0023](0023-native-navigation-and-routing.md) (application API name only)
- **Preserves**: [ADR-0008](0008-canonical-application-package-and-composition-root.md)

## Context

ADR-0023 names the planned application composition widget `NativelyApp` and its
router constructor `NativelyApp.router`. Neither symbol has been implemented or
exported. The current public bootstrap remains `runApp(Widget app)` in
`package:natively`; existing examples pass widgets, including `Navigator`, to
that function directly.

The project owner prefers the shorter `NativeApp` spelling for application code
and explicitly approved the naming amendment on 2026-10-05. This decision does
not approve the still-open Router/location API shapes or implementation.

## Decision

- The planned application widget is named `NativeApp`, and its planned router
  constructor is named `NativeApp.router`.
- The widget's application-composition role and owning `natively` module remain
  as specified by ADR-0023. `runApp(Widget app)` remains the bootstrap entry point.
- `Navigator`, `NavigatorState`, `Navigator.of(context)` and `Router` retain their
  existing or planned names and ownership.
- Do not introduce a `NativelyApp` compatibility alias solely for this change:
  there is no implemented public symbol or existing constructor to migrate.
- This ADR does not approve a `NativeApp(home: ...)` constructor, a particular
  `NativeApp.router` signature, Router behavior, or Phase 14D/14E work. Those
  surfaces require the Phase 14C API and architecture audit before admission.

## Consequences

Future public API, examples, templates and documentation use `NativeApp` when
the application widget is implemented. Existing `runApp` applications continue
to work without a source migration. No Navigator, runtime, ABI or native-host
behavior changes as a result of this naming decision.

## Alternatives considered

- Keep `NativelyApp`: rejected for the planned API because the shorter name reads
  more naturally and no public compatibility obligation attaches to the unused
  spelling.
- Add both names and deprecate `NativelyApp`: rejected because it would create an
  unnecessary public alias for a symbol that never shipped.

## Reversal conditions

Revisit the name only if an actual exported-symbol conflict or a demonstrated
public compatibility obligation appears before admission. Any reversal requires
a further accepted ADR.
