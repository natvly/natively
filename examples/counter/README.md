# Canonical Phase 4 Counter Example

This directory contains the canonical Phase 4 Counter application for Natively.

The application mounts a genuine Natively `Counter` `StatefulWidget` through the core framework, Dart-owned layout (`Phase4VerticalFixture`), fine-grained incremental native materialisation, binary Little-Endian wire protocol (ABI v3) FFI transport, and the canonical iOS native host (`NativelyIosHost`).

The application runner owns only the platform window/container. Native host sources are compiled by reference from `native/ios/Sources/NativelyIos`.

## Running Acceptance on iOS Simulator

With the pinned Flutter Zero runtime:

```sh
cd examples/counter
flutter pub get
flutter build ios --simulator --debug
cd ios
xcodebuild test -workspace Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=iPhone 17'
```

The test (`RunnerTests.swift`) proves:
- Initial mount creates real UIKit objects: root `UIView` (node 0), `UILabel` (node 1, "Count: 0"), `UIButton` (node 2, "Increment").
- Geometry is Dart-owned (200x120 layout; children at 200x50).
- `natively_ios_mount_content_root` mounts content into the window root view.
- Exactly 1 initial FFI mutation commit.
- `UIButton.sendActions(for: .touchUpInside)` dispatches a native interaction event.
- No reentrant render commit during event ingress.
- Deferred framework `setState()` execution produces exactly 1 local `SetProperty` mutation.
- Same `UILabel`, `UIButton`, and root `UIView` instances are retained in place (zero object recreation).
- Event unregistration stops action dispatch.
- Reset lifecycle cleanly clears registry, hierarchy, recognizers, and dispatcher.

## Experimental public navigation example

`lib/navigation_public_main.dart` uses the public Natively API: an explicit
initial route and `Navigator.of(context).push` with `NativePageRoute<String>`.
It opens the scrollable `FormScreen`; swipe back to return home. App code does
not manage transaction identities or commit acknowledgements.

With the configured Flutter Zero runtime and an Android device/emulator:

```sh
cd examples/counter
natively run -t lib/navigation_public_main.dart
```

Tap **Push details**, then use the native back gesture (or Android system back)
to leave the form. The broader Navigator milestone remains pending; see
[the API audit](../../docs/tasks/phase_14_api_audit.md).

For the public navigation/editor acceptance example:

```sh
natively run -t lib/navigation_editor_main.dart
```

Use **Focus editor**, **Cover editor**, then **Reveal editor** (or native back).
This example uses public Navigator, route, controller and focus APIs only.
Coverage, IME, autofill and interactive-cancellation acceptance is still in progress.

## Shared Stage 1 theme demo

[`lib/theme_demo.dart`](lib/theme_demo.dart) is the developer-facing iOS/Android
example. It uses only `package:natively/natively.dart`: State selects a
`ThemeMode` on `NativeApp`, ordinary builders explicitly consume its selected
`Theme` tokens, and existing native Buttons select modes and increment a
keyed counter. The counter remains in the same composition when colours change.
The amber card copies ambient data before replacing its local background/text
tokens; the text below it consumes the application theme.

From this directory, use the repository CLI (which forwards `-t` to the managed
runtime):

```sh
../../bin/natively devices
../../bin/natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/theme_demo.dart
../../bin/natively run -d emulator-5554 -t lib/theme_demo.dart
```

These are the smoke-check targets: iPhone 17 Pro / iOS 26.0 and Pixel 9 Pro /
Android API 36. Run one at a time; replace device IDs with your connected target
if needed. Both launch logs must say `Launching lib/theme_demo.dart`.

Start with the OS in light appearance and tap **Increment**. In **System** mode,
switch the actual OS light → dark → light: the background/text follow and the
count remains. Tap **Light**, switch the OS dark, and compare **System brightness**
with **Selected theme**. Tap **Dark**, switch the OS light, then return to
**System**. The amber card stays local throughout. Restore the OS preference.
Buttons retain their existing platform styling: this slice does not apply accent
tokens automatically or implement adaptive controls.

