# API Fidelity

## Purpose

Natively aims for Flutter-like and, where explicitly claimed, Flutter-compatible Dart APIs.

This creates a strict rule:

> Natively must not invent Flutter-looking APIs and then describe them as Flutter-compatible.

## Two kinds of examples

Every code example in Natively documentation must be treated as one of two categories.

### 1. Public API example

A public API example is intended to show code a Natively developer may actually write.

If the API is described as Flutter-compatible, its:

- class name
- constructor shape
- named parameters
- parameter ownership
- default behaviour
- relevant type relationships

must be verified against the pinned Flutter compatibility baseline.

Example of valid Flutter structure:

```dart
Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
  ),
)
```

`borderRadius` is a property of `BoxDecoration`, not a direct `Container` constructor parameter.

A public example must never use convenient shorthand that changes the API shape.

### 2. Conceptual pseudocode

Conceptual pseudocode explains architecture rather than public API.

It must be labelled clearly, for example:

```text
Conceptual:
LayoutNode -> NativeNode -> PlatformObject
```

or:

```text
Pseudo-API, not public:
measure(request) -> metrics
```

Conceptual pseudocode must not be placed in a Dart code fence if doing so could make an AI or human reader believe it is a real public Dart API.

## Source of truth for Flutter-compatible APIs

When Natively claims compatibility, use this order:

1. pinned Flutter public API documentation
2. observable behaviour from the pinned Flutter SDK
3. Natively conformance fixtures
4. Natively specification

Do not derive public API shape from:

- memory
- another framework
- an old prototype
- AI-generated shorthand
- proprietary third-party implementation
- screenshots
- convenient internal representation

## Compatibility baseline

The current initial baseline is defined in:

`docs/COMPATIBILITY_BASELINE.md`

Every compatibility-sensitive task must use the exact pinned Flutter/Dart versions documented there.

## Public API admission

Before adding a Flutter-compatible public API, record:

```text
Flutter class:
Flutter library:
Flutter constructor/signature checked:
Flutter version:
Parameters intentionally supported:
Parameters intentionally unsupported:
Natively semantic differences:
Conformance fixtures:
```

## Partial compatibility

Natively may intentionally support only part of a Flutter API.

If so, document it precisely.

Good:

```text
Natively supports Container.padding, alignment, constraints and decoration.
foregroundDecoration is currently unsupported.
```

Bad:

```text
Container is supported.
```

when important parameters are silently ignored.

## API shape versus implementation

Natively may use a radically different internal implementation while retaining compatible public syntax.

For example:

```text
Flutter implementation:
RenderObject / painting stack

Natively implementation:
Element / Dart layout / NativeNode / UIKit or Android View
```

That is acceptable.

Compatibility is about the documented public contract, not copying Flutter internals.

## No false convenience parameters

Do not add parameters merely because they make native implementation easier.

For example, if Flutter expresses rounded Container corners through:

```dart
Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(16),
  ),
)
```

Natively must not casually introduce:

```dart
Container(
  borderRadius: ...,
)
```

and still call that API Flutter-compatible.

A Natively-specific convenience API may exist only if:

- it is deliberately designed
- it is clearly documented as Natively-specific
- it does not masquerade as Flutter source compatibility
- an API design review accepts it

## Verification rule for AI agents

Before implementing or documenting a Flutter-compatible widget, an AI agent MUST verify the actual public Flutter API for the pinned baseline.

The task report must include:

```text
Flutter API verified: yes
Flutter baseline:
Source/API class inspected:
Intentional deviations:
```

If verification is unavailable, the agent must not guess.

## Examples are normative

For public API docs, examples are part of the contract.

An incorrect example is considered a documentation bug and must be fixed.

## Internal APIs

Internal Natively types do not need to copy Flutter internal class structures.

Types such as:

```text
NativeNode
MutationBatch
RuntimeAdapter
```

are Natively architecture concepts and should be designed for Natively rather than made artificially Flutter-shaped.

## Clean-room rule

API fidelity does not authorise copying implementation code.

Natively can match public APIs and observable semantics while maintaining an independently designed implementation.

## Phase 2 verification record

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Source/API classes inspected:

- `Size`
- `Offset`
- `Rect`
- `EdgeInsets`
- `Alignment`
- `BoxConstraints`
- `SizedBox`
- `Padding`
- `Align`
- `Center`

