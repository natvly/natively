# Physical iPhone asynchronous clamp lag — 2026-10-25

Measurement only. No retained production, test, ABI, public API or ownership change. ADR-0043 remains status-bar-only; Phase 15 remains open.

## Findings

- Twelve acquired indicator scrubs, six in each direction, were measured across two release runs. Each run made three distant jumps followed by reverse scrubs. Acquisition is supported by native requested/held progress and movement by tens of thousands of rows, not merely by a successful gesture command.
- Repeated clamp episodes lasted about 4 ms at the median, with an observed 95th percentile near 12 ms. Worst observed first-request-to-release holds were 33.80 ms (detailed) and 44.29 ms (minimal). All measured episodes released; no pending hold remained at the end of either run.
- Preparation scheduling, Dart layout and native batch application dominate the detailed matched samples. Event delivery itself was much shorter. This is evidence of the cost of waiting for committed rows under the existing asynchronous policy, not evidence of a slow FFI bridge.
- The detailed trace observed 1,379 pending-destination translations with no coordinate-consistency violations, and 2,173 releases with none outside the newly committed allowable offset interval. These checks support the narrow coordinate fix; they do not prove every rendered frame is complete.
- **One complete blank app-body frame was captured in each release recording.** Both were inspected visually. Neither normal drag/fling nor the final status-bar check contained a complete blank candidate. The cause of the two captured blanks remains unresolved; USB capture does not establish whether they were physically displayed or a capture/presentation artifact.
- No defensible physical finger-to-display latency, display-refresh freeze count or display-hitch measurement was obtained. Internal hold durations and USB video samples must not be relabelled as those quantities.

## Device, source and builds

- Connected USB device: iPhone 14 Pro Max (`iPhone15,3`), UDID `00008120-000C4CA61168C01E`, actual iOS **27.0.1 (24A446)**. The build SDK is 27.1; that is not the device runtime. No simulator evidence is substituted here.
- Branch `phase/15-android-page-transition`; HEAD `b34f0063281bc3aa9adcd59cb2f7118025d12467` **plus the pre-existing working changes**, including the completed coordinate fix, earlier geometry/Scaffold/AppBar work and owner example. This is not a clean-HEAD benchmark. `baseline.patch`, `baseline-status.txt` and `baseline-hashes.json` in the artifact directory identify that exact starting source.
- Pinned Flutter Zero: `~/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter`.
- Signed **release** builds of `examples/counter`, entrypoint `lib/icon_button.dart`, bundle `com.natively.example.counter`. No debug timing is used. Detailed run: `--dart-define=CLAMP_DART_TRACE=true`; minimal run: no Dart tracing define. Both include disposable native instrumentation and USB recording.
- Owner example SHA-256 before/after: `61dd0010a9025324b9b850eb067b15dc100fc08c9431e5fb6aca022e4925c88c`.

The authoritative hash is in the baseline/restoration JSON; see restoration below.

## Fixture and reproducible interaction

The unchanged owner example is a large-title Chats AppBar over a Scrollbar-wrapped, safe-area-adjusted `ListView.builder` of 100,000 keyed `Item N` rows. Rows have deterministic independently coloured backgrounds, 40-point vertical padding and 30-point text. No disposable app fixture replaced the owner's example.

Disposable public XCUITest in the Control runner launched the already installed release Counter app explicitly, using `testPhysicalClampFull` / `testPhysicalClampMinimal` (instrumentation patch retained outside git):

1. Wait for Item 0; perform two ordinary upward swipes at velocity 5,000 as the drag/fling comparison.
2. Reveal the right indicator with an upward swipe at velocity 1,000. Press for 0.3 s at `(425,130)` in the 430×932-point screen, below the AppBar. Drag to `(425,852)` at velocity 180, holding at the end for 0.2 s.
3. Confirm distant native progress and the visible item range. Reacquire the thumb near `y = 135 + firstVisibleIndex / 100000 * 760`, x=425; drag back to y=130. Confirm reverse progress. The formula only positions the test gesture; it does not enter production or determine acquisition classification.
4. Repeat three pairs. Between pairs reset to Item 0 using the status bar, then scroll enough to expose the indicator. The measured windows include reveal/accessibility waits and are not exact finger-contact windows.
5. Separate final regression: tap status bar `(80,24)`, wait for Item 0 and settled row position, then assert its y position stays within 0.5 point for a further 1.2 s. Home the app to flush buffered native logs.

