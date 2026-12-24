# Public member and export audit

The [residual triage](residual-audit.md) follows up on all 222 gaps from this
snapshot and records the current member counts.

This pass followed the [declaration audit](README.md). It used the canonical
application barrel for reachability and the supported-surface record, owning
implementation, existing tests and active guides for behavior. The source
edits are documentation comments. The guide records the current import gap.
The working tree also contains concurrent framework changes.

## Inventory

[member-coverage.tsv](member-coverage.tsv) is the compact count and gap index
for each canonical export. The [inventory tool](inventory.dart) enumerates
all 14 barrels, including separate testing libraries, with Dart analyzer
export resolution. Member output includes constructors, properties, enum
values, methods, functions, typedef callback signatures and parameter types,
requiredness and declared defaults. Members carry their defining source.
Field and super formals reference documented backing fields when the analyzer
can trace them. The report keeps inherited declarations and override comment
candidates visible without copying the owning documentation.

From the repository root with Dart 3.13.2:

```sh
dart run docs/tasks/developer_documentation_audit_2026-11-20/inventory.dart \
  /tmp/natively-final-member-inventory.json --members
```

The full JSON includes generated icon symbols, repeated re-exports and
inherited slots. Regenerate it from source. The counts track comment presence
and ancestor candidates. A missing member comment can still have a contract
in the class, field or constructor documentation. Inferred defaults,
constructor prose and the applicability of inherited comments require
source review. Core Object members and compiler-generated enum machinery are
outside the count. The inherited rows identify defining declarations and
preserve their signatures before generic substitution on each subtype.

The canonical library has 251 exports and 2,701 member slots outside the
generated icon catalogs. Of those slots, 1,975 have a declaration comment,
504 have an ancestor comment candidate, and 222 have neither. The inventory
records 2,167 constructor, method, function and typedef parameter slots.
The [validation record](member-validation.txt) also lists the 20 remaining
top-level documentation gaps in contributor barrels.

## Material documentation corrections

| Surface | Clarified contract |
| --- | --- |
| App startup and routing | Initial route factory, application-owned route definitions, typed results, committed versus pending locations, the asynchronous guard path and policy failures |
| NavigationBar and NavigationShell | Enabled activation, application selection versus UIKit standalone selection, retained keyed branches, programmatic selection and scoped Material fallback |
| Scaffold and AppBar | Remaining insets, keyboard resize, native action and title placement, direct collapse constraints and the invalid non-null leading width |
| AppBarSearch and menus | Controller attachment, native acceptance and completion, current callback delivery, disabled commands and checked state ownership |
| Buttons and styles | Enabled and selected defaults, caller ownership of focus and style state, button styles and density constraints, older iOS glass fallback, explicit native overrides |
| Themes, text and images | Theme fallback and color roles, paragraph ownership and text scaling, asynchronous image frames, failure observer, retry identity and replacement semantics |
| Focus, editing, forms and autofill | Programmatic controller value, pending focus cancellation, form validation and registration, controller lifetime, native autofill context and formatter input values |
| Structural scrolling | Scrollbar controller identity and attachment ownership |

## Audience and reachability

