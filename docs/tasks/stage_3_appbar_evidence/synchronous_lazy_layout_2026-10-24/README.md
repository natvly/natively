# Synchronous lazy layout investigation — 2026-10-24

Investigation only. No production implementation is admitted by this report. Recommendation: **feasible only with a narrower scope**, subject to owner review of [Proposed ADR-0043](../../../adr/0043-synchronous-lazy-layout-preparation.md). The disposable probe is deliberately broader than the proposed contract.

## 1. Platform contract and observations

Apple's [UIView.layoutSubviews](https://developer.apple.com/documentation/uikit/uiview/layoutsubviews()) permits precise subview layout and frame assignment. `setNeedsLayout` requests a subsequent layout pass; `layoutIfNeeded` performs pending layout immediately. This does not promise an exact ordering of scroll delegate calls and layout across every interaction. Apple's [UITableView data-source callback](https://developer.apple.com/documentation/uikit/uitableviewdatasource/tableview(_:cellforrowat:)) synchronously returns the configured cell requested by UIKit.

Independent plain-UITableView instrumentation recorded `didScroll`, layout entry/exit with the current physical offset, and cell requests. On iOS 27, the successful run included drag/deceleration, a jump to 500,000, an animation to 490,000, and status-bar return to physical top (-116 including inset). Of 463 cell requests, 372 occurred inside the instrumented layout pass and 91 outside it. Thus synchronous creation during layout is real, but **not every cell request is confined to layoutSubviews**. See [UIKit 27 trace](uikit27.log).

On iOS 26.4, drag/deceleration and programmatic positioning/animation were observed, with cell creation both inside and outside layout. The attempted status-bar taps did not invoke `scrollViewShouldScrollToTop` in the independent reference, including a retry using SpringBoard's status-bar element. Its XCTest passed because that disposable reference test did not assert arrival at top. **Independent UIKit 26.4 status-top coverage remains missing.** See [UIKit 26 trace](uikit26.log). Natively's separate status-top test did reach top on that runtime.

The traces show scroll notifications at changed offsets followed by layout passes reading those offsets, with cell requests occurring before the corresponding layout exit. Multiple notifications/passes can occur; this is observed ordering, not a one-callback-per-display-frame guarantee. The instrumentation did not prove exactly when Core Animation presents the resulting pixels.

No platform documentation found prohibits synchronous child preparation in layout. This is not permission to re-enter an in-progress Natively transaction or to mutate arbitrary framework state during UIKit callbacks.

## 2. Existing rule: simplify, not delete

The arbitrary-native-callback deferral rule is already present in the initial runtime lifecycle specification (history begins at commit 752c86b). No specific scrolling incident establishing a UIKit prohibition was found. The Flutter Zero spike actually demonstrated main-thread synchronous native→Dart→native label updates. The rule protects Natively transaction boundaries, rather than an absolute platform restriction.

`docs/RUNTIME_LIFECYCLE.md` separately specifies the concrete hazards: commit-generated events must wait until snapshot acknowledgement and idle; failed-commit events must be discarded; arbitrary callbacks must not recursively drain framework work. The engine rejects nested flushes and queues events during native application. These protections remain necessary. The specification already allows explicitly classified reentrant-safe operations, so a narrowly classified layout-preparation entry is a possible amendment, not wholesale removal of deferral.

## 3. Threading, reentrancy and failure

The pinned Flutter Zero spike records Dart/FFI callbacks on the iOS main thread (including physical-device evidence in `spikes/flutter_zero/RESULTS.md`). Every logged simulator layout sample in this probe reported main=1. Dart's [NativeCallable.isolateLocal contract](https://api.dart.dev/dart-ffi/NativeCallable/NativeCallable.isolateLocal.html) requires invocation on the creating isolate's mutator thread; another thread is not a supported fallback.

Disposable Natively instrumentation called the existing scroll event, let event dispatch unwind, then invoked the existing internal runtime-frame callback before returning from layout. It used the canonical engine/materializer/MutationBatch/FFI application path. Logged native apply depth never exceeded 1 on either simulator. This establishes a successful same-thread sequence in these executions, not proof for arbitrary app callbacks.

The probe retained the production touch prepared-window protection and status-top exception. It therefore does **not** demonstrate safe removal of either mechanism.

Two disposable runtime tests establish important negative results:

- During event dispatch, `flushPendingNow()` returns false; the pending work can flush after dispatch unwinds without a duplicate scheduled flush.
- With an unresolved deterministic build error, `flushPendingNow()` can return true even though publication and `afterFlush` are withheld. True means an attempt, **not readiness**. A fresh recovery input restores publication.

The existing void native event callback cannot communicate successful row preparation. Exceptions must not be interpreted as readiness. ADR-0035's app-wide no-partial-publication rule must remain intact. A native caller must not unblock content merely because Dart returned.

[Runtime probe tests](runtime-probe-tests.excerpt.log): 8 passed, including the two added cases. [Existing dirty-queue tests](dirty-tests.excerpt.log): 17 passed. Earlier runtime/engine regression selection: 30 passed. These are scoped investigation checks, not a full product certification.

## 4. Narrow scope and simulator result

The current `LazyViewportElement.handleScrollEvent` updates the range **and notifies ScrollController listeners**, which can run arbitrary application code. A full engine flush also includes unrelated dirty work and navigation publication. Calling it from layout is therefore too broad for production.

A candidate design admits only already-mounted lazy-range maintenance through the same canonical reconciliation/layout/materialization path, while deferring application listener delivery. It needs an explicit complete/not-admitted/failure result and must refuse busy engines, unresolved build failure, or work escaping the admitted scope. Both dev and FFI must consume the same resulting MutationBatch. No parallel row renderer or native widget interpretation is proposed. This is an architectural proposal, not something the disposable probe has established as implemented.

The corrected far-offset setup first prepared 500,000 through Dart, then positioned UIKit once. This setup is disposable measurement initialization, **not destination prediction or a proposed scroll-to-top implementation**. Earlier runs whose setup was clamped near the origin are excluded.

| Runtime | Verified initial offset | Maximum observed | Top-active layout samples | Layout offsets outside prepared range after return | Native apply max depth | Test result |
|---|---:|---:|---:|---:|---:|---|
| iOS 27.0 | 500,000 | 518,570 | 90 | 0 | 1 | pass, 30.158 s |
| iOS 26.4 | 500,000 | 515,081.333 | 90 | 0 | 1 | pass, 25.095 s |

Evidence: [27 trace](simulator27.log), [26 trace](simulator26.log), [27 test](far27-final.excerpt.log), [26 test](far26-final.excerpt.log).

The test asserted Item 0 exists after the real status-bar tap, then observed for one second; logs return to logical zero. It did not assert every presented pixel or sample first-row screen intersection. Range coverage is **not a blank-frame video measurement**. No claim of zero visible blank frames or pixel-perfect containment follows from these logs.

All-layout callback timings include many no-op passes: simulator 27 median 0.2255 ms, p95 0.928 ms, max 13.001 ms; simulator 26 median 0.2005 ms, p95 1.355 ms, max 15.853 ms. These debug simulator timings are not device performance evidence.

## 5. Release device cost

See the device measurement addendum below. The owner approved automated USB use of iPhone 14 Pro Max, 00008120-000C4CA61168C01E. The release app was built with the pinned Flutter Zero runtime. Two initial attempts failed before any gesture with an automation-mode timeout; after unlocking, the driver ran successfully.

The public XCUITest driver sends high-velocity swipes (7,000) but waits for application idle between gestures. This covers fast flings and sequential flicks, **not rapid overlapping repeated flicks during deceleration**. Do not relabel it as that workload. The unresolved overlapping-flick workload and total displayed-frame cost remain acceptance gates.

## 6. Mechanisms potentially removed

| Mechanism | Classification under a future approved design |
|---|---|
| Prepared-window clamp | Conditional replace/remove for synchronously completed eligible ranges; cannot remove universally while busy/failure cases remain unresolved. |
| Pending offset release | Remove where it exists solely to replay positions after asynchronous row readiness; never replay over UIKit's active interaction. |
| Predictive corridor | Optional performance optimization, not a correctness requirement if current-window preparation is guaranteed. |
| Special status-top exception | Potentially redundant if a general native-owned scrolling contract covers this interaction; retain today. |
| Event deferral / commit reentrancy guards | Keep for arbitrary callbacks and commit-generated events. |
| ADR-0035 failure barrier | Keep. No partial native commit to make scrolling appear successful. |

## Ownership analysis

- Dart owns: widget configuration, application State, structural constraints/layout and row construction.
- Natively owns: retained identity, canonical mutation publication, readiness admission, callback lifetime and transaction safety.
- Native platform owns: physical offset, touch/deceleration/status-top animation, layout/display scheduling and native view rendering.
- Platform requirement being satisfied: make content available at UIKit's current position without replaying stale Dart offsets over UIKit.
- Why existing ownership is insufficient: asynchronous preparation lags large native offset changes; a synchronous flush currently has neither narrow scope nor a readiness result.

Existing abstractions inspected: NativelyScrollView, LazyViewportElement, RuntimeSession, NativelyEngine, DirtyQueue, LayoutOwner, DelegateNativeTreeMaterializer, FfiEventBridge and MutationBatch.
Reason a new abstraction is necessary: no new renderer is warranted. A narrowly specified runtime entry/result may be necessary because the existing void event and attempt-only flush result cannot express readiness safely; exact API/wire design awaits approval.

## Open before implementation

Owner approval of ADR-0043; explicit busy/error policy; scoped-work escape tests; dev/FFI equivalence; reload/teardown safety; independent UIKit 26.4 status-top observation; rapid overlapping flicks; presented-frame blank-row measurement; and complete 120 Hz device frame budget. No production mechanism was removed by this investigation.

## Device measurement addendum

Final labelled release run: process 50410, USB iPhone 14 Pro Max running iOS 27.0.1 (verified with ideviceinfo), test passed. The trace records preparation setup at 500,000, sequential fast flings reaching about 518,000, then status-top samples returning to zero. [Release measurements](device-release.log), [driver outcome/timing](device-context-test.excerpt.log).

| Labelled attempted flushes | Samples | Median | p95 (nearest lower rank) | Maximum |
|---|---:|---:|---:|---:|
| Fast-fling/sequential-flick layout, top=false | 61 | 2.601 ms | 5.633 ms | 6.973 ms |
| Status-top layout, top=true | 42 | 3.7715 ms | 5.553 ms | 8.029 ms |

These measure `flushPendingNow`, including canonical engine work and synchronous native mutation application. They exclude the preceding scroll notification/range update, callback ingress, subsequent UIKit layout/drawing and displayed-frame scheduling. They are therefore **partial pipeline costs**, not proof of meeting 8.3 ms. Attempted flushes may include work that produces no mutations. Logging follows the stopwatch, but instrumentation can still perturb subsequent work. No claim of a measured refresh rate is made.

An earlier unlabelled successful release run recorded 135 attempted flushes: median 3.151 ms, maximum 10.840 ms. It mixes setup/frame/layout work and cannot attribute that maximum to an interaction, so the labelled table is the primary evidence. The native NSLog messages were not present in the USB syslog capture; the final run consequently labels context in Dart's captured output. No fabricated native per-batch or full-frame cost is reported.

The status-top maximum leaves only about 0.27 ms of an 8.3 ms budget before the excluded work. This makes synchronous preparation a credible architectural direction, **not a demonstrated performance fix**. A narrower range-only implementation and measured total-frame acceptance are still required. Rapid overlapping flicks remain unmeasured because the automation driver waits for idle.

## Restoration

All five touched source/fixture files were restored to their exact pre-probe bytes; hashes are in [restoration.txt](restoration.txt). The disposable runtime test was deleted. Existing registry lookup, active-gesture remap and status-top exception are preserved. No XCTestDevices clones remained. Git-status comparison uses the same `--untracked-files=all` mode as the baseline; only this evidence folder and Proposed ADR-0043 are new paths, and the ADR index has the intentional new entry. No staging, commit or push occurred.
