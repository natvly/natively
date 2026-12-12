# Two captured blank-body samples — saved-evidence investigation

2026-10-25. This is a new, evidence-only analysis, separate from the [original measurement](../README.md). No app launch, installation, phone operation, new capture, production/test edit or architecture change was performed. ADR-0043 remains status-bar-only; Phase 15 remains open.

## Findings and classification

| Event | Established observation | Classification | Confidence and missing discriminator |
|---|---|---|---|
| Detailed `full4` | One decoded sample has a white list body between samples containing coloured rows. Chrome and indicator remain. | **Unresolved** between actual row-coverage failure, transient layout/compositing gap and capture/encoding artifact. Detection false positive is excluded by visual and full-resolution checks. | High confidence about the saved image; no evidence that establishes physical display output or actual attached-row coverage at that sample. |
| Minimal `minimal1` | Independently, one decoded sample has the same blank-body appearance between samples containing rows. | **Unresolved**, with the same remaining categories. | High confidence about this saved image; the sparse trace has even less timing information. Its cause need not be the same as `full4`. |

No concrete production defect causing either sample was demonstrated. In particular, a correct pending destination and a release inside prepared bounds do **not** establish that attached, visible native rows covered the viewport. Conversely, an encoded blank is not proof that the physical display went blank. Neither event is dismissed as a recording artifact.

## Source and retained inputs

The source is HEAD `b34f0063281bc3aa9adcd59cb2f7118025d12467` plus the existing working changes, including the pending-destination fix, earlier geometry/Scaffold/AppBar changes and the owner's example. The measurement's baseline patch/hashes identify the recorded build; this investigation separately hashed the starting checkout before analysis.

Both original runs were signed **release** builds of `examples/counter/lib/icon_button.dart` on the physical iPhone 14 Pro Max (`iPhone15,3`, `00008120-000C4CA61168C01E`), **iOS 27.0.1 (24A446)**. SDK 27.1 is not the runtime. Detailed logging was enabled only for `full4`; both builds had disposable native tracing and USB video capture. No simulator result is substituted here.

Raw inputs remain in `/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/`:

- [Detailed movie](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/full4-capture.mov), [minimal movie](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/minimal1-capture.mov).
- `full4-native.log`, `minimal1-native.log`, corresponding test/capture logs and `*-windows.json`.
- `full4-correlation.json`, `full4-stages.json`, Dart logs under `dart/`, and `disposable-instrumentation.patch`.
- `video_scan.py`, `white_bands.py`, `capture.swift`, per-sample `*-video.json` and summaries.

Movie SHA-256:

```text
full4:    6eedeb0446652795c23fb60f41a88134923750ff4c4d955f0d8addc172a8f2a8
minimal1: 9dc06d23ed9cc4c32fd6d330fe601f5099026f0204911271474e67921a47d90a
```

New outputs: [frame/timeline data](frame-and-timeline-data.json), [illustrative trace excerpts](illustrative-traces.txt), the two annotated panels below and [restoration audit](restoration-audit.json). Original evidence files were not rewritten.

## Detection and decoding verification

The original detector decoded the 1290×2796 H.264 movies to 220×478 RGB. Its body crop was `x=[10,210), y=[85,450)`; a coloured pixel has `max(channel)-min(channel)>30` and `min(channel)<220`. A body with less than 1% coloured pixels was a candidate. This crop maps approximately to full-resolution `x=58.6..1231.4, y=497.2..2632.2` and omits some visible content near the bar. It was not itself sufficient to establish a complete blank body.

This analysis independently decoded seven neighbouring samples for each event at full resolution and inspected them visually. In a larger conservative body region `x=[30,1230), y=[360,2700)`, both candidates have **0% coloured pixels and 100% pixels with every RGB channel >245**. Neighbours contain coloured rows. The AppBar, status bar and indicator remain visible, with no Control Center or page transition visible. The full1 Control Center attempt is a different recording and remains excluded.

An independent **Apple AVAssetReader** decode completed without error and reproduced both candidates at the same PTS and decoded indices as FFmpeg. The candidate body metrics agree between readers. This makes an FFmpeg-specific decoding error unlikely; it cannot rule out an artifact already encoded in the movie or in the USB capture source.

Indices below are **zero-based decoded presentation-order indices**, not nominal 120 Hz frame numbers or packet/decode-order indices. FFmpeg and Apple produced 5,347 samples for `full4`, 3,492 for `minimal1`. Stream-header `nb_frames` values were 5,384 / 3,505; they are not used as the indexing oracle. Agreement between readers does not explain that container count discrepancy, and it is not treated as evidence of a lost physical display frame.

