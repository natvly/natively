> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Status-bar scroll-to-top — 2026-10-24

Implements the owner-approved ADR-0018 exception. Evidence is simulator-only,
iOS 27.0 and 26.4. No physical device measurement or Phase 15 completion claim.

## Result

| Runtime | Starting logical offset | Native animation | Settlement | Full native suite |
|---|---:|---|---|---|
| 27.0, iPhone 18 Pro Max | 25,348.333 pt | One status-bar animation to physical y = -168 / logical 0 | First row retained, 1.2 s observation | 148 tests, 1 skipped, 0 failures |
| 26.4, iPhone 17 Pro Max | 25,239.333 pt | One status-bar animation to physical y = -168 / logical 0 | First row retained, 1.2 s observation | 148 tests, 1 skipped, 0 failures |

The disposable offset-write channel recorded **no Natively offset writes** in
these runs, including settlement. Progress samples demonstrate movement outside
the prepared window without clamping. Ordinary rapid swipes reached the distant
window before the status-bar tap; the existing touch path was not changed.

Logs: [27 offset](offset-ios27.log), [26 offset](offset-ios26.log),
[27 touch](touch-ios27.excerpt.log), [26 touch](touch-ios26.excerpt.log),
[27 suite](native-ios27.excerpt.log), [26 suite](native-ios26.excerpt.log).

## Real touch interruption

Both runs used a real status-bar click followed immediately by a browser-driven
simulator drag, avoiding XCUITest's animation-idle wait. On 27.0 the touch ended
status-bar ownership at physical y = 32,497.333 after the first animation sample.
On 26.4 it ended at y = 13,344.667 after several samples. Neither produced a
Natively offset write; subsequent dragging stopped at an intermediate list
position with complete visible rows, rather than finishing the trip to the top.

[27 interruption](interrupt-ios27.log), [26 interruption](interrupt-ios26.log).
The native regression separately asserts that normal prepared-window protection
resumes on `scrollViewWillBeginDragging`, including an out-of-window clamp.
This separates real interaction evidence from deterministic boundary coverage.

## Unprepared-row comparison

The same-runtime independent baseline was a plain UIKit UITableView with 100,000
coloured rows, a large navigation title, and 126-point rows. It was driven far
down and returned through a real status-bar tap. It has no Natively preparation
path. It is a qualitative blank-content baseline, not a claim of identical cell
layout or scheduling cost. The final baseline tap used the right status-bar edge:
the left edge hit the system return-to-app affordance, and the centre hit the
Dynamic Island in earlier discarded attempts.

| Runtime | Natively recorded frames in examined window | Frames with visible unprepared rows | UITableView recorded frames | Blank baseline frames | Incomplete content at settlement |
|---|---:|---:|---:|---:|---|
| 27.0 | 274 | 2 | 146 | 0 | None observed |
| 26.4 | 102 | 2 | 171 | 0 | None observed |

These are encoded video frame counts, **not display-refresh counts**. Simulator
recording is variable-rate and can miss display frames. Windows include animation
and settled observations: Natively 27 PTS 53–58.448, 26 PTS 54–58; baseline 27
135–137.2, 26 123–126. The 26 Natively recording continued beyond this window;
later unrelated interactions are excluded.

Analysis script (`dart run tool/evidence/video.dart white-rows VIDEO OUTPUT.csv START END`) decodes each video at its original frame
sequence, scales to 440×956, and examines body x=25–415, y=170–920. A white run
exceeding 15 points across 98% of the width flags missing coloured rows (ordinary
separators are 10 points). Flagged frames and final contact sheets were visually
inspected. Natively's two flagged runs were 750/618 points on 27 and 750/198 on
26; the baseline had none. This detects broad unprepared areas, not every
possible small rendering defect. No unprepared rows were observed at settlement
or in the subsequent observation. No additional mechanism was added.

[Natively 27 frame data](frames-ios27.csv), [26 frame data](frames-ios26.csv),
[baseline 27 data](table-frames-ios27.csv), [26 data](table-frames-ios26.csv),
[example transient blank frame](transient-unprepared-ios27.png),
[baseline 27 contact sheet](table-ios27-contact.png),
[baseline 26 contact sheet](table-ios26-contact.png),
[baseline 27 test excerpt](table-ios27.excerpt.log),
[baseline 26 test excerpt](table-ios26.excerpt.log).

## Contract and coverage

Existing abstractions inspected: NativelyScrollView delegate lifecycle, logical /
physical offset mapping, pending prepared offset release, coalesced scroll events,
nativeView lookup, and the diagnostic registry projection. No new abstraction,
wire record, queue, epoch, timer, replay, or preparation prediction was needed.

Ownership analysis:
- Dart owns row construction and preparation through the existing coalesced path.
- Natively owns offset-coordinate mapping, event delivery and touch prepared-window protection.
- UIKit owns physical progress and settlement during status-bar scroll-to-top.
- Platform requirement: allow UIKit's native animation to finish without a framework offset write cancelling it.
- Existing ownership was insufficient because prepared-window enforcement treated this native animation like an ordinary unprepared offset and stopped it.

The exception begins in shouldScrollToTop and ends in didScrollToTop,
willBeginDragging or cleanup/reset. It suppresses all three framework offset-write
paths and adopts the physical position. Pending offsets are discarded, including
ones retained before the tap. Reversed lists retain UIKit physical-top semantics:
the owner sees the content at the physical top, corresponding to logical maximum,
not Dart logical zero. Reversed behavior has native regression coverage; the live
100,000-row fixture is not reversed.

Part B replaces seven single-ID registry projection reads in PageNavigation with
nativeView. The structural guard now scans every production Swift file and allows
only the diagnostic declaration and natively_ios_view_count use. Both full suites
include that guard. Navigation behavior and ownership are unchanged.

## Reproduction and restoration

Permanent acceptance: ControlTests.testNativelyStatusBarScrollToTop, with the
owner's examples/counter/lib/icon_button.dart built using the pinned Flutter Zero
runtime. It uses rapid swipes (velocity 5000), requires visible row >=200, taps the
status bar, and checks first-row position for 1.2 seconds. Device IDs:
27 `394B2939-328F-412D-9199-74C45E9164E6`; 26
`21D1D23A-4F67-45D6-8002-4522F9BC3403`.

Disposable instrumentation and UITableView source/test were removed. AppDelegate
was restored byte-for-byte; see [restoration](restoration.txt). The permanent
host/test changes remain intentionally. Both simulators received the clean app
build after measurement. No device was created; XCTestDevices is empty. Existing
unrelated working-tree changes remain. Nothing was staged, committed or pushed.

Large recordings/build logs remain local in `/tmp/natively-status-top/` and are
not included here. Per-run logs are individually whitelisted. Raw videos:
probe27.mp4, probe26.mp4, table27-right.mp4, table26-right.mp4.

Deferred: VoiceOver, scrollRectToVisible, Android, older iOS runtimes, physical
release performance/final feel, and real-touch reversed-list acceptance. No gate
outside the approved status-bar scope is closed.
