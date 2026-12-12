# Body-slot regression: failing before, passing after

Test: `NativelyIosTests.testBodyAvatarHostKeepsButtonInItsOriginalParent`,
native/ios/Tests/NativelyIosTests/NativelyIosTests.swift. The independent test
asserts the actual UIButton remains in its original parent, the passive slot is
its descendant, body mode is set, no ancestor accessibility enumeration exists,
outer frame/control identity survive preferred-size updates and content removal
keeps the original button/parent.

Cause: the existing subtree association loop computed body eligibility but still
removed the button from its parent and constructed the slot in AppBar mode. A body
slot then reinserted its own ancestor through the wrong hosting path, creating a
UIKit layer cycle. Correction is through the same association owner: preserve the
body button's parent and forward the computed body flag to the existing slot.
AppBar attachment, fitting and doubled-background policy remain unchanged.

The before run uses a disposable copy at
`/Users/binemmanuel/.codex/tmp/natively-body-menu-20261104/native-before`.
Only these two corrections are reversed there:

```swift
// Correct production code:
if !body { button?.removeFromSuperview() }
slot = NativelySubtreeSlot(button: button, body: body)

// Isolated failing-before copy:
button?.removeFromSuperview()
slot = NativelySubtreeSlot(button: button)
```

Build for testing succeeded. The test reports `CALayerInvalid: ... part of cycle
in its layer tree`, then fails body/parent/accessibility/update/removal assertions.
See logs/native-before-test.log.txt. Production code was never reverted.
The corrupted before hierarchy stalls during cleanup after those assertions.
After sampling, only this test's xctest runner was terminated; xcodebuild reports
TEST EXECUTE FAILED (exit65). The retained sample distinguishes this bounded
termination from an ordinary completed failing suite. No unrelated process was
stopped. No final before-state screenshot is claimed from the invalid hierarchy.
The identical test passes after the correction in logs/native-ios-accepted.log.txt
(0.011 seconds); the complete focused suite is31pass, including18 existing fitting
and8 subtree tests. Actual avatar input passes on iOS26.4/27.0 separately.

Reproduce in an isolated native package copy, an existing authorized simulator
and explicitly disable parallel testing/device cloning:

```sh
xcodebuild build-for-testing -scheme NativelyIos \
  -destination id=394B2939-328F-412D-9199-74C45E9164E6 \
  -parallel-testing-enabled NO -derivedDataPath ../native-before-build \
  -only-testing:NativelyIosTests/NativelyIosTests/testBodyAvatarHostKeepsButtonInItsOriginalParent
xcodebuild test-without-building -scheme NativelyIos \
  -destination id=394B2939-328F-412D-9199-74C45E9164E6 \
  -parallel-testing-enabled NO -derivedDataPath ../native-before-build \
  -only-testing:NativelyIosTests/NativelyIosTests/testBodyAvatarHostKeepsButtonInItsOriginalParent \
  -resultBundlePath ../native-before.xcresult
```

Do not run the reversed source in the shared production checkout. This native
regression is distinct from the unfixed simultaneous-sibling publication blocker
documented in the ledger.
