# Flutter Compatibility Strategy

## Goal

Natively should be familiar to Flutter developers and progressively compatible with well-defined portions of Flutter's programming model.

Compatibility must be semantic, not cosmetic.

## Compatibility levels

### Level 0: Dart compatible

Pure Dart business logic works unchanged.

### Level 1: conceptual API compatibility

Natively provides familiar concepts:

- Widget
- StatelessWidget
- StatefulWidget
- State
- BuildContext
- Key
- Row
- Column
- Padding

Names alone do not imply identical semantics.

### Level 2: tested semantic compatibility

A supported API passes Natively's defined Flutter conformance fixtures.

### Level 3: source migration compatibility

An application can migrate selected UI code with import changes and small documented edits.

### Level 4: source compatibility

Specific documented code can compile with no source changes under a compatible Natively toolchain.

This is a long-term target, not an initial promise.

## Import strategy

Practical early target:

```dart
import 'package:natively/natively.dart';
```

rather than pretending to be `package:flutter/material.dart`.

A future compatibility package may provide a narrower migration layer.

## Pure Dart packages

Pure Dart packages should work naturally if runtime assumptions are satisfied.

## Flutter-dependent packages

Packages importing Flutter framework APIs are not automatically compatible.

Examples include many packages built specifically on:

- Flutter Widgets
- RenderObject
- SchedulerBinding
- platform channels
- dart:ui

Natively should provide explicit compatibility adapters where justified rather than pretending those packages are pure Dart.

## State management

State-management libraries should be evaluated by dependency layer.

A pure Dart state library is easier to support than a package tightly coupled to Flutter's widget layer.

Compatibility status should be documented package by package.

## Material and Cupertino

Natively's purpose is native UI, so "Material" and "Cupertino" need careful semantics.

Possible future directions:

- `natively/cupertino.dart` maps to UIKit-native conventions
- `natively/material.dart` maps to Android-native/Material controls

Do not promise that Flutter Material pixel output will be reproduced.

## Flutter semantics as a behavioural reference

For supported layout APIs, Flutter may be used as a behavioural oracle.

Natively should not copy Flutter implementation unnecessarily.

The objective is compatible observable semantics where useful.


## Tooling compatibility

Natively's initial tooling strategy is to inherit as much of the existing Flutter developer workflow as practical through Flutter Zero.

Desired experience:

```text
debug/run
hot reload
hot restart
device selection
VM service/debugger
iOS/Android builds
```

may initially be provided by compatible Flutter tooling underneath a Natively-specific developer experience.

A future `natively` CLI should preferably orchestrate or wrap this substrate rather than reimplementing the full Flutter toolchain.

Tooling compatibility does not mean Natively uses Flutter's renderer.


## Version policy

Conformance must record the Flutter version it targets.

Compatibility statements should look like:

```text
Natively Row semantics conform to the tested fixture set generated with Flutter X.Y.
```

not:

```text
Natively is fully Flutter compatible.
```


## Pinned behavioural baseline

The initial conformance baseline is **Flutter 3.47.2 / Dart 3.13.2**.

See `docs/COMPATIBILITY_BASELINE.md`.

Never generate conformance expectations against an unpinned `stable` or `latest` installation.


## API fidelity

Public source compatibility requires more than familiar class names.

Constructor shapes and parameter ownership must match the pinned Flutter API wherever Natively claims source compatibility.

See `docs/API_FIDELITY.md`.
