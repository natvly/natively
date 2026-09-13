# Native integration verification

`ios_counter_vertical_slice_test.dart` starts with the real Counter StatefulWidget and proves framework rebuild, Dart layout, stable native IDs, precise incremental materialisation, exact MutationBatch contents and equivalence to the full oracle. It needs no native host.

`ios_vertical_slice_integration_test.dart` retains the lower-level binary FFI/host checks with manually authored logical nodes. On macOS it uses stub platform objects and injected events; it is not the final UIKit acceptance.

Real UIKit/Dart round-trip acceptance lives in the existing Flutter Zero runner's `ios/RunnerTests/RunnerTests.swift`. It uses UIButton action dispatch and object identity assertions. Android and native text measurement are outside Phase 4.
