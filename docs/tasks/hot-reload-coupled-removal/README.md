# Hot reload of a rule inside a shrink-wrapped list row

On 29 November 2026, removing the one-point `Rule` in FreshLine's
`ReadyCard` reproduced the reported error on an existing iPhone 18 Pro
Max simulator (iOS 27.0). A separate nested painted-card fixture reproduced
it on an existing Pixel 9 Pro emulator (Android 16, API 36). Both were debug
sessions using the managed Natively runtime and real source hot reload.

## Before the fix

Ordinary reconciliation found one previously published native root in the
removed branch and provisionally assigned its direct native parent as the
no-slot publication boundary. Neither run had issued OPEN or supplied a
candidate. Once Dart laid out the shorter row, the resolver rejected a
retained ancestor's geometry outside that slot.

| Reproducer | Removed root | Direct slot parent | First changed ancestor | Scroll owner |
| --- | ---: | --- | --- | --- |
| iOS FreshLine Workspace | 24 | 15, height 199.333 → 198.333 pt | 14, bottom 219.333 → 218.333 pt | 13, content height 239.333 → 238.333 pt |
| Android independent fixture | 8 | 7, height 231 → 230 dp | 6, height 247 → 246 dp | 4, content height 1590 → 1589 dp |

On Android the next painted ancestor, ID 5, also moved its bottom from
322 to 321 dp. The scroll viewport and application and route roots kept
their frames in both reproductions.

## After the fix

Each platform completed two removal and reinsertion cycles while scrolled.
On iOS the disposable Workspace copy used the actual `ReadyCard`, with a
counter button and extra scroll extent appended below it. XCUITest
synthesized the swipe and taps. Android used a separate clipped, doubly
painted shrink-wrapped card inside a ListView, with adb touch input and
UIAutomator button bounds.

| Observation | iOS | Android |
| --- | --- | --- |
| Retained scroll and button IDs | 13 and 26 | 4 and 9 |
| Settled scroll offset across edits | 107.667 pt | 100.667 dp |
| Button top on device, visible → removed → restored | 227.667 → 226.667 → 227.667 pt | 820 → 817 → 820 px at 3 px/dp |
| Committed scroll content height, visible → removed → restored | 1468.333 → 1467.333 → 1468.333 pt | 1590 → 1589 → 1590 dp |
| Rule lifetime across two cycles | 24 → absent → 27 → absent → 28 | 8 → absent → 10 → absent → 11 |

Button actions continued to increment the same mounted counter. Each
platform also accepted another hot removal with the final
materialization-provenance check in place. The complete Android Workspace did
not reach the reload check. Its AppBar fitting failed on startup with
`-105`. A scratch attempt without the AppBar separately failed its first
native commit with `-12`. The independent Android probe verified the reload
fix without those startup failures.

## Framework regression

```sh
dart test packages/natively/test/bootstrap_test.dart \
  packages/natively_widgets/test/publication_open_admission_test.dart \
  packages/natively_widgets/test/coupled_removal_lazy_entry_test.dart
```

The bootstrap tests drive reassembly, verify deletion and ancestor frames
and scroll extent in a single accepted native batch, reject the first
ordinary commit and recover from the last acknowledged snapshot, and
preserve mounted actions across repeated reinsertions. A separate bootstrap
case holds a real OPEN boundary, rejects an ancestor resize, then finishes
on exact PUBLISHED after the scoped layout is restored. The existing
resolver test rejects an ancestor frame fabricated outside materialization.

The admission change is owned by `natively_widgets`. It reuses the existing
publication resolver, materialized snapshots and the engine's acknowledged
ordinary commit. Dart still computes layout. Natively validates the
projection and commits it. UIKit and Android retain scroll, touch and
presentation ownership. No widget API, wire command or native host change
was necessary. The tested fallback requires a single provisional removal
with unchanged retained topology. Coalesced lazy entries and exits, active
publication holds and protected owners keep their existing admission rules.
