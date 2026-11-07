> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Repeated managed asset image / scrolling — 2026-10-26

## Finding and correction

At source `10e53726859711fe67102d61dcdaae06ce1ac58a`, each newly mounted
managed-asset decoration called `UIImage(contentsOfFile:)`. The node retained its
own image, but no resource sharing occurred across equal asset keys. A Release
UIKit probe retained 120 independent CGImage backings for 120 loads of the same
1280 × 853 JPEG. Repeated drawing also cost more. This is a confirmed avoidable
native resource/preparation cost, not evidence of a changed Dart scroll policy.

The existing `bundledAssetImage` resolver now uses
`UIImage(named: fullManagedPath, in: bundle, compatibleWith: nil)` for immutable
managed bundle assets. UIKit owns caching and eviction; full paths preserve key
identity. No application cache, asynchronous loader, downsampling, new state,
transport, ABI or public API was added. Other provider paths remain unchanged.
The injected bundle is internal test access. Per-node decoration state still owns
its image reference, fitting, clipping, invalidation and disposal; existing failure
reporting and asynchronous stale-result protection are unchanged.

Apple documents [named resource caching](https://developer.apple.com/documentation/uikit/uiimage/init(named:in:compatiblewith:))
and [cache eviction under memory pressure](https://developer.apple.com/documentation/uikit/uiimage/init(named:)).
This is evictable resource reuse, **not a specified hard cache budget**. Mutable
file, memory and network providers are outside this change. No image is preloaded
for all 100,000 rows. No resampling/quality or BoxFit change is made.

## Controlled fixture and actual runs

The owner's example and Xcode project were preserved. A separate
[fixture](fixture.dart.txt) uses 100,000 fixed 180-point rows, identical toolbar and
layout, and switches only the child of a 100 × 100 rounded decorated box between
empty and the repeated asset (`assets/running 5.jpg`, BoxFit.cover). Alternating
red/blue row backgrounds expose missing coverage. It is intentionally not the
owner's unequal-height image/no-image comparison.

[Real-input driver](driver.swift): per mode, two deep jumps to 500,000 points,
fast ordinary up/down swipes, two acquired indicator round trips with reversal,
then a real status-bar tap and Item 0 checks including a one-second settled wait.
Thumb acquisition used the rendered thumb pixels; native requested destinations
subsequently exceeded five million points. This distinguishes acquired scrubs
from an ordinary content drag. Each final run passed its input/return assertions:

| Run | Runtime | Input test duration | Result |
| --- | --- | ---: | --- |
| before4, original loader | iOS 27.0 | 71.672 s | pass |
| after, resource reuse | iOS 27.0 | 68.089 s | pass |
| after26, resource reuse | iOS 26.4 | 69.279 s | pass |

The simulator devices were the existing iPhone 18 Pro Max (27.0) and iPhone 17 Pro
Max (26.4). No physical devices were used. The counter was built with pinned
Flutter Zero `0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`.
Flutter's simulator app path supports **debug only**: these integrated timings are
debug simulator observations, not release/device performance. The independent
native resource/draw probe and final native regressions used optimized Release
with `ENABLE_TESTABILITY=YES`.

Earlier local before/before2/before3 attempts were unsuccessful or used a different
thumb acquisition gesture. They are excluded from comparable statistics. The
final original-loader run was collected after the fixed run by restoring the
original loader; run order and warmed OS resources are limitations, not controlled
cold-start evidence. There is one comparable run per revision, with two repeated
scrub round trips per mode, not a large independent trial series.

## Resource cost, reuse and first use

[Probe source](resource-cost-probe.swift), [raw result excerpt](resource-cost.excerpt.log).
It loads the same asset 120 times, retains every image and draws each to a
100 × 100, scale-3 UIKit renderer. Draw time includes decode/render preparation;
no CPU profile separates the precise decoder fraction.

| Release iOS 27 probe | Original file loader | UIKit named resource |
| --- | ---: | ---: |
| distinct CGImage backings, 120 retained loads | 120 | 1 |
| first load / first draw | 62.607 / 80.026 ms | 7.706 / 3.643 ms |
| mean subsequent load | 0.411 ms | 0.005 ms |
| mean subsequent draw | 3.614 ms | 1.186 ms |
| total load / draw | 111.510 / 510.033 ms | 8.346 / 144.734 ms |

The file-loader arm ran first: **first-use numbers are not a clean cold A/B**.
Backing identity and repeated-use behavior establish reuse directly. The native
regression independently verifies the production full-path lookup, same-key
revisits, different keys with equal basenames, missing/invalid data and preserved
scale/pixels. Its sharing assertion fails with only the old loader restored.

Integrated native snapshots include repeated resolver calls, rather than avoiding
the lookup: the image window before had 472 additional calls / 200.597 ms of load
work (0.425 ms/call); after had 2,543 / 194.112 ms (0.076 ms/call), while traversing
more content. These are lookup counts, **not counts of physical disk reads or
independent decoder invocations**. Batch application averaged about 3.85 vs 3.88 ms
across those snapshot intervals; total batch cost did not decrease because more
rows/progress were processed. The fix removes redundant resource work rather than
claiming every native batch became faster.

## Prepared-window holds

[Measurements](metrics.json), [all completed hold durations](hold-durations.json),
[representative trace excerpt](runs.excerpt.log), reducer (`dart run tool/evidence/measurements.dart image-timings LOG_DIRECTORY OUTPUT.json`).

| Runtime / loader / mode | completed holds | median | nearest-rank p95 | worst |
| --- | ---: | ---: | ---: | ---: |
| 27 original / empty | 217 | 6.607 ms | 11.108 ms | 22.933 ms |
| 27 original / images | 33 | 10.707 ms | 70.894 ms | 75.573 ms |
| 27 fixed / empty | 237 | 6.142 ms | 10.968 ms | 22.097 ms |
| 27 fixed / images | 244 | 6.908 ms | 7.806 ms | 11.691 ms |
| 26.4 fixed / empty | 237 | 6.842 ms | 11.144 ms | 16.542 ms |
| 26.4 fixed / images | 241 | 7.188 ms | 8.849 ms | 14.164 ms |

These are completed clamp episodes over the entire mode window (ordinary swipes,
scrubs, reversals and return), not gesture-specific finger latency. Longer holds
were observed with the original image loader and were shorter in the fixed run.
Episode samples within a run are correlated; the p95 is descriptive. Aborted or
still-pending episodes are not counted as completed releases. The existing
asynchronous clamp, pending-destination correction, status-bar-only synchronous
scope and layout boundary are unchanged.

Temporary instrumentation recorded native progress at at most 10 Hz, batch/load
snapshots at at most 2 Hz, and completed hold durations with monotonic uptime.
Driver epoch times select mode windows against NSLog wall timestamps (+0100);
emission/window-boundary uncertainty is a few milliseconds. Hold duration uses
one monotonic clock, so does not depend on epoch alignment. No per-frame log was
added. An attempted Dart flush-duration probe yielded no captured samples; Dart
build/layout, scheduling and delivery time therefore **cannot be independently
apportioned** from this dataset. Instrumentation overhead was not isolated with
a second minimally instrumented timing run. No claim of precise display hitches
or physical finger-to-content latency is made.

## Memory and visual observations

Simulator process RSS sampled once per second (GPU memory not included):

| Run/mode | samples | observed RSS range |
| --- | ---: | ---: |
| 27 original empty | 30 | 363.094–421.672 MiB |
| 27 original images | 33 | 364.984–418.109 MiB |
| 27 fixed empty | 19 | 421.469–423.797 MiB |
| 27 fixed images | 31 | 435.422–439.719 MiB |

**No overall memory reduction was demonstrated.** The fixed image interval stayed
within about 4.3 MiB, but prior process history, GC, cache warmth and different
progress prevent an absolute memory comparison or a leak/budget conclusion.
Sharing avoids one independent image backing per live row; UIKit can retain
cached resources after row disposal and evict them under pressure.

Video scanner (`dart run tool/evidence/video.dart spine VIDEO OUTPUT.json`) sampled at 10 fps, scaled to 264 × 574, using the
left colored row spine at x≈5 pt, y=142–923 pt. It tests white coverage (RGB>235),
not arbitrary image contents. Results: **zero complete blank-body candidates
detected** in 789 original, 803 fixed-27 and 744 fixed-26 samples; no >10% partial
white-spine sample. A small initial white strip (~3.2%) is the resting large-title
layout gap. [Before scan](video-before4.json), [fixed 27 scan](video-after.json),
[fixed 26 scan](video-after26.json).

This detector is not a guarantee against brief missing rows, especially under the
translucent bar or outside its sampled spine. It does not measure frozen displayed
frames reliably. Owner recordings show white at list start/end and above the bar,
consistent in places with native boundary/inset background; the uninstrumented
recordings do not establish the cause of every extreme white exposure. No separate
coverage fix or claim that all blanks are eliminated is made.

Fixed runs visibly preserve complete, evenly spaced rows, rounded clipping and
cover fitting in the retained samples:

![Fixed iOS 27 image rows](after-images.png)
![Fixed iOS 26.4 image rows](after26-images.png)

## Validation, reproduction and restoration

[Focused results](checks.excerpt.log): new sharing regression fails before the
loader correction and passes after it. Final optimized native selection: **8
passed on iOS 27.0 and 8 on iOS 26.4**, including two resource regressions, invalid
memory-image diagnostics and five status-bar/touch-protection regressions.
Root `dart test test/tool`: **34 passed**. This is not a full native/Dart repository
suite claim. No shared Dart/image semantics or Android code changed, so unrelated
Android suites and already-passing toolbar matrices were not rerun.

Reproduction sources are retained, not installed framework code:
- Copy fixture.dart.txt temporarily to `examples/counter/lib/image_scroll_probe.dart`;
  build that target with the pinned runtime and existing example iOS project.
- Integrate driver.swift temporarily with the existing Control test target.
- host-probe.patch is the disposable instrumentation patch against 10e5372, with
  the cached loader enabled. For the baseline restore just the managed loader's
  `contentsOfFile` call. It includes diagnostic access/fixture edits and is **not
  the retained production patch**. dart-probe.patch records the unsuccessful
  attempted Dart timing instrumentation; it produced no independent Dart timings.
- Run the driver per runtime while `simctl io <device> recordVideo` records, retain
  the app console, then use `dart run tool/evidence/measurements.dart image-timings LOG_DIRECTORY OUTPUT.json` and `dart run tool/evidence/video.dart spine VIDEO OUTPUT.json`.
- Resource probe runs inside the native Release test target with the asset copied
  into its temporary fixture bundle. Final checks use `xcodebuild test -scheme
  NativelyIos -configuration Release ENABLE_TESTABILITY=YES` with focused
  `-only-testing` selectors for ManagedAssetImageTests and the six existing
  native image/status-bar methods listed in checks.excerpt.log.

Full raw logs, videos, RSS tables and result bundles remain **local only**, outside
Git at `/tmp/natively-image-scroll-20261026/` (before4.mp4, after.mp4, after26.mp4,
console-*.log, control-*.log, rss-*.tsv and final-native*.log). They are temporary
local artifacts, not repository evidence attachments. The compact sources,
excerpts, summaries and two stills above are retained in the repository.

Original ControlTests, NativelyIosTests, engine and fixture instrumentation were
restored; disposable fixture removed. The Xcode project hash matches the start. The owner example was not edited by
this task; it acquired concurrent owner edits after the baseline snapshot, which
were preserved rather than overwritten.
Only the loader correction, its new tests, specifications/checkpoint and this
compact evidence remain. [Restoration manifest](restoration.json). No XCTestDevices clones remain. No physical operations,
staging, commits or pushes. Phase 15 and physical-device acceptance remain open.

## Ownership and abstraction report

Existing abstractions inspected:
- DecorationImage / ImageProvider URI projection and accepted ADR-0015 contract.
- bundledAssetImage managed-resource resolver.
- node decoration state, fitting/clipping, disposal and failure/stale-result paths.
- UIKit UIImage named-resource cache.

Reason a new abstraction is necessary: none; extend the existing resolver only.

Ownership analysis:
- Dart owns composition, provider identity and structural geometry.
- Natively owns resource translation, node references, fitting and failure reporting.
- Native platform owns image caching/drawing and active scroll interaction.
Platform requirement being satisfied: reuse immutable bundle resources without
repeated independent image preparation for equal keys.
Why existing ownership is insufficient: ownership is sufficient; the managed
branch selected an uncached loader instead of UIKit's existing resource facility.
No synchronization, scroll policy or layout ownership change is required.

Flutter API verified: existing accepted DecorationImage/provider audit reused;
no Flutter-like API changed. Flutter baseline: pinned 3.47.2. Intentional
deviations: unchanged; no new Flutter-equivalence claim.

Remaining limits: physical release performance and display hitches were not
measured; exact Dart/dispatch attribution, strict image-memory budget, memory
pressure eviction behavior and every owner-recording white exposure remain
unproven. No architectural follow-up is implemented here.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
