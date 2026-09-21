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

Required whenever the feature adds, changes, or completes a Flutter-like public API.

```text
Flutter class/constructor:
Flutter library/source:
Pinned Flutter version:
Constructor/signature verified:
Intentional Natively deviations:
```

Audit the **entire relevant pinned-baseline constructor/property surface**, not only the parameters planned for implementation:

| Flutter parameter/property | Classification | Evidence / owner / reason |
| --- | --- | --- |
| ... | admitted now / deferred / not admitted | ... |

- [ ] Actual pinned Flutter public API was checked before implementation.
- [ ] Every constructor parameter and relevant public property is classified.
- [ ] Every deferred item names a later subsystem/phase and a concrete native implementation path.
- [ ] Every not-admitted item records the native-capability reason.
- [ ] The full audit was repeated after implementation before completion.
- [ ] No Flutter-looking parameters were invented from memory.
- [ ] Documentation examples use valid intended syntax.
