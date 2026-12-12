# Destructive menu actions — 6 November 2026

DSTR1–DSTR3 is explicitly approved by the owner, with exact provenance in the
[amendment](proposed-amendment.md). Implementation extends existing menu owners.
`MenuItemButton.destructive` is **experimental and Natively-specific**, not Flutter
API. Default false, no inference, confirmation or callback change. This continuation
also preserves/completes the [ordinary-button styling corrections](../variants-2026-11-06/README.md).
N1 remains pending/unimplemented; Phase15 remains open.

## Implementation and ownership

The previous descriptor could carry colors but no destructive intent. Color cannot
stand in for an action attribute. The existing command declaration now has a bool;
the existing serializer emits version5 only when some recursive command is true.
Strict native parsers require the boolean on every version5 row, reject true on
checked rows/branches, and preserve version2/3/4 behavior. Current hosts advertise5
(Android; UIKit17.4+), zero on earlier UIKit. Capability5 includes existing2/3/4.
No C ABI/event/mutation/measurement shape, dependency, presenter or lifecycle change.

UIKit adds `.destructive` to its existing UIAction attributes, unioned with
`.disabled`. It owns title color, feedback/accessibility and menu behavior. Existing
explicit image tint stays on public alwaysOriginal UIImage. Android's official
Expressive component has **no destructive role**: enabled label/icon fallback uses
current `MaterialTheme.colorScheme.error` through public MenuItemColors/Icon tint.
Disabled defaults remain native unless an admitted resolved style overrides them.
Image priority: Icon.color > style.iconColor > foregroundColor > enabled destructive
fallback > native default. Android foreground overrides label fallback; UIKit title
foreground remains a documented no-op. No hard-coded semantic red or custom rows.
False/clearing restores ordinary appearance on next opening; open menus may retain
native snapshots. Current membership/enabled/callback validation remains authority.

Existing abstractions inspected:
- MenuItemButton, MenuAnchor descriptor/row/style resolution and selection validation.
- NativelyNativeMenu parser/Row/MenuRows and official Compose Expressive presenter.
- NativelyIosHost+Validation parser/UIAction factory; direct UIButton menu lifecycle.
- Existing capability context/transport and strict descriptor/native availability tests.
Reason a new abstraction is necessary: none. Existing owners are extended only.

Ownership analysis:
- Dart owns explicit intent, style inputs, enabled membership and current callbacks.
- Natively owns declaration validation, association, capability/schema and projection.
- Native platform owns themes/defaults, rendering, feedback, focus, accessibility,
  positioning, motion, selection and dismissal.
Platform requirement being satisfied: UIAction has a native destructive attribute;
Compose exposes theme colors, not a semantic role. Both need explicit application intent.
Why existing ownership is insufficient: it is sufficient; only the declaration/wire
lacked the intent. No new synchronization owner, timer, retry or input emulation.

## API fidelity

Flutter API verified: complete MenuItemButton constructor/public properties/methods
in the [accepted S1 audit](../../app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md), reused without reclassifying its17 constructor entries.
Flutter baseline:3.47.2/Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: destructive is explicitly a Natively extension; native row
visuals/styling projections/snapshots remain bounded as documented. It does not belong
in IOSButtonStyle, which configures buttons rather than cross-platform menu actions.
The [complete runnable minimal example](examples/delete.dart) includes enabled and
disabled Delete; [the actual application fixture](examples/main.dart) exercises four
retained modes, icons/live avatars, AppBar/body and recursive commands. Ordinary
buttons have no nativeMenu/destructive property; null callbacks remain disabled.

## Inventory and provenance

Production owners: `packages/natively_widgets/lib/src/native_menu.dart` declaration,
capability validation and recursive descriptor; Android `NativelyNativeMenu.kt` parser
and existing row color projection; `natively_android_jni.cpp` capability return;
UIKit `NativelyIosHost+Validation.swift` parser/action attributes,
`NativelyIosHost.swift` capability guard, `NativelyMeasurementHost.swift` capability
return. Existing `nativeMenu` button API is not restored.

Regressions: `app_bar_native_menu_test.dart`, `NativeMenuTest.kt`, `NativeMenuTests.swift`,
`MenuAvailabilityTests.swift`, `configured_button_measurement_wire_test.dart`.
Documentation: ADR0047 approved amendment, NATIVE_MENUS, SUPPORTED_SURFACE,
PLATFORM_CAPABILITIES, FFI_ABI, API_FIDELITY, current availability example and this report.
Ordinary styling hunks/tests are inventoried separately; whole dirty-file diffs are
not this task's ownership. Concurrent Android extraction is included byte-for-byte
in the built source comparison, not silently excluded from the validation snapshot.

