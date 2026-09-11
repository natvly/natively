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
| Widget | planned | lifecycle tests |
| StatelessWidget | planned | lifecycle tests |
| StatefulWidget | planned | lifecycle tests |
| State | planned | lifecycle tests |
| BuildContext | planned | dependency tests |
| Key | planned | identity tests |
| inherited dependencies | planned | dependency invalidation tests |

## Layout

| Feature | Status | Conformance |
|---|---|---|
| BoxConstraints | planned | invariant tests |
| SizedBox | planned | Flutter fixture |
| Padding | planned | Flutter fixture |
| Align | planned | Flutter fixture |
| Center | planned | Flutter fixture |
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
| Element reconciliation | planned |
| dirty rebuild scheduling | planned |
| layout invalidation | planned |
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
