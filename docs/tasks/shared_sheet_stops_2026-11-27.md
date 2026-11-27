# Shared native sheet stops

The [approved navigation decision](../adr/0023-native-navigation-and-routing.md#shared-native-sheet-stops--approved-in-coordinating-review)
adds declarative rest positions to the existing modal sheet presentation.
[Application examples and fallback rules](../NATIVE_SHEETS.md#declare-resting-positions)
cover a content-sized picker, a mixed three-position sheet and a full-height note editor.

## Existing ownership

- NavigationPresentation and the routed, declarative and imperative entry
  points already own creation configuration and route lifetime. They retain
  an immutable authored list and opening choice as part of that identity.
- The configured navigation codecs already transmit and acknowledge the full
  creation identity. Shared stops need a versioned suffix inside that record
  because the existing options express only platform-specific state and sizes.
- The native host already measures route bounds and sends a separate finite
  offer for content-fitting Android sheets. UIKit reuses that offer, and both
  hosts reuse the same Dart layout and returned frame. An explicit sized stop
  uses the measured viewport even when the child wants less or more space.
- UIKit and Material own selection, animation, nested scrolling, keyboard
  adaptation and native dismissal. There is no Dart gesture recognizer or
  second pass to size the sheet.

## Native verification

UIKit already exposes native detents starting with iOS 15, but requires iOS 16
for custom sizes. In a standalone iOS 26.4 reference, a measured content
request of 180 points produced 214 points of logical bounds including the
34-point bottom safe area. Changes to 320 and 140 measured 354 and 174
points. The physical screen frame also reflected UIKit's own transform.
The integrated iOS 27.0 touch driver resolved the content picker, dragged
the mixed sheet through full, half and fixed positions, restored the sheet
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
and reject malformed shared records. The old-host Navigator test confirms
rejection before a preparation mutation is produced.

## Reproduce

Build `examples/counter/lib/native_sheet_stops_main.dart` for the test
platform. Use an approved existing target. For Android, install the fixture
APK and Android test APK, then select the shared test:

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
  -only-testing:ControlTests/SharedSheetStopsTests/testSharedStopsNativeDragsAndEditor
```

## Compatibility boundary

Flutter API verified against 3.47.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart 3.13.2. Flutter has
no equivalent NavigationPresentation or SheetStop. The Flutter
ModalBottomSheetRoute and DraggableScrollableSheet own their transitions
and scrolling differently. Arbitrary Android stops, retained-route option
changes, selected-stop streams and programmatic live selection remain
outside this feature. The native capability distinguishes old hosts, the
iOS 15 large fallback and hosts that support custom shared positions.
The iOS 15 fallback was not exercised on an installed runtime. The
integrated iOS 26.4 test could not start in the local XCUITest runner, so
the iOS 26.4 evidence is from the standalone UIKit geometry check.