| Run | Candidate index (one-based equivalent) | Actual PTS ticks / timescale | PTS seconds | Previous → candidate gap | Candidate → next gap |
|---|---:|---|---:|---:|---:|
| full4 | 1573 (1574) | 2680131 / 60000 | 44.668850 | 50.050 ms | 16.667 ms |
| minimal1 | 556 (557) | 854684 / 60000 | 14.244733333 | 33.350 ms | 33.367 ms |

Both candidates are non-key P frames. The intervals describe **saved samples**, not physical blank durations. This variable-frame-rate recorder can omit static images: sample gaps or repeated-looking neighbours cannot establish freezes, dropped display frames or finger latency.

Complete-body disappearance is distinguishable here from a small gap behind translucent chrome. The original under-bar detector is ambiguous because the native large-title area normally contains whitespace and blur. Missing/partial rows **behind the bar remain unquantified**. This analysis does not expand the original zero-other-white-band result into a claim that all other rows were correct.

## Visual event timelines

### Detailed full4 — reverse scrub 2, broad workload association

![Detailed neighbouring samples](full4-neighbours.png)

| Decoded index | PTS s | Visible evidence |
|---:|---:|---|
| 1570 | 44.552083333 | Coloured rows; first fully readable label Item 76931. |
| 1571 | 44.602116667 | Same readable range. |
| 1572 | 44.618800000 | Same readable range. |
| **1573** | **44.668850000** | **Entire list body blank; chrome/indicator remain.** |
| 1574 | 44.685516667 | Rows return, Item 76373 onward. |
| 1575 | 44.735566667 | Item 75928 onward. |
| 1576 | 44.768916667 | Item 75335 onward. |

The saved workload markers identify reverse scrub 2 as Item 76922→11453, native uptime 651169.475133–651177.065991. That window contains 383 clamp requests, 205 corrections, 328 releases, 481 dispatches and 329 batch begin/end pairs. Its 328 hold episodes had median 3.639 ms, observed p95 11.609 ms, worst 21.525 ms. These are **window statistics, not the blank sample's hold duration**.

### Minimal minimal1 — forward scrub 1, broad workload association

![Minimal neighbouring samples](minimal1-neighbours.png)

| Decoded index | PTS s | Visible evidence |
|---:|---:|---|
| 553 | 14.161333333 | Coloured rows, Item 57 onward. |
| 554 | 14.178016667 | Same readable range. |
| 555 | 14.211383333 | Same readable range. |
| **556** | **14.244733333** | **Entire list body blank; chrome/indicator remain.** |
| 557 | 14.278100000 | Rows return, Item 538 onward. |
| 558 | 14.311466667 | Item 1666 onward. |
| 559 | 14.344816667 | Item 1984 onward. |

Forward scrub 1 markers span Item 48→83024, native uptime 651381.739331–651389.766117. The window contains 452 clamp requests, 396 corrections and 394 releases. Its 394 hold episodes had median 3.815 ms, observed p95 11.651 ms, worst 44.291 ms. Minimal tracing contains no dispatch, Dart-layout or batch-boundary records. Those missing stages cannot be reconstructed from the release timestamp.

## Clock alignment: why no candidate can be assigned to a batch

The saved recorder timestamps the Mac's `didStartRecording` callback, not the first video sample's host-clock correspondence. Phone test markers record wall clock and monotonic uptime. Adding video PTS to that Mac callback's wall time and subtracting the phone wall-minus-uptime gives only a **nominal, uncalibrated** placement:

| Run | Mac callback wall s | Phone wall−uptime s | Nominal candidate native uptime s |
|---|---:|---:|---:|
| full4 | 1792923450.8173308 | 1792272321.896236 | 651173.589945 |
| minimal1 | 1792923693.895869 | 1792272321.8936288 | 651386.246974 |

There is no measured Mac↔phone wall-clock calibration, capture-pipeline latency or sample-to-display relation. Uncertainty is **unquantified**, not an invented ±one-frame bound.

There is also direct reason not to trust this arithmetic for batch attribution: beside the full4 candidate the visible row labels are around 76,000, whereas the nominally aligned trace requests approximately 5.32 million content points. In this roughly 112-point-row fixture that is around 47,500 rows, far from the recorded image. Minimal1 shows roughly Item 57→538 while the nominal trace requests 1.123 million points, around 10,000 rows. Relative +275-point corrections cannot explain those differences. An unmeasured capture/clock offset is a possible explanation, **not a measured correction**. No shifted alignment is fitted to force a match.

The native↔Dart relationship is separate and better constrained: 2,731 matched synchronous FFI calls bracket native-minus-Dart time within `[-252868.7913342499, -252868.79133366665]` seconds. That 0.583 µs fit-bracket width is not total timing accuracy, and does not connect either clock to video presentation.

