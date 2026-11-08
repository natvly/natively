# Stretch decoration reproduction

The native harness is shared with [AppBar probe support](../app_bar_supplementary_content_2026-11-07/REPRODUCTION.md).
Its UIKit and Android runs also generate the independent stretch fixtures.

## Pinned Flutter comparison

The pinned SDK is `/Users/binemmanuel/Projects/flutter-3.47.2-oracle`, commit
d3b14c876900e553bc736ca19295fc09e3853e8e. Copy
docs/tasks/stretchable_image_decoration_2026-11-07/probes/stretch_oracle_test.dart.txt to test/stretch_test.dart in the existing
temporary Flutter test project `/tmp/native-sizing-flutter-oracle`; run that SDK's
`flutter test test/stretch_test.dart`. This is an engine test with no device.
It verifies valid 96/240 destinations and the 16-unit centerSlice assertion.
It does not establish all image combinations or native platform conformance.

Generate the Android fixture before the linked native build:

```sh
swift docs/tasks/stretchable_image_decoration_2026-11-07/probes/MakeStretchFixture.swift /tmp/chat-android-contract-probe/app/src/main/res/drawable-mdpi/stretch.9.png
```
