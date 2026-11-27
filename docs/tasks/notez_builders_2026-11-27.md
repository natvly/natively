# Notez builder SDK integration

The saved Notez SDK identifies `9760e5d69fe89007f0e400f7c65bf99f78091b38`
as its starting revision. The owner's edits add the two listener builder
files and export them and their typedefs through both widget and application
libraries. The later active snapshot already carried the value builder in
both public libraries. LayoutBuilder was absent from the saved SDK, active
SDK and phase15. The manifest differences cover vendoring, SDK constraint
and formatting, plus a dependency already present in phase15. The bootstrap
differences concern the older runtime and contain no builder API.
The coordinating reviewer approved the three-widget scope on
27 November 2026 under the owner's delegated authority.

## Pinned API audit

Flutter 3.47.2 / Dart 3.13.2 is checked at
`d3b14c876900e553bc736ca19295fc09e3853e8e` in the widgets library sources
`widgets/transitions.dart`, `widgets/value_listenable_builder.dart` and
`widgets/layout_builder.dart`.

| Flutter surface | Classification |
| --- | --- |
| `const ListenableBuilder({key, required listenable, required builder, child})` and its `listenable`, `builder`, `child` and `build(BuildContext)` members | Admitted through Natively State and the existing Listenable interface. |
| `TransitionBuilder` | Admitted as a function returning Widget from BuildContext and an optional Widget value. |
| `const ValueListenableBuilder<T>({key, required valueListenable, required builder, child})` and its `valueListenable`, `builder`, `child` and `createState()` members | Admitted through Natively State. The builder receives the current possibly nullable value of `T`. |
| `ValueWidgetBuilder<T>` | Admitted with BuildContext, a value of type T and an optional Widget value. |
| `const LayoutBuilder({key, required builder})`, `builder`, `LayoutWidgetBuilder`, concrete `updateShouldRebuild` hook and ordinary Element lifecycle | Admitted. The hook is expressed in terms of the concrete Natively LayoutBuilder. |
| Flutter AnimatedWidget inheritance and Flutter render-object types, `createRenderObject`, `updateRenderObject`, `AbstractLayoutBuilder` and `ConstrainedLayoutBuilder` | Outside admission. The compatible constructor and callback surfaces use Natively's own elements and layout nodes. |
| Speculative intrinsic and dry layout, sliver-builder extension APIs and Flutter ErrorWidget replacement | Outside admission. The real layout callback is scoped to box layout. Build failures follow the existing Natively recovery policy. |

The capability is Dart-only composition. The listener builders require no
layout primitive. LayoutBuilder uses one transparent proxy allocation. It
adds no clipping, intrinsic measurement, native materialisation or platform
availability branch. UIKit and Android still own all native descendant controls.

## Existing ownership

The widgets package owns each adapter. The listener builders reuse the
existing State lifecycle and Listenable interfaces. LayoutBuilder reuses
LayoutElement attachment, ProxyLayoutNode sizing, ordinary child reconciliation
and ADR-0035's synchronous scoped queue. A private Element and proxy
specialization let the current constraint value configure one child before
that child is laid out. The existing generic Scaffold callback is tied to its
own slots. It cannot represent an arbitrary retained box child without adding
another configuration adapter.

Dart owns builder configuration, State, and structural constraints, geometry
and identity. The existing Natively scheduler owns scope enforcement and
withholding native publication on failure. UIKit and Android maintain the
previous committed controls and interactions they own. The requirement for
layout-time builder invocation comes from the public box-layout contract.

Independent UIKit/Android leaf behavior tests are unnecessary for these
platform-neutral adapters. Verification uses the pinned Flutter test runner
for listener and box behavior, mounted Natively scheduler and geometry tests,
public import checks and the Notez iOS simulator build.

## Verification

Five independent widget tests passed on Flutter 3.47.2 and Dart 3.13.2.
The [oracle template](../../tool/flutter_builder_oracle/builders_test.dart.template)
covers first layout, equal and changed constraints, both unbounded axes,
child sizing, dependency changes, the concrete update hook and the listener
lifecycle. It can be run as a test file in a scratch package with Flutter
and flutter_test SDK dependencies.

All 2,275 Natively tests passed across the widgets, layout, framework, engine
and application packages. The mounted LayoutBuilder tests also exercise
retained State and native identity, nested scoped dependencies, no publication
on callback or mount failure, and recovery from a fresh widget update. Only the
LayoutBuilder callback is deferred to layout. Separately invalidated
descendants can still rebuild in Natively's ordinary build step.

The Notez iOS Simulator build succeeded using a disposable copy of the
active application and the exact six SDK source files destined for its local
vendor directory. A separate program resolved all three builders and
callback typedefs from `package:natively/natively.dart` in that copy.
The application source and existing simulator session were preserved.
The older backup was read for comparison.

The architecture validator still flags the existing `dart:ffi` import in
`packages/natively/lib/src/bootstrap.dart`. Scoped analysis reported no
new findings. It retains two existing import/export ordering notices in
the widget barrel.