### Available preparation timelines — illustrative, not candidate state

The following saved cycles surround the *nominal* times above. They establish what the logs record, not what was happening in either blank frame. Exact source excerpts are retained in [illustrative-traces.txt](illustrative-traces.txt).

| Detailed full4 native/aligned time s | Observation |
|---:|---|
| 651173.587575458 | Clamp: requested 5320207.333, held 5332277.333, prepared allowable interval [5332277.333,5332777.333]; old pending nil (logged −1). |
| 651173.587725208 | Dispatch requested destination. |
| 651173.587736042 | Dart event receives 5320207.333. |
| 651173.589178042 / .589194042 | Runtime flush / lazy layout begin. |
| 651173.589850042 | Layout ends at pixels 5320482.333. |
| 651173.590152042 / .590159333 | FFI before / native batch begin, 5,600 bytes. |
| 651173.591762583 | Correction +275, logged before translating pending. |
| 651173.591854917 | Release pending 5320482.333; held 5332552.333; allowable interval [5320232.333,5320732.333]. |
| 651173.591908375 / .591910042 | Native batch end / successful FFI return. |

That cycle's clamp-to-release duration is 4.279 ms. Pending 5320207.333 + 275 = 5320482.333, as intended.

| Minimal1 native time s | Observation |
|---:|---|
| 651386.245404000 | Clamp: requested 1122979.333, held 1110276.333, interval [1109776.333,1110276.333]; previous pending nil. |
| 651386.248187917 | Correction +275, logged before translation. |
| 651386.248256083 | Release pending 1123254.333; held 1110551.333; interval [1123004.333,1123504.333]. |

That cycle lasts 2.852 ms and likewise translates pending by +275. Dispatch, Dart and batch stages are unavailable here. **For the actual candidate samples in both runs, requested/held/pending offsets, correction, prepared interval, dispatch, layout, batch and release remain unassigned.**

Instrumentation placement also matters: clamp logs precede storing the new pending destination; `held` is the computed clamp boundary. Correction logs precede translation. Release logs precede clearing pending and writing the offset. Batch end records mutation application, **not drawing or presentation**. No trace records attached row IDs/frames, viewport coverage, window attachment, visibility or presentation-layer output before/during/after either candidate. Prepared metadata cannot fill that gap.

## Read-only source inspection

References describe the investigation's starting working tree, not clean HEAD.

- [lazy viewport layout and correction](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets/lib/src/lazy_viewport.dart:1029>) measures rows, adjusts the anchor and queues relative correction. [Range reconciliation](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets/lib/src/lazy_viewport.dart:1414>) creates entering Dart elements before disposing exiting elements. That is not native presentation ordering.
- [Prepared metadata](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets/lib/src/lazy_viewport.dart:1490>) describes the allowable offset interval; [child positioning](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets/lib/src/lazy_viewport.dart:1513>) and native attachment are separate work. The random-access/base-cache path is reached through [scroll event handling](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets/lib/src/lazy_viewport.dart:1670>).
- [Canonical diff order](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_engine/lib/src/diff.dart:637>) removes/deletes outgoing nodes, creates incoming nodes, applies frames/properties, then inserts. A distant range replacement can therefore have an **intermediate in-memory** state without old/new attached rows. This alone does not show that Core Animation or USB capture presented that state.
- [Engine application](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_engine/lib/src/engine.dart:442>) combines the mutation work; [successful consumption](</Users/binemmanuel/Projects/natively (antigravity)/packages/natively_engine/lib/src/engine.dart:481>) advances the committed snapshot. Successful mutation consumption is not evidence of a completed presented frame.
- [Native applyMutations](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:5508>) validates the shadow state before main-thread application. [Delete/recycle and insert paths](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:6275>) detach outgoing views and attach entering ones, with layout calls during insertion. No row-coverage invariant is checked there.
- [Relative correction](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:1015>) translates both the correction target and pending destination. [Batch finalization](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:6604>) calls `endHostBatchUpdate` **after** applying command insertions. Thus “release always happens before incoming insertions” is contradicted by this code. No per-command or presentation evidence establishes an exceptional path for the candidates.
- [Pending admission/release](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:1428>) checks numerical prepared bounds, then writes the mapped position. It does not inspect actual child coverage. [didScroll](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:1509>) holds an out-of-window destination and dispatches the requested offset; [dispatch coalescing](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:943>) retains the existing path. [Synchronous layout preparation](</Users/binemmanuel/Projects/natively (antigravity)/native/ios/Sources/NativelyIos/NativelyIosHost.swift:1461>) remains status-bar scoped.

