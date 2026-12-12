# Android AppBar outlined button press shape

FreshLine's trailing Notifications action is an outlined icon button with a
58 dp fitted box, a 25 dp bell and explicit fill and stroke. The reproduction
changed only `IconButton.styleFrom(foregroundColor: ...)` in the same mounted
action. It ran on an existing Pixel 9 Pro Fold API 37 emulator, at 3 px/dp in
compact posture and dark appearance.

The shared Dart style derives a pressed overlay from its foreground. Android
reports actual contact, and the derived overlay reaches the retained
`MaterialButton` through the existing button-property update. Previously
that update also set the overflow item's unchanged title, content description
and enabled state. The native stack showed `MenuItemImpl.setTitle` and
`setEnabled` invoking the presenter, then
`BaseMenuPresenter.updateMenuView` clearing pressed state and jumping
drawables while the pointer was still down.

The Android host now updates hosted menu labels and enabled state only when
their values change. It retains the parent-supplied layout parameters as well.
The old fitter assigned `Toolbar.LayoutParams` to a retained child of
`ActionMenuView`. Presenter refresh had masked this incompatible parameter
type by converting it before layout. The host now updates dimensions on the
parent's existing parameters when the size changes.

## Rendered verification

Width of the painted top-corner scanline, 3 px inside the outline's top
edge, measured against the outside background. The button view and fitted
outline extents were 174 × 174 and 150 × 150 px respectively.

| Implementation | At rest | While held after settling | After release settles |
| --- | ---: | ---: | ---: |
| Before, foreground omitted | 48 px | 130 px | 48 px |
| Before, authored foreground | 48 px | 50 px | 48 px |
| After, authored foreground | 48 px | 130 px | 48 px |
| Stock Expressive outlined with the same foreground | 48 px | 130 px | 48 px |

All three working controls widened the contour after contact and showed
intermediate widths on release. The stock comparison used an independently
constructed `MaterialToolbar` with an MDC 1.14.0 outlined
`MaterialButton`, matched bounds, paint, and glyph. Adding a constant
custom ripple color to stock also preserved the morph.

The patched control kept the same button and background through a live accent
update and through clearing foreground while held. The held press completed. Four
enabled pointer releases invoked four callbacks. The disabled pointer
sequence produced zero new callbacks or contour motion. The uninstrumented
FreshLine app reached the workspace through the local demo sign-in and
matched the stock settled contour with its authored glyph color, stroke,
fill and size.

The host regression mounts a real AppBar action and an ordinary neighbor,
holds the action's native pressed state through overlay addition and removal,
checks retained identity, and measures a live resize using its original
layout parameters. Disabling deliberately ends the press. The regression
fails on the previous host when adding the overlay.

Dart owns declared colors and callbacks. The Android host publishes actual
style, layout and overflow metadata changes. MDC and AppCompat own the
shape, press lifetime and presenter behavior. This is an Android host fix
under the existing [button ownership contract](../adr/0037-button-content-projection-and-native-fitting.md).
It introduces no public API or ABI fields.
