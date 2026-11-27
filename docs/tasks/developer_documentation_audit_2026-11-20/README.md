# Developer documentation audit — 20 November 2026

The [member audit](member-audit.md) records the follow-up review, current
export reachability, per-export member inventory and final validation. The
lists and counts below describe the original declaration pass.

## Review status and scope

Documentation-only changes, ready for independent review. This is a framework-wide
export/reference audit with targeted semantic corrections, **not certification that
every exported member has complete documentation or that every feature is accepted**.
No runtime behavior, API signature, export, support status, native code, dependency,
branch or commit was changed by this task. Existing concurrent work was preserved.

Owning modules: application composition (`natively`), widget API documentation
(`natively_widgets`), and contributor reference documentation in foundation,
layout, native model and FFI. The developer index belongs to `docs/`.

Existing abstractions inspected:
- All 12 package barrels and the two testing barrels, with analyzer-resolved
  export namespaces rather than file-name guesses.
- Canonical `natively.dart` show lists, package READMEs, supported surface and
  API-fidelity records; existing CLI, navigation, sheets, menus and progress guides.
- Existing NativeApp/runApp, RouterDriver/configuration/snapshot, native button
  style/theme, layout and clipboard contracts, implementations and focused tests.

Reason a new abstraction is necessary:
- None. The new developer guide indexes existing contracts and gives complete
  startup examples. No framework abstraction was introduced.

Ownership analysis (documentation clarification only):
- Dart owns application intent, immutable configuration and structural layout.
- Natively owns session bootstrap, reconciliation and committed route lifetimes.
- Native platform owns actual controls, accepted interaction and presentation.
Platform requirement being satisfied: existing behavior is made discoverable.
Why existing ownership is insufficient: it is sufficient; no ownership change.

## Findings fixed

1. The application README listed only early widgets, called exports supported,
   and used an undefined MyApp. It now gives a complete startup example, labels
   the surface experimental and points to the developer guide/support contract.
2. The widgets README called implemented controls future work. It now distinguishes
   its internal barrel from the narrower canonical application import.
3. The FFI README said ABI v3 and the protocol header comment said v5 while the
   actual current constant is v9. Comments now point to the single version constant
   rather than repeating a number that drifts. No protocol changed.
4. The CLI guide claimed a Phase 4 fixture, a fixed 200×120 viewport and no general
   environment/text measurement. Current create-command/template and Counter source
   contradict that. The obsolete paragraph now describes the actual generated entry
   and its ordinary layout composition, without upgrading platform acceptance.
5. NativeApp and runApp hover text now explains theme defaults/fallback, home versus
   router composition, managed-frame timing, synchronous admission errors, error
   observation, repeated configuration, reload and restart.
6. Six previously undocumented Natively routing values plus RouterDriver methods
   now explain immutable data, committed versus desired state, redirect provenance,
   validation and failure timing. NavigatorState documents its ownership boundary.
7. Previously undocumented Android AppBar options, iOS corner policy/aliases,
   component button themes, native border descriptions and widget-state values now
   describe actual precedence, defaults, platform restrictions, first-match behavior,
   nullable/unmatched results and the boundary with native interaction.
8. Twenty unresolved source-reference warnings across FFI, foundation, layout,
   native model and widgets were corrected. Native class names and numeric intervals
   are no longer treated as Dart symbols; stale member references now point to the
   correct owning member or describe the actual inputs. Package README repository
   pointers are explicitly source-root paths so standalone dartdoc has no broken
   repository-relative links.
9. API_FIDELITY incorrectly assigned nullable automatic MediaQuery padding to Padding.
   Exact pinned Flutter source and Natively source both require non-null padding.
   The statement is corrected and historical Phase 2 inset limits are distinguished
   from current Phase 10 directional support.
10. `docs/DEVELOPER_GUIDE.md`, linked from DOCUMENTATION_MAP, provides two complete
    startup examples, subsystem guide/test/example links, ownership guidance,
    handled-error guidance and correct per-package reference generation instructions.

## Coverage method and limits

