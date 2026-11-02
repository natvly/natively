# Search results spacing, retention and scroll position — 31 October 2026

Owner reproduction: unchanged `examples/counter/lib/icon_button.dart`
(SHA-256 `0d668a6b…7b23a`, untouched). Simulators: iPhone 17 Pro Max iOS 26.4
(21D1D23A), iPhone 18 Pro Max iOS 27.0 (394B2939), Pixel 9 Pro Fold API 37
emulator. Temporary native/Dart `NSLog`/`print` diagnostics and a disposable
probe entry point (the owner's page with the original `top: padding.top`
results padding, plus title/entry switches) were used and then removed. No
device, staging, commit or push.

## Verdicts

| Issue | Result |
| --- | --- |
| Direct-presentation reopen: doubled top space and lost offset | **Confirmed defect, fixed.** UIKit's `_UISearchControllerOffscreenSearchBarAnimator` (stack-traced) writes `contentInset.top = 62` and moves `contentOffset` on the results controller's auto-discovered scroll view. On first open the Dart list is not mounted yet; on every retained reopen it is. Dart already consumes the same 62 through `MediaQuery.padding.top`, so clearance was counted twice and the retained offset ended at logical 0. Affects inline `.field` (and `.none`) entry, and `.icon` on iOS < 26. |
| Managed (`.icon` on iOS 26+, owner example) spacing | **No Natively defect.** Results safe-area top equals UIKit's actual navigation-bar bottom at every sample (116 titleless; 187.33 with an expanded large title, 116 once collapsed). The native list keeps `adjustedContentInset == 0`; clearance is counted once. The large-title band is UIKit's bar keeping its expanded height; UIKit collapses it (bar 125 → 95 → 54) as the results scroll. A pure-UIKit reference shows the same band. |
| Retention | **Working as specified.** Same results Element/State identity and the same native scroll view across ≥3 close/reopen cycles on iOS 26.4/27.0 and Android; no remount, no reset with `retainResultsOnClose: true`. |
| Managed/Android scroll position | Retained exactly mid-list (iOS 516, 2351, 140; Android Item 6). **Application-level boundary:** within the last `viewInsets.bottom` of the list, the owner's `padding: bottom: viewInsets.bottom` shrinks by 347 when the keyboard hides at dismissal start, so the extent shrinks and the offset clamps (7391 → 7044); reopening restores the keyboard, not the clamped offset. This follows the application's keyboard-dependent padding and matches Flutter's clamping semantics. |

## Correction

`native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift` —
`NativelySearchResultsController.contentScrollView(for:)`:

- Direct presentation: returns `nil`, so UIKit does not treat the Dart-owned
  results scroll view as its own content scroll view (no second inset, no
  offset move).
- Managed presentation: returns the results scroll view (UIKit's default, or
  the first scroll view in the results root). Any override is authoritative to
  UIKit; returning `nil` here (tested) stops UIKit's results-driven large-title
  collapse, so the designation is kept.
- `applyPlacement()` sets the flag from `usesDirectPresentation`, so admitted
  placement-only updates switch it.

No ABI, publication, Dart, Android, guard or scheduling change.

## Regressions

| Test | Before fix | After fix |
| --- | --- | --- |
| `RunnerTests.testDirectSearchReopeningLeavesRetainedResultsInsetAndOffsetToDartInScene` (scene-hosted, 3 real present/dismiss cycles) | Fails on 26.4 and 27.0: inset `{62,0,0,0}`, offset −62 vs 900, every cycle | Passes on 26.4 and 27.0 |
| `NativelyAppBarSearchTests.testResultsContentScrollDesignationFollowsPresentationOwner` | Fails (managed designation missing) | Passes; full search suite 17/17 on 26.4 and 27.0 |

A scene-less package test cannot present (results never gain a window), so the
behavioural regression lives in the scene-hosted Runner suite (no project-file
change). `testSearchResultsInterruptedOpeningCompletesCleanupInScene` was re-run
alongside it and passes on both runtimes.

## Captures

- `ios26-direct-reopen-before-fix.jpg` / `ios26-direct-reopen-after-fix.jpg`
- `ios26-largetitle-band-uikit-owned.jpg`, `ios26-largetitle-band-collapses-on-results-scroll.jpg`
- `ios27-owner-third-reopen-after-fix.jpg` (identical to pre-close frame)
- `ios27-owner-endclamp-before-reopen.jpg`, `android-reopen-retained.png`

## Not covered

iOS < 26 (`.icon` direct path) is covered only by the shared direct-path
mechanism, not executed. Orientation/text-scale inset changes, VoiceOver and
physical devices were not exercised. Interactive keyboard reversal remains as
recorded in the preceding follow-up.