XCTest used an explicit physical-device destination, signed Control runner and `test-without-building`; no private touch APIs, new interaction classifier or production synchronization was introduced. Test-runner logs/results and the disposable patch preserve the executable protocol.

## Attempt inventory

| Attempt | Observation | Statistical treatment |
|---|---|---|
| full1 | Initial press near y=22 pulled down Control Center; automation failed. This is the owner's reported mistaken interaction. | Unsuccessful acquisition, excluded. |
| full2 | Test passed, but all six attempted grabs moved only a few rows as ordinary content drags; no clamp episodes recorded. | Excluded from acquired-scrub statistics. |
| full3 | One distant forward scrub acquired; other five missed. Final assertion was made before the large-title layout settled. Retrieved native file was stale (identical to full2). | All timing excluded; retained for audit. |
| full4 | Six acquired scrubs; normal comparison and settled status-bar check passed. | Detailed measured release run. |
| minimal1 | Six acquired scrubs; same comparisons passed. | Minimal measured release run. |

Failed attempt logs and recordings are retained. A green test command alone was not treated as proof of thumb acquisition.

## Hold and displacement results

A hold episode starts at the first clamp and ends immediately before the existing pending-destination release write. New clamp requests can supersede its destination. “Latest request” measures from the last such request to release. These are internal durations; publication/display can occur later. Percentiles use the observed sorted sample at `floor(.95*(n-1))`.

| Release run | Acquired scrubs | Clamp requests / hold episodes | First request median / p95 / max (ms) | Latest request median / p95 / max (ms) | Requested−held absolute displacement median / p95 / max (content pt) |
|---|---:|---:|---|---|---|
| Detailed full4 | 6 | 2,549 / 2,173 | 3.660 / 11.554 / 33.802 | 3.378 / 4.330 / 33.802 | 13,970 / 16,973 / 34,291 |
| Minimal minimal1 | 6 | 2,536 / 2,177 | 3.918 / 11.750 / 44.291 | 3.667 / 4.619 / 21.846 | 14,040 / 17,412 / 33,555 |

Displacement is measured in the **current logical content coordinate system at each clamp**. It is not pixels on screen, thumb travel, a persistent distance across extent corrections, or finger latency. The list has millions of content points, so a small thumb movement requests a large content jump. Relative corrections translate the live pending destination and the held position together.

### Per acquired scrub

The window spans begin/end harness markers, including acquisition/reveal and waits. Summed holds are not a contiguous freeze and the window is not exact contact time.

| Run / direction | First visible item before → after | Window s | Holds | Median / observed p95 / worst ms | Sum of holds s |
|---|---|---:|---:|---|---:|
| full4 / down 1 | 42 → 80,126 | 8.057 | 402 | 3.637 / 11.548 / 33.802 | 1.944 |
| full4 / up 1 | 80,126 → 9,118 | 7.709 | 325 | 3.716 / 11.648 / 21.582 | 1.579 |
| full4 / down 2 | 21 → 76,922 | 8.115 | 396 | 3.612 / 11.497 / 19.488 | 1.919 |
| full4 / up 2 | 76,922 → 11,453 | 7.591 | 328 | 3.639 / 11.609 / 21.525 | 1.575 |
| full4 / down 3 | 21 → 76,549 | 8.090 | 407 | 3.616 / 11.428 / 12.286 | 1.917 |
| full4 / up 3 | 76,549 → 15,926 | 7.595 | 315 | 3.720 / 11.551 / 18.318 | 1.625 |
| minimal1 / down 1 | 48 → 83,024 | 8.027 | 394 | 3.815 / 11.651 / 44.291 | 1.931 |
| minimal1 / up 1 | 83,024 → 9,504 | 7.794 | 344 | 3.882 / 11.763 / 21.280 | 1.712 |
| minimal1 / down 2 | 18 → 77,028 | 8.105 | 397 | 3.942 / 11.752 / 12.862 | 2.059 |
| minimal1 / up 2 | 77,028 → 8,784 | 7.544 | 325 | 3.891 / 11.681 / 19.903 | 1.558 |
| minimal1 / down 3 | 21 → 76,985 | 8.137 | 393 | 3.948 / 11.790 / 12.590 | 2.027 |
| minimal1 / up 3 | 76,985 → 13,797 | 7.592 | 324 | 4.012 / 11.746 / 21.846 | 1.704 |

