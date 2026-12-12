# Search navigation-background ownership correction — 2026-11-01

## Finding and correction

Unchanged AppBar publication could call `setNavigationBarHidden(false)` after UIKit had hidden the bar for search. `NativelyIosHost.configureAppBars` reaches the existing navigation owner during mutation application; the navigation owner previously treated native visibility differing from Dart bar presence as a reason to replay visibility.

`NativelyPageNavigation.configureAppBars` now requests visibility updates only when AppBar presence changes. Existing route-transition calls still establish destination visibility. Appearance and direction updates continue through the existing path. There is no forced-visible search policy, custom background, hard scroll edge, timer, queue, new stored state, public API or ABI change.

The permanent regression in `NavigationPageTests.testManagedChromePreparationRejectsProvisionalAndDuplicateOwnership` fails with the old implementation: unchanged publication exposes the UIKit-hidden bar. It passes with the correction and verifies genuine removal/reattachment still establishes visible route chrome.

## Comparison and limits

The owner's unchanged `icon_button.dart` was rebuilt through the normal CLI and exercised on iOS 26.4 (dark) and 27.0 (light), scrolling before three open/type/close cycles. The native background is present after dismissal in the inspected captures; search retains UIKit's normal bar hiding. Independent UIKit reference input passed three cycles on each runtime.

The comparison source is the retained independent UIKit reference, adapted to a standard Chats bar and colored scrolling content. It is **not verified as the exact source/binary installed as UIKit Search on the owner's phone**. That earlier comparison used simulators only; the later authorized physical-device investigation below supersedes that boundary.

The reported phone recording showed a missing background. This run establishes a reproducible visibility-ownership defect and successful corrected application flows, but does not establish a deterministic visual fail-before reproduction of that exact phone symptom. An earlier installed iOS 27 binary also restored its background; its build provenance was insufficient for a causal before/after claim. Owner verification of the rebuilt app remains valuable.

An initial reference driver failed because its first close-button activation dismissed the keyboard without completing search dismissal. The corrected driver verifies the navigation bar and closes again if required. This was not classified as a UIKit defect. One earlier reference result export failed to finalize. Neither failure is counted as visual acceptance.

## Fresh validation

- Permanent visibility regression: fails before, passes after.
- iOS 26.4 NavigationPageTests: 29 passed.
- iOS 27.0 NavigationPageTests: 29 passed.
- Actual owner application: one three-cycle input test passed on each runtime.
- Independent UIKit: one three-cycle input test passed on each runtime.
- Captures inspected for restored native background and absence of a forced original bar during active search.

Compact captures: [owner 26 closed](owner26-closed.jpg), [owner 26 active](owner26-active.jpg), [owner 27 closed](owner27-closed.jpg), [UIKit 27 closed](uikit27-closed.jpg). These are bounded settled captures, not exhaustive animation-frame acceptance.

## Reproduction

Retained disposable drivers and reference source are in `sources/`. Build the unchanged example using `natively run -t lib/icon_button.dart -d <simulator> --debug`. Run OwnerDriver's test through the existing Control target against `com.natively.example.counter`. Build the independent UIKitReference with UIKitDriver separately. Scroll, open the native search entry, type, dismiss using the native control, and repeat. Inspect the original bar background after every completed dismissal.

Package regression: from `native/ios`, run `xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=<id>' -only-testing:NativelyIosTests/NavigationPageTests`.

## Scope and ownership

Existing abstractions inspected:
- Native host AppBar publication and configuration.
- Page navigation `configureAppBars`, `applyChrome`, and navigation delegate callbacks.
- UISearchController association, presentation and dismissal.

Reason a new abstraction is necessary: none; corrected the existing visibility update responsibility.

Ownership analysis:
- Dart owns requested AppBar content and structural configuration.
- Natively owns attachment and route-chrome translation.
- UIKit owns search presentation, transient bar visibility, animation and material background.
- Platform requirement being satisfied: unchanged publication must not interrupt native search visibility.
- Why existing ownership was insufficient: publication replayed static bar presence over UIKit's transient hidden state.

Production inventory for the initial visibility correction: `native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`. Permanent test: `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`. Evidence: this folder. Temporary Control driver restored. The subsequent physical correction below also changes the existing search dismissal callback. No public API change; no new Flutter compatibility claim.

Protected example and Xcode hashes match task entry. No staging, commits or pushes. Other uncommitted work remains intact.

## Physical profile follow-up — 2026-11-02

The unchanged owner example reproduced the missing background on the authorized iPhone 14 Pro Max, iOS 27.2, through the normal CLI profile build. Scrolling, opening search without typing, closing through UIKit, and scrolling again left sharp row content behind the restored navigation controls. The earlier visibility correction alone did not fix this physical symptom.

### Matched native diagnosis

A separate UIKit application reproduced the same failure with a compact title. Its large-title configuration restored the material. This establishes a concrete configuration-sensitive difference; it does not establish the exact source/configuration of the previously installed UIKit Search app. Experiments with unchanged placement, scroll selection, title attributes, configuration replay, scroll reassociation and appearance copying did not resolve the issue and were not retained as production fixes.

