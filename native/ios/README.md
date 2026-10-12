# iOS native host — Phase 4

The canonical host creates UIView, UILabel and UIButton from binary `MutationBatch` records. It applies Dart-computed frames directly, validates the entire batch before applying it, and retains UIKit objects across compatible property updates. Text measurement and other native controls are deferred.

`NativeNodeId(0)` is ordinary. The runner supplies an externally owned platform container; Dart creates a logical content node, then explicitly calls `natively_ios_mount_content_root`. Reparenting requires RemoveChild then InsertChild. Attached logical nodes cannot be deleted.

UIButton `.touchUpInside` maps to `onPressed`. The low-level `onTap` route remains available. Unregister removes the route; reset removes objects, hierarchy, events, mounted content and the dispatcher pointer. See [the exact ABI](../../docs/FFI_ABI.md) for signatures and pointer lifetimes.

## Verification layers

- `swift test --package-path native/ios`: macOS host/ABI tests using stub views; **not UIKit acceptance**.
- From this directory, `xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,name=iPhone 17'`: host tests compiled with real UIKit.
- From `examples/counter`, build with the pinned Flutter Zero toolchain: `flutter build ios --simulator --debug`.
- From its `ios` directory, `xcodebuild test -workspace Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=iPhone 17'`: complete framework Counter acceptance. Discover an installed simulator ID if names are ambiguous. Note that `spikes/flutter_zero/spike_app` is exclusively the Phase -1 feasibility spike.

The Runner target in `examples/counter` compiles the two canonical host source files directly by reference; it does not contain a separate rendering implementation. `RunnerTests.testCounterUIKitRoundTripRetainsObjects` invokes `UIButton.sendActions(for: .touchUpInside)`, waits for Dart's deferred flush, and checks `===` object identity, text, frames and FFI commit counts.

Current simulator evidence and physical-device status are in [the Phase 4 report](../../phase_4_implementation_report.md). macOS benchmark numbers must not be described as UIKit timings.
