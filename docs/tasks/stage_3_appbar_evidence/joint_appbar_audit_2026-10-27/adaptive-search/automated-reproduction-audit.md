> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Failed adaptive-search reproduction audit — 29 October 2026

> **Extended acceptance update:** Extended acceptance establishes a separate logged API24 Column/loading-results failure under ordinary input. The original historical pre-tap trigger remains unresolved; the new observation does not establish already-open supersession. [Current matrix](acceptance-extended-2026-10-29/README.md).

**The proposed ordinary-slot supersession change is not justified by the evidence established here.** Retain the publication guards, ABI 8 and results-retention contract. The original run really logged a publication rejection before result activation, but the earlier report overstated the causal diagnosis. Neither that log nor the two mocked negative tests establishes the exact native acknowledgement/input ordering that produced it, or why the result callback was absent. That part remains unresolved, not disproved by passing reruns.

The owner's two recordings demonstrate successful Documents-fixture search updates and callbacks. Fresh focused tests also pass without production instrumentation. They must be reconciled with the failure rather than dismissed. No framework source, fixture, guard, ABI, public API or retention policy was changed in this audit. Phase 15 remains open.

## Classification and acceptance matrix

| Issue | Classification | Evidence / remaining limit |
|---|---|---|
| Owner Report → Team → unmatched → Team | **Successful manual evidence inspected** | Visible results update, submission, activation, dismissal/reopening. Recordings show the Documents fixture, not the owner's Chats list. Exact installed binary/runtime/settings were not archived. |
| Original pre-tap rejection | **Confirmed runtime observation; production trigger unresolved** | `Coupled removal changed retained native structure` at 08:52:49.247, during burst typing, precedes result tap. Cannot attribute it to invalid synthetic scheduling or to a demonstrated real-host acknowledgement gap from the available log. |
| Original result activation | **Failed application assertion; causal link unresolved** | A tap was synthesized on the Annual report element; no Opened callback indication appeared. Existing frame/hierarchy evidence does not identify the actual receiver. Publication rejection alone does not prove this surviving result was made inert. |
| Original empty results | **Failed assertion after an already-failed flow** | Clear/typing occurred, but prior rejection and continued execution prevent treating this as an independent diagnosis. |
| Original driver | **Confirmed test defects** | Result existence can match stale recent content; submission was optional/unobserved; failure cascades continued; obsolete Cancel selector; unconditional PASS print. These defects do not explain away the earlier rejection. |
| Two bootstrap negatives | **Valid guard checks; insufficient production reachability evidence** | Both intentionally hold native acknowledgements indefinitely. No real UIKit/Android validator or input runs. They prove rejection in that mocked state, not that ordinary input reaches it on a real host. |
| Fresh iOS 26.4 burst query | **Fresh pass**, 18.533 s | Native Search submission observed by application, committed result, activation/dismissal; no matching publication errors in captured Runner debug log. Not original-binary reproduction. |
| Fresh iOS 26.4 keyboard sequence | **Fresh pass**, 81.142 s | Individual software-key taps with observed field values; Report → Team → Zzzz → Team; mandatory submission, activation, reopening/close. No matching publication errors. Waits establish state, not arbitrary retry/delay. |
| Android reference query/insets, prior lifecycle/IME, timing-gap fix | **Reused, not rerun** | Earlier corrected evidence remains bounded. This audit changes none of those owners. |
| VoiceOver, legacy runtime execution, complete matched native motion | **Still unavailable/incomplete** | This audit adds no such acceptance. Existing manual VoiceOver checklist remains required. |

**Commit verdict:** no unqualified complete-search readiness. Preserve the historical failure as unresolved; do not make a publication architectural decision from it. Other previously identified accessibility/runtime/visual gaps also remain. A successful current flow is not a claim that all asynchronous orderings work.

## Build and fixture provenance

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch `phase/15-android-page-transition`, plus the pre-existing uncommitted search/publication work. No clean commit tree was validated.

| Run | Established | Not established |
|---|---|---|
| Original 08:52 failure | iOS 26.4 / simulator destination from exact xcodebuild command and result; Documents search fixture visible; dark appearance; debug build log; fresh app launch; original driver retained | Installed kernel/source checksum, complete launch environment and exact content-size category. The original Annual report frame was 153 × 44 pt versus 321 × 80 pt in the fresh XXXL test. Do not label them identical text-scale configurations. |
| Owner 10:26/10:33 recordings | Documents family, light appearance, visible query/results/submission and activation; later persistent Submission label, unlike original fixture | Exact OS, build hash, source snapshot, launch arguments, exact accessibility text category. A simulator bezel is not runtime provenance. |
| Fresh audit | Separate `lib/app_bar_search_acceptance.dart`, iOS 26.4 (23E244), iPhone 17 Pro Max Simulator, dark, accessibility-extra-extra-extra-large; debug pinned Flutter Zero build; freshly installed; production publication source uninstrumented | Original failing build equivalence; physical/release performance; exhaustive timing permutations |

