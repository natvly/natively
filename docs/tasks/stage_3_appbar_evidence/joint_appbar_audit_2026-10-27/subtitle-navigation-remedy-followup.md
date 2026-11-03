> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Bounded native-remedy follow-up — 2026-10-27

**Outcome: no correction preserving the unspecified native appearance was established. No production change.** The independent UIKit reproduction remains illegible in inspected iOS 26.4 transition frames. On 2026-10-27 the owner accepted this exact documented limitation and directed Natively to preserve native defaults, **without a hard-edge workaround**. The tested hard-edge comparison changes scroll-under appearance and is not the selected policy. The native defect remains unfixed.

This continues [the original investigation](subtitle-navigation-followup.md). It does not reopen the navigation model, subtitle API, v15 framing, Android theme correction, or the documented pre-26 subtitle no-op. The appearance-policy decision is now recorded in ADR-0042. The [combined commit review](subtitle-alignment-commit-review.md) distinguishes readiness to commit this bounded experimental slice from complete visual or Phase 15 acceptance.

## Exact scope and source

Branch `phase/15-android-page-transition`, HEAD `0566e9cce0f5d42fbe4381c5ed1139d20f4db44c`, including the pre-existing uncommitted subtitle/alignment/v15 work. Native UIKit-only Control fixture, Debug simulator build with SDK 27.1. Runtime results:

- iOS **26.4 (23E244)**, iPhone 17 Pro Max.
- iOS **27.0 (24A434)**, iPhone 18 Pro Max.

No physical device, other iOS 26 release, or release-performance conclusion. All configurations below are one launch each, not repeated statistical trials.

The reduced reference has a direct-root `UINavigationController`, native large Chats title, compact Buttons destination, and managed compact/expanded subtitles. It has **no navigation delegate, appearance updates during navigation, title/tint overrides, custom titleView, or Natively dependency**. The associated root UIScrollView contains green rows with black image-sized blocks; the destination is system-background white/black. These blocks are an analogous reproducible backdrop, not the owner's photograph. Managed attributed strings have no attributes. The underscored Swift spellings in the source are public SDK refined attributed-subtitle accessors, not private APIs.

[Complete disposable UIKit app](NativeSubtitleRemedyApp.swift.txt) · [complete input test](NativeSubtitleRemedyInput.swift.txt).

## Public configuration comparisons

Only unanswered, plausible public configurations were added. The default managed-attributed reference and iOS 27 control were repeated to compare the reduced source under one method. No opaque navigation-bar workaround, forced text color, custom title view, transition replay, or gesture disabling was attempted.

| Independent UIKit configuration | iOS 26.4 observed | iOS 27.0 observed |
|---|---|---|
| Managed attributed subtitles; inherited native appearances; colored/block root backdrop; light | Title/subtitle white or very pale on white during inspected push/pop frames | Readable in inspected transitions |
| Plain `subtitle` / `largeSubtitle`, otherwise identical | Same illegibility during held/complete pop | Readable |
| **No subtitles on either page, no navigation delegate/writes** | Title still white/invisible in held pop | Not repeated; not needed to decide subtitle representation |
| Opaque system-background color on the UIScrollView itself, with row backdrop retained | Does not fix held/complete pop | Readable |
| Neutral system-background rows, black blocks removed | Readable in inspected frames | Not repeated |
| Copy the bar's existing standard/compact/scroll-edge appearances to each item; nil remains nil; no supplied colors/fonts/background | Does not fix held/complete pop | Not repeated |
| Root `scroll.topEdgeEffect.style = .hard`; original colored/block rows | Readable in inspected push, held/cancelled and completed-pop frames | Readable in targeted comparison |
| Default attributed reference, dark appearance | Readable in inspected transitions | Readable |

The fresh no-subtitle reference removes the earlier no-subtitle control's `willShow` appearance-reset confound. Subtitle presence is not necessary for this **reduced configuration's** 26.4 failure. Changing the actual backdrop matters; merely making the scroll view opaque does not fix it when opaque rows remain. None of this identifies UIKit's internal legibility algorithm, proves the exact cause, or establishes every iOS 26 version/configuration is affected.

The hard-edge comparison changes only the root scroll view's edge style. There is no color override or title/subtitle rewrite. It produces a visibly different native gradient/background, so it cannot be relabeled as preserving the unspecified native default. Hard-edge dark mode, live theme switching, explicit subtitle styling, retained Natively updates, accessibility settings and arbitrary backdrops were **not newly validated for this candidate**. It is not ready to ship as a general remedy.

![Reduced 26.4 public-configuration comparisons](native-remedies264.jpg)

![Matched targeted 27.0 controls](native-remedies270.jpg)