### Phase 2 compatibility scope

Phase 2 implements a deliberately limited, experimental compatibility surface for Natively's pure Dart constraints-based layout kernel.

The implemented surface is sufficient for the Phase 2 roadmap milestone, but it does not claim complete Flutter API coverage.

The authoritative public status remains `experimental` in `docs/SUPPORTED_SURFACE.md`.

### Geometry

#### `Size`

Parameters and behaviour intentionally supported:

- immutable width and height values
- equality and hashing
- supported arithmetic used by the Phase 2 layout kernel
- origin-based geometry helpers used by the documented Phase 2 surface
- positive-infinity semantics for the supported surface
- zero-safe `aspectRatio` behaviour

Parameters and behaviour intentionally unsupported:

- Flutter geometry APIs not required by the documented Phase 2 surface

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `Offset`

Parameters and behaviour intentionally supported:

- immutable dx and dy values
- equality and hashing
- supported vector arithmetic
- positioning operations required by Phase 2

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the documented Phase 2 subset

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `Rect`

Parameters and behaviour intentionally supported:

- construction and derived geometry required by Phase 2
- supported containment/intersection-style operations used by the layout kernel
- inset/deflation interactions required by the documented surface

Parameters and behaviour intentionally unsupported:

- Flutter `Rect` APIs outside the documented Phase 2 subset

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

#### `EdgeInsets`

Parameters and behaviour intentionally supported:

- concrete edge insets
- `EdgeInsets.all(...)`
- inset arithmetic required by `Padding`
- size/rect deflation required by the Phase 2 layout kernel

Parameters and behaviour intentionally unsupported:

- the broader Flutter `EdgeInsetsGeometry` abstraction
- directional inset APIs not implemented in Phase 2

Natively semantic differences:

- Natively Phase 2 `Padding` accepts concrete `EdgeInsets` rather than Flutter's broader `EdgeInsetsGeometry`

#### `Alignment`

Parameters and behaviour intentionally supported:

- concrete x/y alignment values
- common alignment constants required by Phase 2
- offset calculation required by `Align` and `Center`

Parameters and behaviour intentionally unsupported:

- the broader Flutter `AlignmentGeometry` abstraction
- directional alignment APIs not implemented in Phase 2

Natively semantic differences:

- Natively Phase 2 `Align` accepts concrete `Alignment` rather than Flutter's broader `AlignmentGeometry`

### `BoxConstraints`

Flutter class: `BoxConstraints`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- min/max width and height constraints
- tight constraints
- loose constraints
- `tightFor`
- expansion
- boundedness queries
- tightness queries
- width/height constraining
- size constraining
- deflation
- enforcement
- invariant validation

Parameters and behaviour intentionally unsupported:

- Flutter `BoxConstraints` APIs outside the Phase 2 surface

Natively semantic differences:

- the public Phase 2 API is intentionally narrower than Flutter's complete `BoxConstraints` API

### `SizedBox`

Flutter class: `SizedBox`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `width`
- `height`
- `child`
- the documented Phase 2 constructor surface implemented by Natively

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the implemented Phase 2 `SizedBox` surface

Natively semantic differences:

- layout is executed by Natively's `LayoutNode` system rather than Flutter's rendering implementation
- this internal implementation difference is not itself a public API incompatibility

Conformance fixtures:

- `tool/conformance/fixtures/sized_box_tight.json`
- `tool/conformance/fixtures/sized_box_override.json`

### `Padding`

Flutter class: `Padding`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `padding`, including Flutter-compatible automatic main-axis `MediaQuery.padding` when the explicit value is null
- `child`

Parameters and behaviour intentionally unsupported:

- `EdgeInsetsGeometry` values other than concrete `EdgeInsets`
- directional padding semantics not implemented in Phase 2

Natively semantic differences:

- Flutter accepts `EdgeInsetsGeometry`; the Phase 2 Natively surface intentionally accepts `EdgeInsets`

Conformance fixtures:

- `tool/conformance/fixtures/padding_basic.json`

### `Align`

Flutter class: `Align`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `alignment`
- `widthFactor`
- `heightFactor`
- `child`

Parameters and behaviour intentionally unsupported:

- `AlignmentGeometry` values other than concrete `Alignment`
- directional alignment semantics not implemented in Phase 2

