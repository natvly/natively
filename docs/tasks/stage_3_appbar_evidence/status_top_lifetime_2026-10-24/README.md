# Status-bar scroll-to-top lifetime — 2026-10-24

Simulator evidence only: iPhone 18 Pro Max / iOS 27.0
(`394B2939-328F-412D-9199-74C45E9164E6`) and iPhone 17 Pro Max / iOS 26.4
(`21D1D23A-4F67-45D6-8002-4522F9BC3403`). No device or release-performance claim.

## Independent UIKit observations

A disposable plain UIScrollView fixture (1,000,000 pt content, no Natively)
recorded delegate calls and touchesBegan. XCUITest tapped the status bar at
(350, 24); a synthesized content touch at (210, 500) interrupted the distant
return without moving into a drag. At-top runs waited after the status-bar tap.
Logs contain every fixture observation for each selection.

| Runtime | Tap at physical top | Tap during native animation |
|---|---|---|
| 27.0 | No shouldScrollToTop or didScrollToTop; y stayed 0 | From 500,000 to 26,614; didScrollToTop immediately before touchesBegan; tracking true, dragging false |
| 26.4 | No shouldScrollToTop or didScrollToTop; y stayed 0 | From 500,000 to 30,819; didScrollToTop immediately before touchesBegan; tracking true, dragging false |

[27.0 at top](uikit-27-top.log), [26.4 at top](uikit-264-top.log),
[27.0 interrupted](uikit-27-touch.log), [26.4 interrupted](uikit-264-touch.log).
These runs did **not** reproduce an omitted completion after interruption.
They establish the callback ordering actually observed, not a UIKit guarantee.
The regression test deliberately exercises touchesBegan without either completion
or willBeginDragging, so correctness no longer depends on that ordering.

## Natively real-touch interruption acceptance

The unchanged owner example `examples/counter/lib/icon_button.dart` was built
with the pinned Flutter Zero runtime. Disposable host logging recorded the flag,
physical position, synchronous preparation requests, and the existing three
Natively offset-write sites (idle remap, pending prepared offset and protection).
XCUITest flicked down, tapped the real status bar, then synthesized a stationary
content touch during the return. After a one-second pause it performed a finger
scroll. The 27.0 selection used 12 setup flicks and a 0.1 s pause before touch
injection; the final 26.4 selection used eight setup flicks and no pause, ensuring
interruption clearly before settlement. XCTest event delivery has additional
latency; the host observations below establish the actual overlap.

| Runtime | Starting y | Interrupted y | Physical top at interruption | Active synchronous requests | Requests after end | Natively offset writes, entire run |
|---|---:|---:|---:|---:|---:|---:|
| 27.0 | 30,347.33 | 1,841.33 | -116 | 17 | 0 | 0 |
| 26.4 | 20,781.33 | 3,046 | -116 | 12 | 0 | 0 |

Both selections passed. In both, UIKit delivered didScrollToTop at the
intermediate position immediately before touchesBegan (no drag). The flag was
false thereafter; the next content touch still had the same physical position,
more than one second later. The subsequent willBeginDragging saw active=false,
and the list moved more than 100 pt through the ordinary asynchronous path.
There were no synchronous requests after ending and no Natively offset writes.
The unit test separately drives outside the prepared window and proves the
ordinary protection clamp resumes; the live gesture did not need that clamp.

[27.0 event excerpt](natively-27-touch.excerpt.log),
[26.4 event excerpt](natively-264-touch.excerpt.log), [analysis](analysis.txt).
Excerpts retain all animation/interruption events plus following scroll samples;
counts were computed over the complete source logs before trimming.
This closes the earlier real-touch **overlap** limitation in the
[status-top implementation evidence](../status_top_sync_2026-10-24/README.md).
It does not extend synchronous preparation to finger scrolling.

## Regression and full suites

Before the fix, the two new tests produced nine failed assertions on iOS 26.4:
unwanted synchronous preparation, suppressed idle remapping, and disabled
prepared-window protection. The process was stopped after the failed selected-test
summary because Xcode remained running; this was a red-test observation, not a
successful build run.

After the fix, full `NativelyIos` suites passed:

| Runtime | Executed | Skipped | Failures | Suite wall duration |
|---|---:|---:|---:|---:|
| 27.0 | 151 | 1 | 0 | 22.514 s |
| 26.4 | 151 | 1 | 0 | 19.744 s |

[Validation excerpt](validation.excerpt.log).
`testStatusBarTapAtPhysicalTopDoesNotBorrowPreparationOrDisableIdleRemapping`
covers normal/reversed physical top with adjusted insets, a content-size update,
zero synchronous requests and the expected idle remap.
`testTouchWithoutDragEndsStatusTopPreparationAndRestoresProtection` omits both
completion and drag-start callbacks, then verifies no borrowed preparation or
offset write and the normal clamp on the following scroll. The older drag
interruption test now begins away from the top, so it actually starts an animation
scope. No Dart or Android behavior changed.

## Scope and restoration

Existing abstractions inspected: UIScrollViewDelegate callbacks, touchesBegan,
endStatusBarScrollToTop, prepared-window protection and native layout preparation.
No new abstraction is necessary.

Ownership analysis:
- Dart owns row configuration, layout and asynchronous preparation.
- Natively owns the narrow preparation admission flag and restoration of its
  existing idle/protection paths.
- UIKit owns physical scrolling and stopping the animation on touch.
- Platform requirement being satisfied: no borrowed-animation work after the
  animation has ended or when it never starts.
- Why existing ownership is insufficient: the old flag relied on completion or
  drag-start delivery and could outlive the interaction.

Disposable Control app/test and example edits were restored byte for byte;
production logging was removed. [Restoration checks](restoration.txt).
No simulator devices were created. XCTestDevices was empty after validation.
No staging, commit, phase-completion claim, new timer or state was introduced.
Release acceptance and the wider ADR-0043 rollout gates remain deferred.
