# Reproduction boundary

Use the existing isolated generated application at
`/Users/binemmanuel/.codex/tmp/natively-menu-navigation-20261104/application`.
This is a task fixture, not the protected Counter application. Retained `.txt`
sources describe exactly what ran; they are not additional executable examples
in the public package. The earlier clean-build fixture matches `evidence/final-host-sources.json`.
The subsequent eligible-overlap/keyboard capture uses logging-only instrumentation
in that isolated copy, retained under `sources/eligible-overlap-keyboard/`. It does
not change production timing or behavior; the repository source remains unchanged.
Do not copy those diagnostics into production or call those builds uninstrumented.

## Deterministic checks

From `packages/natively_widgets`:

```sh
dart test test/app_bar_native_menu_test.dart test/icon_button_app_bar_test.dart test/button_state_test.dart test/navigation_transaction_commit_test.dart
dart analyze test/app_bar_native_menu_test.dart
dart format --output=none --set-exit-if-changed test/app_bar_native_menu_test.dart
```

The isolated application's Android test directory contains byte-identical copies
of the repository's four named test classes. From its `android` directory:

```sh
./gradlew :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest --tests com.natively.android.AppBarSubtreeTest --tests com.natively.android.NativeButtonIconMetricsTest --tests com.natively.android.NativelyAndroidHostTest
```

The red run used the turn-start `updateBounds` conversion with the first new
coordinate test; its expected frame is independently calculated from fixed
parent/child coordinates. Preserve its XML/log. Restore the current source before
the green run. Never restore files in the concurrent checkout to reproduce red;
use the isolated copy.

## Generated builds and application input

From the task application, run one CLI build at a time (asset synchronization
is shared within that fixture):

```sh
natively build apk --debug --target lib/navigation_acceptance.dart
natively build ios --simulator --target lib/navigation_acceptance.dart
```

Use `lib/position_counter.dart` for the unchanged Counter menu source and
`lib/movement_acceptance.dart` for onOpen-triggered movement, row updates and
owner removal. The native-reference launch is isolated from the Dart host.
`natively` resolves the recorded verified runtime; current default Dart/Flutter
SDK versions are not the pinned Flutter conformance oracle. The existing complete
API audit retains that oracle's separate provenance.

Install/launch only `dev.natively.bodymenu` on an available authorized target.
Android screenshots use `adb -s emulator-5554 exec-out screencap -p`; application
input is retained in `evidence/android-application-input.log` and the source
input helper. Do not use another session's UiAutomation endpoint. TalkBack input
used the emulator's authenticated public mouse interface; its token is neither
retained nor printed. Disabled settings were restored after the authorized check.

The external XCTest project is at
`/Users/binemmanuel/.codex/tmp/natively-menu-navigation-20261104/driver/Control.xcodeproj`,
scheme `Control`. Use explicit existing IDs, never name-based auto-creation or
parallel clones:

```sh
xcodebuild build-for-testing -project "$DRIVER/Control.xcodeproj" -scheme Control -destination "platform=iOS Simulator,id=$TARGET" -derivedDataPath "$DERIVED" -parallel-testing-enabled NO
xcodebuild test-without-building -project "$DRIVER/Control.xcodeproj" -scheme Control -destination "platform=iOS Simulator,id=$TARGET" -derivedDataPath "$DERIVED" -parallel-testing-enabled NO -only-testing:ControlTests/ControlTests/testBodyMenuPositioningAndAccessibility -resultBundlePath "$UNIQUE_RESULT"
```

`TARGET` is authorized27.0 `394B2939-328F-412D-9199-74C45E9164E6` or26.4
`21D1D23A-4F67-45D6-8002-4522F9BC3403`. Use separate derived-data directories
for their test builds. Other focused methods are
`testCrossPageContinuousMenuContacts`, `testHorizontalBodyAnchorsLight`,
`testRetainedMovementRemovalAndStaleRows`, `testRetainedMovementReopenUsesCurrentSource`
and `testIndependentNativeMovingMenu`.
Select the matching Dart fixture and installed application first. Horizontal
light sets app-window appearance using `-menu-light`, not simulator settings.
The final three methods use the movement fixture. The independent native method
additionally launches `-native-moving-menu`, bypassing Dart entirely.

