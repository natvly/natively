# MenuItemButton styling — implemented 5 November 2026

**Verdict: the approved bounded experimental styling slice is implemented and
passes focused validation.** Updated Dart and native hosts must ship together.
This is not validation of a staged/exported commit or full menu/Phase 15 acceptance.
N1 remains pending and unimplemented. The dirty checkout contains concurrent work.

The owner explicitly approved **S1–S3**, replying “Approve S1–S3” to
`call_d44c12596ae243428897afd39df67267`. The [exact amendment](proposed-amendment.md)
records the contract. Earlier proposal-only results are preserved under `history/`.

The task attachment also confirms manual keyboard and VoiceOver worked
satisfactorily. This is **owner-confirmed acceptance**, without invented individual
observations, keyboard models, recordings or automated evidence. Those sequences
were not repeated. Earlier reports marking them outstanding remain historical.
Fresh styled VoiceOver/hardware-keyboard execution is not claimed.

## Public behavior

One parameter is added: `MenuItemButton.style: ButtonStyle?`. No ordinary button
menu property, new style class, CheckboxMenuButton style or SubmenuButton style is
introduced. Existing trigger callbacks continue to decide whether to call
`MenuController.open()`; null callbacks remain disabled.

| Explicit input | Android official Expressive row | UIKit UIAction row |
| --- | --- | --- |
| foregroundColor | Label color and image fallback | Image fallback only; native title color |
| backgroundColor | Native enabled/disabled container color | Intentional no-op |
| iconColor | Leading image tint | Leading image tint |
| textStyle | fontSize, fontWeight, fontStyle, fontFamily in native text slot | Intentional no-op |
| padding | Direction-resolved logical dp content padding | Intentional no-op |
| iconSize | Native leading-image slot size | Intentional no-op |
| TextStyle.color | Intentional no-op; use foregroundColor | Intentional no-op |
| overlayColor, minimumSize, fixedSize, maximumSize, alignment, iconAlignment, side, shape, visualDensity, tapTargetSize, enableFeedback | Intentional contextual no-ops | Intentional contextual no-ops |

Valid shared styles do not throw because UIKit cannot project them. Invalid values
still fail. Native feedback, row geometry outside these explicit inputs, semantics,
focus, placement, edge avoidance, animation and dismissal remain platform-owned.
Red is not interpreted as destructive intent.

Properties resolve with `{}` for enabled rows and `{WidgetState.disabled}` for
null-callback rows. Native transient press/focus states are not replayed through
Dart. Image precedence: `Icon.color`, style.iconColor, style.foregroundColor, native
default. Omission, a null field or null resolver result preserves native defaults.
Replace the style without that field, or set `style: null`, to clear it;
`ButtonStyle.copyWith(field: null)` retains its old value.

An open menu may keep its native visual snapshot. Reopening uses current style,
theme and direction. Current membership/enabled/callback authority is checked at
selection even when an old snapshot remains visible. Styling does not force
reopening. Checkbox state remains application-owned; nested command leaves can
have styles while their branch and checkbox rows remain native defaults.

Automatic overflow is separate: Android's AppCompat outer menu and UIKit's More
wrapper retain native appearance. A command callback reached through overflow can
open the application menu whose command leaves use this style. UIKit's accepted
More wrapper can require another activation; visible triggers still open directly.

## Runnable example and API fidelity

[examples/main.dart](examples/main.dart) is the complete application used for the
final light checks. It includes body icons/live avatars, AppBar leading/actions,
a disabled row, checkbox, nested command, current selection count, RTL, overflow,
and a normal control that clears the style to null. The example uses the actual
public exports and dedicated widget classes. It analyzes without issues inside
the generated application with its declared dependencies.

```dart
MenuItemButton(
  style: styled
      ? ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.disabled)
                ? const Color(0xff888888)
                : const Color(0xff8a1748),
          ),
          iconColor: const WidgetStatePropertyAll(Color(0xff2457a6)),
          padding: const WidgetStatePropertyAll(
            EdgeInsetsDirectional.fromSTEB(24, 10, 12, 10),
          ),
        )
      : null,
  onPressed: onProfile,
  child: const Text('Profile'),
)
```

