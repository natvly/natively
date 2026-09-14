# Natively Package Ecosystem

## Status

The Natively package ecosystem is **not yet a stable public native-plugin API**.

Natively already has several foundations required for third-party Dart packages, including a public `package:natively` surface, strict module boundaries, a canonical mutation pipeline, runtime isolation, and a stable native-host boundary.

Native package/plugin discovery, registration, build integration, lifecycle, and compatibility contracts remain future work.

This document defines the intended direction and the rules that apply before those APIs are admitted.

## Goals

Natively should support reusable third-party packages without exposing internal implementation layers.

The package ecosystem must preserve these invariants:

- one canonical mutation pipeline
- Dart-owned structural layout
- actual UIKit and Android Views remain the platform objects
- framework lifecycle remains owned by Natively
- Flutter Zero remains an internal runtime/tooling substrate
- packages do not own application bootstrap
- packages do not bypass reconciliation or mutation generation
- packages do not depend on private FFI transport or native-host internals

## Package categories

Natively distinguishes two broad package categories.

### Dart-only Natively packages

A Dart-only package composes public Natively framework APIs and contains no platform-native integration.

Examples may include:

```text
natively_badges
natively_theme
natively_forms
natively_calendar
```

Conceptually:

```text
natively_badges/
├── lib/
│   ├── natively_badges.dart
│   └── src/
└── pubspec.yaml
```

A third-party Dart package should depend on:

```text
package:natively
```

It must not require direct access to `natively_engine`, `natively_runtime`, `natively_ffi`, native-host implementation details, or Flutter Zero.

### Native Natively packages/plugins

Some packages require native iOS or Android functionality.

Examples may eventually include:

```text
natively_camera
natively_maps
natively_webview
natively_notifications
natively_audio
```

A native package may conceptually contain:

```text
natively_camera/
├── lib/
│   ├── natively_camera.dart
│   └── src/
├── android/
│   └── native implementation
├── ios/
│   └── native implementation
└── pubspec.yaml
```

Native package/plugin support requires a dedicated public Natively plugin architecture.

That architecture is not yet part of the supported public surface.

## Public dependency rule

Third-party packages may depend only on explicitly public Natively APIs.

The default dependency direction is:

```text
third-party Dart package
        |
        v
package:natively
```

Internal repository packages are not public extension points merely because they are separate Dart packages.

Unless an accepted ADR explicitly promotes an API, third-party packages must not depend directly on:

- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_native_model`
- private native-host headers or implementation files
- Flutter Zero libraries or implementation details
- phase-specific diagnostic or acceptance symbols

Any proposal that requires such access must first define an explicit public abstraction and compatibility contract.

## Future plugin discovery

Natively will require a deterministic way to discover packages that provide native integrations.

A future manifest may conceptually resemble:

```yaml
natively:
  plugin:
    platforms:
      android:
        package: dev.example.natively_camera
        pluginClass: NativelyCameraPlugin
      ios:
        pluginClass: NativelyCameraPlugin
```

This schema is illustrative only and is not yet approved.

The intended flow is:

```text
pub dependency resolution
        |
        v
Natively plugin discovery
        |
        v
plugin metadata validation
        |
        v
platform registration generation
        |
        +----------+
        |          |
        v          v
     Android      iOS
        |          |
        +----+-----+
             |
             v
      Natively runtime
```

Flutter Zero must not become the public plugin API.

## Future plugin registration

Third-party native packages must not register directly with Natively's private FFI implementation.

A future public plugin layer should provide a Natively-owned registration API.

Conceptually:

```dart
abstract interface class NativelyPlugin {
  void register(NativelyPluginRegistrar registrar);
}
```

A registrar may eventually expose capabilities such as:

- native-view type registration
- native method registration
- native event registration
- platform capability queries
- selected lifecycle participation

The exact API is intentionally unspecified until the package/plugin ecosystem gate.

Package developers must not be required to manipulate:

- raw mutation buffers
- private C ABI wire structures
- internal callback registries
- internal native node tables
- engine reconciliation state

## Native view packages

Some future packages will expose native controls as Natively widgets.

For example:

```dart
CameraView()
MapView()
WebView()
```

The intended architecture is:

```text
Dart Widget
    |
    v
Element
    |
    v
NativeNode type
    |
    v
canonical mutation pipeline
    |
    v
Natively native registry
    |
    +-------------------+
    |                   |
    v                   v
