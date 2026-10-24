# Sheet navigation review — 2026-10-23

Runtime evidence is **iOS 27.0 only**, iPhone 18 Pro Max simulator
`394B2939-328F-412D-9199-74C45E9164E6`. No production source or test assertions
changed during this review. ADR-0040 remains Proposed.

| Run | Result | Log |
| --- | --- | --- |
| Full `NativelyIos` scheme | 141 executed, 1 skipped, 0 failures | [Native suite](natively-sheet-review-native.log) |
| `dart test test/tool` | 33 passed | [Tool suite](natively-sheet-review-tool.log) |
| Scene-hosted sheet tests | 3 passed | [Scene suite](natively-sheet-review-scene.log) |
| `ControlTests/testNativelySheetAppBar` | 1 passed, 24.446 seconds | [Control flow](natively-sheet-review-control.log) |

Scene selections: `testSheetChromeProgrammaticDismissal`,
`testSheetChromeRestoredAfterPreparationRollback`, and
`testSheetOwnsChromeDetentsAndReleasesAfterDismissal`. The failure injection
withholds replacement-sheet readiness during appearance and verifies the original
wrapper/item restoration and acknowledgement-delayed release. It passed in
1.734 seconds. This exercises successful completion of the async recovery path;
it does not prove that every reachable UIKit refusal/interruption calls back.

Counter was built through `bin/natively build ios --debug --simulator -t
lib/app_bar_sheet_main.dart` before running the real-touch Control flow. The
user-edited `lib/icon_button.dart` was not changed. All native runs disabled
parallel testing. `~/Library/Developer/XCTestDevices` was empty afterwards;
there were no clones to delete.

No missing-completion hang was reproduced, and the source/documentation audit
does not establish impossibility. No speculative fault, timeout, delegate or
ownership change was implemented. See [ADR-0040](../../../adr/0040-sheet-navigation-containment-and-recovery.md).
