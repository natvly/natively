# Application member follow-up

The follow-up reviewed all 222 member slots without a declaration comment
or ancestor comment candidate in the [first member audit](member-audit.md).
The [triage table](residual-triage.tsv) records a decision and rationale for
each original slot. The [current coverage index](residual-member-coverage.tsv)
records the resulting counts and remaining names.

| Outcome | Slots | Basis |
| --- | ---: | --- |
| Documented | 102 | Added an owning comment covering a developer decision, default, constraint, or failure case. Subclasses and inherited setters share their defining documentation. |
| Covered by existing documentation | 62 | The class, fields, factory, or lifecycle methods already describe the contract. Most entries are ordinary constructors. The table identifies the relevant existing contract for each entry. |
| Framework or host integration | 58 | Native measurement, native property projection, managed error recovery, or framework-created state and layout objects. The table identifies the application entry points where applicable. |

The current canonical import has 250 documented exports and 2,701 members
outside the icon catalogs. Among those member slots, 2,077 have a declaration
comment, 504 have an ancestor comment candidate, and 120 have neither. The
prior snapshot had 251 exports. Concurrent work removed the
`IOSNavigationShellOptions` alias from both barrels. The alias contributed
no member slots, so the before/after member populations are comparable.

## Developer contracts clarified

- **Routing.** `RouterSnapshot.committedLocation` and
  `NavigatorState.committedLocation` reflect the top committed route. An
  unaddressed imperative route at the top produces null even if a routed page
  remains below it. The accessors explain bottom-to-top snapshot order,
  occurrence keys on repeated pushes, and which URI accompanies a redirect
  failure. Desired hierarchy and redirect provenance are documented separately
  from committed state.
- **Theme lookup.** `TextButtonTheme.of` and `IconButtonTheme.of` subscribe
  to the nearest component scope, then use their application theme aspect
  when applicable. `IconButtonTheme.wrap` creates a scope from the instance's
  data without lookup or merging. `DefaultTextStyle.fallback` is a value for
  lookup and cannot be mounted. `merge` retains a parent's line cap when null
  is supplied, while a replacement scope can clear the cap.
- **Native style.** The iOS appearance values name the selected UIKit
  configuration and older OS glass fallback. Toolbar variants describe
  older-OS prominence behavior. Android and iOS enum docs cover title
  placement, progress appearance and size, and icon button profiles. Padded
  tap targets use a 48-pixel base minimum in admitted contexts, subject to
  button density and parent constraints. Visual density affects allocated
  minimums and leaves native artwork size alone.
- **Layout and geometry.** `BoxConstraints.expand` produces a tight
  infinite bound for an omitted axis. `biggest` can likewise be infinite,
  so callers should check bounds before using it as a child size.
  `tighten` clamps supplied dimensions and `enforce` clamps disjoint bounds
  against the parent range. Directional insets and alignment require a text
  direction even when mixed with physical values. Stack selection, uniform
  border radius and the native gradient tile-mode limit are visible from
  their owning reference pages.

The remaining 120 slots have individual rationales in the triage table.
Examples include parameterless constructors for catalog classes, ordinary
widget constructors whose fields document the defaults,
`WidgetStatePropertyAll.value` whose constant resolution is documented on
the class, and native measurement methods consumed by the framework.
This disposition covers the requested residual set. It does not certify
every other comment or all ancestor candidates in the application reference.

## Separate export issue

All 14 Phase 13 forms, autofill and formatter names in the
[original export finding](member-audit.md#api-export-finding) remain in the
widget barrel and absent from the application barrel. That specification
and reachability discrepancy is tracked separately.

## Validation and fidelity

The documented behavior was checked against the owning Dart implementation,
the accepted architecture and admission records, and existing native mappings
where relevant. The pinned Flutter reference for the inspected density and
tap-target semantics was Flutter 3.47.2, Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing API fidelity
records govern the Flutter-like surfaces. For example, native fitting remains
platform-owned, button shape and feedback follow admitted native projections,
and component wrapping does not admit Flutter's inherited-theme capture API.
The Router driver and UIKit-specific choices are Natively contracts.

Dart 3.13.2 analyzed and formatted the 20 edited sources cleanly. A token
comparison against the beginning of this pass verified that the source edits
were documentation and enum trailing commas. Dartdoc generated both public
application-package libraries with zero warnings and errors. Twenty-six
rendered assertions checked the revised contracts. The validation here is
for source and generated documentation. The prior pass records the
application/widget suite and its distinct evidence scope.

[Validation evidence](residual-validation.txt)
