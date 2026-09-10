# Native Host Specification

## Purpose

The native host turns platform-neutral mutations into actual platform objects.

It must remain intentionally dumb about Natively framework semantics.

## Host responsibilities

The host owns:

- platform application lifecycle integration
- native object registry
- view/controller creation
- property application
- native frame application
- accessibility mapping
- native event capture
- intrinsic measurement
- native scrolling/list internals where specified
- navigation controller integration where specified

## Host non-responsibilities

The host does not own:

- Row/Column/Flex algorithms
- Padding semantics
- Element reconciliation
- StatefulWidget lifecycle
- BuildContext
- key matching
- widget compatibility
- Flutter-like constraint propagation

## iOS

Typical mapping examples:

```text
Text       -> UILabel
Button     -> UIButton
TextField  -> UITextField
Switch     -> UISwitch
Image      -> UIImageView
Scroll     -> UIScrollView
Lazy list  -> UITableView / UICollectionView where appropriate
Navigation -> UINavigationController where specified
```

A mapping may vary by API design and platform version.

## Android

Typical mapping examples:

```text
Text       -> TextView
Button     -> Button / Material-compatible native control by policy
TextField  -> EditText
Switch     -> Switch-compatible native control
Image      -> ImageView
Scroll     -> ScrollView
Lazy list  -> RecyclerView
Navigation -> Android navigation/activity/container policy
```

The exact component policy must be documented.

## Frame application

Natively layout produces logical `Rect` geometry.

The host converts that geometry to platform coordinates.

### iOS

Logical units normally map naturally to points.

### Android

Logical units must be converted to device pixels using the current density.

Rounding happens at this boundary.

## Intrinsic measurement

The host provides intrinsic metrics for native leaves.

Measurement must use the same effective native styling used during rendering.

If the displayed label uses:

- font size 17
- weight 400
- max lines 2

the measurement request must represent those same values.

Do not measure one style and render another.

## Environment snapshot

At frame/layout boundaries, the host supplies environment state including:

- viewport logical size
- safe/system insets
- density
- text scale
- keyboard insets
- layout direction
- locale where needed
- platform capability/version flags

Changes to environment state invalidate only the affected framework domains.

## Accessibility

Accessibility is a first-class native-host concern.

Native controls should retain native accessibility behaviour by default.

Natively may add platform-neutral semantic properties, but should avoid replacing native accessibility unless necessary.

## Native navigation

When Natively chooses native navigation controllers, the host owns platform transitions and container mechanics.

Dart still owns declarative application navigation state.

A dedicated navigation spec should be created before this feature is implemented.

## Native lazy lists

Lazy lists are allowed to delegate cell/view reuse and viewport mechanics to native list containers.

Dart still owns:

- logical item identity
- data changes
- event handlers
- declarative item construction contract

The design must avoid building an unbounded Dart layout tree for off-screen items.


## Reload/restart host lifecycle

The native host participates differently in hot reload and hot restart.

### Hot reload

The host remains alive.

Existing native controls should remain registered and mounted unless the canonical mutation stream removes or replaces them.

The host must not rebuild the native hierarchy merely because Dart code was reloaded.

### Hot restart

The host must provide a deterministic Natively reset operation that:

- removes or resets the Natively-owned root native hierarchy
- clears NodeId/native-object registry entries
- unregisters Natively callbacks
- clears pending host-side Natively state
- leaves the host application/runtime in a condition where a new Dart root can mount cleanly

This reset operation is part of the runtime/native-host lifecycle contract, not widget semantics.

Native code changes themselves are outside Dart hot reload and require rebuilding/restarting the native application.


## Host parity

iOS and Android need semantic parity, not implementation parity.

Do not force identical native implementation techniques when the platforms differ.

The shared contract is the mutation/native-model semantics.

## Debugging

Native hosts should expose debug-only introspection:

- NodeId
- native class
- parent NodeId
- current logical frame
- applied properties
- registered events

This makes cross-layer bugs diagnosable without leaking these internals into the public API.
