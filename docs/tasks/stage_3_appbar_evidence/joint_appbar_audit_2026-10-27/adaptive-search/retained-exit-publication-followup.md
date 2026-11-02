# Retained ordinary exits and real asynchronous results — 28 October 2026

**Approved ABI 8 manifest implemented; the tested asynchronous results sequences now pass. Complete search acceptance remains open.** This supersedes the later-update blocker in [the historical fresh-entry report](nested-publication-followup.md), not its retained negative evidence. The unrelated originating-page movement investigation is [reported separately](originating-page-search-geometry.md).

## Source, cause and correction

Base `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch `phase/15-android-page-transition`, with the ongoing uncommitted search implementation and unrelated owner changes. The full working diff is not this correction. Android: MDC 1.14.0 Expressive, API 37 Pixel_9_Pro_Fold, Debug. iOS: existing iPhone 17 Pro Max 26.4 and iPhone 18 Pro Max 27.0 simulators, Debug. Pinned Flutter Zero and Java 17; no physical-device or performance claim.

The actual bootstrap/materialization/publication resolver rejected removing a loading label while changing children of a retained results scroll view. The first restricted amendment admitted fresh nested ordinary entries only. A subsequent populated → fewer results update also removes already-published controls; admitting it without extending OPEN would leave their old native pixels interactive until PUBLISH. This is a general publication assumption, reproduced with ordinary non-search content, not a search-only renderer problem.

The owner approved the restricted ordinary-exit amendment and, separately, mutation **ABI 8 OPEN exit-root manifest**. Existing `NativeControlRootElement` captures eligible ordinary exits, canonical differ produces the atomic handoff, and both shadow validators prove the complete change before effects. OPEN carries immutable `additionalExitRootIds`; the existing hold retires precisely those roots' input/accessibility authority, preserving live siblings, frames and parents. PUBLISH removes exactly the declared branches, admits eligible fresh branches and coupled geometry, and preserves surviving parents/order/identity. Exact matching PUBLISHED alone promotes the baseline.

No boundary expansion, retained reorder/reparent, overlapping publication, navigation/presentation entry, active-interaction bypass, error suppression, new results coordinator, queue or scheduler is admitted. Failure/abort preserves the prior published projection; a held logically removed control stays inert. A valid successor can finish the same removal without reviving it. Fresh registry nodes cannot leak from rejected batches.

### Wire and old-host proof

ABI 8 OPEN retains the ABI 7 prefix and appends a `u16` count and sorted unique nonzero `u64` IDs: exactly **51 + 8 × count bytes**. Length mismatch, duplicates, invalid identities, overlaps and foreign exits reject. Nonempty manifests are restricted to the approved no-slot scope. Dev uses the same immutable model and native validation. Measurement, editor and search capabilities do not implicitly upgrade.

Both immediately preceding ABI-7 decoders reject an ABI-8 packet containing CREATE before OPEN at the version boundary, before returning any commands for application. This is the relevant new compatibility proof; the earlier fresh-entry ABI-7 proof did not establish retained-exit inertness. No claim that ABI 7 can carry this manifest remains.

- [Android previous decoder](PreviousABI7AndroidDecoder.kt.txt), [proof test](PreviousABI7AndroidProof.kt.txt). Copied from the checkout's pre-extension decoder, namespaced only to run alongside the new one; the focused Gradle invocation succeeded.
- [Swift previous decoder](PreviousABI7IOSWire.swift.txt), [proof executable source](PreviousABI7IOSProof.swift.txt), [result](exit-prior-validator.log). Reproduce with `swiftc PreviousWire.swift main.swift -o prior-proof` after copying the two sources into a disposable directory. No binary retained.
- Capability negotiation still requires the exact advertised mutation ABI. A decoder rejection is before-effects safety, not permission to send new semantics to an old host.

## Fresh regression checks

| Check actually run | Outcome | Evidence |
| --- | --- | --- |
| Publication OPEN/STAGE/PUBLISH/recovery wire tests | **15 passed** | [Literal fixtures, malformed framing and event validation](exit-wire-tests.log). |
| Selected real-bootstrap sequences | **6 passed** | [Log](exit-bootstrap-tests.log): Android/iOS initial admission, retained-exit sequence in both contexts, ordinary non-search content, exact-PUBLISHED promotion. Full bootstrap suite was not freshly rerun after the exit extension. |
| Android focused nested/exit/old-decoder Gradle invocation | Succeeded | [Build-result excerpt](exit-android-tests.log). Preliminary result XML was superseded by the following focused run; do not derive an aggregate test count from Gradle success lines. |
| Android final manifest regression | **1 passed**, 0 skipped/failures/errors | [JUnit summary](exit-android-junit-summary.json), [excerpt](exit-android-tests.log). Contains positive, invalid manifest, active interaction, failed batch, abort and successor assertions. |
| iOS 26.4 nested-entry + declared-exit native regressions | **2 passed** | [Excerpt](exit-ios-tests.log). |
| iOS 27.0 same native regressions | **2 passed** | [Excerpt](exit-ios-tests.log). The new highlighted-control rejection assertion fails before the active-interaction correction and passes afterward; the before failure is retained. |

Native expectations independently inspect actual retained view identity/parent/order, events, accessibility, frames and absence of fresh registry entries. Representative hierarchy: boundary 100, loading 101, scroll 102, obsolete row 105, survivor 106, fresh row 103. OPEN retires 105 while 106 remains live. Foreign geometry plus PUBLISH rejects with the old projection intact and no 103. ABORT does not revive 105. A successor handoff removes 101/105, retains 106, installs 103 and routes the current callback once. Invalid foreign/stale/boundary/overlapping roots and an actively pressed/highlighted control reject before hold effects. Existing reparent/reorder, boundary escape and overlap negatives remain.

Dart sequences independently check surviving keyed State/identity across populated → fewer → simultaneous fresh/removed → empty → restored content. They run through full bootstrap, not the earlier widget fixture that bypassed the failing resolver. Existing historical full bootstrap **88**, admission widgets **25**, Android host **111**, earlier nested iOS **1 per runtime**, and search/Dart theme checks are reused evidence, not freshly rerun whole-suite acceptance of ABI 8.

## Real application acceptance

The [same retained asynchronous fixture](AsyncSearchAcceptance.dart.txt) was run through actual Dart bootstrap and native presentation, with [Android driver](SearchAsyncAcceptanceTest.kt.txt) and [XCTest methods](AsyncSearchControlTests.swift.txt). Loading → populated/fewer/empty/restored, rapid annual/product queries with stale completion rejected by application query token, actual result activation, current callback once, close/reopen, native typed query and remove/recreate search/page teardown pass in these bounded flows.

| Runtime | Fresh application result |
| --- | --- |
| Android API 37, Fold | **1 passed**, 11.505 s. |
| iOS 27.0 | **1 passed**, 38.602 s. |
| iOS 26.4 | **1 async test passed**, 38.419 s, in a 2-test run also containing geometry (32.826 s). |

[Excerpts](async-abi8-live.log). Early Android attempts reopened before native HIDDEN and failed input acquisition; final driver waits for the actual native state. An earlier iOS 26.4 launch timeout is not counted as a publication defect. XCTest idleness can outlast the fixture's loading interval, so settled assertions alone do not prove every displayed loading frame. Recorded iOS 26.4 application playback was inspected for the visible handoff; compact geometry strips concern the separate transition check. No per-display-frame atomicity or zero-blank guarantee is inferred from these recordings. Raw recordings and full logs remain local-only, listed with hashes in [the artifact manifest](exit-and-geometry-local-artifacts.json).

### Android body-size diagnostics

[Eight diagnostics](android-body-diagnostic.log) occur over **218 ms** while the route opens and its width grows from 918 to 1079 px. For example Dart body 1749/native 1597 at width 918; final 1959/1961 at width 1079. No additional envelope mismatch was found later in that captured log. The existing envelope guard compares Dart's requested body geometry with MDC's allocation during layout; this observation does not establish a settled search-results mismatch, nor prove all intermediate route layouts correct. No compensating production geometry change is retained. Intermediate route-animation geometry remains a bounded acceptance observation.

## Ownership, abstractions and remaining acceptance

Existing abstractions inspected: `NativeControlRootElement` scoped projection/hold; `NativeDiffer`; bootstrap publication resolution and exact-PUBLISHED promotion; both native shadow validators and existing hold authority/event ancestry; shared search presentation/results-root owners.
Reason a new abstraction is necessary: **none**. The approved ABI adds the bounded root set the existing hold needs before handoff.

Ownership analysis:
- Dart owns application query/results truth, keyed State, constraints and structural layout.
- Natively owns projection proof, mutation transport, inert holds, atomic handoff and current event routing.
- Native platform owns views, editing, scrolling, native search presentation, interaction and accessibility.
Platform requirement being satisfied: logically removed controls must lose interaction authority while prior pixels are held; native hierarchy changes must be complete and validated.
Why existing ownership is insufficient: the old single-root OPEN could not identify additional removed published rows before PUBLISH. Extending that data, rather than adding coordination, satisfies the approved model.

Flutter API verified: existing ADR-0044/ADR-0042 audit against Flutter **3.47.2**, revision `d3b14c876900e553bc736ca19295fc09e3853e8e`, reused. No Flutter API added by this publication slice. Intentional deviations: Natively search/controller/results composition and native platform lifecycle; no SearchAnchor equivalence claimed.

Still unverified: real IME candidate/composition restart during theme reconstruction (InputConnection is narrower evidence), system predictive-back cancellation, TalkBack/VoiceOver focus restoration, theme-time page/sheet teardown, full matched Android native-reference motion/visual acceptance, older supported runtime execution and broader iPad integration. Android theme's prior **5 unit + 1 mounted** result is reused. The originating-page investigation is bounded separately. Search and Phase 15 remain open.
