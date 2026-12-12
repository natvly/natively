# Native integration verification

`ios_counter_vertical_slice_test.dart` and `android_counter_vertical_slice_test.dart` start with the real Counter StatefulWidget and prove framework rebuild, Dart layout, stable native IDs, precise incremental materialisation, exact MutationBatch contents and equivalence to the full oracle. They need no native host.

`ios_vertical_slice_integration_test.dart` retains the lower-level binary FFI/host checks with manually authored logical nodes. On macOS it uses stub platform objects and injected events; it is not the final UIKit acceptance.

Real UIKit/Dart round-trip acceptance lives in `examples/counter/ios/RunnerTests/RunnerTests.swift` on iOS.
Real Android Views/Dart round-trip acceptance lives in `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt` and runs with `connectedDebugAndroidTest` on an emulator/device.
The Robolectric host, wire decoder, and density tests under `examples/counter/android/app/src/test/` are separate JVM tests; they do not prove the JNI/Dart round trip.
`spikes/flutter_zero/spike_app` is exclusively the Phase -1 feasibility spike.