Natively semantic differences:

- Flutter accepts `AlignmentGeometry`; the Phase 2 Natively surface intentionally accepts `Alignment`

Conformance fixtures:

- `tool/conformance/fixtures/align_center.json`

### `Center`

Flutter class: `Center`

Flutter constructor/signature checked: yes

Parameters and behaviour intentionally supported:

- `widthFactor`
- `heightFactor`
- `child`
- centred alignment semantics through the Phase 2 alignment implementation

Parameters and behaviour intentionally unsupported:

- Flutter APIs outside the documented Phase 2 surface

Natively semantic differences:

- none intentionally introduced within the documented Phase 2 subset

Conformance fixtures:

- `tool/conformance/fixtures/nested_acceptance_001.json`

### Conformance status

The Phase 2 conformance fixtures and Natively-side runner satisfy the roadmap requirement that conformance fixtures exist for the implemented primitives.

They do not, by themselves, establish reproducible Flutter-oracle provenance.

Therefore:

- the Phase 2 roadmap milestone may be marked `COMPLETE`
- the Phase 2 public compatibility surface remains `experimental`
- promotion from `experimental` to `supported` requires a reproducible Flutter-oracle generation path or equivalent retained evidence

### Phase 2 verification summary

```text
Flutter API verified: yes
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2
Source/API class inspected: Size, Offset, Rect, EdgeInsets, Alignment,
                            BoxConstraints, SizedBox, Padding, Align, Center
Intentional deviations: documented above
```

## Phase 11 scrolling API verification record

Flutter API verified: yes

Flutter baseline: Flutter 3.47.2 / Dart 3.13.2

Source/API classes inspected:

- `ScrollView`
- `BoxScrollView`
- `ListView`
- `GridView`
- `SingleChildScrollView`
- Material `Scrollbar`

### Phase 11 compatibility scope

The Phase 11 public type hierarchy follows Flutter where that hierarchy maps
cleanly to Natively's native scrolling architecture: `ListView` and `GridView`
extend `BoxScrollView`, which extends `ScrollView`. `SingleChildScrollView` and
`Scrollbar` remain separate `StatelessWidget` APIs.

Natively does not mirror Flutter constructor options that require behaviour the
current native hosts do not implement. Those options are omitted from the
public API rather than accepted and rejected at runtime. The native-backed
scroll host and lazy viewport remain internal implementation details.

Parameters intentionally supported:

- vertical and horizontal `scrollDirection`
- `reverse`
- explicit `ScrollController`
- `padding`
- pixel `cacheExtent`
- fixed `itemExtent` for `ListView`
- existing `ListView`/`GridView` child delegates and finite lazy builders
- native `Scrollbar` opt-in using the platform scroll indicator
- `Scrollbar.controller` when it is the same controller as the descendant scrollable

Intentional omissions until native semantics exist:

- `PrimaryScrollController` inheritance
- custom `ScrollPhysics` and `ScrollBehavior`
- `shrinkWrap`
- viewport-relative cache extent
- scroll restoration and automatic keyboard-dismiss behaviour
- non-default drag, clip, or hit-test policies
- `prototypeItem` and `itemExtentBuilder`
- semantic child-count overrides and automatic keep-alive/repaint/semantic flags
- persistent/custom-painted scrollbar thumbs and tracks, thickness/radius styling,
  notification filtering, explicit scrollbar interaction, and orientation

Intentional deviations:

- Natively preserves Flutter's `ScrollView` -> `BoxScrollView` ->
  `ListView`/`GridView` type relationship, but the constructor surface is a
  native-supported subset rather than a source-complete Flutter clone.
- `BoxScrollView` matches Flutter's null-padding behaviour: ambient `MediaQuery.padding` is consumed only on the scroll main axis, explicit padding replaces it, and already-consumed ancestor insets are not re-added.
- Material `Scrollbar` is represented by the platform-native transient
  indicator rather than Flutter's `RawScrollbar` painting stack.

Conformance coverage:

- `packages/natively_widgets/test/scroll_api_fidelity_test.dart`
- `packages/natively_widgets/test/box_scroll_view_media_query_padding_test.dart`
- `packages/natively_widgets/test/scrollbar_test.dart`
- existing `scroll_view_test.dart`, `list_view_test.dart`, and `grid_view_test.dart`
