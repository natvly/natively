# Experimental search and AppBar checkpoint — 2026-11-02

The owner requested committing the accumulated work before assessing broader
AppBar widget composition. This is a checkpoint, not complete Phase 15 or
unqualified search acceptance. The owner no longer considers the background
behavior a blocker; this records acceptance, not a newly verified correction.

## Scope

Includes adaptive search and entry options, query builders and optional results
retention, associated publication/lifecycle corrections, capability and
measurement transport changes, keyboard policies, title direction and older-iOS
fallback work, regression fixtures, specifications and retained evidence.
Historical failures, superseded experiments and open decisions remain identified
in their reports. The iOS inline middle-field mapping remains retired.

## Fresh packaging validation

- 42 tool and project-generation tests passed.
- 58 focused widget/search/publication/keyboard/rejected-build tests passed.
- Four new scene-backed native tests were registered in the strict iOS test
  selection inventory; missing classifications caused the initial tool failures.
- The search subprocess check was rerun from its package directory after an
  initial repository-root invocation could not locate its relative fixture.
- No full native suite was rerun for packaging. Native execution and visual
  findings are reused evidence, with the limitations in their individual reports.
- Non-evidence EOF warnings were corrected. Original evidence logs, CSVs and
  reproduction patches retain whitespace warnings rather than rewriting artifacts.

## Exclusions and preservation

The owner's icon_button.dart, personal form_page.dart and sitting 1.png asset,
and Android heap dump are excluded. Only four native search-source registration
lines from project.pbxproj are included; unrelated Xcode edits stay unstaged.
Both protected working-file hashes matched the packaging baseline.

## Remaining work

Android styled/custom leading placement remains an unresolved native mapping;
the declined icon-only downgrade is not authorized by this checkpoint. Broader
runtime/accessibility and visual acceptance remains governed by the current
reports. No push, physical-device operation or phase-completion claim is made.

Existing abstractions inspected: configured-button projection, native toolbar
hosting, search lifecycle, publication, measurement and strict test selection.
No new framework abstraction was introduced during packaging.
