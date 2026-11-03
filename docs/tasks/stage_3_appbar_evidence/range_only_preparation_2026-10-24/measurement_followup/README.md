> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Measurement follow-up — 2026-10-24

**Partial evidence, not rollout acceptance. ADR-0043 production implementation remains unapproved.** All twelve simulator selections passed. After the owner unlocked the phone, the range-only release probe completed all three USB workloads. It recorded hitches and an app-update span above the frame budget. Production comparator validation is recorded separately below; missing measurements are not zero.

## Workload and provenance

The disposable range-only prototype uses the earlier corrected interval including content beneath translucent chrome. The full [disposable patch](disposable-probe.patch) is relative to the pre-probe working files, not HEAD. It includes the instrumentation and Objective-C XCUITest driver. No full-engine flush is introduced by this probe.

Both installed simulators were used: iOS 27.0 (`394B2939-328F-412D-9199-74C45E9164E6`) and iOS 26.4 (`21D1D23A-4F67-45D6-8002-4522F9BC3403`). Simulator apps are debug builds through the pinned managed runtime, not release performance evidence. Counter has 100,000 deterministic coloured rows, a translucent large-title AppBar, and the owner's row structure. The independent UIKit fixture uses ordinary reusable UITableView cells, 126-point rows, alternating colours and a large-title navigation bar. It is not pixel-identical. Accessibility enumeration is disabled in that disposable table fixture; accessibility is not under test.

Each run starts near logical 500,000. One synthesized event record per stroke travels 450 points in 150 ms and lifts at 160 ms. Fast flings use three strokes with three-second start spacing. Rapid flicks use twelve strokes, requesting 350 ms minimum start spacing; dispatch completion, not XCTest application-idleness, controls delivery. Each stroke uses XCSynthesizedEventRecord/XCPointerEventPath. **All eleven follow-up strokes started during previous deceleration in all four overlap selections** (two fixtures × two runtimes), established by pan-start observations of the previous display-link deceleration flag. This verifies overlapping flings rather than ordinary idle-waiting swipes. Status-top uses a real synthesized top-edge tap at (80,24).

The table and Counter top selections settled at physical -168 (logical zero for Counter), with row zero visible. The top tap is not a pan and consequently has zero pan-start records. Individual `*.txt` excerpts preserve driver epochs, results and pan observations. Full local videos, logs and telemetry are indexed with SHA-256 and size in [local-assets.json](local-assets.json); large recordings are not added to the repository.

## Recorded-frame screening

`xcrun simctl io <udid> recordVideo --codec=h264` ran from before gesture delivery through settlement. Analysis script (`dart run tool/evidence/range_video.dart CAPTURE_DIR OUTPUT.json`), [raw counts](screening.csv). Screening downsamples to 220 pixels wide and examines the scroll bounds from 62 pt downward, **including the region behind the collapsed AppBar**, excluding lateral edges and the bottom 20 pt. A near-white band covering 95% of the inspected width for at least 16 pt is a candidate missing-row region; intended 10-point separators do not qualify. Top inset movement is accounted for using telemetry. This is a white-background missing-band detector, not a proof that every row identity is correct or that isolated missing text is absent.

| iOS | Fixture | Workload | Encoded frames screened | Blank-band candidates | Repeated-image candidates during motion |
|---|---|---|---:|---:|---:|
|27.0|Range probe|Fast|470|0|1|
|27.0|Range probe|Overlap|403|0|11|
|27.0|Range probe|Top|85|0|0|
|27.0|UITableView|Fast|423|0|15|
|27.0|UITableView|Overlap|434|0|50|
|27.0|UITableView|Top|91|2|29|
|26.4|Range probe|Fast|585|0|119|
|26.4|Range probe|Overlap|589|0|189|
|26.4|Range probe|Top|96|0|13|
|26.4|UITableView|Fast|546|0|73|
|26.4|UITableView|Overlap|516|0|147|
|26.4|UITableView|Top|102|9|20|

The table top candidates fall in the expanding large-title region. Inspected representative frames show the normal header and complete Item 0, not a missing row. They must not be counted as demonstrated blank rows. Counter has no white-band candidates in these samples, including behind the bar. This is encouraging evidence, **not a complete displayed-blank-frame acceptance claim**.

Repeated-image counts compare consecutive encoded images while interpolated telemetry indicates motion. They are **not confirmed frozen display frames or hardware hitch counts**: simctl produces variable-frame-rate video; command-start epoch is only an approximation to first-frame capture, and simulator recording can drop/coalesce frames. Encoded holds over 33.34 ms and maxima are included in the CSV for inspection, not treated as app render latency. Thus the requested exact displayed frozen-frame count remains unresolved.

