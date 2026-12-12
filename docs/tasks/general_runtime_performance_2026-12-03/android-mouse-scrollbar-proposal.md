# Proposed Android stock mouse scrollbar admission

Status: proposed for coordinator review. The disposable candidate does not change
the repository’s current interaction contract.

## Observed contract gap

The existing `Scrollbar` flag shows the native indicator, but Chat handles a
primary-button stroke from that thumb as a list-content drag. In stock Android,
`ViewGroup.onInterceptTouchEvent` recognizes the mouse button down on the thumb
and redirects it to `View`'s native scrollbar handler. Natively's override skips
that superclass decision. A matched disposable build that respects a positive
superclass decision made Chat's indicator move in the mouse direction and caused
the list to reach distant rows. The baseline took the same input as a content
drag and moved the indicator oppositely. The Android part of ADR-0018 expressly
describes the current mapping as an indicator without an admitted interactive
fast scroller, so the candidate needs a bounded contract decision.

## Smallest proposed amendment to ADR-0017 and ADR-0018

An enabled Android `NativelyScrollView` with its existing native scrollbar
enabled may defer to the stock `ViewGroup` interception result. When positive,
the existing Android `View` path owns primary-button mouse thumb hit testing,
tracking, offset mapping and release/cancellation. The pointer behavior is
available only when the platform supplies it. There is no new Dart constructor
parameter, custom touch thumb, pointer synthesizer, mutation, scheduling owner,
or platform version requirement. Touchscreen drags and flings retain their
existing Natively handling, and UIKit keeps its existing indicator contract.

Dart continues to own row geometry and lazy preparation. Natively continues to
guard offsets against the prepared interval and publishes requested movement
through the existing coalesced event path. If measured cold-range motion cannot
meet this contract, stop and return the trace evidence to the coordinator before
changing readiness, holding or correction rules. This proposal does not admit
synchronous Android lazy preparation, removal of the prepared-window guard, or
an Android touchscreen fast scroller.

The production release gate is a stock-matched primary mouse comparison in both
directions, including endpoint reachability, visibly populated cold ranges,
ordinary touchscreen scroll/fling, cancellation and a fresh subsequent drag.
Report Android device and OS coverage separately. Measure performance only for
drags with verified thumb engagement. Baseline content drags are a negative
interaction control and cannot establish a speedup for scrollbar scrubbing.

## Disposable evidence on Android 17

All builds ran on the same authorized 60 Hz Pixel 10 Pro emulator. Both Chat
builds used the same authored Dart and asset files. A ZIP entry comparison
identified the host dex as the only changed payload entry. The input driver
used `SOURCE_MOUSE`, `TOOL_TYPE_MOUSE` and `BUTTON_PRIMARY`; it found the center
of the real indicator from captured pixels immediately before dragging.

| Case | Stock ScrollView | Baseline Chat | Candidate Chat |
|---|---|---|---|
| Down 180 px | Thumb moved +160 px | Thumb moved −6 px | Thumb moved +160 px |
| Up 180 px | Thumb moved −160 px | Thumb moved +6 px | Thumb moved −160 px |
| Endpoints | Native offsets 0 and 41,684 | Content movement observed | Native offsets 0 and 41,808 |
| Cancel and re-grab | 12,425 at cancel and after settling; next drag moved | Content movement observed | 4,253 at cancel and after settling; next drag moved to 812 |

The endpoint and cancel numbers for Chat came from a separate diagnostic
variant. The stock interceptor took all six mouse-downs. At the sampled held
destinations the public accessibility tree contained 8–10 visible rows, even
after moving to distant, previously unmounted ranges. The endpoint rows were
still populated after release. These observations do not prove that every
presented frame during the drag was populated.
