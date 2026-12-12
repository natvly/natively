# Nested ordinary-entry publication — 28 October 2026

**Historical fresh-entry checkpoint.** Its later-update failures were subsequently resolved under separately approved retained-exit semantics and ABI 8. See [the current follow-up](retained-exit-publication-followup.md). The observations and failures below describe the earlier implementation; they are retained rather than erased.

## Source and method

Base `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch `phase/15-android-page-transition`, with the pre-existing adaptive-search implementation and unrelated owner changes. This report concerns the restricted ADR-0026 addition, not the entire working diff. Android uses MDC 1.14.0 Expressive, Pixel_9_Pro_Fold API 37 (`emulator-5554`), Debug. iOS uses the existing iPhone 18 Pro Max iOS 27.0 and iPhone 17 Pro Max iOS 26.4 simulators, Debug. Pinned Flutter Zero and JDK 17; no physical-device/performance claims.

The [separate application fixture](AsyncSearchAcceptance.dart.txt) runs actual bootstrap → materialization → publication resolution. It keeps keyed old document cards while a loading label appears, then asynchronously changes the list. Six initial documents include distinct interactive callbacks. Rapid queries start annual (1800 ms), then product (100 ms); a query token rejects stale completion in application code. These delays create application workload, not framework synchronization or production timers. [Android input source](SearchAsyncAcceptanceTest.kt.txt), [XCTest method](AsyncSearchControlTests.swift.txt). Drivers use actual native search/result targets. Early Android attempts that touched before route/search settlement did not establish acquisition and are excluded from successful-step claims; the final driver locates the actual SearchBar and waits for native HIDDEN before reopening.

## Implementation and independent regression evidence

- `NativeControlRootElement` admits fresh ordinary entry subtrees beneath retained scroll descendants of the existing no-slot boundary. Previous retained edges, parents and order stay unchanged after excluding the held old root and fresh entries. Held projections omit entries and retain old geometry until canonical PUBLISH; only exact PUBLISHED promotes the scoped baseline. No wider boundary, extra results coordinator, replay or queue.
- Both native PUBLISH validators enforce fresh identity, nested scroll attachment, complete shadow hierarchy and retained scope **before effects**. Original direct-boundary suffix rules remain. Navigation/presentation entries, overlapping holds, retained exits/reorder/reparent and foreign structure remain rejected.
- Native tests independently inspect actual parent/child object identity, order, frames, event registrations and absent fresh registry nodes after rejection/abort. A later successful handoff on the same retained hierarchy proves failure does not poison attachment. Dart tests inspect the actual emitted canonical batch, held snapshot, wrong-revision rejection and exact-PUBLISHED baseline promotion.

| Fresh check | Result | Evidence |
| --- | --- | --- |
| Full `packages/natively/test/bootstrap_test.dart` | **88 passed** | [Excerpt](nested-bootstrap-tests.log). Includes the three formerly failing full-bootstrap reproductions (Android context, iOS context, ordinary non-search content) and two explicit retained-exit negatives. |
| Coupled-removal / publication-admission widget checks | **25 passed** | [Excerpt](nested-dart-admission.log). Existing independent rejection coverage retained. |
| Android `NativelyAndroidHostTest` | **111 passed** | [Excerpt](nested-android-tests.log); JUnit count checked. New test runs valid and overlapping-hold scenarios with stale ID, foreign/ordinary parent, presentation/navigation owner, retained reorder/reparent, boundary escape, invalid index, failed batch, abort and successor publication. |
| iOS `testPublicationNestedScrollEntriesPublishAtomically`, 27.0 | **1 passed** | [Excerpt](nested-ios27-tests.log). Includes corresponding positive/negative/abort/overlap assertions in the test. |
| Same iOS regression, 26.4 | **1 passed** | [Excerpt](nested-ios26-tests.log). |
| Pre-extension Android validator | **1 focused test passed with rejection expected** | [Excerpt](nested-android-old-validator.log). Temporarily restored the incompatible pre-extension validator only; same newly admitted valid batch rejected, old hierarchy/frames/events intact and no fresh registry node. Restored approved validator afterward. |
| Pre-extension iOS validator, 27.0 | **1 focused test passed with rejection expected** | [Excerpt](nested-ios-old-validator.log). Same before-effect oracle and restoration. |

This proves the conditional ABI-7 compatibility requirement for the tested immediately pre-extension validators. It is not a claim that every historical ABI-7 implementation was executed. No codec framing changed and search capability does not implicitly grant this admission. Full iOS suites were not rerun; targeted results are not whole-repository acceptance.

## Actual asynchronous application results

| Runtime | Reached and verified by real input | Final outcome |
| --- | --- | --- |
| Android API 37 | Initial loading → six results; tap Product roadmap invokes its callback and closes; reopen retains the actual results-root View. | Rapid annual → product makes application result count one, but publication rejects retained exits; old six rows/loading remain. **1 test failed**, 7.156 s. [Diagnostics](async-live-android.log). |
| iOS 26.4 | Initial results visible; Product roadmap callback closes; reopen reaches interactive controls. | Same remaining Annual-report assertion fails after subsequent update. **1 test failed**, 18.311 s. [Excerpt](async-live-ios26.log). |
| iOS 27.0 | Same initial results/input/close/reopen steps. | Same later assertion fails. **1 test failed**, 20.720 s. [Excerpt](async-live-ios27.log). |

Android records `Coupled removal changed retained native structure` through `_captureCoupledRemovalGeometry`, then app-rejected stale annual completion. iOS's final console did not retain equivalent Dart stack output; the same fixture, retained-row visual state and two full-bootstrap platform-context negatives establish the shared boundary. Do not describe app stale-token filtering as successful native publication. These complete application tests **are not green**.

XCTest completed its failing assertions but Xcode's result-log finalization hung; the owned build processes were stopped afterward. Final `.xcresult` bundles lacked a usable manifest and their attachments could not be exported. Retained text records contain actual XCTest outcomes. The iOS images below were fresh simulator captures of the still-mounted blocked state after the test, **not exported transition attachments**.

## Inspected visual evidence and limits

[Android initial populated results](async-android-populated.png) and [later loading/retained results](async-android-loading.png) show actual Dart-projected content inside native search, with the native editor/IME. [iOS 26.4 blocked state](async-ios26-blocked.png) and [iOS 27.0 blocked state](async-ios27-blocked.png) show the old results/loading with query product. Images are uniformly reduced for compact retention. No native layout is redrawn or altered.

These are diagnosis/step-reachability evidence, **not owner visual acceptance**. The iOS fixture's control row is cramped and body typography is plain; no claim that this layout matches official search examples. No new matched native-reference transition recording was completed. The earlier [theme comparison and editor crops](android-theme-amendment.md) remain bounded independent-native evidence; they do not establish all search surface/transition fidelity. Android logcat also emitted AppBar-envelope body-geometry diagnostics during route transition; not diagnosed or accepted here. No unrelated geometry fix was made.

## Exact remaining architecture decision

An initial empty retained scroll gains **fresh entries**: approved and implemented. The subsequent list removes **previously published result roots** while the loading root is removed: expressly excluded by ADR-0026 restriction 1. The general `prepareIncompatibleChildReplacement` path admits one ordinary old root/no-slot boundary; it cannot absorb these additional retained subtree exits into that loading publication under the current rule. This is a shared publication admission issue, not native search construction/theme behavior.

Two full-bootstrap negative tests publish three rows, add loading, then request one retained row. Both contexts throw before any new native batch; committed snapshot and scroll-node object remain the same, and results State remains mounted. The guard is deliberately intact. The owner authorized a **draft only** [retained-exit amendment](../../../../adr/0026-coherent-native-replacement-publication.md#proposed-amendment--ordinary-retained-exits-under-retained-scroll-descendants-2026-10-28). No implementation approval follows from this draft.

Until that decision, loading → empty, subsequent row removal, full rapid-query native convergence, post-update scroll-position/input, removal and teardown sequences cannot claim end-to-end acceptance. Native-only retirement tests are not a substitute. Recommendation: review the precisely bounded ordinary-exit proposal, then implement only if approved and rerun the retained full fixture unchanged.

## Android theme acceptance carried forward

Fresh theme correction checks from this task: four `AppBarSearchTest` cases, one independent MDC surface comparison and one mounted API37 check (ten dark/light state applications; 12.357 s). Actual native text/UTF-16 selection survives reconstruction; composing characters become committed text when the IME session ends; exactly one real composition-end edit notification, no synthetic activity pair or retired callbacks. Same results root/toolbar and ordinary-update search identity are retained. [Tests, images and exact limits](android-theme-amendment.md).

The mounted check uses native InputConnection; **real IME candidate/composition restart, system predictive-back cancellation, TalkBack focus restoration, theme-time page/sheet teardown and complete matched native-reference motion remain unverified**. Initial app input above does not close those gaps. Existing basic native/back/theme evidence is reused where unchanged, not reclassified as fresh full acceptance. Accepted subtitle/alignment and iOS 26.4 navigation limitation are unchanged.

## Restoration and task-owned inventory

Task-owned production hunks: nested-entry capture/held-baseline handling in `packages/natively_widgets/lib/src/native_control.dart`; corresponding PUBLISH validator blocks in Android/iOS hosts. Tests: three full-bootstrap positive reproductions, two retained-exit negatives/helper; one parameterized-scenario native regression in each host test file. Runner batch helper additionally encodes existing searchActive for the pre-existing search tests. Theme owner/test changes are the separately approved search correction reported above. Other ongoing search/configuration/wire/fixture work predates this admission change; the complete working diff is not this fix.

Disposable async Dart/Android driver files were copied as text above and removed; ControlTests restored byte-for-byte from its task-start copy. Temporary Swift source inclusion was removed. No raw recordings/full build logs or generated artifacts added. No staging, commits, pushes or physical-device use. Protected Xcode hash remains unchanged. The protected example changed externally during the task: task-start `1ba23d1a48942493e9ef0ba791282a1f20b66bf4a5ff96ff8892fe8fd7cc6eab`, intermediate `ddd56489eedce9f73b1f2ca2b9c75b94228a30a45e0d6a7b8378f4ad3ee06af4`, latest observed `e99630d5f68f8c94211846d8543448759420cd66def817199b81a0fc29d34200`; it was neither edited nor restored by this task. Final status preserves those concurrent contents. Phase 15 remains open.

Existing abstractions inspected:
- NativeControlRootElement publication admission/held projection and bootstrap exact-PUBLISHED promotion.
- NativeDiffer, both PUBLISH shadow validators and existing scroll content containers.
- Native search configuration, theme factory, editor events, activity deduplication and teardown.
Reason a new abstraction is necessary: **none** for the approved entry or theme corrections; existing owners were extended.

Ownership analysis:
- Dart owns application query/result intent, compatible State and structural layout.
- Natively owns scoped admission/projection, validation, event routing and bounded theme reconstruction.
- Native platform owns attachment/display, editing/IME, focus, scrolling and search motion.
Platform requirement being satisfied: one coherent visible hierarchy, current native theme and retained interaction owners.
Why existing ownership is insufficient: ownership is sufficient; the admitted structural subset excludes additional retained exits. No new lifecycle mechanism is justified by this evidence.

Flutter API verified: existing pinned AppBar/TextField audit reused; this admission adds no public Flutter-like API. Flutter baseline: 3.47.2. Intentional deviations: adaptive search remains an experimental Natively extension; no complete Flutter or Phase 15 claim.