Exact commands: [reproduce](reproduce.md). Compact native originals/contact sheets,
input logs/results, source/artifact checksums and parser/test summaries are retained
here; complete binaries, result bundles and caches remain in
`/Users/binemmanuel/.codex/tmp/natively-menu-destructive-20261106`.
Counter/sample/Xcode/signing, concurrent styling/symbol/navigation files are excluded.
No production project/signing changes, dependency/toolchain upgrades, staging,
commits, pushes, cross-chat communication, new devices or phone operations.

## Historical failures and boundaries

The test-first Dart/native compile failures show the new field was absent; they
are **not** claimed as failing runtime assertions. Initial application builds failed
on a task-only VoidCallback import and passed after replacing the fixture type with
`void Function()`. Initial Android input inspected an enabled child TextView instead
of the disabled native row ancestor; XML confirmed the disabled parent. Only that
driver assertion changed. Full old logs remain. Broad disposable `lib` analysis
found inherited Counter/navigation entrypoints unrelated to the standalone fixture;
the focused main/minimal-example analysis is the relevant check, with both retained.

Reused unchanged: seven pinned Flutter styling oracle cases; prior independent
TextButton and MenuItemButton state-color comparisons; accepted fitting/tonal,
single-background/glyph contrast, retained identity/current callback/teardown,
R1/R2 and five completed eligible-overlap sequences. None were repeated or labelled
fresh destructive accessibility evidence. Native tests exercise disabled/stale rows,
role clearing, styles and retained tokens; actual application input is a separate layer.

No iOS16–17.3 execution or admission; accepted initial menu availability is17.4+.
Fresh iOS26.4 only: the occupied27 Counter session stays untouched. Reused earlier27
captures do not validate this new role branch. Previous owner-confirmed XS VoiceOver observations remain as reported, without inventing per-case logs or fresh
role announcements. UIKit hardware-keyboard checks retain their outstanding status. This extension has no new physical accessibility/keyboard pass.
No full Phase15 or whole-checkout commit-readiness claim.

## Fresh verification and verdict

| Check | Result and exact retained evidence |
| --- | --- |
| Dart behavior | **380 pass**, five focused button/menu suites (`checks/dart-final.log`). After const-only test cleanup, **55 menu cases pass** again (`dart-menu-final-clean.log`). This later set includes the ordinary precedence matrix. |
| FFI/transport | **25 pass**, existing configured measurement/capability forwarding and menu-active wire checks (`transport.log`). Unknown capability6 stays unknown rather than silently mapped. |
| UIKit native | **44 pass**, menu/parser/availability and shared fitting/subtree suites (`native-summary.json`). Strict v2/3/4 compatibility plus v5 roles/attributes/current authority are checked. |
| Android native/build | **10 NativeMenuTest cases pass**, offline generated APK build succeeds (`android-native-tests.xml`, `android-build-tests-after.log`). Independent reference rebuild also succeeds. |
| Generated iOS integration | Separate application build succeeds (`ios-build-after.log`); **four XCTest application/reference cases pass**, iOS26.4 arm64 (`ios-input-summary.json`). |
| Actual UIKit input | Application light/dark each delivers **21 callbacks**, reference each20; four disabled taps per run deliver none. Four retained modes, AppBar leading icon/action live avatar, body icon/live avatar, root/submenu, reopening/clearing and avatar update are exercised through XCTest. |
| Actual Android input | Application light/dark each delivers **21 callbacks**, independent reference each8; four disabled taps per run deliver none (`android-input-results.json`). Reference covers root/submenu color/role, not all application trigger compositions. |
| Analysis/format | Focused library/tests and runnable main/minimal example analysis pass. Selected formatting passes; the earlier minimal-example format discrepancy and its corrected check are both retained. |
| Native visual comparison | All six [comparison sheets and originals](evidence/README.md) inspected: light/dark UIKit/Android, clearing and recursive commands. These establish role/color behavior; existing matched anchor/fitting evidence is reused. |

Source identity and artifact hashes are recorded in [source-manifest](source-manifest.json)
and [artifact-manifest](artifact-manifest.json). The built Kotlin/Swift/widget source
comparison, fixture-only JNI package substitutions and later Dart documentation-only
diff are retained separately. Test const cleanup changes no production behavior.
Selected retained checks include fresh failures as well as successes; caches, full
binaries, build folders and xcresult bundles are disposable local outputs rather
than proposed repository additions. Compact retained captures/logs are checksummed.

Verdict: **DSTR1–DSTR3 is implemented and validated within the experimental menu
contract**, together with both ordinary-button color corrections. No new dependency,
presenter or lifecycle mechanism was needed. The bounded styling work has no known
remaining confirmed defect in the executed matrix. A full menu/Phase15 acceptance
or whole-checkout commit-ready claim is not made: fresh new-branch iOS27 execution,
new destructive-role physical accessibility/hardware-keyboard evidence and any
still-open historical theme/runtime admission decisions remain explicitly unproven.
Menu runtime availability stays Android24+/UIKit17.4+; no iOS16–17.3 support is
silently added. N1 remains pending and unimplemented.