## Transition evidence, not just settlement

Each launch scrolls the root, activates the native Open detail item to push, begins a slow content back-swipe from normalized (0.25, 0.65) to (0.50, 0.65), holds two seconds and releases to cancel, then swipes to (0.98, 0.65) to complete pop. XCTest checks the expected navigation destination after each gesture. The visual judgment additionally inspects recorded screen frames; those XCTest checks alone do **not** assert legibility.

The detailed sheets contain six samples each for push, cancelled pop and completed pop. Labels give seconds after the input marker, not animation progress. In the 26.4 default reference, the early push sample is white/pale and later push samples become readable; the held outgoing title/subtitle remain white/pale across multiple sampled frames and recover when cancellation settles. The hard-edge reference stays readable in the inspected samples. The 27.0 default and hard-edge controls are readable in the corresponding inspected samples. This is qualitative sampled evidence, not an exhaustive every-frame pass, contrast-ratio measurement, display-hitch count or latency measurement.

| Runtime | Native inherited edge treatment | Public hard-edge comparison |
|---|---|---|
| 26.4 | [Detailed transition samples](native-detail-264-attributed-light.jpg) | [Detailed transition samples](native-detail-264-hard-edge-light.jpg) |
| 27.0 | [Detailed transition samples](native-detail-270-attributed-light.jpg) | [Detailed transition samples](native-detail-270-hard-edge-light.jpg) |

## Primary-source check and its limits