The selected page scroll view, public bar visibility and restored geometry were correct. Asking UIKit to complete its existing navigation-container layout after completed search dismissal restored the material in both the independent compact-bar reference and Natively's unchanged example on the phone.

### Correction

`NativelyAppBarSearch.didDismissSearchController` invalidates the native navigation bar/container layout and performs `layoutIfNeeded`. It runs only for its associated search controller, after inactivity and presentation detachment, while its owner remains the top navigation page. It does not change visibility, appearance, search placement, content offsets, insets or scroll-edge style. No observer, timer, queue, stored state, new renderer, API or ABI is introduced.

The permanent `testCompletedDismissalRefreshesOnlyTheOwnedInactiveTopBar` checks the completed-dismissal refresh and rejects effects while search is active, still presented, owned by a non-top page or torn down. Existing query/results/activity reporting remains in its original order after the layout refresh.

### Physical evidence

The correction restored the native background across three repeated search/close/scroll cycles on iPhone 14 Pro Max, iOS 27.2, in the normal profile example. Active search retained UIKit's presentation. Input assertions alone are not the visual proof: the retained scrolled captures were inspected for the material obscuring row content.

- Before: [first close and scroll](phone-before-scrolled-after-close-0.png), [third close and scroll](phone-before-scrolled-after-close-2.png).
- Corrected: [first close and scroll](phone-corrected-scrolled-after-close-0.png), [third close and scroll](phone-corrected-scrolled-after-close-2.png).
- Active presentation: [before](phone-before-active-0.png), [corrected](phone-corrected-active-0.png).
- Reproduction: [independent UIKit source](UIKitBackgroundReference.swift.txt), [physical application driver](PhoneBackgroundDriver.swift.txt).

The initial physical correction run preceded the additional inactive/top-page guards. After resolving driver launch/signing and phone-lock interruptions, the final guarded profile build passed the physical driver on 2026-11-02: one test, zero failures, three search/close/scroll cycles. All three post-close scrolled captures were inspected and show the restored native material. The active capture preserves native search presentation.

Final guarded build: [cycle 1](phone-final-scrolled-after-close-0.png), [cycle 2](phone-final-scrolled-after-close-1.png), [cycle 3](phone-final-scrolled-after-close-2.png), [active search](phone-final-active-0.png). Result bundle: `/tmp/bg-phone-final-unlocked.xcresult`; driver log: `/tmp/bg-phone-final-unlocked.log`.

Fresh final search package suites: 18 tests passed on each of iOS 26.4 and 27.0. The earlier navigation test results above are reused. These bounded checks do not establish complete search or Phase 15 acceptance.

Existing abstractions inspected: associated search dismissal callbacks, native navigation container layout, page chrome configuration, results release and activity reporting. No new abstraction is needed. Dart still supplies content/configuration; Natively requests native layout at its existing completed-dismissal boundary; UIKit retains presentation, animation and material rendering.

Local diagnostic artifacts include `/tmp/bg-phone-profile-before.xcresult`, `/tmp/bg-reference-compact-default.xcresult`, `/tmp/bg-reference-layout-refresh.xcresult`, `/tmp/bg-phone-layout-refresh.xcresult`, and final simulator test logs `/tmp/bg-dismissal-tests26.log` and `/tmp/bg-dismissal-tests27.log`. Failed candidates are diagnostic evidence, not acceptance.

Flutter API verified: no public Flutter-like API changed. Flutter baseline: existing pinned audit reused, no new equivalence claim. Intentional deviations: none introduced by this correction.

The new completed-dismissal regression fails when only the layout correction is removed (no refresh observed). The production source was then restored byte-for-byte. Temporary Control driver restored without discarding unrelated tests. Protected example and Xcode hashes match task entry; nothing staged, committed or pushed.

After the negative test, the restored correction passed its focused regression again on iOS 27.0.

## Repeated dismissal without intervening scrolling — 2026-11-02

The owner recording `ScreenRecording_11-02-2026 08-04-45_1.MP4` shows material present after the first close and missing after the second close, followed by Settings as the desired reference. The earlier close-and-scroll driver could mask a restoration failure by triggering additional layout.

Fresh physical verification used the unchanged Counter profile example and final guarded correction on iPhone 14 Pro Max / iOS 27.2. After initial scrolling, five search opening/dismissal cycles ran without any intervening scroll. The input test passed; all five closed captures were separately inspected and showed restored native material. [Second close](phone-no-scroll-second-close.png) and [fifth close](phone-no-scroll-fifth-close.png) retain the critical evidence. [Driver](PhoneRepeatedCloseDriver.swift.txt). Result: `/tmp/bg-repeat-noswipe.xcresult`, log: `/tmp/bg-repeat-noswipe.log`.

No additional production change was made during this verification. This establishes restoration in the tested repeated-close sequence, not exact pixel equivalence with Settings or universal transition acceptance. No hard scroll-edge style, artificial separator, forced appearance or visibility override was added. Protected example and Xcode hashes remained unchanged; nothing staged, committed or pushed.