There are only three acquired samples per direction per build, not thousands of independent gesture trials. Episode distributions describe these runs; no population tail-confidence claim is made.

Ordinary drag/fling: full4 Item 0→42 over a 6.839 s harness window, minimal1 Item 0→48 over 7.133 s; **zero clamp episodes** in those windows. Final status-bar return: full4 Item 15,926→0 and minimal1 Item 13,797→0, **zero clamp episodes**, settled position stable for 1.2 s in each. This is a separate scoped-sync regression check, not evidence of asynchronous thumb-scrub readiness.

## Correlation and measured cause

Instrumentation was disposable and buffered: native monotonic `ProcessInfo.systemUptime` records for requested/held offsets, pending destination, prepared allowable interval, corrections, release and (detailed only) dispatch/batch boundaries. Native data was flushed on leaving the app, outside the workload. Detailed Dart logs used `Timeline.now` for event receipt, lazy layout, runtime flush and FFI before/after; asynchronous file output was enabled only in that build. Minimal retained only native clamp/release/correction instrumentation. No new production synchronization or state is retained.

For 2,731 native/Dart batch pairs, order and batch byte counts matched. Each synchronous call brackets the native timestamps: `N_end − D_after <= nativeMinusDart <= N_begin − D_before`. The intersection was `[-252868.7913342499, -252868.79133366665]` seconds; midpoint alignment used. Its 0.583 µs width is a **clock-fit bracket**, not a claim of submicrosecond total measurement accuracy. Floating-point precision, timestamp placement and logging overhead still apply. No round-trip-to-display inference is made.

For **1,797 fully matched single-request episodes**:

| Stage | Median ms | Observed p95 ms | Worst ms |
|---|---:|---:|---:|
| Clamp → native dispatch | 0.113 | 0.154 | 8.293 |
| Dispatch → Dart event receipt | 0.009 | 0.020 | 0.169 |
| Dart event → layout start | 1.109 | 1.532 | 7.795 |
| Dart lazy layout | 0.523 | 0.879 | 13.442 |
| Layout end → native batch begin | 0.235 | 0.431 | 2.225 |
| Native batch begin → release | 1.634 | 2.047 | 16.877 |
| Whole matched episode | 3.510 | 4.373 | 33.802 |

Stage medians do not add to the median total. Single-request statistics omit superseded/coalesced episodes, explaining the lower p95 than all first-request holds. Overall native batch duration (2,731 batches) was median 1.703 ms / observed p95 2.206 ms / max 17.120 ms.

Representative longest detailed episode: clamp uptime 651142.507132 requested 10,539, held 5,832.059; Dart layout 13.442 ms; native application to release 15.357 ms. A +275-point correction translated pending 10,539→10,814 before release at 651142.540934, within newly committed interval [10,564,16,656]. The 33.802 ms total was mainly layout plus application, not dispatch. A representative 3.510 ms episode is also retained in [the excerpt](representative.excerpt.log).

**Observation:** the native clamp repeatedly waits for the scheduled preparation and commit cycle. **Interpretation:** this policy can account for progress being held under an absolute thumb scrub. It does not establish the full visible finger lag or the exact cause of a captured blank. There is no measured additional long delay between a completed admitted batch and the release branch, although displayed presentation was not timestamped.

## Screen recording and visibility