The full saved detailed trace has 1,379 pending translations without a coordinate inconsistency and 2,173 releases within the recorded allowable intervals. This supports the narrow pending-coordinate fix. It does not exclude an incorrectly described interval, missing/incorrectly framed rows, or a presentation gap. No particular coordinate disagreement at a candidate was observed, and none can be ruled out solely from the metadata.

## Competing explanations and the smallest next observation

For **each event separately**, the surviving possibilities are: missing committed/attached row coverage; rows attached but not laid out/composited in time; or blank output introduced by capture/encoding. Existing evidence cannot rank these confidently. A sampled blank immediately before a large row jump is compatible with all three and is not a causal discriminator.

A narrowly scoped **new measurement**, requiring authorization before implementation/device operation, should answer: **when a blank is captured, did the corresponding native viewport actually have complete drawable row coverage, and was the blank physically displayed?**

1. Reuse the same physical release fixture and existing automated acquired-scrub protocol. Add disposable, bounded diagnostic recording at existing batch completion, pending release and subsequent layout points: actual attached row-root IDs and frames transformed into scroll-viewport coordinates, visible bounds including the area behind translucent chrome, and window/hidden/alpha/transform state. Check the **union of row coverage**, not only its bounding box. Capture model versus presentation geometry where it differs. Use a diagnostic batch ordinal only for correlation; add no production coordination state or admission rule.
2. Establish a defensible video correspondence: record capture sample PTS against the recorder's monotonic host clock, calibrate the Mac/phone clock relationship, and include a measured visual synchronization event. A wall-clock timestamp in `didStartRecording` is insufficient. Record timing uncertainty rather than assuming the marker or batch is presented immediately.
3. To decide physical display versus USB output, record both using external high-frame-rate footage of the phone while automation drives the existing gestures. No owner scrolling is needed. A native coverage trace alone cannot distinguish an offscreen compositing gap from a USB artifact. External footage is needed for that final distinction, not for checking numerical coverage.
4. Interpret outcomes narrowly: incomplete actual coverage at a matched output points to preparation/attachment; complete model coverage but missing presentation geometry points to layout/presentation; a blank USB sample while the filmed display remains populated points to capture. A filmed blank with apparently complete model/presentation coverage still needs render-stage evidence, rather than an automatic assumption of a UIKit defect.

Cost is not assumed negligible: tree/coverage sampling and external/USB recording can perturb timing. Restrict diagnostics to the one scroll view, buffer records without per-frame console/file formatting, and compare lightweight versus coverage-instrumented runs. Measure record counts, CPU/frame timing if available, and report unmeasured overhead. Restore every diagnostic/fixture file byte for byte against a pre-run hash manifest. This is a proposal only: no instrumentation, fix, scope expansion, ABI change or new mechanism was implemented here.

## Ownership and abstractions

```text
Existing abstractions inspected:
- LazyScrollViewElement/LayoutNode: mounted range, measured extents, prepared metadata.
- NativeTreeDiffer and NativelyEngine: canonical mutation ordering and commit.
- NativelyScrollView: preparedBounds, pending release, relative correction,
  coalesced events and status-bar-only preparation.
- NativelyIosHost: main-thread batch application, recycling and insertion.
- Existing USB recorder, frame detector and native/Dart trace correlation.
Reason a new abstraction is necessary:
- None for this investigation. Only evidence documents and annotated images added.

Ownership analysis:
- Dart owns: lazy row configuration, structural frames, preparation and mutations.
- Natively owns: transport/application, coordinate mapping and the accepted clamp.
- Native platform owns: indicator interaction, view rendering/compositing/display.
Platform requirement being satisfied:
- This pass measures output without taking over the native interaction.
Why existing ownership is insufficient:
- No ownership change is established as necessary. Existing instrumentation lacks
  attached-row coverage and presentation-correlated timing, not an approved owner.
```

## Checks and retained changes

Offline checks: both complete movies decoded with FFmpeg and Apple AVAssetReader; candidate PTS/indices agreed; seven neighbours per event inspected; both candidates checked at full resolution; source paths and instrumentation placement inspected; original movie SHA-256 verified. Annotated panels and JSON/excerpts were checked against their inputs.

No production, test or retained analysis-tool code changed, so app/native/Dart suites were not rerun. No device, build or simulator operation occurred. Only this new investigation subdirectory was added. The separate restoration audit checks all 2,559 original baseline file hashes and the exact git-status delta; the owner's example remains unchanged. No staging/commit/push occurred. The precise cause of each blank, actual attached-row coverage and physical display visibility remain open.