[`lib/theme_acceptance.dart`](lib/theme_acceptance.dart) remains the existing
instrumented **iOS runtime-test fixture**, with native-pointer/service-extension
inspection. It is separate from this public demo and is not the Android entrypoint.
The demo adds no instrumentation. The external iOS UI harness's
`testNativelyThemeDemoSmoke` drives the installed demo; it does not install or
compile its Dart entrypoint.

See the [recorded smoke results and screenshots](../../docs/tasks/phase_15a_evidence/theme_demo/README.md).
The API remains the approved experimental Stage 1 subset; this example makes no
new Material/Flutter ThemeData, native identity or measurement-count claim.


## Shared Stage 2 Scaffold demo

[`lib/scaffold_demo.dart`](lib/scaffold_demo.dart) is the shared public Dart
entrypoint for the bounded first slice. It uses `Scaffold`, `Theme`, `ThemeData`,
existing native controls, ListView, TextField and the existing sheet route. It
contains no test imports, FFI, service extensions or element inspection.

From this directory, run one platform at a time:

```sh
../../bin/natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/scaffold_demo.dart
../../bin/natively run -d emulator-5554 -t lib/scaffold_demo.dart
```

Confirm the launch output says `Launching lib/scaffold_demo.dart` and the screen
says **Natively Scaffold demo**. Compare **Without Scaffold** / **Body-only
Scaffold**, increment, toggle top/bottom, change height, toggle SafeArea, then use
visible/final editor focus and real typing with resize on/off. Hide the keyboard,
change theme with retained count/text, and open the smaller sheet to repeat the
local geometry checkpoint and dismiss. Generic slots do not represent native
navigation bars. ThemeData contains the existing native tokens, not the Material
catalogue.

**Current result: blocked.** The iOS entrypoint launched, but bottom-slot keyboard
placement and final-editor visibility failed. The test-only mounted inspection
confirmed a full-width 345-point keyboard obstruction with stale route geometry.
Android has not run. Do not treat a visible screen as accepted geometry; see the
[bounded evidence and screenshots](../../docs/tasks/phase_15b_evidence/README.md).

## TextButton examples

[`lib/text_button_demo.dart`](lib/text_button_demo.dart) demonstrates basic,
disabled, styled, tap/long-press and naturally sized TextButtons. Its private
widget classes separate the four example sections from the page's mutable state.

```sh
../../bin/natively run -t lib/text_button_demo.dart
```

[`lib/text_button_acceptance.dart`](lib/text_button_acceptance.dart) preserves
the native acceptance flow's labels, keys, counters, contact updates, focus,
coverage and removal checks. Build that entrypoint for the styled native flow;
add `--dart-define=NATIVELY_STYLED_BUTTON_DEMO=false` for the earlier projection
flow. The introductory demo contains no acceptance orchestration.

## Native AppBar example

[`lib/app_bar_example.dart`](lib/app_bar_example.dart) is the developer-facing
notes app: a scrolling notebook, two native icon actions and a pushed detail
page with native back navigation. It uses default scroll integration and native
semantic colours, with ordinary horizontal margins inside each row.

```sh
../../bin/natively run -t lib/app_bar_example.dart
```

[`lib/icon_button_app_bar_demo.dart`](lib/icon_button_app_bar_demo.dart) remains
an acceptance fixture. Its labels, keys and controls are used by native tests;
copy the notes example when starting an application.

The notes flow was inspected on iPhone 17 Pro / iOS 26 in light and dark modes.
Android was not verified for this example. Native back-button activation works;
the managed-AppBar edge swipe was re-verified as passing on iOS 27 (2026-10-20).
These results do not constitute owner visual or swipe acceptance.

## Native grouped list

[`lib/grouped_list_main.dart`](lib/grouped_list_main.dart) uses the ordinary
`ListView(children: ...)` with direct `Section` and `ListTile` declarations.
Tap **Notifications** and its separate details button to update the footer.
The **Privacy** row is disabled, and the **About** row is passive.

```sh
../../bin/natively run -d <existing-device> -t lib/grouped_list_main.dart
```

Pass a `ScrollController` to the same ListView for programmatic movement.
Check `ListTile.isSupported(context)` before choosing a declaration for a
previous native host. The [ADR](../../docs/adr/0069-native-list-tiles-and-sections.md)
lists supported slots and grouped viewport constraints.