The first iOS 26.4 table-fast and Counter-overlap videos had non-monotonic timestamps (the latter also duplicates). They were excluded and repeated; both repeat files have monotonic, unique timestamps. The table uses the `repeat26-*` evidence. Earlier compressed multi-stroke attempts were also excluded: they did not demonstrate deceleration overlap.

## Physical-device total frame cost

The owner approved USB use and unlocked the iPhone 14 Pro Max. The phone reports **iOS 27.0.1**; these are physical-device release captures, separate from the iOS 27.0/26.4 simulator videos. Builds used the pinned managed runtime. Animation Hitches attached to the launched app's verified PID. The driver delivered the same synthesized strokes; all eleven follow-up overlap strokes began during deceleration.

| Range-only workload | Hitches | Hitch durations (ms) | Maximum app-update span (ms) | Maximum render span (ms) |
|---|---:|---|---:|---:|
|Fast flings|0|none|8.312|13.876|
|Overlapping flicks|2|8.345, 33.341|36.824|14.726|
|Status-top from 500,000|1|8.345|13.675|15.542|

The overlap 8.345 ms hitch and the top hitch carry Instruments' “Potentially expensive app update(s)” narrative. Their matching swap IDs include app-update spans of 36.824 ms and 13.675 ms respectively. The overlap 33.341 ms hitch has no narrative attribution; matching app/render/GPU records do not establish its cause. It remains **unattributed**, rather than being labelled a render or app-commit defect. These are app-update phase observations, not isolated Dart build or mutation-commit timings.

The table filters trace timestamps to the driver's gesture-through-settlement interval, app PID, and matching swap IDs for processless render/GPU records. Exported update tables can contain nested duplicate spans; counts are not unique frame counts and phase durations must not be summed. Frame lifetime includes pipeline waiting and is not CPU execution cost. The observed 36.824 ms app-update span independently prevents a successful 8.3 ms budget claim.

[Fast summary](probe-unlocked-device-fast.json), [overlap summary](probe-unlocked-device-overlap.json), [top summary](probe-repeat-device-top.json) retain the hitch rows, narrative and associated phase durations. Matching `.txt` files contain small driver/trace/pan excerpts. [Asset index](device-local-assets.json) records local trace locations and hashes of exported tables; multi-megabyte trace bundles remain outside the repository. Exporter (`dart run tool/evidence/export_trace.dart CAPTURE_DIR`) and summary parser (`swift tool/evidence/trace.swift CAPTURE_DIR OUTPUT.json`) document the method.

The first top attachment failed with “Cannot find process for provided pid” although the app remained alive. That run was excluded and repeated successfully. The earlier locked-phone preflight is historical, not the current blocker.

Production comparison remains **incomplete**. Initial disposable ScrollController setups produced an empty app hierarchy and stale telemetry; those runs are excluded. Restoring the owner's example and using the existing native `jumpTo` for setup mounted the list near logical 500,000. Its [diagnostic fast-fling trace](production-diagnostic-fast.json) recorded one 25.006 ms hitch (maximum app-update span 7.981 ms; render span 14.327 ms), but included a pre-workload accessibility snapshot/screenshot and is not the clean matched comparator. Subsequent clean attempts failed Instruments attachment twice by verified PID (exit 21), then by process name (exit 19), while XCTest gestures completed. These failures are not zero-hitch results. No valid clean overlap/top production traces were obtained and no comparative improvement is claimed.

[Attempt excerpts](production-comparator-attempts.txt) preserve the attachment failures and local result locations. [Production observer patch](production-observer.patch) contains only disposable display-link/pan observation and the native setup jump, relative to the pre-probe host. The setup runs before gesture measurement; it is not a proposed production timer or behavior. All source is restored. The reason for the earlier controller-setup blank screen is not established here.

## Rollout gates and restoration

- Gate 4: real overlapping-flick delivery is demonstrated on both simulators; device overlap is also demonstrated; other lifecycle/reverse-list cases remain open.
- Gate 5: recorded blank-band screening completed, but exact displayed freezes and the valid production comparator remain open. Device probe hitches and over-budget app-update work are now measured. **Do not close the gate.**
- Gates 1–3 and 6 are unchanged; this prototype does not implement the proposed complete failure/lifetime contract.
- All ten touched source/project/fixture files were restored byte-for-byte; [SHA-256 record](restoration-sha256.txt). The added Objective-C probe source was removed. No XCTestDevices clones existed at cleanup. Only evidence/documentation changes from this follow-up are retained; no staging or commit.