Android View         UIKit view
```

Package-defined native views must participate in the existing Natively mutation pipeline.

They must not create a parallel renderer or independently interpret the Widget tree.

## Structural layout ownership

Third-party packages must not take ownership of Natively structural layout.

Natively remains responsible for structural geometry.

A package-provided native leaf may eventually support explicit intrinsic measurement through an admitted measurement contract, but it must not make Auto Layout, Android layout managers, Compose, Yoga, or another layout system authoritative for Natively's application structure.

A package-native view should receive geometry produced by Natively and apply it to the platform object.

## Plugin lifecycle

Native packages will eventually need selected lifecycle events.

Packages must not subscribe directly to Flutter Zero lifecycle mechanisms.

The intended ownership is:

```text
Flutter Zero/runtime lifecycle
        |
        v
natively_runtime
        |
        v
Natively public plugin lifecycle
        |
        v
third-party plugin
```

A future plugin lifecycle may expose selected events such as:

- registration
- application start
- reassemble
- hot restart
- host recreation
- shutdown/disposal
- foreground/background transitions where appropriate

The exact public lifecycle contract must be designed and versioned before becoming supported.

## Compatibility and versioning

A package ecosystem introduces compatibility requirements beyond Natively's existing host ABI.

Future Natively releases may need to distinguish:

```text
Framework API version
Native host ABI version
Plugin API version
Native-view/plugin protocol version
```

These versions do not need to be identical.

A native package must fail clearly when its required plugin contract is incompatible with the active Natively runtime.

A future package may conceptually declare:

```yaml
natively:
  plugin:
    api: 1
    requires_natively: ">=1.0.0 <2.0.0"
```

The final compatibility schema remains future work.

## Build integration

Native packages require deterministic platform build integration.

Natively must eventually define how package-native sources participate in:

- Android Gradle builds
- JNI/CMake integration where required
- iOS Xcode builds
- Swift/Objective-C integration
- native dependency resolution
- generated plugin registration

Application developers should not manually edit native host files merely to install an ordinary Natively plugin.

The intended developer experience should remain close to:

```bash
natively pub add natively_camera
natively run
```

or equivalent package-manager usage.

The exact command/API contract is not yet approved.

## Current Pre-Phase-6 source distribution

Before public Natively package distribution exists, apps created by:

```bash
natively create my_app
```

contain a project-local Natively SDK source snapshot.

Conceptually:

```text
my_app/
├── lib/
├── android/
├── ios/
└── natively_sdk/
    ├── packages/
    └── native/
```

This is an intentional pre-release distribution mechanism.

It makes apps created with `natively create` portable before Natively packages are independently published.

It is not necessarily the final package ecosystem model.

Before third-party package compatibility is declared stable, Natively must define how package dependencies resolve against the application's Natively version without creating incompatible duplicate framework instances.

## Testing requirements

Package support must be demonstrated using packages located outside the Natively repository.

### Dart-only package acceptance

Create an external package such as:

```text
natively_test_badge
```

and prove:

```text
external package
        |
        v
depends only on public package:natively
        |
        v
used by an app created with natively create
        |
        v
builds on iOS and Android
```

The package must not import internal Natively implementation packages.

### Native package acceptance

Create an external package such as:

```text
natively_test_native_view
```

containing:

```text
Dart widget/API
Android native View
iOS native UIView
```

Then create an independent application:

```bash
natively create package_test_app
```

Add the package and prove:

```text
package discovery
        |
        v
native build integration
        |
        v
registration
        |
        v
native view creation
        |
        v
Dart-owned geometry
        |
        v
native event
        |
        v
Dart callback
        |
        v
State update
        |
        v
canonical mutation pipeline
```

Both Android and iOS must expose the same logical package API.

## Package and Plugin Ecosystem Gate

Before third-party native packages are considered supported, Natively should complete a dedicated package/plugin architecture gate.

Suggested scope:

1. Public package dependency policy
2. Dart-only third-party package support
3. Native plugin manifest
4. Plugin discovery
5. Plugin registrar
6. Native-view registration
7. Native method/event registration
8. Plugin lifecycle contract
9. Android build integration
10. iOS build integration
11. Plugin/API compatibility negotiation
12. Package testing harness
13. External Dart-only package acceptance
14. External native package acceptance
15. Final package distribution strategy

This gate should be completed before package developers are encouraged to depend on native extension APIs.

## Current non-goals

The current Pre-Phase-6 bootstrap/distribution work does not establish:

- a stable public native-plugin API
- native package auto-registration
- package-native build integration
- a public FFI extension API
- third-party native-view registration
- a public plugin lifecycle API
- plugin ABI compatibility rules
- final package publication/distribution
- a public plugin registry

These remain future work.

## Architectural rule

Until a public plugin system is admitted:

> Third-party packages may compose public Natively framework APIs, but must not depend on internal engine, runtime, FFI, native-host, or Flutter Zero implementation details.

If package functionality requires access to one of those layers, Natively must first introduce an explicit public abstraction and architecture decision rather than treating an existing internal type as public API.