Public AVFoundation/CoreMediaIO USB capture recorded 1290×2796 variable-frame-rate screen movies, audio disabled. The device screen-record command was unavailable, so the retained capture source documents this alternative. `ffprobe` actual sample PTS were used; the advertised 120 rate is **not** a measured display refresh rate. Static frames can be omitted for long periods. PTS gaps therefore cannot count freezes or dropped display frames.

Native phone wall/uptime anchors and Mac capture wall/uptime anchors locate broad workload windows. There was no calibrated Mac↔phone wall-clock synchronization or screen-frame presentation callback. Cross-domain screen alignment has unquantified uncertainty, so exact video-frame→native-event causality is not asserted.

Candidate detection decoded every captured sample to 220×478 RGB; searched body x=10..209, y=85..449 for a fraction below 1% of distinctly coloured pixels (`max(channel)-min(channel)>30` and minimum channel<220); then inspected candidates. This uses the owner's deterministic coloured rows as the fixture oracle. Additional white-band screening searched x=15..204 for ≥3 consecutive scaled lines with >98% pixels above RGB245. Scripts and complete per-sample results are retained externally.

| Run | Encoded samples in six scrub windows | Complete blank-body samples | PTS / workload | Next captured content sample |
|---|---:|---:|---|---|
| full4 | 1,528 | 1 | 44.668850 s, reverse scrub 2 | 16.667 ms later |
| minimal1 | 1,606 | 1 | 14.244733 s, forward scrub 1 | 33.367 ms later |

Those intervals are sampled capture intervals, **not physical blank-display durations**. Both images show a white entire list body while the AppBar/status/indicator remain: [full4 candidate](full4-candidate.png), [minimal candidate](minimal1-candidate.png). Neighbouring sampled frames contain rows. These results cannot be called blank-free or converted into universal display blank rates.

No other partial white body bands met the stated detector in these windows. That does not exclude smaller defects, coloured partial rows, or corruption outside the detector. Screening behind the translucent AppBar was attempted separately (top band y=40..84 / white-band y=60..84), but normal large-title whitespace/chrome produces ambiguous positives. **Missing rows behind the translucent bar remain unquantified.** Normal comparison (268/297 encoded samples) and final status return (178/176 samples) had no complete blank candidates.

**Visible freezes / display hitches:** not reliably measurable from this VFR capture; no count claimed. **Finger-to-content latency:** not measured; XCUITest API call times are not actual contact timestamps and no external high-speed footage captured both contact and display. A later latency study would need synchronized touch/contact observations plus presented output (for example external high-speed footage); the current internal traces alone are insufficient.

## Overhead and limitations

- Minimal logging produced comparable hold distributions (median 3.918 vs 3.660 ms); this does not quantify or subtract instrumentation overhead. Run order, cache/thermal state and independent gestures differ. Both builds still format native events and record video; no unrecorded/uninstrumented timing control was obtained.
- Device temperature, OS scheduling, ProMotion refresh and USB capture overhead were not controlled or measured. Native records are buffered rather than printed per frame, but allocation/formatting cost remains. Detailed Dart logging can perturb layout/application timing.
- Two measured runs / twelve scrubs support reproducibility here, not broad hardware/OS claims. There is no iOS 26.4 physical-device result, Android result, or UITableView physical control in this task.
- Pending/release checks validate the recorded coordinate invariants; completeness/presentation is a separate unanswered question. The minimal run lacks full Dart/native stage correlation by design.

## Validation and restoration

- Real physical release XCUITest `testPhysicalClampFull`: **passed, 75.620 s**, 0 failures.
- Real physical release XCUITest `testPhysicalClampMinimal`: **passed, 75.701 s**, 0 failures.
- These are disposable measurement flows against the correct owner entrypoint, not the full native or Dart suite. No retained framework/test/tool behavior changed, so no new full-suite result is claimed.
- Restored all five touched files **byte for byte to their task-entry contents**, preserving earlier changes: `NativelyIosHost.swift`, `lazy_viewport.dart`, `ffi_consumer.dart`, `runtime_adapter.dart`, and `ControlTests.swift`. No probe file remains in the repository.
- Fresh hash audit of 2,551 tracked files: zero changes relative to the task-entry snapshot. Owner example hash unchanged; ignored `examples/navigation` untouched. Only this new evidence folder is added by this task. Earlier modified/untracked work remains intact.
- Restored clean-source release rebuild passed (65.7 s, 10.9 MB), installed and launched successfully on the explicit physical device without probe environment. The phone is left running that restored release app. Diagnostic log streaming stopped. `~/Library/Developer/XCTestDevices` does not exist; no clones remain.
- No staging, commit, push, ADR decision change or phase-completion claim.

