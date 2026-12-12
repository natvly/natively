# iOS direct registry lookup — 2026-10-24

## Change and regression coverage

`platformNodes` remains the sole authority. Single-ID host reads use `nativeView(_:)`, mirroring `nativeItem` and `nativeAppBar`, without constructing the diagnostic `registry` dictionary. Whole-map operations iterate platform nodes directly. The public read-only projection remains for tests/diagnostics.

Existing abstractions inspected: `platformNodes`, `PlatformNode`, `nativeItem`, `nativeAppBar`, and the diagnostic `registry`. The small view lookup helper supplies the missing equivalent; no cache, second registry, ownership, ABI or scheduling change is needed.

The structural regression rejects any host-class use of the diagnostic projection. The fixed property batch additionally succeeds with retained view identity at 50 and 5,000 registered views. These tests establish absence of repeated projection construction, not constant-time total batch validation: Phase A still traverses the registry once. The fixture registers views; it does not mount 5,000 views into a window.

Android is unaffected: its registry `get` reads `platformNodes[key]` directly. Its whole-map `entries` enumeration creates a snapshot once, not once per ID lookup. No Android change or Android test run was needed.

## Native suites

- iOS 27.0, iPhone 18 Pro Max (`394B2939-328F-412D-9199-74C45E9164E6`): 144 tests, 1 skipped, 0 failures. [Excerpt](ios27.excerpt.log).
- iOS 26.4, iPhone 17 Pro Max (`21D1D23A-4F67-45D6-8002-4522F9BC3403`): 144 tests, 1 skipped, 0 failures. [Excerpt](ios26.excerpt.log).

## Physical release measurement

Owner-approved iPhone 14 Pro Max (`00008120-000C4CA61168C01E`), unchanged `examples/counter/lib/icon_button.dart`: large-title AppBar and 100,000-row separated lazy list. Pinned Flutter Zero runtime `0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`.

The disposable XCUITest performed 25 fast upward swipes for 65 wall seconds and passed. XCTest waits between gestures; this is not equivalent to rapid repeated flicks during ongoing deceleration. The owner subsequently performed a separate rapid-flick capture, recorded below. A small initial manual interaction is included in cumulative counters. The probe counted 60.473 active seconds (dragging or decelerating), 7,251 display-link intervals, 123 mutation batches and 74,746 batch bytes. A hitch is an interval above 12.5 ms (1.5 times the 120 Hz interval); this is an explicit cadence threshold, not an Instruments hitch metric. [Cumulative samples](device-scroll.log), [driver result](device-driver.excerpt.log).

| Build | Active scroll seconds | Hitches | Avg apply per batch | Max apply | Avg batch size |
|---|---:|---:|---:|---:|---:|
| Owner-supplied original working tree | 105 | 58 | 4.9 ms | 27.1 ms | 2.4 KB |
| Owner-supplied disposable cached registry | 54 | 0 | 2.6 ms | 7.7 ms | 1.4 KB |
| Direct lookup, this run | 60.47 | 0 | 1.72 ms | 4.50 ms | 0.608 KB |

The historical rows are supplied evidence, not rerun here. Fling speed/batch sizes differ substantially, so the table is not a matched throughput benchmark and does not establish a precise speedup ratio.

### Remaining batch costs — report only

Across active batches, total apply time was 212.110 ms:

| Instrumented section | Total | Per batch | Share of apply |
|---|---:|---:|---:|
| Phase B mutation/property loop | 169.516 ms | 1.378 ms | 79.9% |
| Phase A shadow state / validation | 21.295 ms | 0.173 ms | 10.0% |
| Prepared items / AppBar / navigation chrome passes | 13.357 ms | 0.109 ms | 6.3% |
| Remaining decode, setup and other work | 7.942 ms | 0.065 ms | 3.7% |

These are coarse inclusive sections, not per-property attribution. Phase B includes native mutation work beyond setting properties. No further optimization was made. Instrumentation itself adds overhead.

## Restoration and limits

The first driver attempt was canceled by device UI-test authentication; after unlock the retry passed. The host source was restored to the fixed, uninstrumented version and the control test source to its original bytes after building the disposable binaries:

- Host SHA-256: `c7fae73a95ec610ac244b9031724160a49853d10108d95a940eb4d94b6495943`.
- ControlTests SHA-256: `6e2d0f39f7a097f2919a213545a4bb3c60dc68c6f30f4aabfa85f87049d19970`.

Dart still owns structural layout/preparation, Natively owns mutation validation/application, and UIKit owns scrolling. This fixes implementation cost without changing those boundaries. Status-bar scroll-to-top is not implemented or verified by this task. No phase completion is claimed.

## Owner rapid-flick follow-up

The owner challenged the automated gesture workload and performed rapid flicks while the same instrumented release app remained running. [Boundary samples](device-manual.log) isolate this capture from the automated run:

| Build/workload | Active scroll seconds | Hitches | Avg apply per batch | Max apply | Avg batch size |
|---|---:|---:|---:|---:|---:|
| Direct lookup, owner rapid flicks | 22.32 | 1 | 3.03 ms | 7.20 ms | 1.552 KB |

156 batches, 242,098 bytes, 2,676 display intervals; total apply 472.761 ms. Phase B 397.490 ms (84.1%), Phase A 38.962 ms (8.2%), chrome 17.418 ms (3.7%); residual 18.891 ms (4.0%). The stronger workload exposes a remaining hitch; zero-hitch scrolling is **not** established. A display-link hitch cannot be attributed to apply alone from these aggregate counters. The owner capture is only 22.32 active seconds, not a separate 40-second stress acceptance. The automated run meets the 40-second duration but is less demanding.

The uninstrumented release app was rebuilt after capture for restoration to the device. No further performance mechanism was added.
