# Pinned Flutter divider oracle

Reference Flutter 3.47.2 and Dart 3.13.2 at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Evidence schema version 1,
2026-11-29.

```sh
flutter --version --machine
cd tool/flutter_divider_oracle
flutter test --reporter expanded
```

These tests cover Material 3 defaults, indents in both writing directions,
component theme precedence and mounted updates, interpolation, and a
physical hairline at 3×. The native acceptance separately checks actual
UIKit and Android paint.