Flutter API verified: the complete MenuItemButton constructor/properties,
styleFrom signature, ButtonStyle fields and WidgetState values are classified in
[api-audit.md](api-audit.md). Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviations: declaration-only
rows, bounded styles/no-ops, enabled/disabled snapshot resolution, native checked
and submenu presentation, no arbitrary Flutter row rendering or styleFrom helper.
Source audit is not a full styling oracle. The existing pinned oracle's one
ordinary-disabled/checked/disabled-row semantics case is reused; no new Flutter
row appearance parity is claimed. Test execution used Dart 3.13.5 and the installed
Flutter Zero 3.50.1/Dart 3.15 development runtime, not the pinned oracle SDK.

## Exact change inventory and ownership

Existing abstractions inspected:
- MenuItemButton, retained row Elements, MenuAnchor descriptor/selection validation.
- Shared ButtonStyle/TextStyle/WidgetStateProperty, Icon tint, direction resolution.
- Android NativelyNativeMenu parser/data and existing Expressive MenuRows presenter.
- UIKit NativelyNativeMenu parser/UIAction builder, retained button/menu slots.
- Existing capability context/export and pre-effect host validation.

Reason a new abstraction is necessary:
- No new architectural abstraction is needed. Internal immutable decoded-style
  records carry the approved data through existing owners.

Ownership analysis:
- Dart owns explicit style, application checked/enabled state and current callbacks.
- Natively owns validation, state/direction projection, association and current
  selection authority.
- Native platform owns row/popup layout, feedback, focus, accessibility, placement,
  motion, dismissal and active snapshot behavior.

Platform requirement being satisfied: provide explicit supported inputs to real
native rows while omissions restore their defaults.
Why existing ownership is insufficient: ownership is sufficient; only the bounded
row payload and compatibility negotiation needed extension.

| File/owner | Styling-owned change |
| --- | --- |
| packages/natively_widgets/lib/src/native_menu.dart | style parameter/Dartdoc, validation/resolution, descriptor4 and known capability4 |
| packages/natively_widgets/test/app_bar_native_menu_test.dart | Explicit/stateful/nested/no-op/clearing/identity/capability regressions; existing assertions retained |
| native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt | Exact4 parser, immutable row style, public Expressive row inputs/defaults |
| native/android/tests/NativeMenuTest.kt | Valid/invalid4, legacy descriptors, clearing and unchanged native ownership checks |
| native/android/src/main/cpp/natively_android_jni.cpp; native/android/include/natively_android.h | Capability4 export/documentation only |
| native/ios/Sources/NativelyIos/NativelyIosHost+Validation.swift | Exact4 validation, accepted no-op data and existing image tint projection; known4 checks |
| native/ios/Sources/NativelyIos/NativelyIosHost.swift; NativelyMeasurementHost.swift; native/ios/include/natively_ios.h | Known/exported capability4 on admitted runtimes; documentation |
| native/ios/Tests/NativelyIosTests/NativeMenuTests.swift | Exact4 validation, image tint/no-ops and clearing regressions |
| packages/natively_ffi/test/configured_button_measurement_wire_test.dart | Capability4 round trip in unchanged measurement record |
| docs/NATIVE_MENUS.md, SUPPORTED_SURFACE.md, PLATFORM_CAPABILITIES.md, FFI_ABI.md, NATIVE_HOSTS.md, API_FIDELITY.md, ROADMAP.md, ADR-0047 | Approved contract/classification and acceptance provenance |
| This task directory | Complete audit, amendment, runnable fixture, independent references, compact evidence, commands and manifests |

