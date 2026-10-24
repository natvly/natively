# ADR-0043 range-only release probe — 2026-10-24

Partial evidence; production implementation remains unapproved. Device: owner-approved USB iPhone 14 Pro Max, iOS 27.0.1. Counter was built in release with the pinned Natively Flutter Zero runtime. No simulator evidence is claimed here.

## Rows disappearing behind the AppBar

The initial disposable probe incorrectly set both cache extents to zero and used the inset-adjusted logical offset as the leading visible edge. UIKit content remains visible behind translucent chrome before that edge. The corrected probe covers that leading interval using the observed adjusted top inset, without disabling cache retention. The recorded inset reaches 165 points. This explains a concrete premature-retirement path in the probe; it does not establish that production has the same defect.

The corrected disposable implementation and driver are preserved in [disposable-probe.patch](disposable-probe.patch), relative to the pre-probe working files, not HEAD. This is evidence, not code approved for application. The prototype is vertical/non-reversed only; the proposed ABI instead carries an explicit required interval. Existing layout, reconciliation, differ and mutation consumption are reused; it does not invoke the full engine flush. It is not a complete implementation of the proposed failure/lifetime contract (including native commit failure handling and scope-result classification).

## Results

Counter setup succeeded at logical 500,000, fast sequential swipes reached 513,888, and a real status-bar tap returned to logical zero (physical -165, adjusted inset 165). [Test excerpt](counter-test.excerpt.log), [raw layout spans](layout-samples.txt), [metrics](metrics.txt), [settled screenshot](counter-settled.png).

| Outer scroll layout span, ms | Samples | Median | p95 | p99 | Maximum |
|---|---:|---:|---:|---:|---:|
| All | 1375 | 0.950 | 2.592 | 3.374 | 7.015 |
| Status-bar animation | 157 | 1.592 | 3.316 | 3.904 | 7.015 |

1374 calls reported Complete and one reported Not admitted. These spans include the synchronous preparation path and UIKit work inside that outer layout call. They are **not total frame CPU/render time**, and do not prove an 8.3 ms display budget.

The independent UITableView baseline also returned to row zero: physical -126, adjusted inset 126, first visible row 0. [Settlement](table-settlement.txt), [test excerpt](table-test.excerpt.log), [screenshot](table-settled.png). It used ordinary reusable UITableView cells, fixed 126-point rows, large-title navigation and 100,000 rows; it is not pixel-identical to Counter. Accessibility enumeration was disabled in this disposable baseline after repeated snapshot timeouts; accessibility was not under test. Its final driver uses coordinate gestures, whereas Counter uses scroll-view swipes; both request velocity 7000, but this is not a matched frame-cost comparison.

## Explicitly missing acceptance

- No displayed-blank-frame count, for either app. USB capture failed with AVFoundation -11852 (not authorized); [error](capture-error.txt). Final screenshots show complete visible rows at settlement only, not every animation or settlement frame.
- No usable total-frame Instruments result. An earlier all-process trace could not be exported reliably and belonged to an earlier, unsuccessful 500,000-point setup; it is excluded. No large trace or build log is included.
- Four fast swipes are sequential: XCTest waits for idleness. They do not cover overlapping flicks interrupting deceleration.
- No visual proof yet that the corrected probe eliminates the reported disappearing rows throughout upward scrolling.
- Earlier runs whose setup returned Not admitted are excluded from the 500,000-point claim.

The request/result amendment therefore remains Proposed. Do not approve production implementation or close performance/visual gates from these partial results.

## Restoration

See restoration.txt for byte-for-byte restoration of every disposable source file. The patch remains solely as reproducibility evidence. No staging, commit or push.

## Later measurement follow-up

See the [simulator recordings and device blocker](measurement_followup/README.md). It adds verified overlapping flicks on both simulators and recorded-frame screening, but does not close the displayed-freeze or device total-frame gates.
