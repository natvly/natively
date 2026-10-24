# Newly attached views during rotation — 2026-10-24

## Result and scope

Confirmed and fixed the growing-block defect in iOS mutation application. Retained views still animate their canonical geometry changes with UIKit. Newly created, recycled, reattached or first-framed views receive their initial geometry without inheriting the surrounding animation. No ABI, public API, structural-layout ownership or scrolling-policy change.

The affected module is the iOS native host. The implementation extends the existing recycling animation-suppression helper and existing batch-local recycling-ID set; it adds no persistent coordination state. Outside UIKit animation contexts, fresh/reattached application is unchanged. Recycled-object suppression remains as before.

## Confirmed cause

Runner's `viewWillTransition(to:with:)` delivers environment updates and two ordinary runtime-frame flushes inside `coordinator.animate(alongsideTransition:)`. This correctly puts retained frame changes inside UIKit's rotation animation. Previously the host also applied newly introduced frames in that context. Those views acquired `position` and `bounds.size` animations from zero/default or detached geometry.

The independent regression test applies one mutation batch inside `UIView.animate`, confirms `UIView.inheritedAnimationDuration > 0`, and inspects actual layer animations. Before the fix, fresh, reattached and prior-batch-created/first-framed nodes fail the no-animation assertions. The retained view has both animation keys. Recycling already suppressed animations before this task.

- [Before-fix regression excerpt](before-native.excerpt.log)
- [iOS 27 full-suite result and layer observations](full-native-27.excerpt.log)
- [iOS 26.4 full-suite result and layer observations](full-native-26.excerpt.log)

