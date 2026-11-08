# Reproduction and evidence boundaries

Run commands from the repository root unless stated otherwise. Existing approved
targets only; the commands below do not create or clone a device.

```sh
bin/natively test packages/natively_widgets/test/text_paragraph_options_test.dart \
  packages/natively_widgets/test/text_max_lines_test.dart \
  packages/natively_widgets/test/rich_text_widget_test.dart \
  packages/natively_widgets/test/text_button_projection_test.dart \
  packages/natively_widgets/test/app_bar_subtree_test.dart \
  packages/natively_widgets/test/button_styling_variants_test.dart \
  packages/natively_ffi/test/text_paragraph_options_wire_test.dart

bin/natively test packages/natively_layout/test packages/natively_ffi/test test/layout \
  test/unit/chat_example_boundaries_test.dart test/unit/chat_example_identity_test.dart \
  test/unit/chat_example_test.dart test/unit/chat_message_rows_test.dart \
  packages/natively_widgets/test/app_bar_native_menu_test.dart \
  packages/natively_widgets/test/text_with_trailing_test.dart
```

The retained final logs establish 119 and 611 tests respectively before the final
example-only ellipsis/foreground declarations. Their focused follow-up passes 30 tests; it does
not imply that all earlier suites were rerun afterward.

```sh
bin/natively test test/unit/chat_example_identity_test.dart \
  test/unit/chat_example_boundaries_test.dart \
  packages/natively_widgets/test/text_paragraph_options_test.dart
```

From `native/ios`, choose a new result-bundle path for each run:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO -collect-test-diagnostics never \
  -resultBundlePath /tmp/native-paragraph-fresh.xcresult \
  -only-testing:NativelyIosTests/NativeParagraphTests \
  -only-testing:NativelyIosTests/TextParagraphOptionsTests \
  -only-testing:NativelyIosTests/NativelyIosTests/testNativeParagraphHostRetainsRootAndChildAndClears
```

Eight tests passed in native7; one additional RTL line-allocation test was added
and passed separately. Do not infer screenshot paint or spoken accessibility
from these geometry assertions.

From `examples/chat/android`:

```sh
./gradlew :app:testDebugUnitTest \
  --tests com.natively.android.NativeParagraphTest \
  --tests com.natively.android.TextLineLimitsTest
```

These 11 Robolectric tests use native graphics. They do not operate an older
physical device. No new device is provisioned by this unit-test command.

Pinned Flutter oracle, from `/tmp/native-sizing-flutter-oracle`:

```sh
/tmp/natively-review-flutter3472/bin/flutter test \
  test/text_contract_test.dart test/text_ellipsis_boundary_test.dart
```

Three tests pass. The initial line-limit oracle is retained separately as
`oracle/text_lines_test.dart.txt`; it is not counted as another current pass.
The manifest records the exact pinned framework revision. To recreate the
fixture, copy the retained oracle source into a disposable Flutter project using
that baseline; do not run Flutter test against Natively imports.

Build the normal example from `examples/chat`:

```sh
../../bin/natively build ios --simulator
../../bin/natively build apk
```

The task-owned all-mode fixture is `test/fixtures/text_paragraph_acceptance.dart`,
with `paragraph_sample.dart` beside it. The managed Chat target supplies its
facade dependency and assets; build it with the existing tool's `--target` option
pointing to the fixture's absolute path. It has six passive paragraphs and Scale,
Direction, Clear modes controls. Those controls are absent from normal Chat.

Actual iOS checks use the retained external `ControlTests.swift.txt` and public
`ChatNarrowContainer.m` fixture in Chat's paragraph-integration evidence. Its
native containment makes the bar itself 320/280 points; it does not change the
system keyboard width. Run the existing Control project with the same destination
and `-parallel-testing-enabled NO`; select only
`ControlTests/ControlTests/testGenuineNarrowNativeHeaderAndComposition`.
The final clean run injects only the native-width fixture, not glyph inspection.

Final example-only ellipsis/foreground rendering was checked separately:

```sh
xcodebuild test -project /tmp/natively-chat-ui/Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO -collect-test-diagnostics never \
  -resultBundlePath /tmp/chat-header-fresh.xcresult \
  -only-testing:ControlTests/ControlTests/testFinalEllipsisHeaderOnly
```

This final header-only check passes. Two final attempts at the full typing driver
fail before typing because XCTest targets an offscreen native keyboard key.
The final header-only check does not replace keyboard acceptance. Earlier passing
typing/send runs use the same framework build before the example-only label
declarations. Their retained logs remain separate from the failed repetitions.
The final driver source is retained under Chat's `final-sources` evidence folder.

Actual Android checks use Chat's retained `ContinuationQA.mjs` on emulator-5554,
with actual `wm size 840x2856` at density 480 for 280dp. The evidence ledger keeps
full screenshots/UI trees, disjoint target bounds, draft and reader checks. Restore
size and font settings afterward. The recording falls back to 720x1280 and is
motion evidence only; screenshot scale comparisons use full-resolution PNGs.

Logs retain failed candidates, fixture failures and intrusive diagnostics as well
as passing runs. A filename containing `red` is not itself proof of a failure:
consult the actual log result. Never replace historical hashes with later output.
