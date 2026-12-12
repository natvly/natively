# Resting body placement under a UIKit AppBar

On a pushed iOS page, a plain Scaffold body and a body containing an opted-out
scroll both began at the local top under a managed AppBar. The managed bar has
no Dart frame. UIKit reported the correct top safe inset, but only explicit
SafeArea or the route's designated automatic content scroll consumed it.

The `natively_widgets` Scaffold and its existing measured slots now allocate a
body without automatic content scrolling below the ordinary page's native bar.
The existing route-local selection identifies who consumes that space.
UIKit still owns its bar, automatic insets, scroll offsets and transitions.
Dart consumes the reported inset structurally and removes that same amount
from residual body media. The measured-slot refinement resolves a primary
scroll that mounts during first layout, before publication. There is no new
native property, wire change or synchronization phase.
[Accepted scope](../adr/0023-native-navigation-and-routing.md#accepted-amendment-resting-body-below-an-ordinary-ios-appbar)

## Verification

The same disposable public `NativePageRoute` fixture ran before and after on
an existing iPhone 17e simulator with iOS 27.0. Mounted XCTest measured
the first real body button and the native navigation bar, in logical points.

| Pushed body | Before Y | After Y | Bar bottom |
| --- | ---: | ---: | ---: |
| Standard static | 0 | 101 | 101 |
| Medium static | 0 | 153 | 153 |
| Large static | 0 | 153 | 153 |
| Standard explicit extension | 0 | 0 | 101 |
| Large explicit extension | 0 | 0 | 153 |
| Standard explicit SafeArea, default and extended | 101 | 101 | 101 |
| Standard automatic scroll, default and extended | 101 | 101 | 101 |
| Large automatic scroll | 153 | 153 | 153 |
| Standard opted-out scroll | 0 | 101 | 101 |

All eleven candidate closures passed. The four incorrect baseline placements
failed as expected. The automatic scroll viewport still started at y=0 with
one UIKit top inset and its matching resting offset. Native scrolling moved
its content behind the bar. The test returned to the starting page between
cases through the native navigation controller.

The retained public fixture passed all five combinations of direct/extracted
chrome and normal/extended geometry. The default and extended bare body labels
were at y=101 and y=0 respectively. The separate explicit SafeArea label stayed
at y=117, including the app's extra 16 points. Wrapper State and native label
identity were retained. The editor became first responder with the same body
position. The software-keyboard frame was absent in the simulator run, so that
additional keyboard assertion did not pass. The pushed-page test finished with
zero failures independently.

Dart recorded 1,528 widget, 333 layout and 287 SDK passes. The independent
Flutter 3.47.2 / Dart 3.13.2 top extension oracle was regenerated from the
pinned framework revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. Its
ordinary body began after the measured bar and consumed top media, and the
extended body began at zero and retained the offered padding. The existing
[28-entry Scaffold audit](phase_15e_bottom_body_extension_preimplementation.md#3-pinned-flutter-api-audit-and-semantic-precedent)
still applies. Natively's primary scroll uses native insets and a full
viewport with both flag values. Sheet placement is specified separately.
Older iOS runtimes and physical devices were outside this runtime run.