[exports.json](exports.json) records every analyzer-resolved top-level export and
whether its declaration (or inducing variable for a synthetic getter) has a Dart
comment. All 251 canonical application exports now have declaration documentation;
22 lacked it at the initial snapshot. Counts include re-exports, so they must not
be summed as unique APIs. The testing libraries are counted separately.

This metric checks presence, not usefulness or correctness. It does not count all
constructors, fields, methods, inherited members or platform branches. It is not a
replacement for API fidelity or native acceptance.

| Library | Exported names | Without declaration docs |
| --- | ---: | ---: |
| `packages/natively/lib/natively.dart` | 251 | 0 |
| `packages/natively/lib/testing.dart` | 5 | 0 |
| `packages/natively_cli/lib/natively_cli.dart` | 34 | 2 |
| `packages/natively_engine/lib/natively_engine.dart` | 13 | 1 |
| `packages/natively_ffi/lib/natively_ffi.dart` | 45 | 7 |
| `packages/natively_foundation/lib/natively_foundation.dart` | 33 | 0 |
| `packages/natively_framework/lib/natively_framework.dart` | 19 | 0 |
| `packages/natively_geometry/lib/natively_geometry.dart` | 14 | 0 |
| `packages/natively_layout/lib/natively_layout.dart` | 63 | 0 |
| `packages/natively_native_model/lib/natively_native_model.dart` | 67 | 5 |
| `packages/natively_plugins/lib/natively_plugins.dart` | 0 | 0 |
| `packages/natively_runtime/lib/natively_runtime.dart` | 3 | 0 |
| `packages/natively_widgets/lib/natively_widgets.dart` | 255 | 17 |
| `packages/natively_widgets/lib/testing.dart` | 1 | 0 |

## Exact remaining declaration gaps

These are internal-package exports, not missing canonical application exports.
They remain documentation work; no unsupported classification is inferred.
- `packages/natively_widgets/lib/natively_widgets.dart`: `AutofillClient`, `AutofillContextAction`, `AutofillGroup`, `AutofillGroupState`, `FormFieldBuilder`, `FormFieldErrorBuilder`, `FormFieldSetter`, `FormFieldState`, `FormFieldValidator`, `FormState`, `NativeControlElement`, `NavigationFailure`, `TextFormField`, `TextInputFormatFunction`, `associateNavigationContentFailure`, `describeNavigationContentFailure`, `isReportedNavigationFailure`.
- `packages/natively_native_model/lib/natively_native_model.dart`: `NativeNavigationAction`, `NativeNavigationEditKind`, `NativeNavigationEventKind`, `NativeNavigationPhase`, `NavigationOutcome`.
- `packages/natively_cli/lib/natively_cli.dart`: `RuntimeProgressCallback`, `RuntimeProgressEvent`.
- `packages/natively_ffi/lib/natively_ffi.dart`: `NativeMeasureTextWithDiagnosticsFn`, `NativeParagraphRequest`, `NativeParagraphResult`, `NativeProgressIndicatorRequest`, `NativePublicationCodec`, `NativeSetLazyRangePreparer`, `NativelyMeasurementProtocol`.
- `packages/natively_engine/lib/natively_engine.dart`: `FrameworkFlushFailure`.

## Remaining member, guide and verification gaps

- Member-level completeness remains open. The initial generated index found large
  gaps in IconButton, ButtonStyle, TextButton, TextInputType, AppBar, Image, Icon,
  Theme/ThemeData and controller properties. Catalogued icon constants dominate raw
  counts (8,825 Icons entries without descriptions); replacing that with repeated
  boilerplate would not improve the developer contract. Per-member defaults and
  availability still need semantic review, not automatic comment insertion.
- Foundation/framework/geometry/layout having zero missing top-level comments does
  not establish exhaustive contract coverage. Their public-member docs and older
  broad compatibility statements were not all re-audited in this pass.
- The guide intentionally reuses normative documents for state/layout/scrolling,
  input, images and themes. Dedicated application recipes covering controller
  disposal/replacement, keyboard/inset composition, async image errors, stateful
  list identity and complete routing failure/recovery remain useful follow-up work.