This table identifies **owned hunks**, not ownership of every change in those dirty
files. No new package/dependency, compiler, SDK, source registration, C signature,
mutation opcode, measurement layout or navigation protocol is introduced by styling.
The existing approved Compose Material3 1.5.0-beta02/compile SDK37 configuration is
reused. Native hosts accept descriptors2/3/4; new Dart accepts known2/3/4 and requires
4 for any nonnull style, including empty/no-op styles. Unstyled declarations retain
2/3. Old Dart rejecting new capability4 is why hosts and Dart ship together.
Android24+/UIKit17.4+ admission is unchanged; older UIKit exports0, not inert actions.

## Corrected baseline and tested snapshot

The external sealed candidate is
`/Users/binemmanuel/.codex/tmp/natively-menu-candidate-20261105`, snapshot
`2c108f27c461edc5f317121ac51244bc0e68074bb19bbd40b0442fb3422cf051`.
Its required manual-iPhone supplemental correction snapshot is
`622332fc09130bdf482319f86a1a22dd3d8df81a20e348d024a758a4a8b74040`;
patch SHA256 `b0b1ca2256042200e8771260b8200b767509d93fd53a619a096a9b18c60b517a`.
The grouped-search-action and retained avatar-to-icon corrections in
NativelyAppBarSearch.swift/NativelyIosHost.swift and their Search/Navigation tests
are present. The fresh 60-test UIKit run includes them. This continuation did not
change that external sealed bundle or supplemental patch.

The concurrent Android host extraction is **not styling-owned**. Its current host
source matches the source copied into the isolated build. The
[136-file comparison](checks/tested-source-manifest.json) records 134 identical
runtime/source files. Two bounded differences are retained as diffs: JNI's four
fixture package-name exports (Counter to bodymenu), and native_menu.dart formatting
only. Current formatted Dart is covered by the final 52 tests. This is not proof
of an independently exported commit or of all concurrent checkout contents.

## Fresh validation and reused evidence

| Check | Result and scope |
| --- | --- |
| Dart menu + button-state regressions | **52 pass**, current checkout; explicit styles, disabled resolution, callback replacement, clearing, no-ops, retained identity, legacy capability rejection and existing lifecycle cases |
| Widgets analysis / generated runnable example analysis | **No issues** |
| Scoped Dart formatting | **4 files, 0 changed** |
| FFI focused configured-button/menu/body-measurement tests | **27 pass**, unchanged transport records with capability4 |
| Android native menu tests / isolated APK build | **8 pass**, offline Gradle build succeeds with copied current host extraction |
| UIKit native tests on approved iOS26.4 | **60 pass**: 5 menu, 3 availability, 20 search, 32 navigation |
| Generated application builds | Android debug APK and iOS simulator app succeed |
| UIKit actual application + independent reference | Light, dark RTL, accessibility XXXL RTL: six matched contexts pass; body icon/avatar and AppBar leading/action each select once, disabled rows inactive, nested leaf works, checkbox and clearing/reopen work. Final ClipOval light rerun and overflow follow-up pass |
| Android actual application + independent Expressive reference | Light, dark RTL, Activity-local fontScale1.8; body/leading/action/live-avatar input, disabled tap, submenu, checked state, clearing/reopen and Back dismissal inspected; overflow command selection advances application count once |
| Earlier overlaps/R1R2/reload/restart/fitting/positioning | **Reused unchanged evidence**, not rerun; [five eligible overlap sequences and native keyboard comparison](../implementation/remaining-acceptance-2026-11-05/eligible-overlap-keyboard.md) remain intact |
| UIKit keyboard/VoiceOver | **Owner-confirmed satisfactory**, not newly automated and not inferred per-case observations |

The first new Dart regression failed before style existed (`dart-red.log`); final
regressions pass. Native parsers reject malformed/unknown/out-of-range style payloads
before effects; clear/style-null restores native projection. Tests protect disabled
and removed rows from old actions. Application counts demonstrate actual selections
once; deterministic lifecycle tests, rather than a new overlap timing claim, cover
callback replacement/removal and retained updates.

## Inspected native evidence

