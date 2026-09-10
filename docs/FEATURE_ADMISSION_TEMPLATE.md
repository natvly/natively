# Feature Admission Template

Use this before implementing a new public native-facing feature.

## Feature

`<name>`

## Capability class

- [ ] A: Native control
- [ ] B: Native composition/platform layer
- [ ] C: Native platform subsystem
- [ ] D: Graphics surface
- [ ] E: Unsupported

## Native mapping

### iOS

`<real UIKit/native subsystem>`

### Android

`<real Android View/native subsystem>`

## Node model

```text
Widget:
Element:
LayoutNode:
NativeNode:
PlatformObject:
```

State whether each exists.

## Layout impact

- [ ] none
- [ ] intrinsic measurement
- [ ] structural layout
- [ ] parent data
- [ ] new clipping/stacking boundary

## Event model

Describe event direction, scheduling, and reentrancy.

## Lifecycle

Describe update, unmount, hot reload, and hot restart behaviour.

## Public semantics

Describe observable behaviour.

## Unsupported behaviour

List it explicitly.

## Tests required

- [ ] unit
- [ ] property/invariant
- [ ] Flutter conformance
- [ ] mutation
- [ ] iOS integration
- [ ] Android integration
- [ ] lifecycle/reload


## Flutter API fidelity

If Flutter compatibility is claimed:

```text
Flutter class:
Flutter library:
Pinned Flutter version:
Constructor/signature verified:
Supported parameters:
Unsupported parameters:
Intentional Natively deviations:
```

- [ ] Actual Flutter public API was checked.
- [ ] No Flutter-looking parameters were invented from memory.
- [ ] Documentation examples use valid intended syntax.