The canonical barrel is the app entry point. App developers also use the
documented CLI commands and project configuration. The CLI Dart barrel
supports repository tooling, including the runtime progress event and callback.
The `testing.dart` barrels contain harness hooks. Runtime, engine, FFI and
native model exports are repository integration contracts. Foundation,
framework, geometry, layout and widgets have contributor barrels and selected
re-exports for apps. Consult the admitted API in each domain before adopting a
low-level extension. The currently empty plugins barrel is reserved for its
future gate. See [module boundaries](../../MODULE_BOUNDARIES.md#third-party-package-boundaries)
and [package ecosystem](../../PACKAGE_ECOSYSTEM.md#public-dependency-rule).

Canonical visibility includes integration-facing names. Examples include
`FfiMeasurementService`, `IntrinsicMeasurementService`, its cached wrapper,
`MeasurementCache`, `MeasurementRequest`, `MeasurementResult` and
`ClipboardPlatformService`. The guide uses the public widget and clipboard
entry points. Framework lifecycle and inherited dependency APIs retain their
documented extension role. Internal methods exposed on those classes, such
as Element build failure recovery and TextField native property generation,
are integration hooks. Their presence in a generated page does not change
the admitted extension surface.

Widget-barrel names absent from the app barrel are grouped below by their
actual consumption.

| Audience or use | Names |
| --- | --- |
| Specified app APIs missing canonical exports | The 14 names listed below |
| Callback names used in app-facing signatures | `ChildIndexGetter`, `IndexedWidgetBuilder`, `NullableIndexedWidgetBuilder`, `VoidCallback`. Apps can supply matching functions or closures through the canonical widgets. |
| Related callback names for the omitted form and formatter declarations | `FormFieldBuilder`, `FormFieldErrorBuilder`, `FormFieldSetter`, `FormFieldValidator`, `TextInputFormatFunction`. Keep these in view during export review. |
| Widget implementation and host integration | `AutofillClient`, `FlexParentData`, `FocusClient`, `GridViewportStrategy`, `IconResource`, `LayoutElement`, `LazyScrollView`, `LazyScrollViewElement`, `LazyViewportStrategy`, `ListViewportStrategy`, `MultiChildLayoutElement`, `MultiChildLayoutWidget`, `NativeControlElement`, `NativeControlRoot`, `NativeControlRootElement`, `NavigationIngressScope`, `ParentDataElement`, `ParentDataWidget`, `SingleChildLayoutElement`, `SingleChildLayoutWidget`, `SingleChildScrollViewElement`, `StackElement` |
| Repository helpers and diagnostics | `NavigationFailure`, `abandonFailedStagedNavigator`, `associateNavigationContentFailure`, `curveFromWireId`, `curveToWireId`, `describeNavigationContentFailure`, `isReportedNavigationFailure`, `maxNativeScrollAnimationDurationMicros`, `nativeClipBehaviorValue`, `snapshotToMediaQueryData`, `validateBackgroundBlendMode`, `validateClipBehavior`. A navigation failure can reach the caller of a public operation. Its internal class name is absent from the canonical import. |

### API export finding

The [Phase 13 text input specification](../../SUPPORTED_SURFACE.md#phase-13-native-text-input)
labels the following declarations experimental. Each resolves in the widget
barrel and is absent from the [application barrel](../../../packages/natively/lib/natively.dart)
in the recorded snapshot.

| Specified contract | Missing names |
| --- | --- |
| Forms and validation | `Form`, `FormState`, `FormField<T>`, `FormFieldState<T>`, `TextFormField`, `AutovalidateMode` |
| Autofill | `AutofillGroup`, `AutofillGroupState`, `AutofillContextAction`, `AutofillHints` |
| Input formatting | `TextInputFormatter`, `FilteringTextInputFormatter`, `LengthLimitingTextInputFormatter`, `MaxLengthEnforcement` |

The [API fidelity record](../../API_FIDELITY.md) defines the admitted hint
subset and formatter contracts. The application guide flags actual reachability.
Resolved in 0.2.0-beta.2. The public input export test covers all 14 names.

## Remaining scope

The compact index names members without direct or candidate ancestor comments.
The largest groups include native measurement integration, iOS appearance
enumerations and density values. Some common unnamed constructors obtain their
contract from class prose and parameter fields. Further work can improve
remaining public member descriptions, particularly router value accessors,
theme lookup/wrapping, style enums and layout/geometry member contracts. The
icon catalogs already encode their symbols in generated source. Material icon
fields have no individual prose, whereas SF Symbol entries carry per-symbol
documentation. Catalog counts include their constructors.

No Flutter compatibility classification or feature admission is changed by the
member pass. Pinned Flutter source was used to check the existing widget state
and color-scheme value meanings in addition to the prior audit. Complete
classification of Flutter-only parameters remains governed by the existing API
fidelity records. Deferred features and intentional omissions stay recorded
there and in the supported-surface document.

All eight Dart blocks in the current developer, NavigationBar, sheets, menus
and circular progress guides were checked using the app import. Complete
entry points were analyzed verbatim. Contextual fragments were placed inside
typed widget builds with minimal application placeholders. Historical ADRs,
task reports and acceptance apps were outside the snippet check. Native
presentation and device acceptance were outside the documentation validation.

[Member validation evidence](member-validation.txt)