The binaries installed at audit start had modification times **after** the failed run and contained the previous follow-up's error-only diagnostic strings. They cannot retrospectively identify its binary or the owner's binary. The old build log alone does not recover the missing kernel snapshot. The error-only patch's presence in later builds is not evidence that instrumentation caused the failure.

[Fresh source/binary hashes](automated-reproduction-audit-2026-10-29/fresh-build.json). Fixture SHA-256 `918438a031fd83a03e0c70f583c74eb130a55d448ab47e7e774bb8fd322f2a68`; publication source SHA-256 `c2c43deff3db01ee0b3274114b27f2ce972b817326cee14f124c8d049cab92d4`. The build used the pinned `flutter-zero/bin/flutter build ios --simulator --debug -t lib/app_bar_search_acceptance.dart` and passed. No physical device was used.

## Original recording/action/log alignment

Test starts at 08:52:40.819. XCTest offsets below are its reported relative times; Runner timestamps and movie creation metadata provide approximate wall alignment, not sub-frame clock synchronization. Prefer ordering where intervals are close.

| Test-relative time | Recorded action/state |
|---|---|
| 5.32 s | Native search field tap; software keyboard subsequently present. |
| 8.24–8.66 s | `typeText("report")`, synthesized burst. |
| Approximately 8.428 s | First Runner rejection at 08:52:49.247, followed at .250 by exit-manifest-changed error. **Before** keyboard submission or result activation. |
| 9.70–9.89 s | Annual report exists; editing attachment still shows six recent rows and Searching documents despite `report`. Existence alone does not establish the requested result update committed. |
| 9.93–10.30 s | Search key tap synthesized. The original optional branch **did execute**. No application submission counter/assertion existed in that driver. |
| 10.70–11.05 s | Annual report tap synthesized; Opened assertion then fails at 21.42 s. |
| 24.08–25.69 s | Native clear, then `zzzz` burst; No documents assertion subsequently fails. |
| 35.97–38.27 s | Obsolete Cancel lookup fails, after both earlier assertions. Four failures overall / 38.588 s. |

[First rejection excerpt](automated-reproduction-audit-2026-10-29/original-first-rejection.txt) · [original driver](review-gap-2026-10-29/OriginalFailedControlTests.swift.txt) · [tap-time samples](automated-reproduction-audit-2026-10-29/original-tap.jpg).

The hierarchy places Annual report at `(16,167,153,44)` in a 440 × 956 pt application; results scroll bounds are `(0,151,440,735)`. After Search, the software keyboard is gone and the action is well above the bottom search toolbar. The tight XCTest movie's tap-time samples show the old rows/loading state, without an Opened transition. There is no positive evidence of keyboard occlusion or an incorrect coordinate conversion. There is also no window-level hit-test/action-receiver trace. A synthesized event and an element rectangle do not prove callback delivery. Consequently, the original tap's exact recipient remains unknown.

The preceding report's implication that Annual report was necessarily inert held content is withdrawn. Native hold membership is scoped to the removed roots/exit manifest, not every descendant of the publication boundary; Annual report may survive filtering. The error establishes rejected structural work, not this result's logical removal or callback retirement.

## Owner evidence and fresh comparisons

Owner recording 1: approximately 44 s. Report shows Annual report; later the Documents page shows Opened Annual report and Submission 1: Report. Reopening and unmatched Zzzzzz displays No documents found and Submission 2. Owner recording 2: approximately 68.5 s. Report, Team, unmatched, then Team visibly update; submission and Opened Team handbook are visible. Brief intermediate results during typing do not negate subsequent correct updates.

[Manual recording 1 samples](automated-reproduction-audit-2026-10-29/manual1.jpg) · [manual recording 2 samples](automated-reproduction-audit-2026-10-29/manual2.jpg).

The fresh driver corrects the observability defects, without changing application behavior:

- Stop at the first assertion failure, avoiding downstream cascades and unconditional success output.
- Observe query text; require requested result hittability, absence of an obsolete result and absence of loading/empty content before activation. These checks test committed application state, not only an old matching title.
- Require the actual software-keyboard Search key and application `Submission 1: <current query>`; reject a visible second count. Submission and result activation are separate actions.
- Record current target geometry and each key's resulting field value. Use native Clear and close/Cancel selectors. No fixed sleeps, arbitrary retries or production synchronization added.

Burst input reproduces the original `typeText("report")` method. The second test taps actual software-keyboard keys through Report → Team → Zzzz → Team, submits Team, activates Team, reopens, enters Report and closes. Both pass. Query matching is case-insensitive in the fixture; the software keyboard capitalizes Report/Team while burst typing yields report. That difference is recorded, not asserted as the historical cause. Waiting for each requested result does not explore every overlapping asynchronous completion.

[Fresh driver](automated-reproduction-audit-2026-10-29/AuditControlTests.swift.txt) · capture commands (`dart run tool/evidence/recipes.dart search PARAMETERS.json CAPTURE.json`, followed by `dart run tool/evidence/capture.dart CAPTURE.json`) · [burst trace](automated-reproduction-audit-2026-10-29/bulk-dark-excerpt.txt) · [keyboard trace](automated-reproduction-audit-2026-10-29/keys-dark-excerpt.txt).

