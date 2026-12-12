# Platform-owned native sheet positions

[ADR-0023](../adr/0023-native-navigation-and-routing.md#platform-owned-sheet-positions--approved-in-coordinating-review)
records the platform-local API. The [native sheet guide](../NATIVE_SHEETS.md#declare-platform-resting-positions)
has Android-only and iOS-only pickers, an Android half/full sheet and a
full-height Notez-style editor. The runnable app for verification is Counter.

## Cause and ownership

The superseded local API required a presentation-level list before creating
a route with an Android geometry override. Constructing a NativePageRoute
with `useSharedStops: false` and `initialState: expanded` reproduced
`ArgumentError: A shared opening stop or override requires stops.` during
the shared snapshot check. Instead, each platform option constructor now
owns list validation and an immutable copy. An Android-only declaration
requires only Android options, and an iOS-only declaration requires only iOS
options.

- Dart owns authored options, logical route identity and ordinary child layout.
- The native model and existing configured navigation codecs frame each option
  in its platform section. The layout offer and measured frame use the
  existing route host channels. Older hosts receive their supported native
  projection, with no change to Dart route identity.
- UIKit and Material own selection, dragging, resize, keyboard and dismissal.
  The existing primary-scroll selector enrolls a body scroll with Material
  for its stop-list path. There is no new synchronization stage or layout
  traversal.

## Native verification

UIKit already exposes native detents starting with iOS 15, but requires iOS 16
for custom sizes. In a standalone iOS 26.4 reference, a measured content
request of 180 points produced 214 points of logical bounds including the
34-point bottom safe area. Changes to 320 and 140 measured 354 and 174
points. The physical screen frame also reflected UIKit's own transform.
The iOS 27 touch driver used the iOS-only content/large picker and dragged
the combined fixture through its independent iOS 120-point, 400-point and
large detents, restored the sheet
after compact adaptation, compared coincident content/full against omitted
defaults, and edited and saved the full-height note.
[UIKit custom detents](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller/detent/custom(identifier:resolver:))

Material Views 1.14.0 provides collapsed, expanded and half-expanded
positions. In the standalone API 36 reference, fit-to-contents with a
600-pixel peek and a 72-pixel bottom inset rested at y=2,184 or y=0. The
non-fit reference also rested at y=1,428. Its restricted skip-half hook does
not cover every nested release, so one- and two-stop configurations use
fit-to-contents. A three-stop configuration supplies all three stock
positions. On the integrated API 36 fixture, the mixed positions were
432, 1,464 and 2,856 pixels, including native inset space. Rotation
recomputed the half stop to 676 pixels. Entry selection did not replay
after a drag or a keyboard change. The independent API 24 fixture rested
at 336, 1,008 and 1,920 pixels for the same mixed list, including native
inset space, and recomputed half to 540 pixels in landscape.
[Pinned Material behavior](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java)

The Android content-plus-full fixture initially exposed a feedback loop.
Material added 156 pixels of top status-bar padding at full, reducing the
route's layout offer from 2,784 to 2,628 pixels. Reading that smaller Dart
extent as a new peek moved the sheet off the top edge, which removed the
padding and reversed the change. The host now recognizes content that fills
the offer that produced its frame. The two positions then share the full
rest without replaying selection or intercepting drag.

Material discovers the body through Android's nested scrolling contract.
On API 24 and 36, a body swipe scrolls at the half stop with the outermost
eligible scroll enrolled and `draggableOnNestedScroll: false`. With the
option omitted, a body swipe at its boundary expands the sheet on both
versions. Header drags still select the physical positions. A widget test observes
the native property moving from one retained candidate to the next and
clearing on retirement while the scroll frames stay the same.

The Android default and stock ownership suite covers omitted geometry,
growth and shrink, the software keyboard, native drag, and predictive Back
without new stop settings. The wire tests keep the exact previous payloads
and reject malformed platform records. The mounted Navigator tests exercise
both older host platforms. An unsupported active field fails before native
preparation, and an inactive new field is omitted while the existing active
options settle normally.

The Android-only half/full and content/full touch flows passed on API 24 and
36. The API 24 legacy configured-sheet flow also passed. The API 36 stock
checks matched native opening heights, resize and dismissal. The separate
appearance suite has an intermittent keyboard-inset assertion on a theme
change. The same assertion failed on a rerun against the preceding commit.
The iOS 27 touch test and seven isolated UIKit/codec tests passed.

## Reproduce

Build `examples/counter/lib/native_sheet_stops_main.dart` for the test
platform. Use an approved existing target. For Android, install the fixture
APK and Android test APK, then select the platform sheet test:

```sh
adb -s "$ANDROID_DEVICE" shell am instrument -w -r \
  -e sheetStops true \
  -e class com.natively.android.SheetStopsRuntimeTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Install the Counter simulator build first on iOS, then run its touch driver:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control -destination "platform=iOS Simulator,id=$IOS_SIMULATOR_ID" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:ControlTests/PlatformSheetStopsTests/testNativeDetentsAndEditor
```

## Compatibility boundary

Flutter API verified against 3.47.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart 3.13.2. Flutter has
no equivalent NavigationPresentation, IOSSheetDetent or AndroidSheetStop.
Flutter's ModalBottomSheetRoute and DraggableScrollableSheet own their
transitions and scrolling differently. Arbitrary Android stops, retained-route
option changes, selected-stop streams and programmatic live selection remain
outside this feature. The capability queries distinguish Android stop-list
support and actual iOS content fitting. An isolated UIKit test verifies the
iOS 15 mapping to native large on a newer runtime. No iOS 15 runtime was
installed. The iOS 26.4 standalone geometry check preceded the API move.
