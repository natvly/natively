# Implicit layout animations

Change a widget's target value through ordinary state, and Natively animates
to that value. A growing container in a `Row` moves its siblings. A control
inside or alongside the moving layout remains a native hit target at its
committed position.

```dart
AnimatedContainer(
  width: expanded ? 240 : 64,
  height: 52,
  duration: const Duration(milliseconds: 300),
  curve: Curves.easeInOut,

  decoration: BoxDecoration(
    color: expanded ? const Color(0xff43895e) : const Color(0xff486ba8),
    borderRadius: const BorderRadius.all(Radius.circular(4)),
  ),

  child: const Center(child: Text('Details')),
)
```

| Widget | Values that animate |
| --- | --- |
| `AnimatedContainer` | Width and height, explicit box constraints, alignment, padding, margin and background decoration |
| `AnimatedPadding` | Physical and directional insets |
| `AnimatedAlign` | Physical and directional alignment, width factor and height factor |
| `AnimatedPositioned` | A `Stack` child's left, top, right, bottom, width and height. The `fromRect` constructor sets left, top, width and height. |
| `AnimatedPositionedDirectional` | A `Stack` child's start, top, end, bottom, width and height |
| `AnimatedSize` | A retained child's measured width and height, with alignment and clipping inside the current animated allocation |

Keep the widget's type and key stable across target changes. The first build
uses the initial values. Null values appear or disappear immediately.
A value change during a run retargets from the current sample. A duration
change on its own applies to the next run. A curve change re-evaluates the
current progress before a simultaneous retarget, following the pinned
Flutter behavior. Child changes use normal widget reconciliation.
Interpolating box constraints requires each paired bound to be finite at
both ends or unbounded at both ends.

`AnimatedSize` forwards the original constraints to its child. It
interpolates the size reported to its parent, so siblings keep moving with
the mounted box. When the child is itself changing size from layout to
layout, the box follows it until it settles. Growth and shrink both use
`duration`. The default rectangular clip is active while the child is
larger than the allocation. For the supported clip modes and verified
runtimes, see the [AnimatedSize contract](tasks/remaining_public_apis_2026-12-02/animated-size-validation.md).

`onEnd` runs once on an ordinary event turn after the endpoint is committed.
It can update state or start another transition. Replacing an unfinished run
or removing its widget discards its completion. A zero-duration change
commits immediately and delivers the same completion. Natively uses five
percent of the configured duration when the active media environment requests
reduced motion. Older native host binaries without display-pulse support
commit the new values immediately and deliver completion.

These APIs are experimental. `AnimatedContainer.decoration` accepts the
same `Decoration?` type as `Container`. Use `color` as a shorthand or
provide `decoration`. `BoxDecoration` interpolates color, corner radii,
borders, normal shadows and supported gradients. Image opacity can
animate when the image and geometry agree or one image is absent. Changes
between different image paints switch at the midpoint, as does the box
shape. The [decoration contract](tasks/animated_container_decoration_2026-11-28.md)
lists the inherited native rendering limits and intentional differences.

Foreground decoration, transform, transform alignment and clipping
remain deferred for AnimatedContainer. AnimatedOpacity still needs
native compositing and accessibility work.
The [remaining surface inventory](adr/0067-implicit-layout-animation.md#deferred-api-boundaries)
records the platform requirements for those widgets.

Run the [Counter example](../examples/counter/lib/implicit_animation_example.dart)
from the example directory on an existing target.

```sh
natively run -t lib/implicit_animation_example.dart
```