![Fresh query, submission and activation states](automated-reproduction-audit-2026-10-29/fresh-keyboard-sequence.jpg)

[Opening transition samples](automated-reproduction-audit-2026-10-29/fresh-opening.jpg) and [activation/dismissal samples](automated-reproduction-audit-2026-10-29/fresh-activation.jpg) were inspected alongside the recordings. They show usable results and callback-driven dismissal/reopening, not a stranded search surface. These coarse samples do not establish complete motion fidelity, physical latency or display-hitch counts.

## What the deterministic bootstrap tests prove

`packages/natively/test/bootstrap_test.dart`, tests beginning around line 1240, use `_MockBindings`, `_FakeAdapter` and fake measurement for platform values 1 and 2. They perform real Dart bootstrap/materialization/publication resolution but **do not execute either native validator**.

1. Initial results mount and its published snapshot is retained.
2. A Future completes; draining the adapter creates an OPEN with candidate root zero.
3. The mock supplies **no DRAWABLE or PUBLISHED acknowledgement**.
4. Direct `beginReload()` inserts loading content, then another adapter drain must reject it. Snapshot and batch count must remain unchanged.

The negative requirement is valid: unadmitted structure must not leak into the published projection. However, the test controls the pending-ack interval by withholding all host responses. It does not model a measured real-host interval, ordinary delivered keyboard input, or an independently observed native lifecycle blocking drawability. Passing both tests therefore neither proves that the normal application reaches this state nor authorizes its admission.

On iOS, `NativelyIosHost.stagePublication` calls the existing drawability proof; valid attached/current-layout evidence can emit DRAWABLE immediately. Bootstrap validates publication identity and only exact PUBLISHED promotes the baseline. The real bridge/event scheduling and native drawability conditions matter. The failed runtime log did not record OPEN/STAGE/DRAWABLE/PUBLISH/PUBLISHED identities and timestamps, so that required sequence cannot be recovered from it. The prior iOS 27 diagnostic identifies a rejected fresh loading label outside the authorized nested-scroll admission, but does not fill in the original run's missing acknowledgement history.

The previous selected bootstrap run (7 passing, including these 2 negatives and existing positive/URI checks) is **reused**. It was not rerun because the audit changes no tested production or bootstrap source. Preserve the guard checks; do not present their expected rejection as a newly proven production failure.

## Why outcomes differ / what is still unknown

Confirmed differences are driver predicates, error continuation, missing callback observability, text scale/appearance, fixture revision observability, and unarchived installed binaries. Successful owner and fresh runs establish that this is not an inevitably broken search sequence. None of those differences has been isolated as the cause of the original structural rejection. Nor is it proven that the original synthetic burst creates an invalid scenario: ordinary fast input is legitimate and the fresh burst passes.

A product correction or supersession proposal needs a valid ordinary-input application reproduction correlated with publication identities, exact acknowledgement timing, logical target identity and callback delivery. Existing evidence does not provide it. Do not ask the owner to type indefinitely, alter loading content to evade the failure, or implement a speculative policy. Retain the failure and this precise uncertainty. No new architecture decision is requested on this record.

## Scope, restoration and ownership

Only this report, compact audit evidence, and qualifications to the earlier review report, acceptance checkpoint and ADR-0044 implementation checkpoint were added/edited. Historical failed recordings/logs and previous diagnostic sources remain intact. Full movies, result bundles and runtime logs remain **local, not in Git**: [artifact manifest](automated-reproduction-audit-2026-10-29/local-artifacts.json). Temporary paths may expire. No bulky recording was copied into the repository.

The temporary external Control driver was retained as evidence and restored to its pre-audit bytes. Simulator appearance/content size were restored to light/extra-small. The fresh debug fixture remains installed on the simulator. No XCTestDevices clones were created. Protected example/Xcode hashes and the production publication-source hash remain unchanged: [preservation record](automated-reproduction-audit-2026-10-29/preservation.json). No staging, commits, pushes or physical-device operations.

Existing abstractions inspected:
- `NativeControlRootElement` publication boundary resolution, retained-exit capture and fresh-entry validation.
- Bootstrap publication event handling and exact-PUBLISHED baseline promotion; native host staging/drawability; event bridge.
- Search controller/results State, existing fixture and native event/callback routing; XCTest interaction/attachments.

Reason a new abstraction is necessary:
- None established. This is an evidence/driver correction, not justification for supersession, a queue, replay rule or another coordinator.

Ownership analysis:
- Dart owns query/application intent, asynchronous results, State and structural layout.
- Natively owns translation, logical callback authority, validated publication and exact baseline promotion.
- Native platform owns delivered input, editing, presentation and native accessibility/transition lifecycle.
- Platform requirement being satisfied: assess actual native input and publication evidence without replacing native interaction or accepting unvalidated structural changes.
- Why existing ownership is insufficient: not established. The missing item is a causal real-host trace, not a demonstrated missing owner.

Flutter API verified: no public API changed; existing search API audit reused.
Flutter baseline: 3.47.2. Intentional deviations: existing experimental native-search extension unchanged; no new compatibility claim.