Inspect screenshots and geometry logs as well as test outcomes. A passing flow
alone does not establish overlap. The continuation's five strict actual-input
orderings and limitations are in [the addendum](eligible-overlap-keyboard.md).

## Eligible-overlap and matched keyboard continuation

The retained `overlap_acceptance.dart.txt` is the compact body/AppBar fixture;
`navigation_acceptance.dart.txt` is the original scrolling fixture. Both use the
same production owners. Build `lib/overlap_acceptance.dart` for the 27.0 overlap
case. Enable only the isolated logging changes described in
`isolated-diagnostics.rb.txt`; SceneDelegate/driver sources retain touch and key
observations. Never alter navigation eligibility, duration or opening behavior.

For overlap, ordinary "Arm opening push" / "Arm opening return" callbacks arm
navigation from the next menu `onOpen`. Use real public desktop mouse input on
the selected body/AppBar trigger through the native transition. Stop input after
the new menu remains visible and select its current row. Pointer coordinates must
be taken from the current visible simulator window. No private UIKit events,
production synthetic activation, delayed open or replay is used. Check logs for
`commit < settled < fresh touch-down < callback < display < old completion`;
reject contacts started before eligibility. Preserve all intervening real
selections/reopens. Return additionally checks retained A identity and absent
callbacks to disposed B. The five extracted logs and `ordering.json` include
exact presentation/configuration IDs and completion observations. `package.rb.txt`
rechecks strict ordering and presence of each recorded timestamp. Full recordings
are retained externally; compact clips preserve actual native frames.

For keyboard, build `lib/keyboard_acceptance.dart` for Android and the normal
navigation fixture for UIKit. The native reference is a separate Activity/view
controller, not another Natively presenter. The public Android input sequence is:

```sh
adb -s emulator-5554 shell input keyevent 20   # Down
adb -s emulator-5554 shell input keyevent 19   # Up; supplemental reference-only capture
adb -s emulator-5554 shell input keyevent 61   # Tab; supplemental reference-only capture
adb -s emulator-5554 shell input keyevent 62   # Space activation
adb -s emulator-5554 shell input keyevent 66   # Enter activation / submenu
adb -s emulator-5554 shell input keyevent 22   # Right, observed no child entry
adb -s emulator-5554 shell input keyevent 21   # Left, observed no child return
adb -s emulator-5554 shell input keyevent 4    # Back from child returns to parent
adb -s emulator-5554 shell input keyevent 111  # Escape at root dismisses
```

These are individual steps with native hierarchy/screenshot observation between
focus changes, not a blind batch from an arbitrary initial state. First focus
Select, then Checked; Space selects once. Enter on the restored trigger reopens.
Move to More, compare Right with Enter; after child readiness Down/Enter selects
once. Reopen/enter child again to compare Left with Back, then Escape at root.
Repeat against the independent reference started with:

```sh
adb -s emulator-5554 shell am start -n dev.natively.bodymenu/.NativePositionReferenceActivity --ez keyboard true --ez dark true --ei x 0 --ei y 939
```

`dumpsys activity top`, ordinary screenshots and application/reference callbacks
record focus and effects. Do not call another session's UiAutomation endpoint.
The returned reference Activity uses the same 48dp trigger frame and official
popup components; surrounding chrome/ellipsis orientation are not an appearance
comparison. No system keyboard/accessibility settings are changed.

For UIKit use explicit 26.4 target and `-parallel-testing-enabled NO` as above,
selecting `testKeyboardNativelyDelivery`, `testKeyboardReferenceControlledDelivery`
and `testKeyboardReferenceAutomaticDelivery`. The driver verifies public text-field
key editing first, dismisses that keyboard through Done, then sends the same
public keys to each menu. Window `pressesBegan` diagnostics are essential: an
XCTest key call alone does not prove the intended HID key was delivered. All
three corrected observational tests pass; none proves full hardware-keyboard
acceptance. Failed first-run bundles remain in the manifest.