- Apple's [WWDC25 UIKit session](https://developer.apple.com/videos/play/wwdc2025/284/) describes managed subtitles/attributed customization and scroll-edge treatment. Around **11:48**, it presents public hard-edge style as an opt-in for denser floating UI, with a different appearance resembling older bar backgrounds. That supports testing the candidate; it does not document this navigation failure or promise a fix.
- [TN3106](https://developer.apple.com/documentation/technotes/tn3106-customizing-uinavigationbar-appearance) advises reducing custom navigation backgrounds on iOS 26 because they can interfere with Liquid Glass/scroll-edge effects. Its older opaque-appearance recipe is not a native-default-preserving remedy here.
- The checked [iOS/iPadOS 26.4 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-26_4-release-notes) do not identify a matching navigation-title/subtitle correction. This is a bounded search result, not proof that no Apple remedy exists anywhere.
- In the [Developer Forums accessory-view discussion](https://developer.apple.com/forums/thread/810401), Apple DTS discusses a soft-edge white gradient and suggests hard-edge style for comparison. **Different surface/framework:** SwiftUI bottom accessory, not this UIKit navigation reproduction. The participant disputes its appearance and reports a different UIKit result. It is supporting context for the public candidate, not an official diagnosis or verified workaround for this issue.

No source found establishes an appearance-inheriting correction for this exact configuration. The locally successful hard-edge result is evidence from our fixture, not an Apple guarantee.

## Fresh validation versus reused evidence

| Fresh check | Result |
|---|---|
| Disposable UIKit Control `build-for-testing` | Passed |
| 26.4 `testSubtitleNativeRemedies` | 1 test passed, 133.864 s; 8 configurations, each push + cancelled pop + completed pop |
| 27.0 same test | 1 test passed, 87.350 s; 5 configurations, each same 3 transitions |
| Recorded native transition crops | Visually inspected; default 26.4 failure and bounded hard-edge candidate as above |
| Probe restoration / protected hashes / Git diff whitespace check | Passed; details below |

[26.4 excerpt](native-remedy264.excerpt.log) · [27.0 excerpt](native-remedy270.excerpt.log). The green test result confirms gestures and destinations, **not a correction of the visual failure**. No failing-before/passing-after production regression is claimed because no production patch is retained.

Reused from the linked original report: 159 Dart AppBar tests; 2 native subtitle tests per runtime (partial compact/expanded attributes, clearing and simulated legacy availability); separate Dart full-example and retained-update input/transition runs on both runtimes. Those cover updates/removal/restoration, retained state and current callbacks. The simple retained fixture did not reproduce all backdrop-dependent failure conditions; it is not after-fix evidence. These checks were not rerun without a code change. No fresh full suite, Android, RTL, physical device, older runtime or comprehensive accessibility claim.

## Reproduction and retained artifacts

Save current Control sources, then temporarily replace `tool/ios_navigation_control/AppDelegate.swift` and `ControlTests.swift` with the retained `.swift.txt` files. Build using the existing Control project/scheme and the desired simulator destination, with `-parallel-testing-enabled NO`; run only `ControlTests/ControlTests/testSubtitleNativeRemedies`. Restore both sources byte-for-byte afterward. The test chooses the reduced comparison list by actual runtime major version.

Example build invocation from the repository root:

```sh
xcodebuild build-for-testing -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/subtitle-remedy-20261027/build -parallel-testing-enabled NO
```

Record each runtime with `xcrun simctl io <simulator-id> recordVideo <local-movie.mov>`, then use `test-without-building` with the generated `.xctestrun` and the single test above. The two recorded destinations were the owner's existing 26.4 and 27.0 simulators. No devices/runtimes were created or downloaded.

**Local artifacts, not included in Git:** `/tmp/subtitle-remedy-20261027/remedies264.mov`, `remedies270.mov`, `result264.xcresult`, `result270.xcresult`, full `run264.log`, `run270.log`, `build.log`. Video Unix start anchors are in `video264-start.txt` / `video270-start.txt`. REMEDY Unix input markers locate screen samples relative to those starts. Scheduling/encoder start uncertainty prevents interpreting these differences as exact interaction or display timings.

Extraction script (`dart run tool/evidence/media.dart MEDIA.json`) accepts a JSON recipe with explicit source paths, frame times and crop rectangles, using ffmpeg and native AppKit. Historical sampling settings are recorded in tool/evidence/historical-sampling.md; retained images are historical outputs, not regenerated migration results. Crops preserve the bar and neighboring content; there is no color/opacity manipulation. Raw movies and full build logs remain local. [Manifest](native-remedy-manifest.txt) records checksums and sizes of the compact sources, logs and images. Only the two named new log excerpts are added to the evidence whitelist.

## Ownership and minimum mechanism

Existing abstractions inspected:
- `NativelyIosHost.applyAppBarSubtitle`, existing optional style resolver and retained AppBar synchronization.
- `NativelyPageNavigation.applyChrome` / native delegate callbacks and content-scroll association.
- UIKit managed item subtitles, native appearance inheritance and public scroll-edge configuration.
- Existing Control app/XCUITest fixture and native subtitle regressions.

Reason a new abstraction is necessary: **none established; none added**.

Ownership analysis:
- Dart owns requested content/styles, identity and structural constraints.
- Natively owns faithful existing projection/configuration and route integration.
- Native platform owns title/subtitle layout, Liquid Glass, transient legibility, push/pop animation and cancellation.
- Platform requirement being satisfied: native navigation remains interactive and requested content remains readable throughout its transition.
- Why existing ownership is insufficient: not established; an independent native app reproduces the failure. A new navigation coordinator, observer or replay mechanism would not follow from the evidence.

Flutter API verified: existing complete AppBar audit reused; no public API changed. Flutter baseline: pinned 3.47.2. Intentional deviations remain the accepted managed subtitle/alignment extensions and pre-26 no-op, not a new animation or scroll-edge compatibility promise.

## Owner decision — 2026-10-27

**Keep native defaults; document the exact iOS 26.4 limitation; no hard-edge
workaround.** Recorded in [ADR-0042](../../../adr/0042-native-appbar-large-titles.md#owner-decision--preserve-native-defaults-with-documented-transition-limitation-2026-10-27).
The owner accepts the bounded runtime/configuration limitation for this slice,
not a claim that the native failure is fixed or that all iOS 26 configurations
are affected. The independent reproduction also fails without subtitles; do not
misclassify subtitle removal as a correction.

[Apple feedback draft](apple-feedback-navigation-legibility-draft.md) remains
unsubmitted. No automatic hard-edge setting, forced foreground, custom titleView,
transition replay or navigation change is authorized or retained. The
[combined review](subtitle-alignment-commit-review.md) covers the implementation
and packaging; older-runtime/generated/accessibility acceptance and the overall
six-area task/Phase 15 remain open.

## Restoration

Both disposable Control files were checked against the exact generated probe versions before restoration, then restored byte-for-byte to their task-start copies. No framework/test implementation, normative spec or ABI changed in this continuation. The only retained edits/additions are within this evidence folder. All pre-existing work remains in place; no index changes, commits, pushes or physical-device operations. No XCTestDevices clones were created or remain.

Protected file SHA-256 values are unchanged before/after:

- `examples/counter/lib/icon_button.dart`: `e197e5b48e99f3fac7abea1a0d1597612a6333cec5655ee3339a354fe4a193a0`.
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj`: `3a52ef51eadd37f7061aa5ef45c3cf4c692346dda24f7761f5a6f23d99a09eb8`.

Restored Control checksums: AppDelegate `e30e482f69e1c99b7b98f17076cdc8854458a5bef223a29253978c590c8f295c`; ControlTests `e7ae22d9b243cc7dd1b76edd5e5e0eedaf0a754b150dc410166fd558cd383e8a`.
