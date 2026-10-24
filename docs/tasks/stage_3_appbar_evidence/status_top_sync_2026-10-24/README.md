# Status-bar-only synchronous range preparation — 2026-10-24

Part A implements the owner's approved ADR-0043 boundary only during UIKit's
existing status-bar scroll-to-top lifetime. Part B is investigation only and is
deferred: the owner's latest device decision was **use simulators for now**.
No physical device was used for this implementation's acceptance. General
synchronous preparation during touch scrolling remains unapproved.

## Implementation and ownership

- Dart owns row construction, State, structural layout and native-tree intent.
- Natively owns admission, subtree confinement, canonical mutation delivery,
  acknowledgement and callback lifetime.
- UIKit owns physical position, adjusted insets and the scroll-to-top animation.
  Preparation never writes the offset.

The existing RuntimeSession, engine configure/layout/materialize/diff/commit
pipeline, DirtyQueue, LayoutOwner, lazy viewport, native-control root and FFI
consumer were extended. The new bridge owns only the optional v1 callback's
registration/lifetime; it adds no second renderer, scheduler, queue or replay.
The observable requirement is to commit visible rows before UIKit draws its
current bounds. Asynchronous preparation alone can arrive after that layout.

The request covers the full physical viewport, including content underneath
translucent chrome. Ordinary cache retention is unioned with that interval.
Complete follows successful native commit and acknowledgement. Busy, closed,
failure-barrier, invalid-constraint, scope-escape and failed results do not grant
readiness. They retain the existing asynchronous status-top exception, including
its allowance for transient unprepared content and prohibition on offset replay.
Touch drags/flings retain their existing asynchronous preparation/protection.

The callback uses a separately versioned optional ABI v1; measurement and mutation
wire formats are unchanged. ScrollController listeners and commit-generated
events stay on the ordinary deferred path. No Flutter-like public API was added.

## Validation

[Result summaries](validation.log):

| Suite | Result |
| --- | --- |
| iOS 27.0, iPhone 18 Pro Max, `394B2939-328F-412D-9199-74C45E9164E6` | 149 tests, 1 skipped, 0 failures |
| iOS 26.4, iPhone 17 Pro Max, `21D1D23A-4F67-45D6-8002-4522F9BC3403` | 149 tests, 1 skipped, 0 failures |
| natively_engine | 105 passed |
| natively_runtime | 7 passed |
| natively_widgets | 934 passed |
| natively_layout | 292 passed |
| natively_ffi | 107 passed |
| natively | 110 passed |
| Analysis of those six packages | No issues found |

Coverage includes busy dispatch/native commit/layout recursion, unresolved build
failure, throwing preparation, unrelated work and observed-tree scope escape,
session closure, reload/restart and callback lifetime. Native tests cover normal
and reversed physical intervals, every result code, no offset writes, ending the
exception on drag and resuming touch protection. Scoped row tests use independently
reasoned geometry/identity assertions. Transport tests compare the canonical batch
and failure barrier through a direct consumer and the real FFI consumer with a
fake wire binding. This is not evidence of a separately deployed development
renderer.

## Real-touch simulator selections

The app was built with the pinned Flutter Zero runtime. Disposable instrumentation
recorded display-link offsets and native callback/offset-write markers. XCUITest
tapped the status bar after positioning at Dart logical 500,000 pt. The selections
asserted the expected top row and unchanged settlement over at least 1.2 seconds.

| Runtime | Normal list | Reversed list | UITableView baseline |
| --- | --- | --- | --- |
| 27.0 | [Passed](ios27-counter-top-valid.log), physical 500,000 → 0, Item 0 | [Passed](ios27-counter-reversetop-reverse.log), physical 10,699,235 → 0, Item 99,999 | [Passed](ios27-righttap-table-top-standard-baseline.log), physical 500,000 → −116, first row 0 |
| 26.4 | [Passed](ios264-counter-top-valid.log), physical 500,000 → 0, Item 0 | [Passed](ios264-counter-reversetop-reverse.log), physical 10,699,246 → 0, Item 99,999 | [Passed](ios264-righttap-table-top-standard-baseline.log), physical 500,000 → −116, first row 0 |

UITableView's −116 endpoint is its adjusted top inset. Reverse preserves UIKit's
physical-top meaning: the owner sees the last logical row, not Dart logical zero.
Each recorded Natively run has one scroll-to-top begin/end pair. The instrumented
reverse runs have no Natively offset-write markers during that lifetime or after
settlement; their two initial writes occurred before it. See the compact
[27.0](ios27-offset-writes.log) and [26.4](ios264-offset-writes.log) excerpts.