## Ownership / abstraction report

Ownership analysis:
- Dart owns: lazy rows, measured extents, canonical structural layout, requested-range preparation and resulting neutral mutation batches.
- Natively owns: coordinate mapping/relative correction, pending destination consistency, prepared-interval admission, existing asynchronous clamp, coalesced event transport and committed native projection.
- Native platform owns: scroll-indicator gesture, requested physical progress, normal drag/fling and status-bar native animation. Measuring these paths does not grant Dart ownership of the gesture.

Platform requirement being satisfied: retain native UIKit interaction and report when Natively withholds progress for committed row readiness. UIKit does not impose Natively's prepared-window clamp; it exists to protect Natively's asynchronously materialised content.

Why existing ownership is insufficient: it is sufficient for the currently approved asynchronous contract, with the measured lag. It cannot promise immediate content availability for every absolute thumb jump. Removing that wait or broadening synchronous correctness guarantees requires a separate owner decision; the measurements do not authorize it.

Existing abstractions inspected:
- `NativelyScrollView` preparedBounds, pendingPreparedLogicalOffset, correction, release and host mapping paths.
- Lazy viewport random-access/base-cache preparation and extent correction.
- Existing coalesced scroll-event dispatch, runtime scheduling, layout and FFI batch consumption.
- ADR-0043 scoped status-bar preparation and its admission boundary.
- Existing Control XCUITest infrastructure and the owner's example.

Reason a new abstraction is necessary: **none**. Only disposable observations and test gestures were added, then restored. This measurement adds no production state or coordination mechanism.

Flutter API verified: no public API changed or compatibility completion claimed. Flutter baseline: unchanged pinned project baseline. Intentional deviations: the existing approved asynchronous prepared-window clamp retains its lag; status-bar-only synchronous preparation remains separate.

## Recommendation / next decision

Keep the current ownership and scope unchanged while the owner reviews these measurements. The pending-coordinate fix appears consistent in the detailed trace. The next narrow investigation should correlate **the two captured complete blanks** with committed view attachment/frame publication and actual presented output, without changing preparation scope. That is a distinct question from coordinate correctness.

The hold/stage evidence also justifies a separately proposed ADR-0043 expansion discussion: preparing visible rows earlier could remove waiting, but synchronous work can instead block UIKit, and the observed layout/native-application tails matter. These runs do not establish that a broader synchronous path is safe or that it fixes the captured blanks. A proposal needs explicit admission/failure semantics and total-frame-cost evidence before implementation. Neither removing clamp lag nor broadening synchronous preparation is implemented or approved here.

## Evidence inventory

Small committed-candidate evidence: this report, [results.json](results.json), the named log excerpt, two candidate PNGs, restoration audit, and [artifact-manifest.json](artifact-manifest.json). `.gitignore` whitelists only the intended excerpt, not all logs.

Raw release movies, complete attempt logs/results, full native/Dart traces, scripts, disposable instrumentation patch, device/build records and source baseline are retained **outside git** at:

`/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25`

- [Detailed acquired-scrub recording](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/full4-capture.mov)
- [Minimal acquired-scrub recording](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/minimal1-capture.mov)
- [Failed Control Center attempt](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/full-capture.mov)
- [Artifact SHA-256/size manifest](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/manifest.json)
- [Disposable instrumentation and test protocol](/Users/binemmanuel/.codex/artifacts/natively/physical_clamp_lag_2026-10-25/disposable-instrumentation.patch)

Raw artifacts remain on this Mac; absolute links are local and are not repository-portable. The manifest identifies retained files for later transfer. Owner Desktop/Downloads recordings were not changed or removed.