Apple documents [inheritedAnimationDuration](https://developer.apple.com/documentation/uikit/uiview/inheritedanimationduration) and [performWithoutAnimation](https://developer.apple.com/documentation/uikit/uiview/performwithoutanimation(_:)). These establish how ambient animation and its suppression work. The specific UITableView insertion behavior below is empirical evidence, not an Apple-documented guarantee.

## Independent UIKit baseline

A disposable plain UITableView fixture uses 100,000 numbered colored rows, 116-point total row pitch, and a native large-title navigation bar. XCUITest rotates portrait → landscape → portrait at the top, then after 12 fast swipes at a distant position. A disposable cell observer records frames, inherited animation duration, layer animation keys and presentation frames.

On both runtimes, retained cells have position/bounds animations under a 0.3-second rotation context. Newly exposed lower cells have full 440 × 116 frames, no animation keys and no presentation layer at `willDisplay`. A previously visible/reentering edge cell can retain geometry animations; not every `willDisplay` callback means a newly introduced cell.

- [iOS 27 UIKit observations](uikit-27-observations.txt), [touch sequence](uikit-27-touch.excerpt.log)
- [iOS 26.4 UIKit observations](uikit-26-observations.txt), [touch sequence](uikit-26-touch.excerpt.log)

## Recorded visual comparison

App builds used the verified pinned Flutter Zero runtime. The disposable Natively fixture copies the owner's icon-button screen with a 100,000-row separated list and 10-point separators. The owner's source file was not edited. UIKit and Natively were recorded with `simctl io … recordVideo`; orientation was driven by `XCUIDevice.shared.orientation`.

Videos were decoded preserving variable frame timestamps. Each overview samples up to 30 distinct decoded frames from a three-second rotation window; the checked-in images retain the first 18 samples. These are manual visual checks, not an exhaustive automated defect count or performance benchmark. The automated touch tests establish that the sequence completed; the screenshots and layer observations establish the geometry result.

| Runtime / build | Top landscape → portrait | Distant rotation | Result |
| --- | --- | --- | --- |
| iOS 27, before fix | [Frames](before-27-top.jpg) | Recorded | Reproduced half-width growing Item 6 block around 15.52–15.70 s |
| iOS 27, fixed | [Frames](after-27-top.jpg) | [Frames](after-27-distant.jpg), Items 228–234 | No small/growing newly exposed rows observed |
| iOS 26.4, fixed | [Frames](after-26-top.jpg) | [Frames](after-26-distant.jpg), Items 252–258 | No small/growing newly exposed rows observed |
| iOS 27, UITableView | [Frames](uikit-27-top.jpg) | [Frames](uikit-27-distant.jpg), offset ≈28,173 pt | New lower cells start with full geometry; retained cells animate |
| iOS 26.4, UITableView | [Frames](uikit-26-top.jpg) | [Frames](uikit-26-distant.jpg), offset ≈30,539 pt | Same distinction |

The full local recordings and decoded frames remain in `/tmp/natively-rotation-20261024/`: `natively-before-27.mp4`, `natively-after-27.mp4`, `natively-after-26.mp4`, `uikit-27.mp4`, `uikit-26.mp4`. Large videos/build logs are not included in the evidence folder.

## Native validation

| Runtime / destination | Full NativelyIos suite | Real Natively rotation flow | Plain UIKit rotation flow |
| --- | --- | --- | --- |
| iOS 27.0 / `394B2939-328F-412D-9199-74C45E9164E6` | 154 tests, 1 skipped, 0 failures | Passed, 58.053 s | Passed, 59.600 s |
| iOS 26.4 / `21D1D23A-4F67-45D6-8002-4522F9BC3403` | 154 tests, 1 skipped, 0 failures | Passed, 61.717 s | Passed, 57.215 s |

[Fixed iOS 27 touch sequence](natively-after-27-touch.excerpt.log), [fixed iOS 26.4 sequence](natively-after-26-touch.excerpt.log), [before sequence](natively-before-27-touch.excerpt.log).

The permanent regression covers fresh views, recycled UILabel identity, a detached/reattached retained identity with frame-before-insert ordering, and a UIScrollView created in a prior batch receiving its first frame. It independently asserts final rectangles, absence of animation keys for initial application, and presence of both position/bounds animations for the retained view.

## Android audit only

Verified AVD `Pixel_9_Pro_Fold`, explicit target `emulator-5554`. Repeated the top and distant rotation workload, confirming 2424 × 1080 landscape and 1080 × 2424 portrait dimensions. [Recorded orientation observations](android-verified-observations.txt), [distant transition frames](android-distant.jpg). The local full video is `android-verified.mp4` in the artifact directory above.

No analogous individual-row growing blocks were observed. Android's whole-window snapshot/crossfade transition is visible and differs from UIKit's animation; this is not a claim of perfect frame continuity. The host applies child frames through `NativelyViewGroup.setChildFrame`/`View.layout`; MainActivity's configuration callback has no equivalent UIKit ambient UIView animation context. Android code was not changed. Rotation settings were restored and the emulator started for this audit was stopped.

## Ownership and existing abstractions

Existing abstractions inspected:
- Host `phaseB` mutation application and its batch-local recycled-node tracking.
- Existing recursive animation clearing, CATransaction disable-actions and UIView.performWithoutAnimation helper.
- Runner environment/ordinary runtime-frame delivery during view-controller transitions.
- NativelyScrollView's existing offset-ownership and scoped preparation paths.

Reason a new abstraction is necessary: none; the existing helper and batch-local set are extended.

Ownership analysis:
- Dart owns structural constraints, sizes and canonical frames.
- Natively owns application of those mutations to platform views, including initial attachment.
- Native platform owns the rotation animation and interpolation of retained geometry.

Platform requirement being satisfied: initial view geometry must not interpolate from an unrelated/default rectangle merely because it is applied inside a platform transition.

Why existing ownership is insufficient: the host previously distinguished recycled views but let other initial attachments inherit UIKit's ambient animation. The fix changes application of initial state, not who calculates layout or owns rotation.

## Runner ownership proposal — not implemented

Runner's comment limits it to platform/window infrastructure, but `viewWillTransition` currently also encodes runtime-specific environment delivery and two-flush ordering. A future approved change should centralize that ordering in the shared iOS host/runtime-adapter integration, leaving Runner to forward the native transition. That would give generated apps a single maintained integration contract. This task neither moves the code nor changes its timing.

## Restoration and limits

[Restoration hashes](restoration.txt) confirm both Control sources restored byte for byte, with their pre-existing changes preserved. Disposable Dart probe source was removed; the owner's screen and Runner are unchanged. Only the host fix, regression test and this evidence folder are added to the pre-task tree. No XCTestDevices clones remain. Android settings were restored.

The registry lookup, active-gesture remap, status-bar scroll-to-top and scoped synchronous range preparation code are untouched. No physical iPhone run was made; final device feel remains for the owner. No claim is made about untested iOS releases. Runner consolidation is a proposal only. Nothing was staged, committed or pushed; Phase 15 remains incomplete.