An earlier baseline tap at x=80 hit the system's return-to-app breadcrumb and
switched apps. Those recordings are excluded. The accepted independent baseline
uses x=350, y=24; its captures were inspected to confirm UITableView stayed onscreen.
The old `range-probe.txt` left in the app's Documents directory came from an earlier
probe and is also excluded. Only freshly recorded display CSVs, test results,
matching native log processes and video are used here.

## Recorded-frame screening

`simctl io recordVideo --codec=h264` captured each accepted selection. Frames were
decoded with their original variable timestamps, scaled to width 220 and screened
inside the scroll view from y=62 to 20 pt above the bottom, excluding 12 scaled
pixels at each side. This includes the content behind the translucent AppBar.
A blank candidate is a contiguous white band at least 16 pt high with over 95%
white interior pixels (all RGB channels >243). Thin intentional row gaps do not
meet that threshold. First/middle/settled captures were also inspected visually.
The screen is wider than the telemetry ROI's safe margins; this is a missing-row
band detector, not proof about every isolated pixel or text-rendering defect.

| Runtime / fixture | Encoded frames screened | Missing-row candidates | Candidates behind bar | Unchanged encoded frames while telemetry moves | Moving encoded holds >33.34 ms | Longest moving hold |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 27.0 Natively normal | 95 | 0 | 0 | 0 | 1 | 165.0 ms |
| 26.4 Natively normal | 123 | 0 | 0 | 9 | 3 | 181.7 ms |
| 27.0 Natively reversed | 98 | 0 | 0 | 2 | 2 | 196.7 ms |
| 26.4 Natively reversed | 135 | 0 | 0 | 20 | 2 | 235.0 ms |
| 27.0 UITableView | 47 | 0 | 0 | 10 | 3 | 733.3 ms |
| 26.4 UITableView | 114 | 0 | 0 | 4 | 3 | 265.0 ms |

No candidate remained at settlement. An unchanged encoded frame means the cropped
image's mean absolute RGB difference was below 0.05 while interpolated offset moved
over 0.5 pt in 1/60 s. Holds use adjacent encoded timestamps. These are **not exact
displayed frozen-frame or hitch counts**: simulator video coalesces frames and its
alignment to display-link telemetry uses the recording command's wall-clock start.
They cannot establish release performance or an 8.3 ms budget.

Counter uses the owner's 100,000 variable-height coloured rows and Natively AppBar;
the independent UITableView uses 100,000 fixed 126 pt alternating coloured rows and
a standard UIKit bar. Start distance and status-bar gesture match, but row/chrome
configuration is not pixel-identical. This comparison answers visible missing-row
bands, not relative performance. Raw paths, video SHA-256 values and counts are in
[screening-summary.json](screening-summary.json).

Representative first/middle/settled montages:

- [27.0 normal](ios27-counter-top-valid-montage.png), [reversed](ios27-counter-reversetop-reverse-montage.png), [UITableView](ios27-table-montage.png).
- [26.4 normal](ios264-counter-top-valid-montage.png), [reversed](ios264-counter-reversetop-reverse-montage.png), [UITableView](ios264-table-montage.png).

## Limits and remaining acceptance

The attempted mid-animation touch selection did **not** place a touch inside an
established progressing scroll-to-top animation. On 27.0 begin/end arrived about
9 ms apart without movement; on 26.4 that attempt did not establish a begin.
[Attempt excerpt](interruption-limit.log). It does not close real-touch interruption
acceptance, despite passing native lifecycle/protection unit tests.

Part A release acceptance (Animation Hitches during status-top, fast flings and
overlapping flicks) remains deferred under simulator-only permission. Part B's
36.8 ms app-update attribution, rows-per-request analysis, production release
comparator and recommendation about general synchronous touch preparation require
that device investigation. No new attribution or performance-improvement claim is
made. Keep general preparation unapproved until that evidence is reviewed.

## Restoration

All four disposable source/fixture edits were restored byte for byte; hashes are
in [restoration.txt](restoration.txt). The host hash is the implementation snapshot
before instrumentation, not the original checkout. Pre-existing unrelated changes
were preserved. The XCTestDevices directory is empty; both owner simulators remain.
No staging, commit, push or Phase 15 completion occurred.

Large videos, xcresults and build logs remain outside the repository under
`/tmp/adr43-implementation-live` and `/tmp/adr43-native*.xcresult`; temporary evidence
may be removed by the OS. This folder admits only named compact logs. The simulator
installation still contains the disposable reverse fixture, although source is
restored; relaunch with the normal example target to replace it.

## Lifetime follow-up — 2026-10-24

The [scoped lifetime correction and real-touch follow-up](../status_top_lifetime_2026-10-24/README.md)
established the previously missing interruption overlap on iOS 27.0 and 26.4.
It records the actual callback ordering, no Natively offset writes and no
synchronous preparation after ending; the following finger scroll uses the
ordinary asynchronous path. The historical failed attempt above remains evidence
of its own limitation. Release and general synchronous-touch gates stay open.