- Existing acceptance apps are linked, not certified as entirely public examples.
  Some use internal/test APIs. Only the two new guide snippets and the README
  startup snippet were independently analyzed here; all historical fenced examples
  across task reports and ADRs were not compiled.
- The complete repository analysis is not green: 41 findings (two unused variables
  in the counter icon example and 39 infos in existing examples, tests and barrel
  ordering). [Exact output](repository-analysis.txt). These files/lines were not
  changed by this documentation task; no pre-task canonical full-analysis run was
  retained, so this is a scope observation rather than a clean baseline comparison.
- No device, simulator, emulator, native build, accessibility or older-OS acceptance
  run was performed. Documentation and Dart tests do not close those feature gates.
- Generated HTML was inspected for rendered text, signatures/links and example
  presence. Browser visual/accessibility inspection was not performed.

## API fidelity

Flutter API verified: yes, for the corrected Padding statement and the existing
widget-state/component-theme declarations inspected during documentation work.
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Source was read using `git show` from the
local Flutter object database, not the current checkout (which has a different
revision).

Sources inspected: `widgets/basic.dart` (complete Padding class),
`widgets/widget_state.dart`, `material/text_button_theme.dart`, and
`material/icon_button_theme.dart`. Existing native button shape/theme classifications
in API_FIDELITY and SUPPORTED_SURFACE remain unchanged. NativeApp, RouterDriver,
RouterConfiguration/Intent/Entry/Snapshot and native platform options are Natively
contracts; this report does not claim they implement Flutter MaterialApp/Router.

Intentional deviations: native rendering/interaction and admitted style subsets;
no general Dart-painted shape or universal native state emission; component themes
use the existing Natively inheritance contract. This documentation work neither
admits omitted Flutter methods nor completes an API-fidelity phase. Full baseline
member classification for every exported class remains outside this audit's
completion claim. The Padding constructor/property clarification is recorded in
API_FIDELITY without changing support status.

## Validation

Canonical executable: temporary standalone Dart 3.13.2. The default PATH Dart is
3.13.5 and was used only for the initial reference reconnaissance; final checks
below use 3.13.2.

- All 12 packages generated with `dart doc --validate-links`; affected packages
  regenerated after corrections. Final package builds have zero warnings/errors.
  See [dartdoc summary](dartdoc-summary.txt).
- 25 touched Dart source files: fatal-info analysis clean; format check changed
  zero files. [Scoped analysis](scoped-analysis.txt).
- Startup and router guide examples: analyzer clean using the workspace package
  configuration. These are compile checks, not native launch tests.
- 43 local Markdown paths/anchors checked across the developer index and edited
  guide/README entry points, with no failures. This is not an all-repository link scan.
- 33 focused bootstrap/error/theme-selection/router tests pass.
  [Output](focused-tests.txt).
- 173 native-theme/semantic-theme/icon-button-AppBar tests pass.
  [Output](style-tests.txt).
- Architecture validator: 12 packages, zero dependency violations.
- Generated application reference inspection checked NativeApp, runApp,
  RouterDriver, RouterConfiguration, AndroidAppBarStyle, IOSButtonCornerStyle and
  the package landing page. [Inspection assertions](generated-inspection.txt).

Reproduction from repository root, with exact Dart 3.13.2 on PATH:

```sh
dart --version
dart run docs/tasks/developer_documentation_audit_2026-11-20/inventory.dart \
  /tmp/natively-exports.json
dart doc --validate-links --output /tmp/natively-api packages/natively
dart test packages/natively/test/native_theme_selection_test.dart \
  packages/natively/test/build_error_runtime_test.dart \
  packages/natively_widgets/test/router_location_test.dart \
  packages/natively_widgets/test/router_policy_test.dart
dart test packages/natively_widgets/test/native_theme_test.dart \
  packages/natively_widgets/test/semantic_theme_test.dart \
  packages/natively_widgets/test/icon_button_app_bar_test.dart
dart run tool/verify_architecture.dart
```

No staging or commits. No new device or measurement artifacts. Temporary duplicate
reference trees and the downloaded SDK archive are removed after recording the
compact evidence; the final application reference is retained temporarily for review.
