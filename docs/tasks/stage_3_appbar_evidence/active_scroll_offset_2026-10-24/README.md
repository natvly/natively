# Active scroll offset investigation — 2026-10-24

Simulator debug evidence, not release-device performance acceptance. Entry point: `examples/counter/lib/icon_button.dart`, 100,000 rows and a large-title Chats bar. Registry-lookup correction was present.

## Ownership correction

`applyCurrentLogicalOffset` now adopts the native physical position while tracking, dragging or decelerating. It no longer converts a stale logical offset using a newly changed adjusted inset. Idle remapping remains necessary when content/viewport geometry changes, especially for reversed lists. Prepared-window clamp and release behaviour are unchanged.

Frame and scroll mapping/preparation property mutations mark the scroll batch for remapping. Thus a preparation publication can reach the remapper during UIKit title collapse even without an application scroll command.

## Offset-write evidence

| Capture | Active remap writes | Prepared clamp writes | Prepared release writes |
|---|---:|---:|---:|
| Original, iOS 27 | 16 | 2 | 1 |
| Fixed, iOS 27 | 0 | 14 | 1 |
| Fixed, iOS 26.4 | 0 | 3 | 0 |

Every captured write is retained in [baseline](baseline-writes.log), [fixed iOS 27](fixed27-writes.log), and [fixed iOS 26.4](fixed26-writes.log). These are different workloads/windows, **not comparable failure rates**. The baseline remaps sampled here had zero displacement; the owner's earlier trace establishes the nonzero 52-point inset replay. Its clamp/release occurred after the automated driver ended and cannot be attributed to that driver.

The initial XCUITest workload included slow drags and fast swipes, but XCTest waits for idle between gestures. A separate simulator pointer-drag workload issued 24 upward and 24 downward gestures consecutively, about 0.5 seconds per gesture, without waiting for deceleration. It reproduced clamps on both runtimes. Simulator drag delivery is recorded separately from XCUITest touch evidence; it is not physical-device release evidence. The iOS 27 recording and full diagnostic logs remain in `/tmp/natively-offset-review/` rather than being committed as large build artifacts.

## Remaining clamp

The live offset can outrun the already committed prepared interval before the coalesced native event, Dart lazy preparation and native publication complete. The trace directly shows requested offsets outside the prepared bounds. Existing adaptive cache predicts travel and reserves runway, but this bounded mechanism does not guarantee arbitrary rapid movement or reversal stays inside the prior committed interval. Instrumentation/debug overhead is a limitation; release latency has not been measured.

The redundant remap is removed. Moving without the intermediate backward clamp would change the accepted touch-protection contract; it has not been implemented. No new predictor, queue, timer or replay has been added. Increasing runway without release evidence is not established as a sufficient fix.

## Validation

- Full native iOS 27.0 suite: 146 tests, one skipped, zero failures.
- Full native iOS 26.4 suite: 146 tests, one skipped, zero failures.
- Native regression covers tracking, dragging and deceleration, both axes, reverse mapping and text direction; zero offset writes across inset changes.
- Idle reverse content/viewport remapping remains covered.
- Slow real-touch comparison and restoration evidence are recorded separately below when complete.

Release rapid-flick acceptance remains open. The owner requested simulator testing first and offered the phone later. Touch protection, status-bar behaviour and Android were not changed.

## Slow real-touch result

[Comparison log](slow-comparison.log): both iOS 27.0 and 26.4 passed three collapse/expand cycles. The oracle compares row movement during collapse with an identical held drag while the bar is already collapsed, so it does not assume UIKit recognises the first point of finger movement. Both travel distances were 85.67 pt. Equal reverse drags restored the original row position and expanded bar height. This is an endpoint displacement check, not proof of every intermediate animation frame.

An initial probe incorrectly assumed total finger travel equalled content displacement and failed with 85.67 versus 95.6 pt. It was replaced by the independent same-gesture comparison above, not a widened tolerance.
