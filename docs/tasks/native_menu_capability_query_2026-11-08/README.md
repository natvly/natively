# Native menu availability query

Status: owner-approved and implemented, 8 November 2026. The later separately
approved native action-sheet amendment extends iOS16–17.3 base availability on
matched capability6 hosts. N1 remains unimplemented. [Current fallback contract](FALLBACK_DECISION.md).

## Exact public change

`static bool MenuAnchor.isSupported(BuildContext context)` is an experimental
**Natively extension**, not a Flutter API. It answers whether the nearest native
root admits a flat native MenuAnchor declaration: Android with known menu protocol
2–5, iOS 17.4+ with known menu protocol 2–5, or iOS 16–17.3 with matched
capability6 for flat unstyled text actions. Missing roots, unsupported platforms,
missing/unknown capabilities and incompatible runtime combinations return false. An OS version alone never
upgrades a host. The method is read-only and creates no controller or native view.

This base query does not promise body hosting, hierarchy, styled/destructive rows,
or arbitrary trigger composition. Those retain their existing specific admission
checks. Chat uses a flat unstyled AppBar menu and an ordinary existing IconButton.
Ordinary AppBar button-hosting requirements still apply independently to either
its menu trigger or its fallback button; they are not menu availability policy.

Application usage (generic unsupported-host handling; Chat no longer substitutes a full-page menu):

```dart
if (!MenuAnchor.isSupported(context)) {
  return IconButton(
    onPressed: showUnavailableMessage,

    icon: const Icon.adaptive(
      material: Icons.call_outlined,
      sfSymbol: SFSymbols.phone,
    ),
  );
}

return MenuAnchor(
  menuChildren: menuActions,
  builder: (_, controller, _) => IconButton(
    onPressed: controller.open,

    icon: const Icon.adaptive(
      material: Icons.call_outlined,
      sfSymbol: SFSymbols.phone,
    ),
  ),
);
```

## Existing owners and implementation

Existing abstractions inspected:
- `_requireMenuCapability` and `_MenuAnchorScopeElement` in
  `packages/natively_widgets/lib/src/native_menu.dart`.
- The root's immutable configured-button measurement/capability snapshot.
- Public exports in `natively` and `natively_widgets`; no public semantic menu
  availability query exists.
- ADR-0047, PLATFORM_CAPABILITIES, NATIVE_MENUS and the complete pinned MenuAnchor
  audit linked from API_FIDELITY.

Reason a new abstraction is necessary: none. Extend the existing MenuAnchor owner
with one query and share its existing runtime/protocol predicate with validation.
Root lookup remains framework-internal. The query itself adds no service,
transport, notification, polling or subscription. The separately approved
capability6/fallback presenter now reuses the existing native menu owner.

Ownership: the framework interprets host support; the application chooses a useful
alternative; UIKit/Android retain menu presentation, interaction and dismissal.
The nearest root snapshot is read at build time, just as declaration validation
does today. This proposal does not introduce mutable capability negotiation.

ADR-0047's accepted amendment replaces the instruction requiring applications to
inspect the root measurement snapshot with this semantic query.
Unsupported declarations still reject before effects. No menu constructor,
MenuController behavior, IconButton callback or existing availability is changed.

## Acceptance and API fidelity

Fresh query/validation agreement tests cover Android and iOS 16.7/17.3/17.4/18,
missing/unconfigured roots, clearing the host snapshot, and
missing/0/1/2/3/4/5/unknown protocols. Invalid platforms are rejected at root ingress;
they cannot become a valid query context. Existing stricter
body/hierarchy/style/destructive tests remain green. ChatOptions is mounted on
protocol0/2/5 hosts; its fallback versus three-action menu is verified. A source
boundary regression rejects internal imports, Element traversal and numeric
platform/version checks in ChatOptions. The current phone icon and commented
alternatives remain unchanged. Actual native fallback-page action execution is
reused from the existing Chat evidence; these new tests do not execute UIKit menus.

Flutter API verified: the complete existing MenuAnchor/MenuController audit in
`docs/tasks/app_bar_native_menu_2026-11-03/api-compatibility-review-2026-11-04/`
remains applicable; this static query is absent from Flutter and is
explicitly a Natively extension. Baseline: Flutter 3.47.2 / Dart 3.13.2. The complete
audit was repeated against the pinned local source before implementation. No
Flutter conformance claim is made for this query. Old-runtime availability tests are deterministic
host-snapshot tests, not claims of physical iOS 17.3 execution.

Owner approval explicitly admits this member and the bounded ADR-0047 amendment.
The initial query correction added no native/protocol change. The later approved
action-sheet amendment is documented separately in FALLBACK_DECISION.md.

## Initial query validation and reproduction — historical scope

Run from the repository root:

```sh
dart test packages/natively_widgets/test/app_bar_native_menu_test.dart \
  test/unit/chat_example_identity_test.dart \
  test/unit/chat_example_boundaries_test.dart
```

Result: **81 tests passed**, including the full existing menu suite and Chat
identity/lazy/draft/theme regressions. The initial red run failed because the
public query did not exist. Logs: `/tmp/menu-query-before.log`,
`/tmp/menu-query-after.log` (58 menu tests), and
`/tmp/menu-query-regressions.log` (combined 81 tests). Host-snapshot matrices are
deterministic framework checks, not device execution on older iOS runtimes.

Focused analysis reports only the preserved unused import supporting the owner's
commented call-icon alternative. No other diagnostics remain. The source was
formatted and visually reviewed. [Archived logs and source snapshots](evidence/PROVENANCE.json)
record exact hashes; they do not replace historical evidence ledgers.

Changed source/tests:
- `packages/natively_widgets/lib/src/native_menu.dart`
- `examples/chat/lib/features/chat/presentation/widgets/chat_options.dart`
- `packages/natively_widgets/test/app_bar_native_menu_test.dart`
- `test/unit/chat_example_identity_test.dart`
- `test/unit/chat_example_boundaries_test.dart`

Changed contracts/reports: this README, ADR-0047, NATIVE_MENUS, API_FIDELITY,
SUPPORTED_SURFACE and the Chat continuation/checklist. Existing historical
fallback examples and evidence checksums are retained without rewriting them.

## Earlier integrated checks — 8 November, before action-sheet amendment

The combined scrolling/Chat/menu run now passes **118 tests**. Actual Android
Chat opens the native three-action menu through the public query; the inspected
screenshot and recording are included in the [Chat after ledger](../chat_example_2026-11-07/evidence/oldest-boundary-after/PROVENANCE.json).
The fallback remains covered by host-snapshot tests and reused earlier application
evidence; no fresh older-iOS device execution is claimed. Focused formatting
passes. Analysis still reports only the preserved owner import beside the
commented call-icon alternative. The earlier 81-test logs and checksums above
remain historical evidence unchanged.

## Current action-sheet integration

The earlier fallback-page example and test counts above describe the original
query implementation; their archived evidence and checksums remain unchanged.
The page substitute is now removed from Chat. Chat uses the flat anchor on matched
hosts; callers needing an incompatible-host alternative can still use the public
query. Capability6 supports base flat unstyled actions only, including disabled
and destructive roles; checked/icon/hierarchy/style declarations reject. No
semantic flattening is performed. The complete API audit remains applicable
because the fallback adds no constructor or Flutter-shaped method.

Fresh combined validation passes158 Dart tests and12 native menu/availability
tests. Focused analysis is clean after removing the now-unused import of the
commented composed-call alternative; the current single-phone widget and the
commented composition are preserved. Actual older-runtime execution remains open.
[Exact current implementation, checks and prerequisite](FALLBACK_DECISION.md).