Comparisons show **Natively left / independent native reference right**. Labels,
row inputs, native theme/direction and scale settings match. Reference anchor
buttons have different content/context, so these compare **menu rows**, not equal
anchor placement or trigger geometry. Placement remains native-owned.

- [UIKit light comparison](evidence/ios-light-comparison.png): native text/background/
  padding/size remain unchanged despite Android style inputs; blue image tint only.
- [Android dark RTL comparison](evidence/android-dark-rtl-comparison.png): red bold
  text, blue icon, pink container and directional padding use the official row.
- [Android larger-text comparison](evidence/android-large-comparison.png): matching
  Activity-local fontScale1.8, native wrapping/row sizing; no global setting changed.
- [UIKit application motion](evidence/ios-application-motion.mp4) /
  [independent reference motion](evidence/ios-reference-motion.mp4).
- [Android application motion](evidence/android-application-motion.mp4) /
  [independent reference motion](evidence/android-reference-motion.mp4).
- [Cleared UIKit](evidence/ios-application-cleared.png),
  [cleared Android](evidence/android-cleared-checked.png),
  [UIKit submenu](evidence/ios-application-submenu.png),
  [Android submenu](evidence/android-submenu.png), and native overflow
  [outer container](evidence/android-overflow-container.png) /
  [styled application menu](evidence/android-overflow-styled.png).

Idle, opening, open, selection and dismissed frames were inspected from actual
captures; comparisons are compositions of those captures, not generated UI.
[Evidence manifest](evidence/manifest.json) retains exact source/capture identities.
Raw xcresults/video/build outputs stay in the isolated external area; compact
selected captures/logs/reference sources are retained here. Commands and limits
are in [reproduction.md](reproduction.md).

## Failures, exclusions and limits

- An Android emulator process crashed with SIGSEGV in its HangDetector worker.
  The [diagnostic summary](checks/android-emulator-crash-summary.json) identifies
  the host incident. The same existing emulator was recovered without creating a
  device or changing another automation endpoint; isolated app checks then passed.
- Initial Activity font-scale fixture configuration ran after resources were used;
  corrected attachBaseContext configuration builds and runs. This was fixture
  setup, not a menu source defect. Wrong-working-directory build/format attempts
  remain as failed logs. Top-level docs example analysis reported package-dependency
  lint info; analysis in the generated app's real dependency context passes.
- The first UIKit overflow driver looked for a button where the native wrapper is
  an XCUI menuItem. Its failed log is preserved; the corrected public query passes.
  That driver correction does not alter production presentation.
- Earlier dark/larger UIKit and transition captures use a square-decorated avatar
  fixture; only menu-row appearance/motion is accepted from them. Final light
  fixture uses existing ClipOval and passes all four triggers. Misconfigured early
  Android theme captures are excluded; selected RTL captures are from a fresh launch.
- Large text uses bounded public app/reference overrides, not a global device setting.
  UIKit keeps its native menu sizing in both references; no systemwide AX-size claim.
- iOS16–17.3 remains outside initial menu admission and unexecuted. No runtime was
  downloaded and no phone was operated for styling. No full pinned Flutter styling
  rendering conformance, fresh styled screen-reader traversal, release-size/startup/
  memory measurement or complete supported-runtime sweep is claimed. The debug APK
  size is not a comparable release-size measurement. Earlier costs remain historical.
- Phase15 and N1 remain open/pending respectively. This bounded experimental result
  does not settle unrelated menu/public API admissions or validate the whole dirty
  checkout for commit.

The user Xcode project and Git index retain their starting hashes. The protected
Counter icon example changed concurrently at20:25:38 after the earlier successful
hash check; this continuation did not edit or restore it. Both hashes are retained
in source-provenance.json. Sample/signing/concurrent changes are excluded from
this task's inventory. No staging, commits, pushes, Python, cross-chat messages, new devices or
phone operations occurred. Full build outputs, signing material, raw xcresults,
emulator diagnostics and disposable apps are not proposed source inventory.
