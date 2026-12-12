# natively

**0.2.0-beta.1 is a preview for iOS and Android.** To try it, download
`install.dart` from the matching [GitHub prerelease](https://github.com/natvly/natively/releases)
and run `dart install.dart` on macOS. Pin both `natively` and `natively_widgets`
to `0.2.0-beta.1` in your app and run `natively pub get`. The stable installer
stays on the stable channel. The beta installer follows beta releases.

Build native iOS and Android apps in Dart. Describe a screen with widgets, keep state in Dart, and let UIKit and Android controls handle text editing, scrolling, focus, and accessibility.

## Create your first app

Start on macOS with stable Dart 3.12 or later in the Dart 3 series. Follow the [SDK installation guide](https://github.com/natvly/natively/blob/main/docs/CLI.md#install-on-macos) and install Xcode for iOS or the Android SDK for Android.

```sh
natively doctor
natively create hello
cd hello
natively pub get
```

Replace `lib/main.dart` with this screen.

```dart
// Use this file as lib/main.dart in an app created with natively create.
import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: Center(child: Text('Hello from Natively'))));
}
```

Run `natively run` with a connected device or simulator. You should see a greeting centered on the screen. The first build downloads the managed runtime.

## Where to go next

- Build a screen with `Scaffold`, `AppBar`, and `ListView`. Group rows with `Section` and `ListTile`.
- Use `StatefulWidget` for local state and `NativeApp.router` for application-managed routes.
- Use `natively pub add` to add a Dart dependency. The generated project already pins the framework packages that match the SDK.

This release is experimental. See the [developer guide](https://github.com/natvly/natively/blob/main/docs/DEVELOPER_GUIDE.md) and [platform support](https://github.com/natvly/natively/blob/main/docs/SUPPORTED_SURFACE.md) before choosing an API. Adding the Dart package alone to an existing project won’t configure the native hosts.
