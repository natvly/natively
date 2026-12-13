# Application developer guide

Import `package:natively/natively.dart` from application code. Natively uses
UIKit and Android controls behind familiar Dart widgets. The application APIs
are experimental. Check the [supported surface](SUPPORTED_SURFACE.md) for each
feature's status and platform limits.

## Start an application

Use the [CLI workflow](CLI.md) to create a project with the matching native hosts
and automatic package resolution. After cloning, run `natively pub get`.
This complete `lib/main.dart` uses the public application import:

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: Text('Hello from Natively')));
}
```

`NativeApp` supplies a native-backed Navigator and a Theme. Use `NativeApp.router`
when an application-owned RouterDriver supplies route configuration. `runApp`
provides the root MediaQuery and Directionality from native environment metrics.
Call it on the platform UI thread. Host admission errors throw synchronously;
application build, layout and commit happen in a managed frame. Returning from
`runApp` does not mean the native content is attached. Repeated calls reuse the
session; compatible State and native identities survive updates and hot reload.
Hot restart resets Dart and native-host state. Native code changes require a
native rebuild.

`themeMode` defaults to `ThemeMode.system`. Dark mode chooses `darkTheme`, then
falls back to `theme`. If neither selected theme exists, NativeApp creates a
ThemeData with the selected brightness. Unspecified native appearance remains
platform-owned; theme values do not promise universal native recoloring.

For location-based routing, create the driver once and pass it to the router
constructor. This is a complete alternative `lib/main.dart`:

```dart
import 'package:natively/natively.dart';

void main() {
  final router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute<void>(
        path: '/',
        builder: (context, state) => const Text('Home'),
      ),
    ],
  );

  runApp(NativeApp.router(router: router));
}
```

The driver resolves a location into desired page configuration; the Navigator
owns the committed stack and route results. A guard returns null to allow a
candidate or a location string to redirect it, synchronously or asynchronously.
It does not receive a mounted page context. See the
[router contract](adr/0030-router-location-and-driver-contract.md) and
[policy contract](adr/0031-router-policy-and-redirect-continuation.md) before
writing a custom driver or asynchronous guard.

An unmatched application path opens the built-in “Page not found” page after
the Router-wide guard allows it. The page shows the requested application URI
in its body. Configure `errorBuilder` on the same Router to customize the page.

```dart
errorBuilder: (context, state) {
  return Scaffold(
    appBar: const AppBar(title: Text('Page not found')),

    body: Center(
      child: Text('No page for ${state.location.path}'),
    ),
  );
},
```

`state.location` includes query and fragment. An admitted HTTPS link first maps
to its application path according to the configured origin and prefix. A push
keeps the previous page available on Back. A cold link creates one fallback
page with no previous route. Malformed locations and invalid redirect targets
still report an error.

## Find the contract and examples

| Task | Documentation | Executable examples or focused tests |
| --- | --- | --- |
| Create, run, build, assets and tooling | [CLI](CLI.md), [toolchain](TOOLCHAIN.md) | [CLI tests](../packages/natively_cli/test/) |
| State, keys and inherited dependencies | [Reconciliation](RECONCILIATION.md) | [Framework tests](../packages/natively_framework/test/) |
| Constraints, flex, stack and geometry | [Layout](LAYOUT.md), [API classifications](API_FIDELITY.md) | [Layout tests](../packages/natively_layout/test/), [conformance](../tool/conformance/README.md) |
| Scrolling, primary content and keyboard behavior | [Supported scrolling contracts](SUPPORTED_SURFACE.md#layout) | [widget tests](../packages/natively_widgets/test/) |
| Text editing, focus, selection and IME | [Text input](TEXT_INPUT.md) | [Chat fixture](../test/fixtures/chat/), [widget tests](../packages/natively_widgets/test/) |
| Navigation bars and retained tab content | [NavigationBar guide](NAVIGATION_BAR.md) | [Native acceptance fixtures](../test/fixtures/native_acceptance/dart/) |
| Native modal sheets and typed results | [Sheet guide](NATIVE_SHEETS.md) | [Sheet fixture](../test/fixtures/native_acceptance/dart/navigation_sheet_main.dart) |
| Native menus and availability | [Menu guide](NATIVE_MENUS.md) | [Native acceptance fixtures](../test/fixtures/native_acceptance/dart/) |
| Native progress controls | [Circular progress guide](CIRCULAR_PROGRESS.md) | [Widget tests](../packages/natively_widgets/test/) |
| Images and composition | [Supported image contracts](SUPPORTED_SURFACE.md) | [Image tests](../packages/natively_widgets/test/) |
| Handled errors, reload and restart | [Runtime lifecycle](RUNTIME_LIFECYCLE.md#framework-error-reporting) | [Managed build-error tests](../packages/natively/test/build_error_runtime_test.dart) |
| Third-party Dart packages and extensions | [Package ecosystem](PACKAGE_ECOSYSTEM.md) | [Module boundaries](MODULE_BOUNDARIES.md) |

Example applications can include acceptance-only imports. Their presence does not
admit those imports for third-party packages. Prefer the canonical application
barrel and check a feature's documented limits before adapting an example.

The forms, autofill and formatter declarations in
[the text input support record](SUPPORTED_SURFACE.md#phase-13-native-text-input)
currently have an export gap. The application barrel exposes `TextField`,
`TextEditingController` and `FocusNode`, but omits names such as `Form`,
`TextFormField`, `AutofillGroup` and `TextInputFormatter`. See the
[export finding](tasks/developer_documentation_audit_2026-11-20/member-audit.md#api-export-finding)
for the full list.

## Ownership that affects application code

Dart owns constraints and structural layout. Native leaf measurement supplies
intrinsic information; UIKit and Android own the actual controls and their
interaction. Do not continuously replay scroll offsets, text selection or
navigation state during native-owned interaction. Use the admitted controllers
and callbacks for application intent.

The viewport is the full drawable window. Safe-area avoidance is an opt-in
subtree policy; native insets are environment data, not global root padding.
A control's native typography and appearance can differ from Flutter even when
its documented Dart API is familiar.

Managed framework failures go to the default diagnostic and
`setFrameworkErrorObserver`. Use that observer for handled framework failures;
Dart Zone uncaught-error handling is not a substitute. Independent application
errors and synchronous caller errors retain their usual Dart handling. See the
[runtime migration guidance](RUNTIME_LIFECYCLE.md#framework-error-reporting).

## Generate the API reference

From the repository root, use the exact Dart version in [TOOLCHAIN.md](TOOLCHAIN.md):

```sh
dart --version
# Expected: 3.13.2
dart pub get
dart doc --validate-links --output /tmp/natively-api packages/natively
```

Open `/tmp/natively-api/index.html`. The `natively` library is the application
reference; `testing` exposes repository test hooks and is not an application
bootstrap guide. Dartdoc also renders inherited members and implementation-facing
members of exported classes. Generated visibility alone is not API admission.
IDE hover text comes from the same Dart documentation comments.

For framework contributors, each package has its own barrel and README. Internal
package exports are repository integration contracts, not automatic third-party
extension points. Consult [MODULE_BOUNDARIES.md](MODULE_BOUNDARIES.md) before
importing engine, runtime, native-model or FFI packages.
