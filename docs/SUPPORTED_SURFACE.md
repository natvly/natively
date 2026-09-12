# Supported Surface

This file is the authoritative feature-status ledger.

Public API documentation and marketing must not claim more support than this file records.

## Status meanings

- `planned`: specified but not implemented
- `experimental`: implemented but not yet at compatibility/stability bar
- `supported`: required tests pass and behaviour is documented
- `unsupported`: intentionally unavailable

## Foundation gate

| Feature | Status | Requirement |
|---|---|---|
| Flutter Zero feasibility spike | passed with accepted limitations | Verified on iOS/Android (spikes/flutter_zero/RESULTS.md) |
| Licence selection | decision pending | Required before public release/contributions |

## Core framework

| Feature | Status | Required before supported |
|---|---|---|
| Widget | experimental | In-memory lifecycle and compatibility tests passing (Phase 1) |
| StatelessWidget | experimental | In-memory lifecycle and element reuse tests passing (Phase 1) |
| StatefulWidget | experimental | In-memory lifecycle and state persistence tests passing (Phase 1) |
| State | experimental | In-memory lifecycle and setState tests passing (Phase 1) |
| BuildContext | experimental | In-memory lifecycle context subset (`widget`, `mounted`) (Phase 1) |
| Key | experimental | `Key`, `LocalKey`, `ValueKey<T>` identity tests passing (Phase 1) |
| inherited dependencies | planned | dependency invalidation tests |


## Geometry

| Feature | Status | Requirement |
|---|---|---|
| Size | experimental | Value type equality, operations, and constraints handling (Phase 2) |
| Offset | experimental | Value type equality, vector operations, and positioning (Phase 2) |
| Rect | experimental | Value type geometric operations and derived rects (Phase 2) |
| EdgeInsets | experimental | Inset arithmetic, size/rect deflation, non-negative assertions (Phase 2) |
| Alignment | experimental | Fractional coordinates and alongOffset positioning (Phase 2) |

## Layout

| Feature | Status | Conformance |
|---|---|---|
| BoxConstraints | experimental | Invariant & property tests (`test/invariants/box_constraints_property_test.dart`) |
| SizedBox | experimental | Flutter fixtures (`sized_box_tight.json`, `sized_box_override.json`) |
| Padding | experimental | Flutter fixture (`padding_basic.json`) |
| Align | experimental | Flutter fixture (`align_center.json`) |
| Center | experimental | Flutter fixture (`nested_acceptance_001.json`) |
| Row | planned | Flutter fixture |
| Column | planned | Flutter fixture |
| Flexible | planned | Flutter fixture |
| Expanded | planned | Flutter fixture |
| Stack | planned | Flutter fixture |
| Positioned | planned | Flutter fixture |
| Container | planned | composition semantics |

## Native controls

| Feature | Status | iOS | Android |
|---|---|---|---|
| Text | planned | UILabel | TextView |
| Button | planned | UIButton | native button |
| TextField | planned | UITextField | EditText |
| Switch | planned | UISwitch | native switch |
| Image | planned | UIImageView | ImageView |
| ScrollView | planned | UIScrollView | ScrollView |
| LazyList | planned | UITableView/UICollectionView | RecyclerView |


## Runtime and tooling

| Feature | Status | Notes |
|---|---|---|
| Flutter Zero runtime adapter | planned | Initial runtime/tooling substrate |
| application bootstrap | planned | Through runtime adapter |
| hot reload / reassemble | planned | Must preserve compatible State/identity |
| hot restart / reset | planned | Must reset framework + native host state |
| VM service/debug integration | planned | Reuse substrate |
| build/run integration | planned | Reuse Flutter Zero/Flutter tooling where practical |


## Engine

| Feature | Status |
|---|---|
| Element reconciliation | experimental (in-memory in `natively_framework`; engine integration planned) |
| dirty rebuild scheduling | experimental (in-memory in `natively_framework`; engine queue planned) |
| layout invalidation | experimental (in-memory in `natively_layout` `LayoutOwner`; engine integration planned) |
| native-state diff | planned |
| mutation batching | planned |
| development transport | planned |
| FFI transport | planned |

## Policy

Never mark a feature `supported` in the same commit that merely introduces its first implementation unless all required tests and documentation are already present.

A stub is not experimental. It is unsupported.


## Specialised subsystems

| Feature | Status | Specification |
|---|---|---|
| Text input/focus/IME | planned | `docs/TEXT_INPUT.md` |
| Animation subsystem | planned | `docs/ANIMATIONS.md` |
| Graphics surface | unsupported | Requires future ADR |
