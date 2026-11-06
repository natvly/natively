# MenuItemButton state colors — 5 November 2026

The requested state map already reaches both production presenters correctly.
No additional menu behavior correction was needed. Fresh application input and
independent native references establish this boundary:

| Requested override | Android Expressive menu | UIKit UIMenu/UIAction |
|---|---|---|
| Enabled foregroundColor | Label and image fallback red | Image fallback red; native title color |
| Disabled foregroundColor `0xFFEF9A9A` | Reddish label and image fallback | Reddish image; native gray disabled title |
| Separate state-resolved iconColor | Overrides image fallback, including disabled green | Same image precedence, including disabled green |
| Explicit leading Icon.color | Overrides iconColor and foregroundColor | Same |
| Clear style and explicit icon color | Native label/image defaults restored | Native label/image defaults restored |
| Disabled row activation | No callback; menu remains open | No callback; menu remains open |

UIKit's public UIAction/UICommand surface has no arbitrary title-color property.
Using an original-rendered tinted UIImage preserves the requested image color;
it does not restyle UIKit's title. The independent reference demonstrates the same
gray disabled title alongside the reddish icon. No private attributed-title key,
custom row, destructive-action substitution or native interaction emulation is
used. Official references: [UIAction](https://developer.apple.com/documentation/uikit/uiaction),
[UIImage.withTintColor](https://developer.apple.com/documentation/uikit/uiimage/withtintcolor(_:renderingmode:)),
and [Compose MenuItemColors](https://developer.android.com/reference/kotlin/androidx/compose/material3/MenuItemColors).
Android implementation/reference use the pinned official Material3
`1.5.0-beta02`, not an upgraded dependency.

## Resolution and existing ownership

Existing abstractions inspected:
- `packages/natively_widgets/lib/src/native_menu.dart`: `_row` around line 498,
  `_resolveMenuStyle` around line 663 and current-row `_select` around line 599.
- Existing native descriptor string/property transport and descriptor version 4;
  no new wire fields, capability or transport route.
- `native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt`,
  MenuRows around lines 200–266 and the existing resource tint path.
- `native/ios/Sources/NativelyIos/NativelyIosHost+Validation.swift`, menu parsing
  and UIAction construction around lines 547–684.

Reason a new abstraction is necessary: none. This follow-up adds regression
coverage and clarifies the already-approved S1–S3 contract beside the public API.

Ownership analysis:
- Dart owns application content, callbacks and the current enabled/disabled
  declaration. Style properties resolve against `{}` or `{WidgetState.disabled}`.
- Natively owns association, validation, current callback authority and projection.
  Image precedence is explicit Icon.color, iconColor, foregroundColor, native tint.
- Native platform owns rows, transient feedback, layout, focus, accessibility,
  opening/dismissal and any retained presentation snapshot.

Platform requirement being satisfied: explicit admitted colors must reach native
inputs without enabling disabled rows or taking over native transient states.
Why existing ownership is insufficient: it is sufficient; no additional owner or
synchronization is introduced.

Dart emits resolved ARGB foreground in `style.foregroundColor` and the final image
tint in `iconColor`. Android uses the current resolved foreground for the active
`textColor`/`disabledTextColor` input, with the native defaults for omitted fields.
UIKit applies tint to UIImage with `.alwaysOriginal` and separately applies
UIAction `.disabled`. Neither presenter makes color determine selectability.
Selection still resolves the retained token against current Dart rows/callbacks.

Open native menus may retain their snapshot. Enable/color updates and clearing
are guaranteed on subsequent opening; current callback validation still rejects
removed or now-disabled actions in an older snapshot. This follow-up does not
promise live repaint of an already-open UIKit menu.

## Exact requested example

```dart
MenuItemButton(
  onPressed: null,
  style: ButtonStyle(
    foregroundColor: WidgetStateProperty.fromMap({
      WidgetState.disabled: const Color(0xFFEF9A9A),
      WidgetState.any: Colors.red,
    }),
  ),
  leadingIcon: const Icon.adaptive(
    material: Icons.person,
    sfSymbol: SFSymbols.person,
  ),
  child: const Text('Export…'),
)
```

This row remains disabled. Android colors its label and image; UIKit colors its
image and retains its disabled title appearance. Supply `style.iconColor` to
override the image independently. Remove that property to restore foreground
fallback; clear `style` and explicit Icon.color to restore native defaults.

## Fresh checks

| Check | Result and evidence |
|---|---|
| Dart focused suite | 279 passed, including 50 menu tests; `checks/dart-focused-final.log` |
| Analysis / formatting | No issues; four touched Dart files already formatted |
| New Dart regression | Enabled → disabled → enabled, foreground fallback, separate disabled/enabled image colors, explicit Icon.color, clearing, retained anchor ID, replaced callbacks and rejected disabled old/current tokens; both platform descriptors and body/AppBar anchors |
| Android native | 9 NativeMenu tests passed offline; `checks/android-native-tests.xml` and build log |
| UIKit native | 6 NativeMenu tests passed on iOS26.4; public native image reference, disabled authority and clearing |
| iOS26.4 application + reference | Four actual-input tests passed: application/reference × light/dark. Each opens leading icon, action avatar, body icon and body avatar, taps disabled rows without action, selects once per open, enables/reopens/selects and clears/disables/reopens/selects. Six selections per case. |
| Android application + reference | Real adb taps in light/dark; disabled tap retains zero selections and an open menu, enabled red selects once, enabled former-disabled row selects once, cleared row selects once. Final counts 1 → 2 → 3 in all four flows; retained captures and `checks/android-visible-status.jsonl` independently read the visible counts. |

These new menu regressions pass the existing implementation. They are not labelled
failing-before tests. The ordinary-button font/tint/fitting defects and their
actual failing-before evidence remain in the parent report.

Inspected visuals:
- [Android application / independent Compose, light and dark](evidence/menu-android-comparison.png).
- [Android enabled transition and clearing](evidence/menu-android-transitions.png).
- [UIKit application / independent UIKit, light](evidence/menu-ios-light.png).
- [UIKit dark and clearing](evidence/menu-ios-dark-clear.png).

Original screenshots are retained alongside the sheets; sheets crop/scale only.
`evidence/ios26-attachments.json` identifies the original XCTest attachments.
References match row labels, resources, color inputs, enabled state and theme.
Their trigger locations/outer structural layout differ: these are menu row/color
comparisons, not whole-screen or trigger-geometry equivalence claims. The UIKit
reference uses a native person avatar symbol; the application uses live composed
avatar content. Avatar retention is covered separately by existing valid tests.

## Reproduction and provenance

Isolated root (`T`):
`/Users/binemmanuel/.codex/tmp/natively-menu-item-styling-20261105`.
No Counter/sample/Xcode files are needed. `examples/main-built.dart.txt` is the
actual application input; `examples/main.dart` is its formatted readable copy.
`reference/` retains independent public native references and input drivers.
The parent `native-reference/Control.xcodeproj` supplies the disposable driver
project; substitute this directory's AppDelegate.swift and ControlTests.swift in
a disposable copy. Use new result paths and only currently authorized targets.

From the framework's widgets package:

```sh
dart test test/text_button_projection_test.dart test/button_state_test.dart test/icon_button_app_bar_test.dart test/app_bar_native_menu_test.dart --reporter expanded
dart analyze lib/src/text_button.dart lib/src/native_menu.dart test/text_button_projection_test.dart test/app_bar_native_menu_test.dart
dart format --output=none --set-exit-if-changed lib/src/text_button.dart lib/src/native_menu.dart test/text_button_projection_test.dart test/app_bar_native_menu_test.dart
```

From `T/application/android`, after copying the current NativeMenuTest to its
existing test source set:

```sh
./gradlew --offline --no-daemon :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest :app:assembleDebug
```

From `T/native-ios`:

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath ../ios-tests-build -parallel-testing-enabled NO -only-testing:NativelyIosTests/NativeMenuTests -resultBundlePath ../state-colors-native-reproduction.xcresult
```

From `T`, after building/installing the separate application through the existing
Flutter Zero toolchain (see parent reproduction instructions):

```sh
xcodebuild build-for-testing -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO IPHONEOS_DEPLOYMENT_TARGET=26.0
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -resultBundlePath ../state-colors-input-reproduction.xcresult
adb -s emulator-5554 install -r application/build/app/outputs/apk/debug/app-debug.apk
```

Run the retained Ruby application/reference drivers using their recorded isolated
paths. Their short sleeps wait for screenshots/native settled input in test code;
no production delay, retry or animation modification is introduced. Activity-local
light/dark choices leave system settings and the other automation session intact.
OCR uses the retained public Vision script and selected-result screenshots; the
actual XCTest assertions and Android input logs are separate evidence.

`checks/build-inputs.json` identifies binaries and actual Dart source.
`checks/native-source-snapshot.json` verifies all 22 Kotlin and 15 Swift application
native source files against the current checkout, including the concurrent Android
host extraction. The copied native-unit Swift package differs in one unrelated
file: its measurement host predates the ordinary-button trait correction. Menu
parser/image tests do not exercise that fitting path. The parent report's 33 native
fitting/subtree tests and actual applications use the corrected measurement host.
Do not present the six menu units as validation of an entirely identical package.
The application's native_menu.dart differs from the current source only by
formatting and public documentation; no menu behavior changed in this follow-up.

The initial independent Android reference inherited an ActionBar theme; those
captures are excluded. The final reference explicitly uses the matching native
NoActionBar Expressive theme. An attempted install used the wrong output path and
failed; the final correct APK was installed before the retained reference flow.
Earlier launcher/old-reference frames are excluded. Historical failures remain in
the isolated directory; final build/input logs and original captures are retained
here. No failure was hidden by changing production code or disabling a test.

## API classification and remaining limits

Flutter API verified: MenuItemButton.style, ButtonStyle and WidgetStateProperty
state resolution, reusing the complete approved
[S1–S3 audit](../../app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/api-audit.md).
Flutter baseline: 3.47.2 / Dart3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: only enabled/disabled style resolution, the admitted native
projections/no-ops, native transient feedback and native presentation snapshots.
UIKit arbitrary title foreground remains an explicitly documented no-op; its
image mapping is supported. No public API/ABI/availability promise is expanded.

MenuItemButton remains experimental. This follow-up verifies its colors on the
recorded modern runtimes; it does not establish older-runtime, hardware-keyboard
or additional VoiceOver acceptance. Existing acceptance records and approved
availability boundaries remain authoritative. No five-sequence overlap repeat,
phone operation, new device, staging, commit or push occurred. N1 remains pending
and unimplemented; Phase15 remains open. The bounded styling correction/coverage
is reviewable, without claiming full menu or repository commit readiness.
