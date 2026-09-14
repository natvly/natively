# natively

Canonical application package and composition root for the Natively framework.

## Overview

`package:natively` is the single package that application code imports:

```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const MyApp());
}
```

It re-exports the supported public surface of Natively:
- Declarative widgets: `Text`, `Button`, `SizedBox`, `Padding`, `Align`, `Center`
- Core framework abstractions: `Widget`, `StatelessWidget`, `StatefulWidget`, `State`, `BuildContext`, `Key`, `ValueKey`
- Geometry primitives: `Size`, `Offset`, `Rect`, `EdgeInsets`, `Alignment`
- Public application bootstrap: `void runApp(Widget app)`

## Architecture

Per `ARCHITECTURE.md` and ADR-0008, `natively` serves as the top-level **composition root**.
It aggregates the framework, layout, engine, runtime, and FFI transport packages:
- Encapsulates platform discovery, dynamic library resolution, and C ABI binding negotiation.
- Manages the `RuntimeSession` lifecycle, event dispatching, and deferred/coalesced framework flushes.
- Connects the native content root without exposing internal FFI mechanics to application code.
