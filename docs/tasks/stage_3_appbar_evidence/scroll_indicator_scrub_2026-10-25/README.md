# Indicator scrub investigation — 2026-10-25

The initial sections record the diagnosis and proposed ownership amendment.
The [approved coordinate-consistency fix](#approved-coordinate-consistency-fix)
below records the subsequent implementation and acceptance; clamp lag remains. The three geometry/identity fixes are recorded [separately](../scroll_geometry_review_2026-10-25/README.md).
No physical device was used.

## Comparison

The owner's unchanged `examples/counter/lib/icon_button.dart` was built with the
pinned Flutter Zero runtime. Its SHA-1 was
`2c9ad16fd36ef080eca5c661c5a2413dbf05c973` before and after the work.
The comparison used disposable archive copies of exact HEAD
`b34f0063281bc3aa9adcd59cb2f7118025d12467` and its parent
`0b1c8ae69589345dca97a167bb352153422f5743`, with the same owner fixture and
diagnostic logging. A separate current-checkout run included the three review
fixes. The exact-HEAD run reproduced the blank viewport too, so those fixes are
not necessary to produce the failure.

A disposable ControlTests selection launched Counter, flicked upward to reveal
the indicator, long-pressed near its top for 0.8 s, then dragged toward the bottom
over about three seconds. Native observations confirm absolute jumps through
thousands of rows. The attempted reverse stroke did not reliably acquire the
indicator and is excluded. These are matched gesture programs, not identical
offset trajectories or repeated statistical trials.

| Build/runtime | Encoded frames during acquired downward scrub | Blank-viewport candidates |
| --- | ---: | ---: |
| Exact HEAD / iOS 27.0 | 168 | 21 |
| Parent / iOS 27.0 | 169 | 0 |
| Current checkout / iOS 26.4 | 196 | 16 |

Videos were recorded with simctl. Counts use actual encoded presentation
timestamps, not resampling to 60 Hz. Each frame was scaled to 220 × 478; the
body crop was x=10..209, y=75..449. A candidate has fewer than 1% coloured
pixels (channel spread >30 and minimum channel <220). The owner's rows have
saturated backgrounds. The contact sheets confirm complete white viewports in
the selected candidates. The crop excludes the bar: these counts do not measure
partial missing rows beneath translucent chrome, display refreshes, freezes,
hitches, or finger-to-indicator latency. Simulator recordings are variable-rate.

[Timestamps and counts](recorded-frame-counts.json),
[HEAD 27.0 frames](exact-owner-frames.jpg),
[parent 27.0 frames](parent-frames.jpg),
[current 26.4 frames](ios26-frames.jpg).

## Observed cause

Two problems coexist:

1. **Existing clamp/lag.** On the parent, UIKit requested logical 15,272.667;
   Natively immediately clamped it to 997 while Dart prepared rows around the
   request. The resulting prepared range 15,022.667..15,522.667 admitted the
   pending request and released it. This already fights an absolute indicator
   interaction; lag was not introduced by b34f006.
2. **New correction/range mismatch.** On exact HEAD, UIKit requested 39,477;
   the clamp held 15,766.333 with pending=39,477. Dart took the random-access
   path and measured leading children. Its new prepared range became
   39,522..40,022, excluding that pending request. The relative correction then
   moved the held position to 16,061.333, far outside the newly prepared rows.
   The viewport remained blank until another sample/preparation resolved it.
   On iOS 26.4 the analogous request 15,280.333 was excluded by the new lower
   bound 15,330.333, while the held position shifted to 1,305.667.

Small correlated excerpts retain native physical offset, native logical/current
offsets, prepared bounds, pending offset, correction target and Dart's previous
pixels/random-access selection:
[HEAD 27.0](head-ios27.excerpt.log),
[parent 27.0](parent-ios27.excerpt.log),
[current 26.4](head-ios26.excerpt.log).

This supports b34f006 as the source of the reproduced blank-viewport regression,
not of the older clamp lag. The prepared window and pending absolute request
end up in different content coordinates; more layout alone does not explain the
observed out-of-range position. Correctly spaced rows remain visible whenever
content appears. Removing leading measurement would discard the overlap fix and
is not proposed.

During acquired scrubbing UIKit reported tracking=true, dragging=true and
decelerating=false, with ordinary willBeginDragging/didEndDragging callbacks.
Those public states also describe ordinary finger dragging. Generic logging of
the public gesture-recognizer array observed a knob recognizer, but its private
class name is not a supported production classifier. No private API was called.
Apple documents [tracking](https://developer.apple.com/documentation/uikit/uiscrollview/istracking)
and [dragging](https://developer.apple.com/documentation/uikit/uiscrollview/isdragging);
neither supplies a documented indicator-only lifetime.

## Android audit/comparison

On Fold `emulator-5554`, the same right-edge drag moved only ordinary content:
current checkout about rows 22..29 → 17..23; parent about 11..17 → 5..12.
It did not acquire an absolute fast-scroll thumb. The Scrollbar widget enables
the host's native indicator; this custom ViewGroup has no native interactive
fast-scroller mapping (ADR-0017). This is not equivalent iOS scrub acceptance.
An initial parent build missing the bundled Material font rendered blank and was
discarded; the comparison was repeated after synchronizing the same assets.

## Ownership and stop condition

Ownership analysis:
- Dart owns measured extents, row structure and canonical row frames.
- Natively owns transport, mapping between content coordinates and committed
  ranges, and admission of existing scoped preparation.
- UIKit owns the indicator's absolute finger-driven offset and indicator motion.
- Android owns native pan/fling; an interactive fast-scroll mapping is not admitted.

Platform requirement being satisfied: native indicator dragging must remain
responsive without Natively clamping/replaying a competing absolute position.
Why existing ownership is insufficient: the asynchronous prepared-window clamp
and relative leading correction can disagree with UIKit's active absolute target.
Only status-bar scrolling currently admits synchronous visible-range readiness.

Existing abstractions inspected:
- ADR-0018 random-access base cache, leading measurement and relative correction;
- iOS preparedBounds/pending prepared offset and current logical remapping;
- ADR-0043 range-only preparation, admission and acknowledged readiness;
- ADR-0017 Scrollbar/native indicator mapping and Android pan/fling.

Reason a new abstraction is necessary: none is implemented. The proposed next
step extends an existing preparation boundary and needs owner approval; it must
not add a private recognizer classifier, timer, queue, retry or replay.

See the **Proposed** amendment in ADR-0018. General touch/indicator synchronous
preparation is explicitly outside ADR-0043's approved status-bar-only scope.
The device frame-cost gate remains open. No production scrub change or permanent
scrub conformance assertion was made before that ownership decision.

## Initial investigation: restoration and remaining limits

Root host, lazy viewport and ControlTests probe edits were restored byte for byte
to their pre-probe copies (which include the three intended review fixes).
The owner fixture and ignored navigation project were preserved. The root APK
was reinstalled on Fold after the parent comparison. XCTest clone devices and
the generated counter `.kotlin` cache were checked/cleaned. No commit was made.
Raw videos and full logs remain outside the repository under
`/tmp/natively-scrub-investigation/`; only small excerpts and frame sheets are
included here.

Still unverified: a fixed scrub on either runtime, reliable reverse-thumb
acquisition, a physical-device scrub/latency measurement, exact displayed freeze
counts, and regression acceptance after an approved fix (deep-jump overlap,
momentum and status-bar return). The parent comparison was iOS 27.0 only.

## Approved coordinate-consistency fix

The owner approved only the narrow asynchronous correction on 2026-10-25. The
broader synchronous-preparation proposal remains unapproved. This narrow fix adds
no new state, ABI, interaction lifetime or private recognizer classifier. The
earlier geometry-baseline change separately added `batchInitialLogicalOffset`;
that field is not introduced by pending-destination translation.

### Change and correlated trace

In both hosts, `correctOffset` already translates the held offset. It now also
adds each correction to `pendingPreparedLogicalOffset`, when present. That
existing destination must move with the newly measured rows, rather than remain
in the old content coordinates. Existing batch-end prepared admission can then
release the translated destination against the translated interval. Multiple
corrections accumulate; a following empty batch leaves the settled offset alone.

An acquired iOS 27.0 downward scrub records the following sequence (points):

| Observation | Physical offset | Logical / Dart position | Pending destination | Prepared interval |
| --- | ---: | --- | ---: | --- |
| UIKit requests a distant position; clamp holds it | 16,973.667 before clamp | requested 17,089.667 | 17,089.667 | 2,298.667..2,809.494 |
| Dart random-access preparation | held at old boundary | `_pixels` 17,089.667, previous 2,576.333 | 17,089.667 | new 17,134.667..17,634.667 |
| Relative correction +295, before applying it | 2,693.333 | held logical 2,809.333 | 17,089.667 before translation | 17,134.667..17,634.667 |
| Batch-end release admitted | 2,988.333 before release | held logical 3,104.333 before release; corrected destination 17,384.667 | 17,384.667 | 17,134.667..17,634.667 |

The release observation is logged immediately **before** assigning the admitted
destination; its physical/held columns are not the final released position.
The translated destination is within the committed interval; the host regressions
assert the actual post-batch offset. Before the fix, the unshifted destination
was outside the new range and the held viewport could remain outside its rows.

[27.0 native/Dart excerpt](fix-ios27.excerpt.log),
[26.4 native/Dart excerpt](fix-ios26.excerpt.log).
Both excerpts still show clamping before asynchronous preparation: this patch
retains that algorithm and its visible lag. No numerical finger-latency or lag
improvement is claimed.

### Matched-method encoded frame counts

The owner fixture is unchanged. The fixed app uses the pinned runtime and the
same diagnostic-only observations as the earlier comparison. Both directions now
acquire the thumb: native positions traverse thousands of rows and return to row
0. The same colour threshold, crop and actual encoded PTS method described above
was applied to each gesture window. The fixed 27.0 downward/upward windows are
17.603307..22.022267 / 22.203518..27.204856 s; 26.4 windows are
11.220935..15.689664 / 15.850380..20.838863 s, relative to video creation time.

| Runtime/build | Downward blank candidates / encoded frames | Upward blank candidates / encoded frames |
| --- | ---: | ---: |
| iOS 27.0 exact HEAD b34f006 | 21/168 | Not acquired; excluded |
| iOS 27.0 b34f006 parent | 0/169 | Not acquired; excluded |
| iOS 27.0 fix on current checkout | **0/194** | **0/246** |
| iOS 26.4 previous checkout | 16/196 | Not acquired; excluded |
| iOS 26.4 parent | Not run | Not run |
| iOS 26.4 fix on current checkout | **0/226** | **0/382** |

[27.0 counts](fix-ios27-frame-counts.json),
[26.4 counts](fix-ios26-frame-counts.json),
[27.0 gesture timestamps](fix-ios27-touch.excerpt.log),
[26.4 gesture timestamps](fix-ios26-touch.excerpt.log),
[27.0 visual samples](fix-ios27-frames.jpg),
[26.4 visual samples](fix-ios26-frames.jpg).

Zero complete blank-body candidates were detected in the recorded fixed runs.
These are complete white-body viewport candidates, not counts of partially
missing rows, missing rows behind the excluded bar, frozen display frames or
physical-device hitches. Gesture programs match; trajectories and encoded frame
rates differ. Single runs do not establish universal absence of blanks. Raw
videos/full logs remain outside Git in `/tmp/natively-scrub-fix/` and the initial
`/tmp/natively-scrub-investigation/` directory.

### Regression and live acceptance

- **Host tests, red then green:** the new Swift and Kotlin tests hold an absolute
  request, install its independently specified corrected window, apply two half
  corrections, and require the final position to equal request + delta. They cover
  forward/backward requests, positive/negative corrections and a stable next
  batch. Both fail without destination translation and pass with it.
- **Dart coverage:** the real lazy layout processes absolute requests 20,000,
  80,000, 15,000, 4,000 and 500,000; emitted corrected pixels must be within the
  committed prepared range, with contiguous 112 pt rows covering the viewport.
  This test passes before the host fix too: the pure Dart fixture does not contain
  either native host's pending destination. It is supporting coordinate/overlap
  coverage, **not** the requested standalone red-before/green-after reproduction.
  Host tests and the live recordings provide that cross-boundary regression proof.
- **Deep jump / fast reverse:** 27.0 reached rows around 91,000, then four fast
  reverse strokes kept consecutive rows with text-top spacing equal to text height
  + the owner's 80 pt vertical padding. The first 26.4 attempt did not acquire the
  thumb and was excluded despite passing spacing checks. A stricter rerun required
  a row >10,000 before proceeding; it reached ~91,000, and all four reverse checks
  passed with 116 pt text-top spacing. 27.0 spacing was 115 pt. Native metrics differ
  by runtime; no shared invented height was used.
- **Status bar:** the real-touch Control test reached row 200 or beyond (>20,000
  pt), tapped the status bar, found item 0 and checked its frame stayed stable for
  1.2 s. Passed independently on 27.0 and 26.4.
- **Fold `emulator-5554`:** the unchanged owner fixture jumped 500,000 logical
  pixels, then six rapid injected strokes exercised reverse/forward movement and
  deceleration. Thirty native geometry samples covered the viewport with adjacent
  rows; no sampled blank viewport/overlap. These are sampled geometry checks, not
  encoded frame counts. The existing clamp can still hold progress. There is no
  admitted interactive Android thumb; no equivalent Android scrub claim is made.
  [Observations](fix-fold.excerpt.log).

[Regression and live test summaries](fix-validation.excerpt.log).

| Suite | Result |
| --- | --- |
| natively | 110 passed |
| natively_cli | 94 passed |
| natively_engine | 105 passed |
| natively_ffi | 109 passed |
| natively_foundation | 28 passed |
| natively_framework | 55 passed |
| natively_geometry | 38 passed |
| natively_layout | 292 passed |
| natively_native_model | 48 passed |
| natively_runtime | 7 passed |
| natively_widgets | 947 passed |
| Focused overlap / variable extent | 6 passed |
| Android host unit suite | 232 passed |
| iOS 27.0 full native suite | 157 executed, 1 skipped, 0 failures |
| iOS 26.4 full native suite | 157 executed, 1 skipped, 0 failures |
| Analysis: widgets, engine, framework, ffi, layout, natively | Clean |
| Additional root test/tool run | 30 passed, 3 failed (existing classification gap) |

The additional tool failures come from two RunnerTests already present in HEAD
but absent from its selection inventory:
`testCorrectScrollOffsetIsRelativeAndRejectsInvalidTargets` and
`testCorrectScrollOffsetLeavesStatusBarScrollToTopOffsetToUIKit`.
At that checkpoint neither RunnerTests nor its classifier was changed. These
were tool inventory failures, not native suite failures. The review follow-up
below repairs the classification and supersedes the failing tool result.

### Ownership and restoration

Ownership analysis:
- Dart owns measured extents, canonical row frames and corrected content pixels.
- Natively owns atomic batch mapping, relative correction and pending destination
  admission/release against committed prepared bounds.
- UIKit owns physical indicator motion, dragging, deceleration and status-bar
  animation; Android owns pan/fling.

Platform requirement being satisfied: an admitted viewport must refer to the rows
actually committed for that viewport. Why existing ownership is insufficient:
the old correction updated only one of two offsets in the same coordinate space.
Correcting the existing pending-offset mapping resolves that mismatch; this does
not claim to solve the older ownership conflict responsible for clamp lag.

Existing abstractions inspected:
- leading measurement and the random-access base cache;
- relative CORRECT_SCROLL_OFFSET and batch-entry correction baseline;
- prepared bounds, pending destination and batch-end admission;
- active-gesture remapping, Android fling-origin shift and status-bar scope.

Reason a new abstraction is necessary: none. This narrow fix adds no new state;
the earlier batch-baseline field belongs to the separate geometry fix.

Disposable native/Dart diagnostic edits were restored before final suites.
ControlTests and the Android instrumentation file are disposable and restored or
deleted after the live runs. The owner's example remains byte-identical; previous
uncommitted geometry/identity fixes and ignored navigation project are preserved.
XCTest clones and the generated counter `.kotlin` cache are absent after runs.
[Final restoration checks](restoration.txt). No stage, commit, push or phase completion.

Deferred/unverified: lag-free scrubbing and broader ADR-0043 scope; physical-device
hitch/latency/finger tracking; partial gaps behind chrome; release-cost gates;
Android interactive fast-scroll; iOS 26.4 parent comparison; a Dart-only regression
that fails on the stale **native** pending destination. No iPhone was used.

## Review follow-up — 2026-10-25

This follow-up changes tests, classification coverage and evidence wording. The
pending-destination production fix was already in the checkout and is unchanged.
This narrow fix adds no new state. The separate geometry review's
`batchInitialLogicalOffset` capture must not be attributed to it. The asynchronous
prepared-window clamp, including its lag, remains in place. No ABI, API, ownership
exception, interaction detection or synchronous-preparation expansion was added.

### Independent direction matrix and removal check

Each host's pending-destination regression now runs all eight axis/reverse/text-
direction configurations (vertical LTR/RTL × forward/reverse, horizontal LTR/RTL ×
forward/reverse), with four request/correction pairs: **32 cases per host**.
Vertical text direction does not invert the axis; horizontal RTL and reverse each
invert it once. The independent oracle uses content extent 1,000,000 and viewport
200, so maximum physical travel is 999,800. It calls no production mapping helper
to derive an expected position.

| Pending logical request | Total correction | Expected logical / forward physical | Expected reverse physical |
| ---: | ---: | ---: | ---: |
| 20,000 | +300 | 20,300 | 979,500 |
| 80,000 | −300 | 79,700 | 920,100 |
| 15,000 | +500 | 15,500 | 984,300 |
| 4,000 | −400 | 3,600 | 996,200 |

The original absolute request must first be held by the asynchronous gate. The
new committed interval is independently set to corrected destination ±250.
Two half-corrections must accumulate and release at the expected logical and
physical positions. An empty following batch must preserve both positions.

With **only** the pending-destination translation removed, leaving the earlier
batch-baseline fix intact:
- iOS 27.0: the regression failed all 32 cases, with 128 assertions (post-release
  logical/physical and post-empty-batch logical/physical).
- Android: the regression failed at its first case: expected 20,300, actual 800.
  JUnit stops the method on its first failing assertion; this does not claim
  red execution of all Android loop iterations.

Both production files were then restored byte for byte. The expanded regression
passes in the final full suite on both iOS runtimes and Android.
[Removal-check excerpts](follow-up-ablation.excerpt.log).

### Classification diagnosis and repair

Both correction methods in `examples/counter/ios/RunnerTests/RunnerTests.swift`
call `makeCorrectionScroll`, which constructs its own host and scroll view with
native mutations. Neither depends on a Dart application fixture. They belong in
`iosNativeTests`, not in a feature-fixture selection or the deferred inventory.

Removing the two native entries and running the original root suite reproduced
exactly **30 passes / 3 failures**. Its first and third failures report the two
unclassified methods. The second expects the deliberately wrong fixture error,
but classification fails earlier for the same missing entries. This is one
inventory omission causing three failed checks, not three product failures.
[Original-failure excerpt](follow-up-classification.excerpt.log).

The checkout already contained the minimal two-entry repair at follow-up entry;
it is verified and retained. A focused new regression requires both methods in
the native group, absent from every application group and from deferrals. The
strict complete-inventory, duplicate and wrong-fixture checks remain unchanged.
No test was excluded. The repaired suite now passes **34 tests**.

### Fresh validation

| Check actually run | Result |
| --- | --- |
| Swift pending-destination matrix, iOS 27.0, before removal | 1 test passed |
| Swift same test, translation removed | 1 test failed, 128 assertions; expected red |
| Android pending-destination matrix, before removal | 1 test passed |
| Android same test, translation removed | 1 test failed; expected red |
| Full native iOS 27.0 | 157 executed, 1 skipped, 0 failures |
| Full native iOS 26.4 | 157 executed, 1 skipped, 0 failures |
| Full Android host unit suite | 232 passed, 0 failures/errors/skips |
| `dart test` in `packages/natively_widgets` | 947 passed |
| `dart test` in `packages/natively_layout` | 292 passed |
| Root `dart test test/tool` | 34 passed |
| Analysis: widgets, layout, root tool tests, iOS selection source | No issues found |

[Fresh validation excerpts](follow-up-validation.excerpt.log).
The iOS skip is the existing system-pasteboard test: a non-application runner
cannot read that pasteboard. Xcode also emitted a nonfatal SDK build-version
parsing diagnostic; both test commands completed successfully. There are no
remaining unexpected failures in these fresh runs. The deliberate removal and
missing-inventory runs are expected failing controls, not final-suite failures.

Commands: `xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=…'`
from `native/ios`, separately on `394B2939-328F-412D-9199-74C45E9164E6`
(27.0) and `21D1D23A-4F67-45D6-8002-4522F9BC3403` (26.4).
Android: `./gradlew :app:testDebugUnitTest` from `examples/counter/android`, with
Java 17. Matrix-only controls used the corresponding single-test filters.
Full local logs are outside Git in `/tmp/natively-pending-followup/`.

### Evidence limits, inventory and next task

The existing videos are reused: this follow-up changes no runtime behavior.
They show **zero complete blank-body candidates detected in the recorded fixed
runs** (27.0: 0/194 down, 0/246 up; 26.4: 0/226 down, 0/382 up). They do not
establish universal absence of blanks, partial-row coverage behind chrome,
display hitch counts or finger-to-indicator latency. No new real-touch Runner or
Fold acceptance flow was run in this follow-up; earlier live evidence and its
limits above still apply. Android's tests are host unit tests, not proof of an
interactive fast-scroll thumb. No physical device was used.

[File/hunk inventory](review-follow-up-inventory.md) separates the narrow fix and
this follow-up from the geometry baseline, Scaffold/body identity, envelope,
AppBar, ABI fixture and owner example changes. Production sources and unrelated
files match their follow-up-entry bytes; only the intended tests/docs changed.
Temporary removals were restored. No stage, commit, push or Phase 15 completion.

**Separate next task, not implemented:** obtain fresh owner permission to use the
physical iPhone over USB; measure the current asynchronous clamp's indicator lag
with acquired upward/downward scrubs, correlating touch/offset/prepared-window
observations with recordings and frame-cost traces. Define and report latency
and missing-row measurements separately from simulator candidate counts. Use the
pinned release runtime, compare the same gestures and preserve all fixes. Any
proposal to broaden ADR-0043 readiness or change native interaction ownership
must return for owner approval after those measurements; this task does neither.
