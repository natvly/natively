# natively

Canonical application package and composition root for the Natively framework.

## Overview

`package:natively` is the single package that application code imports:

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: Text('Hello from Natively')));
}
```

It re-exports the experimental application surface of Natively, including:
- Declarative widgets: `Text`, `Button`, `SizedBox`, `Padding`, `Align`, `Center`
- Core framework abstractions: `Widget`, `StatelessWidget`, `StatefulWidget`, `State`, `BuildContext`, `Key`, `ValueKey`
- Geometry primitives: `Size`, `Offset`, `Rect`, `EdgeInsets`, `Alignment`
- Public application bootstrap: `void runApp(Widget app)`

The list above is illustrative. The barrel also exposes native navigation,
scrolling, input, images and styling APIs with feature-specific limitations.
See the [native dialog guide](https://github.com/natvly/natively/blob/main/packages/natively/doc/native_dialogs.md)
for platform alerts and an example that returns a typed result. The guide
also ships in this package at `doc/native_dialogs.md`.
See `docs/DEVELOPER_GUIDE.md` in the source repository for runnable startup code,
subsystem guides and API-reference generation. `docs/SUPPORTED_SURFACE.md` is
authoritative for status; an export is not a promise of full Flutter
compatibility. These paths are relative to the repository root; they are not
pages in the generated API reference.

## Architecture

Per `ARCHITECTURE.md` and ADR-0008, `natively` serves as the top-level **composition root**.
It aggregates the framework, layout, engine, runtime, and FFI transport packages:
- Encapsulates platform discovery, dynamic library resolution, and C ABI binding negotiation.
- Manages the `RuntimeSession` lifecycle, event dispatching, and deferred/coalesced framework flushes.
- Connects the native content root without exposing internal FFI mechanics to application code.
