# Leading-measurement correction — evidence (2026-10-24)

Supports the proposed ADR-0018 amendment "leading-measurement correction for
variable extents". Nothing here is approved architecture.

## Owner report

iPhone, iOS 27, `examples/counter/lib/icon_button.dart`. After rapid flinging
deep into the list, rows were drawn about 56 pt apart while each was about
112 pt tall, so each row covered the lower half of the row above. The block
persisted until the next scroll.

## Dart reproduction

`dart_reproduction_test.dart.txt` (disposable; rename to `_test.dart` under
`packages/natively_widgets/test/` to run it). It uses `ListView.builder` with
112 pt rows: `jumpTo(2,800,000)`, then 60 upward native scroll reports of 40 pt.

Result on 2026-10-24:

- 424 overlapping visible-row samples during the upward scroll;
- after settling, visible row tops 2797536, 2797592, 2797648, … (56 pt apart),
  every row 112 pt tall;
- the overlap persists with no further scroll report.

## Momentum probe

Protocol and full result tables: ADR-0018, "Momentum probe" and "Momentum
probe results — 2026-10-24".

- **iOS 27.0 and 26.4 simulators**, standalone UIKit probe app with no Natively
  code. Shifting `contentOffset` or `bounds.origin` by ±560 pt at the 20th
  deceleration callback preserved deceleration: the shift-frame step was the
  natural step plus Δ, decay was unchanged, and the run reached normal length.
  `setContentOffset(_:animated: false)` ended deceleration at the shift (20
  frames).
- **Pixel_9_Pro_Fold.** A temporary fling-origin shift in `NativelyScrollView`
  gave identical travel after subtracting Δ (7539 px) for plain and nested
  flings, with ±1400 px.
- **Probe code.** Deleted after the runs: the UIKit app, the Android
  instrumentation test and the temporary `NativelyScrollView` patch.
  `NativelyScrollView` is byte-identical to its pre-probe state.
- **Not covered:** a physical device, a real finger, and a visual recording of
  the shift frame.

## Implementation (2026-10-24)

See ADR-0018, "Owner decision" and "Implementation checkpoint". The Dart
reproduction became `packages/natively_widgets/test/lazy_back_scroll_overlap_test.dart`.
`dart_reproduction_test.dart.txt` is kept as the original failing probe.
