# Canonical Phase 4 Counter Example

This directory contains the canonical Phase 4 Counter application for Natively.

The application mounts a genuine Natively `Counter` `StatefulWidget` through the core framework, Dart-owned layout (`Phase4VerticalFixture`), fine-grained incremental native materialisation, binary Little-Endian wire protocol (ABI v3) FFI transport, and the canonical iOS native host (`NativelyIosHost`).

The application runner owns only the platform window/container. Native host sources are compiled by reference from `native/ios/Sources/NativelyIos`.

## Running Acceptance on iOS Simulator

With the pinned Flutter Zero runtime:

```sh
cd example/counter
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
cd example/counter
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
