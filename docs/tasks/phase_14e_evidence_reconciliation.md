# Phase 14E evidence reconciliation — 7 October 2026

**Disposition:** The project owner accepted Phase 14E and Phase 14 as
**COMPLETE** on 8 October 2026. Phase 14A, 14B, 14C and 14D remain
**COMPLETE**. The
7 October matrix and earlier 8 October entries below are chronological
evidence; the final 8 October reconciliation at the end supplies the current
39-row and 18-race classifications.

## Review boundary and evidence rules

The reviewed branch is `phase/14-navigation` at `0e8cf5e` (`fix(benchmark): discover and verify the native iOS transport library`). The Phase 14E URI implementation, ADR-0032 and its audit/contract are staged but not committed. The Android retained-page lifecycle/transition repair and its runtime evidence include unstaged changes; several ingress and example files have both staged and unstaged changes. There were no pre-existing untracked files. These states are part of the reviewed worktree, not evidence that a clean HEAD alone implements Phase 14E. No file was staged, discarded or committed in this review.

Requirements come from [ADR-0032](../adr/0032-native-uri-ingress-and-deep-link-delivery.md), the [Phase 14E audit](phase_14e_deep_link_preimplementation_audit.md), [ingress contract](phase_14e_ingress_contract.md), [Phase 14 navigation record](phase_14_navigation.md), [roadmap](../ROADMAP.md) and [definition of done](../DEFINITION_OF_DONE.md). The [temporary link runtime record](phase_14e_temporary_link_runtime_evidence.md) is the latest Phase 14E execution record found. No later Phase 14E acceptance report or test-result record was found. The [Phase 14D acceptance](phase_14d_policy_implementation_acceptance.md) and [review checkpoint](phase_14d_review_checkpoint.md) supply retained policy/navigation evidence, not URI-ingress execution.

Status vocabulary is exact: **VERIFIED — CURRENT EVIDENCE** means an applicable current test or runtime observation executed; **VERIFIED — RETAINED EVIDENCE** means accepted earlier evidence still applies to an unchanged contract; **PARTIALLY VERIFIED** means a named additional condition is missing; **NOT VERIFIED** means no adequate executed evidence was located; **BLOCKED** means a specific prerequisite prevents required verification; **DEFERRED — OWNER APPROVED** means the project owner explicitly moved a named proof to a later gate; **NOT APPLICABLE** requires an explicit scope reason. Test source by itself is never an executed result. A passing `dart run tool/verify.dart` is repository verification, not XCTest, Android instrumentation or OS association proof.

Evidence keys used below:

- **E** — [temporary runtime record](phase_14e_temporary_link_runtime_evidence.md), 7 October 2026. It records exact commands, fixture arguments and per-run counts. Its Counter fixture is `navigation_router_main.dart` on Android 16/API 36 and iPhone 17 Pro/iOS 26.0 simulator unless another fixture is named. Android `ACTION_VIEW` without a package is genuine OS link selection; iOS `simctl openurl` proves scene delivery only when the app is actually selected, and never proves normal signed Universal Link association by itself. The later temporary-domain attempt selected Safari, not this app.
- **D** — [Phase 14D accepted implementation evidence](phase_14d_policy_implementation_acceptance.md), 7 October 2026: deterministic Dart policy/result tests and separately identified production iOS/Android runtime checks. The recorded 552/0 `natively_widgets` and 53/0 `natively` package results are historical accepted suite counts, not fresh Phase 14E executions.
- **F** — [mapping tests](../../packages/natively_foundation/test/app_link_configuration_test.dart): `dart test packages/natively_foundation/test/app_link_configuration_test.dart` executed 5/5 on 7 October 2026, 0 failed, 0 skipped. The focused cases cover admitted origin/prefix/query, root prefix, valid percent-encoded path and repeated query values, configuration collision and invalid URI. The earlier full verifier in E passed before the added encoding regression; its count is not combined with this focused run.
- **C** — [link synchronization tests](../../packages/natively_cli/test/link_sync_test.dart): four named tests for generated associations, invalid configuration, entitlement conflict and removal. The same verifier qualification applies. Generated source/configuration is distinct from signed app entitlements.
- **S** — Focused ingress execution on 7 October 2026: `swift test --package-path native/ios --filter IngressStoreTests` executed 5/5 iOS native-store tests, 0 failed, 0 skipped; `clang++ -std=c++17 -O0 -g -I native/android/include native/android/tests/ingress_store_test.cpp -o /tmp/natively-ingress-store-test && /tmp/natively-ingress-store-test` executed its 4 asserted Android native-store scenarios, 4/4 passed, 0 failed, 0 skipped. The three selected `RunnerTests` scene tests executed on the iPhone 17 Pro/iOS 26.0 simulator using the Runner Debug scheme and `xcodebuild test -workspace Runner.xcworkspace -scheme Runner -configuration Debug -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B'` with three `-only-testing:RunnerTests/RunnerTests/<name>` filters: 3/3 passed, 0 failed, 0 skipped. These prove native-store and scene ownership assertions, not full Dart bridge delivery or physical Universal Link selection.
- **T** — [mounted bootstrap tests](../../packages/natively/test/bootstrap_test.dart): `dart test packages/natively/test/bootstrap_test.dart --name 'cold ingress waits for async guard before native preparation'` and `--name 'cold ingress rejects an imperative-only root before preparation'` each executed 1/1 on 7 October 2026, 0 failed, 0 skipped. The subsequent full `dart test packages/natively/test/bootstrap_test.dart` executed 50/50, 0 failed, 0 skipped; these overlapping counts are not added. The first test injects `/store/42?tag=one` into the real root Navigator, verifies that it overrides `/`, and observes no native prepare until the async guard allows it. The second injects `/store/42` into an imperative-only `NativeApp`, observes the single explicit RouterDriver-required error and no native prepare. Neither exercises an OS callback or the FFI ingress bridge.
- **U** — [mounted Router refresh test](../../packages/natively_widgets/test/router_refresh_test.dart): `dart test packages/natively_widgets/test/router_refresh_test.dart --name 'cold ingress redirect retries the original URI after refresh'` executed 1/1 on 7 October 2026, 0 failed, 0 skipped. The subsequent `dart test packages/natively_widgets/test/router_refresh_test.dart` executed 71/71, 0 failed, 0 skipped; these overlapping counts are not added. It injects `/account/42?from=link` through the root ingress scope, settles Login, triggers the existing refresh source, settles Account and checks the same original URI reached policy twice. It is deterministic mounted evidence, not OS callback evidence.
- **V** — [alternative-driver mounted test](../../packages/natively_widgets/test/router_refresh_test.dart): `dart test packages/natively_widgets/test/router_refresh_test.dart --name 'cold ingress reaches an alternative RouterDriver as a canonical go'` executed 1/1 on 7 October 2026, 0 failed, 0 skipped. The subsequent full `dart test packages/natively_widgets/test/router_refresh_test.dart` executed 72/72, 0 failed, 0 skipped; the focused and full counts overlap. The injected canonical `/account?from=link` initial location reached a `RouterDriver` implementation through the public `resolve` contract as a `go` intent, then committed. This proves the mounted driver seam, not native OS delivery to an external-package app.
- **G** — E records the complete `dart run tool/verify.dart` pass on 7 October, the affected Android mounted permanent-gate tests with their exact `lib/<fixture>.dart` entry points and 1/0 counts, and `NativelyPageNavigationTest` 44/44. The verifier does not run those mounted tests or XCTest.
- **X** — [Android Activity-recreation execution](phase_14e_temporary_link_runtime_evidence.md#android-saved-intent-recreation--7-october-2026): `recreatedRouterActivityDoesNotReplaySavedLink` with the `navigation_router_main.dart` Debug fixture on Android 16/API 36 passed 1/1. A lifecycle registry observes the replacement Activity after a cold HTTPS `ACTION_VIEW`; the saved URL does not navigate the recreated root, while a new `ACTION_VIEW` for the same URL does. This is Activity-recreation evidence, not a hot-restart or physical iOS association test.
- **Y** — [mounted location-reconciliation execution](phase_14e_temporary_link_runtime_evidence.md#mounted-location-reconciliation--7-october-2026): two focused `router_refresh_test.dart` cases passed 2/2, followed by the complete file at 74/74 (overlapping counts). An exact-location `go` emitted no native command and retained the page; a query-only `go` used one normal transaction while retaining its route State and native presentation after settlement. These exercise the Router/Navigator half of warm ingress, not native envelope acknowledgement or OS delivery.
- **Z** — [mounted unmatched cold-ingress execution](phase_14e_temporary_link_runtime_evidence.md#unmatched-cold-ingress--7-october-2026): `dart test packages/natively/test/bootstrap_test.dart --name 'unmatched cold ingress does not prepare default Home'` passed 1/1, then the complete file passed 51/51 (overlapping counts). An injected `/missing` failed the startup operation once, left the committed location unset and emitted zero native preparations, despite the Router's `/` default. This is mounted Dart evidence, not a native callback or Zone-delivery test.
- **AA** — [Android Profile ingress sample](phase_14e_temporary_link_runtime_evidence.md#android-profile-ingress-sample--7-october-2026): the existing Android 16/API 36 emulator ran the built Profile Counter Router APK after one stalled install and a same-emulator restart. A package-free cold `ACTION_VIEW` reached Product 100 with Store 42 beneath; a warm `ACTION_VIEW` reached Store 99 in the same Activity. `am start -W` reported 1032 ms cold Activity launch and 14 ms warm dispatch wait; these are not content-ready or bridge-traffic measurements.

The platform-neutral URI mapper, generated project association inputs, root bootstrap, ingress-only ABI/host stores, and existing Router/Navigator path are present in the current worktree. The Android lifecycle repair uses the existing FragmentManager-owned route rather than a new link-specific router. E's later signed-artifact follow-up supersedes the old empty-entitlement observation for the fresh Debug and Profile device builds; the Profile build installed and launched on the physical iPhone. Normal OS link selection remains unverified because Notes taps opened Safari.

## Phase 14E requirement matrix — 7 October review

Each row represents one independently assessable acceptance condition. “Current applicability” identifies the relevant boundary; “missing proof” is deliberately narrow. Counts in the final disposition count these rows once; the 18 race rows below are reported separately to avoid counting overlapping requirements twice.

| Requirement | Status | Exact evidence | Date/environment | Current applicability | Missing proof |
|---|---|---|---|---|---|
| M01. One configured HTTPS origin and literal `/app` prefix maps to the app URI | VERIFIED — CURRENT EVIDENCE | F `maps an admitted HTTPS prefix...`; C `generates association files...`; E served `/app` and linked Product | 7 Oct, deterministic Dart plus Android API 36/iOS 26 simulator | Current one-origin Counter subset | None for the admitted example mapping |
| M02. Canonical path, percent encoding and repeated query values survive mapping | VERIFIED — CURRENT EVIDENCE | F focused 5/5 run includes `mapping preserves encoded path and repeated encoded query values`, asserting canonical URI text, decoded path segments and repeated decoded values; invalid encoded slash/escape cases reject separately | 7 Oct, deterministic Dart | Mapper, before Router | None for mapping; OS query-only retention is W06 |
| M03. Bad scheme, host, port, userinfo, fragment, malformed escape and ambiguous origins reject | VERIFIED — CURRENT EVIDENCE | F `mapping rejects malformed, unmatched and ambiguous external URIs` and `configuration rejects overlapping or invalid associations`; full verifier passed | 7 Oct, deterministic Dart | Mapper/configuration validation | Zone delivery of a native bad request is separate; see C05 |
| M04. Generated Android/iOS project association data and invalid-config atomicity | VERIFIED — CURRENT EVIDENCE | C four named tests; E `natively_links.json`, Android filter and iOS project entitlement setting inspected; full verifier passed | 7 Oct, Dart tooling/current generated project | Build configuration source | Actual iOS signed entitlement/selection is N02 |
| C01. One native initial slot transfers cold URI to the Dart root once | VERIFIED — CURRENT EVIDENCE | E cold dispatch reaches the intended first page on both platforms; S iOS/Android initial-slot, ack/rebind and scene callback tests passed | 7 Oct, Android API 36/iOS 26 simulator plus native-store tests | Host-to-root identity and cold handoff | None for initial-slot transfer; later duplicate Dart-envelope behavior is I02 |
| C02. Cold external link overrides `Router.defaultLocation` without Home-first presentation | VERIFIED — CURRENT EVIDENCE | E Android package-free force-stop `am start -W` reports `LaunchState: COLD`, Product 100 directly with Store beneath; iOS `simctl openurl` after termination opens Product directly | 7 Oct, Android API 36/iOS 26 simulator; Counter Router fixture | Cold startup presentation | None for callback/route behavior; signed iOS selection is N02 |
| C03. Cold async guard admits only after policy, without provisional route | VERIFIED — CURRENT EVIDENCE | T mounted root ingress test executed 1/1: external `/store/42?tag=one` reached the guard, native prepare count stayed zero while pending and became one after allow | 7 Oct, deterministic mounted Dart | Canonical initial ingress scope→Router policy→native prepare | OS callback delivery into the scope is covered separately by C01/C02; this test does not claim OS association |
| C04. Cold guarded redirect commits Login, then refresh retries original URI | VERIFIED — CURRENT EVIDENCE | U mounted root-ingress test executed 1/1: Login committed, refresh retried the identical `/account/42?from=link` URI and Account committed | 7 Oct, deterministic mounted Dart | Canonical initial ingress scope→policy redirect→original-intent retry | OS cold callback selection is separate C01/C02; this test does not claim signed association |
| C05. Cold malformed/unmatched/policy error reports once and does not fall back to Home | PARTIALLY VERIFIED | F proves mapper rejection; S native iOS malformed-initial and Android malformed/invalid-UTF8 cases passed; Z mounted unmatched cold URI passed 1/1 with an errored startup operation, no committed Home and zero native prepares | 7 Oct, deterministic/native store/mounted Dart | Host error delivery and initial state | Native malformed URI and policy-error delivery through the application Zone exactly once, with no fallback |
| W01. Warm URL reaches the existing Activity/scene | VERIFIED — CURRENT EVIDENCE | E package-free Android `am start -W` reused `MainActivity`/`onNewIntent` and committed Store 99; iOS `simctl openurl` changed running app to Store 99 | 7 Oct, Android API 36/iOS 26 simulator | Native callback and running root | None for callback plumbing |
| W02. Warm URI uses Router `go` and commits the intended hierarchy | PARTIALLY VERIFIED | E warm Store 99 and warm nested Product hierarchy commit; D/14C prove `go` reconciliation, but no ingress-intent-kind assertion recorded | 7 Oct, current E and retained 14C/D | Native URI to `RouterIntentKind.go` | Deterministic spy on ingress-created intent and retained-prefix identity |
| W03. Newer warm ingress wins while an older guard awaits | NOT VERIFIED | D proves policy generation staleness; no executed two-native-delivery overlap | Current worktree | New URI identity/generation handoff | Two-envelope asynchronous-guard regression, no stale native prepare |
| W04. Warm ingress waits for an active transaction or native Back/dismissal | PARTIALLY VERIFIED | D and G prove existing queue/native interaction behavior, including page/overlay Back; E proves ordinary warm delivery | 7 Oct, retained D/G plus current E | URI arrival while native transaction owns presentation | One focused URI-during-active-native-interaction overlap with cancel/commit outcomes |
| W05. Same-location URL is acknowledged without duplicate navigation/native command | PARTIALLY VERIFIED | S store-source ack tests and Y mounted exact-location `go` test 1/1: zero new native commands, same page State/presentation. No combined delivery-to-ack assertion | 7 Oct, native store plus mounted Dart | Ingress identity versus equivalent configuration | One native-envelope same-location delivery proving acknowledgement and zero presentation |
| W06. Query-only URI update retains compatible route and native presenter | PARTIALLY VERIFIED | F preserves query; Y mounted query-only `go` test 1/1 retained State and the identical native presentation after one normal transaction; the new committed location appeared after settlement | 7 Oct, mapper plus mounted Dart | URI→Router→retained presentation | One query-only native ingress delivery with before/after identity observation |
| I01. Host-incarnation plus sequence distinguishes two genuine openings of identical URL | PARTIALLY VERIFIED | S iOS/Android identical-URI native-store cases passed and assign distinct sequences; Dart handoff remains untested | 7 Oct, native-store tests | Native delivery identity, not URL equality | Dart handoff assertion for distinct genuine opens |
| I02. Replay of one envelope, ack, unconsumed rebind and duplicate suppression | PARTIALLY VERIFIED | S iOS/Android native-store ack, idempotent ack, wrong-incarnation rejection and unconsumed rebind cases passed; duplicate Dart-envelope forwarding remains untested | 7 Oct, native-store tests | Ingress-only ABI v1 lifecycle | Focused Dart/bridge duplicate-envelope assertion with no second resolution |
| I03. Old session callbacks cannot mutate a restarted root; new delivery still works | NOT VERIFIED | D proves Navigator session isolation; no executed URI callback across hot restart | Current worktree | Native callback/session bridge | Focused old/new envelope plus runtime restart regression |
| I04. Android Activity recreation does not redeliver saved `getIntent()` | VERIFIED — CURRENT EVIDENCE | X mounted production-host test passed 1/1: after `Activity.recreate()`, the new Activity retains the saved `ACTION_VIEW` intent but its fresh root stays on Home; a new same-URL `ACTION_VIEW` then commits Product 100 | 7 Oct, Android 16/API 36 Debug emulator, `navigation_router_main.dart` | Android Activity recreation and new OS delivery | None for saved-intent non-replay; hot restart and stale callback are separate I03/L02 |
| I05. iOS cold scene admits one browsing activity and one window/root/runtime | VERIFIED — CURRENT EVIDENCE | E scene-backed cold/warm app; S three selected RunnerTests passed for one root/runtime, one browsing activity and unordered-multiple rejection | 7 Oct, iOS 26 iPhone 17 Pro simulator | iOS callback forwarding, unordered set, scene ownership | None for the tested scene ownership boundary |
| P01. Existing guard ordering, redirects, errors, refresh, stale policy and retirement remain authoritative | VERIFIED — RETAINED EVIDENCE | D accepted 14D matrix, deterministic suites 552/0 and 53/0 plus separately recorded native policy paths | 7 Oct, accepted 14D environments | RouterIntent→policy→Navigator portion unchanged by ingress | None for old boundary; link-origin entry is C04/W03 |
| P02. Link-origin guarded nested page and terminal sheet retain valid native presenter | NOT VERIFIED | D/14C verify guarded routing and page/sheet presentation independently; no URI-origin combined run found | Current worktree | New URI→guard→nested native hierarchy boundary | One focused protected nested page+sheet ingress case on each platform with valid presenter |
| P03. Competing warm link abandons a redirected typed caller only after successful go | VERIFIED — CURRENT EVIDENCE | D proves typed-result preservation on failed/cancelled competing navigation; mounted native-ingress bridge delivers a warm URI `go` while the redirected caller is pending, then proves the caller remains pending until linked settlement and completes null after exactly one acknowledged release | Retained D; 8 Oct mounted Dart | Link origin of competing request and typed settlement | No additional proof for this contract boundary |
| P04. External public `RouterDriver` receives canonical URI through `resolve` | PARTIALLY VERIFIED | V mounted initial-ingress alternative-driver test passed 1/1, with canonical URI and `go` kind through public `resolve`; E proves OS ingress with the built-in driver; no external-driver warm/OS delivery | 7 Oct, mounted Dart plus retained E native callback | New app-root ingress→public driver seam | External-package driver warm/OS delivery, or a justified platform/deterministic split preserving real OS handoff |
| P05. Imperative-only Navigator stays independent and reports unconsumed ingress | PARTIALLY VERIFIED | T mounted imperative-only cold ingress rejects once before any native prepare; D/14C prove ordinary imperative Navigator isolation | 7 Oct, deterministic mounted Dart plus retained D | Root ingress target selection | OS-delivered URI to an imperative-only app and unchanged committed stack after the reported error |
| N01. Android verified HTTPS association selects Counter without package override | VERIFIED — CURRENT EVIDENCE | E `pm get-app-links` domain `verified` with matching debug SHA; package-free `ACTION_VIEW` selected Counter, cold and warm | 7 Oct, Android 16/API 36 debug emulator, temporary tunnel | Admitted debug signing/origin | Release certificate and permanent domain outside this temporary-example proof |
| N02. iOS signed associated domain, OS recognition and normal Universal Link selection | DEFERRED — OWNER APPROVED | E retains the old empty-entitlement simulator result and superseding correct Debug/Profile signed entitlements, Profile physical installation/launch, and Debug/Profile Notes selection 0/1 each (Safari). The temporary origin served the new Team ID while Apple's canonical CDN still served the old one. Project owner explicitly deferred production-domain physical association/selection proof; proposed ADR-0033 records the required ADR-0032 timing amendment | 7 Oct, iOS 26 simulator plus iOS 27.0.1 physical iPhone | Signed production sample-app association, distinct from required framework callback/runtime evidence | During production sample-app development, verify signed app identity, Associated Domains, AASA, normal physical-device selection, cold/warm navigation and native interaction using the production domain; formal ADR-0033 approval remains pending |
| N03. Android warm Product Back restores usable retained Store, including all three actions | VERIFIED — CURRENT EVIDENCE | E `publicRouterRevealedStoreReceivesRealTouch`, independent W Push/Go/Replace 1/0 each, C and B controls 1/0 each, B Back 1/0 and K cold 1/0; same native IDs/Fragment `RESUMED`; destination taps commit | 7 Oct, Android 16/API 36, real touchscreen injection, Counter Router fixture | Current Android lifecycle repair | Store result Future not directly exposed by fixture; accepted logical result regression is separate |
| N04. iOS native Back and retained input after an externally opened hierarchy | PARTIALLY VERIFIED | E cold nested hierarchy visible; accepted 14A–D iOS native Back/retained-page tests apply generally, but no recorded URL-origin Back sequence | iOS 26 simulator plus retained iOS evidence | URI origin plus UIKit interactive lifecycle | Focused linked Product→Back→Store input case; no need to rerun entire 14A suite |
| N05. Native page, modal and sheet presentation ownership remains platform-owned | VERIFIED — RETAINED EVIDENCE | Accepted Phase 14A–D native presenter checks; G affected Android page/predictive/sheet/modal tests 1/0 each and page unit 44/44 after its repair | Accepted iOS and 7 Oct Android API 36 | Existing presentation after canonical Router configuration | Link-origin terminal overlay is distinct P02 |
| L01. Link navigation preserves editor focus/composition/selection and IME Back priority | PARTIALLY VERIFIED | Phase 13/14 accepted editing ownership; G Android page gate IME first Back 1/0; no URI-origin focused-editor test | Retained prior + 7 Oct Android API 36 | New external navigation while editor/IME active | Focused link-away/link-to-editor and native Back priority check per affected platform |
| L02. Hot reload retains route/ingress identity; hot restart rejects old callbacks and accepts new | NOT VERIFIED | D/14B prove ordinary reload/reset lifecycle, not ingress envelope behavior | Current worktree | New native ingress binding/session | Focused reload and restart test covering consumed initial, stale old and new delivery |
| L03. URI no-op does not replay full tree or emit per-frame native traffic | PARTIALLY VERIFIED | Y exact-location `go` test observed zero new native navigation commands and retained State; native ingress envelope/ack and Release/AOT traffic remain unmeasured | 7 Oct, mounted Dart | Ingress-to-Navigator efficiency | W05 combined delivery/ack plus representative Release/AOT check; no deep profile absent scaling symptom |
| L04. Shared-prefix route/Element/native controller identity survives URI reconciliation | PARTIALLY VERIFIED | Accepted 14C shared-prefix tests; E Android Back retains Store native IDs after warm nested link; Y query-only `go` retained its mounted State and native presentation, but no before/after compatible-prefix URI identity comparison | Retained 14C/current E/Y | New URI-driven reconciliation | One compatible warm link with identity assertions |
| L05. Existing route release/result and cancellation settlement rules apply after navigation | VERIFIED — RETAINED EVIDENCE | Accepted 14B–D transaction/result/native cancellation evidence; G Android affected predictive/retirement/overlay checks | Accepted prior + 7 Oct Android API 36 | Existing post-Router transaction boundary | Link-origin race/result overlaps are W04/P03, not a reason to rerun all old tests |
| V01. Representative Release/AOT URI startup and warm-ingress minimality | PARTIALLY VERIFIED | AA Profile APK ran one cold and one warm OS-selected link on Android API 36; both destinations appeared, with `am start -W` Activity timing recorded. That timing does not measure content readiness, full-tree replay or per-frame bridge traffic | 7 Oct, Android 16/API 36 Profile | AOT startup and ingress cost | Bounded content-ready/traffic observation before claiming minimality; deeper pipeline profile only if a scaling problem appears |
| G01. Affected Android permanent navigation gate after lifecycle/transition repair | VERIFIED — CURRENT EVIDENCE | G exact matching-fixture mounted cases 1/0 each and `NativelyPageNavigationTest` 44/44; E lists commands/opt-ins; full verifier passed separately | 7 Oct, Android 16/API 36 | Changed Android page/back/input code | No identical rerun needed; lower API appearance is optional confidence absent a requirement |
| G02. Affected iOS ingress/scene startup gate | VERIFIED — CURRENT EVIDENCE | E scene-backed cold/warm dispatch; S five ingress-store tests and three Runner scene tests passed; accepted prior iOS navigation gate retained | 7 Oct, iOS 26 simulator/native-store test host | Changed iOS callback/initial/root path | None for scene/initial startup; URI-origin native interaction remains N04/W04 |
| G03. Final public-surface/API and documentation status reconciliation | PARTIALLY VERIFIED | ADR-0032 accepted; roadmap/nav headers correctly keep E in progress; `SUPPORTED_SURFACE.md` correctly withholds completed URI claim | Current worktree | Final acceptance bookkeeping | Repeat Phase 14 API-fidelity classification and status reconciliation only after missing evidence closes; owner approval required for completion |

## Eighteen ingress/routing race scenarios — 7 October review

The [audit race matrix](phase_14e_deep_link_preimplementation_audit.md#race-matrix-and-required-evidence) describes the required *owners* and possible evidence layers, not a demand for 18 full iOS × Android runtime suites. Existing D evidence covers the policy/queue half of several rows. The table records whether a test was found and actually executed for the **new ingress boundary**.

| # / scenario | Status | Exact evidence and execution | Date/environment | Current applicability | Missing proof |
|---|---|---|---|---|---|
| R01 Cold synchronous allow | VERIFIED — CURRENT EVIDENCE | E package-free Android cold `ACTION_VIEW` and iOS cold `simctl openurl` reached Product directly; executed | 7 Oct, API 36/iOS 26 simulator | OS dispatch→initial route | Signed iOS association separately N02 |
| R02 Cold asynchronous allow | VERIFIED — CURRENT EVIDENCE | T mounted root ingress test executed 1/1; no native prepare before async allow, one prepare afterward. C01/C02 separately cover native cold delivery. | 7 Oct, deterministic mounted Dart | Initial scope→awaited policy→prepare | No claim of a newly executed physical OS link with async guard |
| R03 Cold Login redirect/refresh | VERIFIED — CURRENT EVIDENCE | U mounted root-ingress test executed 1/1, with committed Login then committed Account after refresh and identical original URI on retry | 7 Oct, deterministic mounted Dart | Original URI provenance through root scope | Native OS delivery is separately C01/C02 |
| R04 Second ingress during guard | NOT VERIFIED | D stale policy executed; no two native envelopes executed | Current | Ingress IDs plus generation | Latest wins, stale no prepare |
| R05 Warm while transaction queued | PARTIALLY VERIFIED | D queue/revision cases executed, E ordinary warm executed | 7 Oct | URI arrival during queue | Focused queued ingress overlap |
| R06 Warm during page Back | PARTIALLY VERIFIED | G Back cancel/commit executed, E warm and Back separately | 7 Oct, API 36 | URI versus native-owned page gesture | One arrival during held/terminal page Back, cancel and commit |
| R07 Warm during sheet dismissal | PARTIALLY VERIFIED | G Material sheet dismissal/Back executed, no URL overlap | 7 Oct, API 36 | URI versus native sheet owner | One arrival during sheet terminal interaction; presenter/result once |
| R08 Warm while redirected typed intent | VERIFIED — CURRENT EVIDENCE | Mounted native-ingress delivery of `/other` competed with a redirected typed `/account` caller; caller stayed pending through URI acknowledgement and completed null after linked native settlement/release 1/1; D retains failed/cancelled competitor controls | 8 Oct mounted Dart plus retained D | Ingress as competitor | No additional proof for this contract boundary |
| R09 Same URL, two actions | PARTIALLY VERIFIED | S iOS/Android native-store identical-URI tests passed and assign distinct sequences; Y proves the equivalent routed location is a native-command no-op; no repeated real OS-action/Dart handoff run | 7 Oct, native-store plus mounted Dart | Genuine repeated OS actions | Dart receives distinct IDs and acknowledges both |
| R10 Same delivery replay | PARTIALLY VERIFIED | S native-store ack and rebind tests passed; no Dart duplicate-envelope resolution assertion | 7 Oct, native-store tests | Duplicate envelope | Same ID cannot resolve/prepare/settle twice through Dart |
| R11 Invalid or unmatched | PARTIALLY VERIFIED | F invalid URI and S malformed native-initial assertions passed; Z mounted unmatched cold URI passed 1/1 with no Home prepare or committed location | 7 Oct, deterministic/native store/mounted Dart | Mapping plus native error delivery | Native invalid delivery reports once through Zone; warm old stack retained |
| R12 Ingress during hot reload | NOT VERIFIED | Earlier reload lifecycle accepted; no URI delivery during reload executed | Current | Same session/reassembly | No initial replay, compatible route retained |
| R13 Old callback after restart | NOT VERIFIED | D stale session tests executed without URI envelope | Retained D | Native ingress epoch | Old ID ignored/acknowledged, no prepare |
| R14 New delivery after restart | NOT VERIFIED | X admits a new same-URL delivery after Android Activity recreation, but that is not the required same-isolate hot restart | 7 Oct, API 36 | Rebound host/root | New ID admitted once after hot restart; Activity recreation is a narrower control |
| R15 Retirement during async policy | PARTIALLY VERIFIED | D retired async policy tests executed; no URI-origin retired root | Retained D | Scope identity across ingress await | URI-origin late completion cannot create route |
| R16 Direct nested page plus sheet | PARTIALLY VERIFIED | E linked nested page hierarchy; G native sheet; no direct URI terminal sheet | 7 Oct | Native presenter topology | URI directly resolves valid page+sheet on iOS and Android |
| R17 Alternative driver | PARTIALLY VERIFIED | V mounted cold ingress reached alternative public driver as canonical `go` 1/1; E built-in driver OS ingress | 7 Oct, mounted Dart plus retained E | App-root ingress→external driver | Public-package external driver receives real canonical warm link |
| R18 Imperative Navigator | PARTIALLY VERIFIED | T mounted cold URI rejects with one explicit RouterDriver-required error and zero native prepares; D proves ordinary imperative isolation | 7 Oct, deterministic mounted Dart plus retained D | Root without router | OS-delivered URI, unchanged committed stack and one reported error |

No test-existence row above is called executed. The Android mounted tests inject real touchscreen and OS `ACTION_VIEW` through the installed production app; they are not merely protocol-event fixtures. The iOS `simctl openurl` checks are real scene callbacks but cannot replace a signed Universal Link selection test. Previous physical-device and external-gesture results in Phase 14A–D retain their own scope and are not presented as newly run for Phase 14E.

## What remains authoritative from earlier phases

Phase 14D's accepted policy work covers synchronous/asynchronous guards, root-to-leaf ancestor order, redirect rematching and cycle/depth failure, `refreshListenable` and `reevaluateRoutes()`, original-intent retry, stale async policy, deferred typed results, competing operations, native Back overlap, retirement/session isolation and alternative `RouterDriver.resolve`. Phase 14C covers canonical Router resolution, `go` suffix reconciliation, shared-prefix identity and the public experimental Router surface. Phase 14B covers committed route lifetime, result settlement, native release and transaction staleness. Phase 14A and Phase 13 cover accepted platform-owned gestures, focus and editing behavior. These are **retained evidence for their existing boundaries**. Only OS delivery→mapping→initial/warm intent, ingress identity/session, URI-origin overlaps, actual association and URI-specific input need new proof. The current Android repair's affected page/presenter gate passed; rerunning its identical tests would add no necessary evidence.

The earlier Android warm Store dead-page observation was a confirmed product defect at the time. The final Fragment lifecycle repair and independent W/C/B/K touchscreen runs in E supersede it for the tested API 36 build. The intermediate `MATCH_ACTIVITY_OPEN` page-motion selection was superseded by the verified `TRANSIT_FRAGMENT_OPEN` selection; its recording is not current. Wrong-fixture mounted invocations failed at missing controls and remain failed historical runs; the correct fixture-specific results are recorded separately. The first warm attempt before the rebuilt Android app is historical, not relabelled as a pass. The old iOS installed simulator artifact still had an empty entitlement payload. E's later signing checks supersede that finding **only for the fresh Debug and Profile device artifacts**. Profile is now installed on the iPhone 14 Pro Max. One normal Notes link tap on each build selected Safari, so installation and signed entitlement did not establish Universal Link selection.

## Minimal mandatory closure work

At the 7 October review, the rows above identified **required verification gaps**, except N02, which was **DEFERRED — OWNER APPROVED** for the production sample-app domain. No new Phase 14E production defect had been confirmed in the paths then executed. The current production implementation could not yet be called acceptance-complete. Proposed ADR-0033 would reconcile this explicit exception with ADR-0032's original pre-acceptance association requirement; separate formal ADR approval remained necessary. The 8 October mounted bridge checks below have since confirmed two additional production failures.

1. **Keep physical iOS association deferred with its future condition.** E identifies fresh Debug and Profile signed device artifacts and a Profile install/launch, but separate normal Notes taps opened Safari. During production sample-app development, verify signed app identity, Associated Domains, AASA, normal physical-device Universal Link selection, cold/warm navigation and native interaction on the production domain. Obtain formal approval for proposed ADR-0033 before treating the Phase 14E acceptance-timing amendment as accepted. Simulator callback tests remain required independently.
2. **Close remaining deterministic ingress seams.** The five iOS and four Android store scenarios, three iOS scene tests, five Dart mapper tests and two focused mounted cold-ingress tests now have executed passing records. Add only the missing mounted/Dart assertions for latest-wins, ingress-created `go`, no-op/query retention, hot reload/restart/session staleness, retiring scope, competing redirected result, imperative-only root and alternative driver. These can share fixtures where the same boundary is under test; they do not require 18 separate device suites.
3. **Run selected missing real-platform ingress paths.** Android Activity recreation versus saved `ACTION_VIEW` now has X's passing mounted proof. Remaining Android paths are genuine repeated identical link deliveries through Dart, guarded cold link with refresh, one warm link overlapping page Back or sheet dismissal, and editor/IME priority. iOS: guarded link to nested page+terminal sheet, URI-origin Back/retained input, focused editor/keyboard and warm overlap through the existing simulator callback path. Reuse the existing native interaction fixtures. Exercise cancel/commit where the native owner makes those outcomes distinct. A controlled external-driver application can establish OS URI→canonical public `RouterDriver.resolve` while existing D tests cover driver semantics. Do not rerun unrelated Phase 14A–D suites or lower-API visual comparisons without a specific failure.
4. **Finish bounded Release/AOT ingress evidence and final acceptance bookkeeping.** AA establishes Android Profile cold/warm link routing and Activity timing, but no content-ready or bridge-traffic measurement. Check that ingress adds no full-tree replay or per-frame traffic. The audit calls for deeper pipeline profiling only if this reveals a scaling/frame issue. Then repeat the Phase 14 public API-fidelity classification and reconcile `SUPPORTED_SURFACE.md`, roadmap and acceptance status without broadening the experimental claim. Phase 14E and Phase 14 still require explicit project-owner completion approval.

The temporary tunnel, debug Android signing fingerprint and simulator URL dispatch limit the current association claim. Lower supported Android API appearance is **OPTIONAL ADDITIONAL CONFIDENCE** unless a concrete supported-version requirement or defect makes it necessary. Pixel parity with Android Settings, a permanent production domain, custom schemes and Phase 15 styling are **DEFERRED OR OUT OF SCOPE** for this admitted temporary-link proof. The early/incorrect Android fixture runs and intermediate transition are superseded history, not open blockers.

## Completion readiness

At the 7 October review, the 39 requirement rows classified as **15 VERIFIED — CURRENT EVIDENCE**, **3 VERIFIED — RETAINED EVIDENCE**, **16 PARTIALLY VERIFIED**, **4 NOT VERIFIED**, **0 BLOCKED** and **1 DEFERRED — OWNER APPROVED**; none was NOT APPLICABLE. The separate 18 race rows classified as **3 current**, **11 partial** and **4 not verified**. These are historical row counts, not current test counts or additive independent failures. See the 8 October follow-up below for new executed evidence and confirmed failures.

The 7 October evidence was sufficient to retain Phase 14A–D, the corrected Android API 36 warm-link input path, and the focused native ingress-store/scene checks. It was not sufficient to assert signed iOS Universal Link selection (now explicitly deferred), ingress identity/session races beyond the native store, the selected URI-origin policy/native overlaps, external-driver OS ingress, or Release/AOT minimality. Phase 14E was therefore **not ready** for final owner acceptance review. The statement at that time that no confirmed navigation-runtime defect remained has been superseded by the 8 October findings below. Fresh Debug and Profile artifacts corrected the prior signing defect at the binary boundary; normal physical Notes taps on each selected Safari while Apple's canonical association response still named the old Team ID.

## Implementation follow-up — 8 October 2026

This follow-up continues from the same dirty worktree. No staged changes were reset, staged anew, committed or pushed. It adds an injectable **test-only binding for the existing FFI ingress bridge** to the root bootstrap; production still calls the same native bridge. The imperative `NativeApp(home: …)` root now binds the existing warm-ingress callback and reports an unsupported URI once without changing its imperative stack. Cold URI mapping failures and failing startup policy are routed through the existing application Zone error channel rather than escaping bootstrap before the ingress coordinator can acknowledge the delivery. There is no new Router, logical stack, ingress identity model or navigation ABI.

The mounted bridge tests use distinct native delivery identities and the real root Navigator/Router pipeline, but inject delivery records through the bridge seam. They are **not** OS link-selection, device, native-view or physical Universal Link evidence. Focused passing cases cover malformed/unmatched/async-policy cold errors without Home fallback; invalid warm input retaining Home; imperative warm input with one error; canonical warm `go` reaching an alternative driver and committing nested pages; two same-URL openings acknowledged independently with no replay; newer warm input superseding an awaited guard; compatible Store State/native-presentation identity retained while an incompatible child suffix changes; compatible hot reload; and old-callback rejection plus fresh delivery after a test session restart. The restart test passed 1/1. `dart analyze` on the four changed Dart files reported no issues.

The latest complete `dart test packages/natively/test/bootstrap_test.dart -r compact` executed **64 tests: 62 passed, 2 failed, 0 skipped**. The two failures are required Phase 14E behaviors and remain open; this run must not be reported as green:

1. **W06 query-only publication:** a warm native envelope changes only a query value on a compatible route. `go` retains the route lifetime, State and native presentation ID, but creates a transaction with **zero native presentation edits**. `NativeNavigationCodec` rejects the prepare command as `NativelyWireFormatException: Invalid preparation identity/count`. [The ABI specification](../FFI_ABI.md#phase-14-navigation-extension-abi-v4) explicitly requires a nonempty prepare edit list; both native decoders enforce it. [ADR-0030](../adr/0030-router-location-and-driver-contract.md) requires the updated immutable configuration to publish on settlement while keeping the same route and presenter. A local Dart commit would change the accepted settlement owner; permitting zero-edit prepare/settlement would change the accepted wire/native transaction contract. No validation was weakened and no new native path was added. This requires a narrow owner-approved architecture/ABI decision before production repair.
2. **W04/R05 accepted-transition overlap:** a warm native envelope arrives while another page transaction is accepted. The existing queue holds its `go`, but after the first transaction commits, `_requestIsCurrent` rejects the queued request because its captured revision and top lifetime belong to the old committed stack. The desired hierarchy was also built against that old stack before enqueue. Consequently the warm location never prepares. [ADR-0032](../adr/0032-native-uri-ingress-and-deep-link-delivery.md) explicitly requires that accepted native interaction finish and the queued `go` revalidate after settlement. This is a production violation of the accepted contract. Simply removing the revision check would permit stale desired entries; a correct repair must re-resolve and build against the post-settlement committed stack through the existing Navigator transaction owner. No ingress-specific queue, retry delay or second owner was added.

The two red cases were reproducible in the same full mounted test run. The earlier 7 October passing query-only test in `router_refresh_test.dart` injects settlement protocol events and does not exercise the wire encoder, so its narrower result remains valid but does not supersede W06. Likewise, the earlier generic queue evidence does not prove URI-origin revalidation. Other matrix rows retain their 7 October evidence level unless the specific new mounted observations above cover their missing Dart boundary. In particular physical iOS association remains **DEFERRED — OWNER APPROVED**, and proposed ADR-0033 remains **PROPOSED** pending formal approval. Phase 14E and Phase 14 remain **IN PROGRESS**; Phase 15 has not started.

### Current matrix changes from the 7 October review

The 8 October bridge fixture advances only the requirements it actually exercises. Its injected deliveries do not turn a native-store test into a fresh OS callback test. All rows not named below retain their 7 October status and missing proof.

| ID | Current status | New evidence and remaining boundary |
|---|---|---|
| W03 | VERIFIED — CURRENT EVIDENCE | Two distinct injected bridge envelopes arrived while the older guard awaited. The newer request committed; the stale completion produced no native preparation. This is mounted bridge/Router evidence, not two OS taps. |
| I03 | PARTIALLY VERIFIED | An old callback after a test session restart could not mutate the new root, and a fresh delivery was admitted. Real runtime hot restart and native bridge rebinding remain unverified. |
| L02 | PARTIALLY VERIFIED | Compatible reassembly retained the mounted route and admitted another warm envelope; the test restart rejected the old callback. Real hot reload/restart with native callback ownership remains unverified. |
| W06 | BLOCKED | A required query-only delivery fails at the nonempty native prepare-edit contract before settlement. An owner-approved change to the accepted publication/ABI contract is required before its production repair. |
| W04 / R05 | PARTIALLY VERIFIED — FAILING OVERLAP | The mounted accepted-transition overlap executed and failed after the first transition settled. The queued warm request captured an obsolete revision/top lifetime and never prepared. Native Back and sheet overlaps remain unverified. |
| C05, W02, W05, I01, I02, P04, P05, L03, L04, R09–R11, R17–R18 | PARTIALLY VERIFIED | New mounted bridge checks cover cold Zone errors, canonical warm `go`, same-location acknowledgement/no command, distinct/replayed identities, an alternative driver, imperative isolation, retained parent identity and invalid warm input. Their respective real native delivery, complete platform, or performance boundary remains as stated in the 7 October rows. |
| R04 | VERIFIED — CURRENT EVIDENCE | The W03 mounted two-envelope guard race passed at the bridge/Router boundary. |
| R12–R14 | PARTIALLY VERIFIED | Mounted reassembly and test-session replacement passed; actual hot reload/restart and native callback rebinding remain unverified. |

Conservative current requirement counts are **16 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED — RETAINED EVIDENCE, 17 PARTIALLY VERIFIED, 1 NOT VERIFIED, 1 BLOCKED and 1 DEFERRED — OWNER APPROVED** (39 rows). The remaining NOT VERIFIED row is P02. The separate race matrix is **4 current, 14 partial, 0 unverified** (18 rows); R05 is an observed failure within its partial status. These counts describe acceptance coverage, not additional test executions. The 8 October suite itself is still **62 passed, 2 failed, 0 skipped**.

The narrow decision required for W06 is whether a route-configuration-only change with no native presentation edit may use the existing native transaction identity, revision and exactly-once settlement path. The preferred proposal is a no-presentation-edit prepare that advances no native view identity or visual transition, but receives native acceptance/settlement before Dart publishes the new committed configuration. That requires an explicit ADR/ABI amendment and iOS/Android adapter validation; neither the current nonempty edit rule nor native settlement ownership may be bypassed in production without approval. ADR-0032's accepted queue rule already covers W04/R05, but its implementation must rebuild/revalidate the latest warm `go` against the post-settlement stack rather than replay stale desired entries. No amendment or production repair for either failure is claimed here.

## 8 October repair and current disposition

The preceding 8 October failure analysis is retained as the before state. The
project owner approved [ADR-0034](../adr/0034-configuration-only-navigation-transactions.md)
and its ABI amendment, and formally accepted
[ADR-0033](../adr/0033-deferred-physical-ios-universal-link-association.md)
on 8 October. ADR-0033 defers only normal physical-device iOS Universal Link
association and OS selection against the future production sample-app domain;
all other Phase 14E requirements remain mandatory.

**W06 repair.** Mutation ABI v5 is confirmed in Dart, the iOS decoder/host and
the Android decoder/host; the navigation command extension originated in ABI
v4. Action 1 `prepare` now admits zero edits only for a nonempty, unchanged
native presentation projection with the usual valid identity, base revision
and free transaction slot. Bootstrap requires the explicit symmetric host
capability before reset. The existing native presenters emit `began` then
`settled(committed)` without a UIKit or FragmentManager presentation operation,
advance the revision exactly once, retain controller/fragment and presentation
identity, and release the same slot after acknowledgement. Status queries
replay cached terminal/release evidence. The Dart wire round-trip, malformed
input checks and missing-capability check passed. The mounted warm query-only
case passes through the real Dart encoder, has one zero-edit preparation,
retains route State and presentation identity, publishes the new location only
after settlement and acknowledges the envelope once. The iOS simulator
presenter test and Android host presenter test independently cover stale and
empty-stack rejection, ordering, revision, retained identity and evidence
replay. The subsequent Android mounted `ACTION_VIEW` test observes the displayed
query change from `Tag: one` to `Tag: two` on the same Navigator, Fragment,
Fragment view and retained Home button. It targets the app explicitly because
temporary-domain resolver selection is a separate association question. Profile
and Release app runs also display the cold and warm query values; their UI-tree
checks do not independently prove native identity or event ordering. The first
Release build exposed R8 removal of the JNI bridge methods; a narrow Release
keep rule repaired that startup failure, and the rebuilt Release app passed the
same cold/warm query execution.

**W04/R05 repair.** The original queued warm `go` captured the old revision,
top lifetime and desired hierarchy; after an accepted page transaction settled,
the old request failed validation without preparing the link. The existing
Navigator transaction queue now resumes the latest `go` after settlement and
resolves it against the then-committed stack. There is no ingress-owned queue,
new RouterDriver method, route model or settlement owner. The mounted
accepted-transition, cancellation and rollback cases pass; the prior direct
`go` overlap test also asserts that an earlier redirected caller remains
pending until the later competing transaction commits. Native Back and sheet
overlaps remain unverified.

| Matrix ID | Current status | New evidence and remaining boundary |
|---|---|---|
| W06 | PARTIALLY VERIFIED | Mounted bootstrap query-only regression passed in the 68/68 file; Dart wire tests passed 8/8; iOS presenter class passed 14/14 on iPhone 17 Pro/iOS 26 simulator; Android presenter class passed 45/45 on API 36 Robolectric. Android API 36 mounted `ACTION_VIEW` and iOS 26 mounted SceneDelegate callback tests each passed 1/1 with app-visible query change and retained native presenter/control. Profile and Release AOT Android cold/warm query UI checks passed. Physical iOS OS selection is deferred under N02; broader interaction/race coverage remains. |
| W04 / R05 | PARTIALLY VERIFIED | Mounted accepted page transition and cancel/rollback revalidation now pass in the 68/68 bootstrap file. Native Back and sheet overlap deliveries remain. |
| N02 | DEFERRED — OWNER APPROVED | ADR-0033 is accepted. Future production-domain physical iOS association/selection proof remains explicit. |
| N04 | PARTIALLY VERIFIED | An iOS 26 mounted SceneDelegate linked Product reached a native UIKit controller; programmatic UIKit `popViewController` revealed the identical Store controller and its retained control action worked through `sendActions`. A real edge gesture, text input retention and a physical selected link remain unverified. |
| P02 | VERIFIED — CURRENT EVIDENCE | A warm `/app/premium/buy` callback reached the existing async guard, then committed Premium with a native terminal sheet on iOS 26 and Android API 36. Both mounted app tests passed 1/1; sheet dismissal retained the same Premium presenter. The iOS delivery entered `SceneDelegate`; Android used an explicit warm `ACTION_VIEW` to isolate callback/routing from temporary-domain resolver selection. Physical iOS selection remains N02. |
| R16 | VERIFIED — CURRENT EVIDENCE | The same two P02 mounted executions directly resolved the linked nested page plus terminal sheet and retained the native page presenter after sheet dismissal. |

An additional iPhone 17 Pro / iOS 26 simulator `RunnerTests`
`testWarmBrowsingActivityRetainsPresenterThroughQueryAndNativeBack` execution
passed **1/1** with the Router sample entrypoint. It injected browsing
activities through the real `SceneDelegate.scene(_:continue:)` callback,
observed `Tag: one` then `Tag: two`, and asserted the same UIKit navigation
controller, Store controller and `Go home` control remained visible. A third
linked Product activity presented above that same Store; programmatic UIKit
`popViewController` revealed the retained Store, and `sendActions` on its
`Go home` control committed Home. This
closes the specific iOS callback/query-only identity gap in W06 and supplies a
focused URI-origin Back/retained-control check for N04. It does not establish
retained text input or an OS-selected link. A separate `simctl openurl`
attempt against the temporary tunnel timed out before the app opened, so it is
not counted as an app callback or association pass. W06 remains **PARTIALLY
VERIFIED** because the accepted matrix also calls for interaction/race
coverage around linked navigation.

The conservative 39 requirement rows now classify as **17 VERIFIED — CURRENT
EVIDENCE, 3 VERIFIED — RETAINED EVIDENCE, 18 PARTIALLY VERIFIED, 0 NOT
VERIFIED, 0 BLOCKED and 1 DEFERRED — OWNER APPROVED**. The separate 18 race
rows classify as **5 current, 13 partial, 0 unverified**; R05 is no longer an
observed deterministic failure. These counts
are acceptance classifications, not sums of overlapping test executions.
The affected permanent Android core navigation gate passed ten separate mounted
executions on API 36: root/page, page predictive Back, sheet presenter/drag/
predictive Back, full-screen modal, modal transition overlap and nested owner.
The affected iOS application smoke passed five simulator executions across
public page, modal, sheet and nested owner fixtures; native `NavigationPageTests`
passed 14/14. Prior accepted interactive iOS Back evidence is retained because
the changed production paths do not alter UIKit gesture ownership. Exact runs
and limitations are recorded in the
[temporary runtime record](phase_14e_temporary_link_runtime_evidence.md) and
[Phase 14 navigation gate](phase_14_navigation.md).
Phase 14E and Phase 14 remain **IN PROGRESS**. Phase 15 has not started.

## 8 October final-integration continuation

The accepted W06 condition is now **VERIFIED — CURRENT EVIDENCE** on its own
boundary. The mounted query-only ingress test checks one acknowledgement, one
zero-edit prepare, the same State and native presentation, and location
publication after settlement. The iOS scene callback and Android `ACTION_VIEW`
tests observe the same native controller/Fragment and retained control as the
query changes. The native host tests establish one revision advance, event
ordering, settlement replay and no visual presentation operation. Native Back
and sheet arrival races remain W04/R05–R07, not W06 conditions.

N04 is **VERIFIED — CURRENT EVIDENCE** for URI-origin UIKit Back and retained
controls: the mounted iOS scene test enters Store, follows the linked Product,
uses UIKit `popViewController`, observes the identical Store controller and
working retained control, then commits Home. Accepted interactive-gesture
evidence remains valid for the unchanged UIKit gesture owner. Editing and
keyboard retention are assessed under L01; production-domain OS selection is
deferred only under N02.

A new C05 regression covers a native initial-read `FormatException` at the
bootstrap seam. The existing startup error path reports it once through the
application Zone and emits no Home preparation. The FFI bridge now translates
native malformed/ambiguous-initial rejection codes into that error type. Such
a native rejection has no delivery identity to acknowledge; admitted envelopes
still follow the ordinary acknowledgement contract. C05 remains **PARTIALLY
VERIFIED** until a mounted native callback demonstrates the malformed-input
error end to end. Existing unmatched, policy-failure and invalid warm-input
checks retain their previously recorded scope.

The CLI's generated Android package was found to copy Counter's fixed JNI
`MainActivity` symbols even when it relocates the launcher to the generated
application ID. The existing scaffold owner now rewrites those four native
entry points. Its 6/6 create tests pass, including a new assertion that the
generated C++ symbols match the generated launcher package and the Release
keep rule is copied. This is structural template evidence; a generated app
runtime test remains useful before claiming P04 or G03 complete.

The Counter Release keep rule now names only the bridge methods reached by
the C ABI shim or JNI. A fresh Release build succeeded; the installed API 36
app showed `Store 42` and `Tag: one` from a cold explicit `ACTION_VIEW`, then
`Tag: two` from a warm delivery to the same Activity. This verifies the
narrowed rule in the Counter Release fixture, not generated-app execution or
content-ready latency.

Current requirement classification is **19 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 16 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** (39 rows). The race matrix remains **5 current,
13 partial, 0 unverified** (18 rows). Remaining partial requirement IDs are
C05; W02, W04, W05; I01–I03; P03–P05; L01–L04; V01; G03. Remaining partial
race IDs are R05–R15 and R17–R18. This continuation adds focused evidence and
does not grant Phase 14E or Phase 14 completion approval.

## 8 October mounted identity and predictive Back follow-up

W05 now has **VERIFIED — CURRENT EVIDENCE** on its own no-op contract. On
Android API 36, `warmQueryOnlyLinkRetainsNativeStorePresenter` passed **1/1**:
after a cold Store query committed, two separate explicit `ACTION_VIEW`
openings of that identical URL were delivered, followed by a changed-query
opening. The later query reached the same Navigator, Fragment, Fragment view
and control. The native presenter's completed-transaction count increased by
exactly one, for the changed query, and by zero for the two identical openings.
The native ingress store's sequential read/ack contract prevents the later
query from being read until both prior openings are acknowledged. Its Android
and iOS store tests separately verify distinct sequences for genuine repeated
URL captures. The mounted Dart bridge test passed **1/1** after an additional
duplicate notification for each pending envelope: it observed two distinct
`go` intents, two acknowledgements and zero extra preparations. This covers
notification replay while an envelope is pending; it does not assert that an
arbitrary bridge may present an already acknowledged identity a second time.
I01/I02 and R09/R10 remain partial until delivery identities and replay are
observed across the full native-to-Dart bridge rather than only composed from
the store and mounted seams.

The Android API 36 mounted predictive Back overlap was exercised on a cold
Store followed by a normally pushed Product. A native gesture began before
the warm Store 99 URI arrived. Direct invocation of the real
`MainActivity.onNewIntent` callback during the held gesture then cancellation
passed **1/1**: the native cancellation terminal preceded a programmatic pop
commit, and the warm URI resolved to one Store 99 route. A genuine explicit
`ACTION_VIEW` during a held gesture followed by commit also passed **1/1**.
The genuine `ACTION_VIEW` plus cancellation **failed 1/1**: Android reported
`triggerBack=false`, but FragmentManager delivered no cancellation or commit
terminal to the owner, leaving its native transaction active and the warm URI
unresolved. A no-ingress normally pushed page cancellation passed **1/1** as a
diagnostic control. A separately initialized two-page cold hierarchy also
failed cancellation without any warm link, so this native projection has an
additional baseline path needing repair. The direct callback and OS-dispatched
results must not be conflated. W04/R06 remain partial with an observed failing
native interaction. No speculative gesture ownership or settlement path was
retained from this investigation.

Current requirement classification is **20 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 15 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** (39 rows). The race matrix remains **5 current,
13 partial, 0 unverified** (18 rows). Remaining partial requirement IDs are
C05; W02, W04; I01–I03; P03–P05; L01–L04; V01; G03. Remaining partial
race IDs are R05–R15 and R17–R18. Phase 14E and Phase 14 remain **IN PROGRESS**.

## 8 October external-driver native ingress fixture

P04 and R17 are now **VERIFIED — CURRENT EVIDENCE** at the public-driver and
native-callback boundary. The independent
`example/external_router_driver` package imports only
`package:natively/natively.dart`. Its `RouterDriver.resolve` requires
`RouterIntentKind.go` and maps canonical `/external/:id` locations to a
different `/store/:id` route rendered by that package. A Counter entrypoint
uses the package without changes to Navigator, RouterDriver or ingress code.
The package and entrypoint analyze without issues. A Debug APK built with this
entrypoint. On Android API 36, a cold explicit `ACTION_VIEW` of
`/app/external/42` displayed `External driver Store 42`; a warm explicit
`ACTION_VIEW` to the running Activity displayed `External driver Store 99`.
The focused mounted `externalPackageDriverReceivesColdAndWarmIngress` test
passed **1/1** after adding the `go` assertion. It checks one committed native
route and the same Navigator on the warm update. This is an OS callback into
an explicit target, not proof of domain resolver selection. Existing iOS
SceneDelegate native callback evidence covers the platform handoff with the
built-in driver; no iOS-specific driver mechanism exists.

Current requirement classification is **21 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 14 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** (39 rows). The race matrix is **6 current,
12 partial, 0 unverified** (18 rows). Remaining partial requirement IDs are
C05; W02, W04; I01–I03; P03, P05; L01–L04; V01; G03. Remaining partial
race IDs are R05–R15 and R18. Phase 14E and Phase 14 remain **IN PROGRESS**.

W02 is now **VERIFIED — CURRENT EVIDENCE** across the existing seams: native
warm delivery reaches the public driver as `go` in the external-package run;
the mounted bridge test records the canonical nested URI as `go` and commits
both requested hierarchy entries; the earlier Android native warm nested
route run observes the resulting hierarchy. L04 is also **VERIFIED — CURRENT
EVIDENCE**: the mounted URI-origin compatible-suffix test retains the parent
State and presentation while replacing only the changed suffix; Android and
iOS callback runs independently retain the native Store presenter through a
warm linked Product and a return to Store. These classifications combine
distinct evidence layers and do not claim a single run observed every layer.

Current requirement classification is **23 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 12 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** (39 rows). The race matrix remains **6 current,
12 partial, 0 unverified** (18 rows). Remaining partial requirement IDs are
C05; W04; I01–I03; P03, P05; L01–L03; V01; G03. Remaining partial race IDs
are R05–R15 and R18.

### Imperative-only native ingress closure — 8 October 2026

P05 and R18 are now **VERIFIED — CURRENT EVIDENCE**. The opt-in Android API 36
mounted test `imperativeRootReportsWarmIngressOnceAndRemainsUsable` passed **1/1**
using a Debug `NativeApp(home: …)` fixture and an explicit native `ACTION_VIEW`
warm delivery. The existing application Zone error channel updated the visible
error count from zero to exactly one. The same native Navigator and root
Fragment remained committed, with no URI-origin page preparation or implicit
Router; the retained Home button responded and an ordinary imperative push
committed its details page afterward. The separate mounted bootstrap test
`warm URI on imperative root reports once and preserves Home` verifies that
the unsupported delivery is acknowledged once, reports a `StateError` once,
and adds no native prepare command. The Android run observes the callback and
presenter boundary; the Dart test observes the ingress acknowledgement and
error type. Neither claims normal OS domain resolver selection.

Current requirement classification is **24 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 11 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** (39 rows). The race matrix is **7 current,
11 partial, 0 unverified** (18 rows). Remaining partial requirement IDs are
C05; W04; I01–I03; P03; L01–L03; V01; G03. Remaining partial race IDs are
R05–R15. The Android predictive Back cancellation failure described above
still prevents Phase 14E technical acceptance and PR readiness.

The follow-up `activity.startActivity`/`FLAG_ACTIVITY_SINGLE_TOP` discriminator
also failed **1/1** on API 36. ActivityTaskManager reused the existing
Activity, so neither a new Activity instance nor `NEW_TASK` is necessary for
the lost terminal callback. Direct `onNewIntent` remains passing. This narrows
R06 to native Back interaction with an Activity launch, without authorizing
Natively to invent a terminal outcome or add a second settlement owner.

### Emulator restart and AndroidX Fragment follow-up — 8 October 2026

After the first 1.9.1 instrumentation attempt lost its emulator, the same
`Pixel_9_Pro` API 36 AVD was restarted without wiping it. The Counter Debug
APK and Android test APK were reinstalled; `pm list instrumentation` confirmed
the target before execution. With `androidx.fragment:fragment:1.9.1`, an
explicit warm `ACTION_VIEW` during an in-progress predictive Back followed by
cancellation passed **1/1**. FragmentManager reported cancellation, Natively
settled through its existing native transaction, and the queued URI resolved
to one Store 99 route. A separate direct `onNewIntent` delivery during a
gesture that committed passed **1/1**. An actual Activity launch can itself
cancel the gesture, so the two deliveries establish different native
boundaries. The same version also passed the ordinary mounted page and Material
sheet predictive cancellation/commit cases, **1/1** each. Android JVM
`NativelyPageNavigationTest` passed **45/45** and `NativelyWireDecoderTest`
passed **29/29**, with zero failures or skips.

The fresh Fragment 1.9.1 Release/AOT Counter Router APK also installed and
showed cold `Store 42`/`Tag: one`, then warm `Tag: two` in the same Activity
from explicit `ACTION_VIEW` delivery. This is functional Release ingress
evidence, not content-ready latency or bridge-traffic instrumentation for V01.

The earlier 1.8.9 cancellation failures remain valid historical A/B evidence.
AndroidX's public release notes identify 1.9.1 as the current stable Fragment
release and record a 1.9-series fix for a backgrounded Activity during a
predictive gesture; that published fix does not by itself establish the exact
cause of this Counter observation. No new navigation owner or production
gesture synchronization was retained.

A stricter diagnostic continued injecting a forward `ACTION_UP` after the
external Activity launch had already caused a cancellation. FragmentManager
reported a second start and a commit, but a subsequent queued Store 99
reconciliation remained in the prepared native slot. That synthetic
cancel-then-restart sequence failed **4/4** during investigation (two before
and two during a discarded presenter experiment). It is not counted as a
passing OS commit case or silently dropped. W04/R06 remain **PARTIALLY
VERIFIED** pending a focused determination of whether this callback sequence
is an admissible user interaction and, if so, repair through the existing
FragmentManager/Navigator transaction owners. The working tree retains only
the dependency update and the two passing focused tests; the experimental
presenter edits were removed.

The matrix remains **24 current, 3 retained, 11 partial, 0 unverified, 0
blocked, 1 owner-approved deferred** out of 39. Races remain **7 current,
11 partial** out of 18. Remaining partial requirement IDs: C05; W04;
I01–I03; P03; L01–L03; V01; G03. Remaining partial race IDs: R05–R15.
Phase 14E and Phase 14 remain **IN PROGRESS**.

The restarted emulator also ran two cold-error cases through the current
Release APK and actual Android ingress store/FFI bridge: missing URI data
produced one native-read `FormatException`; a configured-origin `/app/missing`
URI produced one Router `Unmatched route` error. Neither presented Home, and
neither crashed the Android process. The default application Zone logged both
errors. This narrows C05, but explicit application-Zone handling of a native
asynchronous policy failure and duplicate-forwarding behavior remain to be
verified at their corresponding boundaries. The counts above are unchanged.

### Predictive Back classification and C05 native policy closure — 8 October 2026

The strict synthetic diagnostic remains a **failed test-harness sequence**, not
a passed regression: its original four executions failed **4/4**, and one
further execution after the native repair failed **1/1**. In mode C the harness
sent `ACTION_UP` with the first gesture's down time *after* an Activity launch
had already caused FragmentManager's `onBackStackChangeCancelled`. The new
start/commit therefore came from an injected continuation of a terminated
pointer stream. That sequence does not model a separate user Back action. Its
trace is retained here rather than relabelled as a product pass.

The investigation also exposed a **separate, confirmed Natively settlement
defect in a valid independent gesture**. Modes B and D ended the old pointer
stream with `ACTION_CANCEL`, began a new DOWN/MOVE/UP stream, and observed a
second FragmentManager `onBackStackChangeStarted` and
`onBackStackChangeCommitted`. Before the repair, both failed **1/1**: native
back-stack count became zero and the retained Store Fragment was `RESUMED`,
but no final `onBackStackChanged` arrived and the native transaction stayed in
phase 1. Mode D had no URI, isolating this from the ingress queue. The first
incorrect Natively boundary was waiting exclusively for that final callback
after native commit. [AndroidX's listener contract](https://developer.android.com/reference/androidx/fragment/app/FragmentManager.OnBackStackChangedListener)
describes committed versus cancelled predictive Back and describes
`onBackStackChanged` as the final callback after a commit. The observed
omission is recorded as AndroidX runtime behavior on Fragment 1.9.1/API 36;
it is not claimed as a proven upstream defect without an independent
Fragment-only reproducer.

The existing `NativelyPageNavigation` owner now posts one native-projection
observation after the committed callback. It settles only if the expected
route descriptors, page back-stack count and resumed top presenter agree.
The check excludes sheets, whose FragmentManager stack representation differs.
This uses the existing identity, revision, native event and acknowledgement
path; it adds no gesture owner, timeout or synthetic terminal event. After the
repair, modes **A/B/D passed 3/3**, and the existing warm-link page Back
cancel/commit tests plus ordinary accepted push then warm revalidation passed
**3/3**. Permanent page and sheet smoke checks passed **3/3 each** on the
Android 16/API 36 emulator. Focused Android JVM presenter and decoder suites
passed **45/45** and **29/29** with zero skips/failures; the full repository
verifier passed in **63.06 seconds**. The invalid C branch was removed from
the runnable opt-in regression after its final failed reproduction; A/B/D
remain as the supported interaction regression.

C05 is **VERIFIED — CURRENT EVIDENCE** at its native Android/application-Zone
boundary. A real cold native `ACTION_VIEW` for `/app/protected` entered the
Router's asynchronous guard and threw once: the application Zone logged
`C05_ASYNC_ZONE_ERROR count=1`; no native Navigator route was prepared, no
Home fallback appeared, and a subsequent native initial-slot read returned
`null`, proving the admitted delivery had been acknowledged. The focused
instrumentation passed **1/1**. The two separate Release native cold errors
(malformed read without an allocated delivery identity, and admitted unmatched
URI) remain passing historical evidence. A focused invalid warm native URI
run passed **1/1**, retaining the identical committed Store 42 Navigator and
Fragment; the mounted bridge regression independently checks acknowledgement.
This also closes R11 at the recorded Android/native and mounted boundaries.

Superseding row changes in the 39-row matrix: **C05 → VERIFIED — CURRENT
EVIDENCE**; W04 remains **PARTIALLY VERIFIED** because URI arrival during
native sheet dismissal has not executed. The race matrix changes **R05 →
VERIFIED — CURRENT EVIDENCE** (accepted page transition plus warm revalidation),
**R06 → VERIFIED — CURRENT EVIDENCE** (real cancellation and independent commit
with warm ingress), and **R11 → VERIFIED — CURRENT EVIDENCE** (cold native
errors and invalid warm retained stack). Scenario E independently passed
**1/1** after an ordinary page push. These classifications do not treat the
synthetic mode C as a passing test.

Current requirements: **25 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED — RETAINED
EVIDENCE, 10 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED, 1 DEFERRED — OWNER
APPROVED** (39). Remaining mandatory partial IDs: **W04; I01–I03; P03;
L01–L03; V01; G03**. Races: **10 current, 8 partial** (18); remaining partial
IDs: **R07–R10; R12–R15**. N02 alone remains deferred under formally approved
ADR-0033. Phase 14E and Phase 14 remain **IN PROGRESS** and are not PR ready.

### Android sheet Back and queued warm URI — 8 October 2026

A new mounted API 36/Fragment 1.9.1 overlap exposed a separate native
admission defect. After a real Material sheet Back cancellation, the queued
warm Store 99 `go` prepared the legal ADR-0023 overlay-to-page replacement,
but the Android presenter rejected it with `-20` solely because the committed
top was a sheet. After that admission guard was corrected, an intermediate
run failed with `-22`: reconciliation attempted to remove the sheet's route
through the page FragmentManager although that route belongs to the sheet's
child FragmentManager. These failures remain historical diagnostic evidence.

The existing Android navigation owner now admits an incoming projection when
the old terminal sheet is in the removed suffix, asks the native sheet to hide,
and waits for its terminal hidden state before applying the page projection.
The page FragmentManager no longer removes the child-owned sheet route. The
sheet's hide request is idempotent while the native hide is pending. The
transaction identity, base revision, native settlement and release remain
owned by the existing Navigator and presenter; no ingress-specific owner or
synthetic settlement was introduced.

The two opt-in mounted Router tests passed **2/2** with actual edge input and
direct warm `onNewIntent` during the held gesture: native cancellation then
queued Store 99, and native commit then queued Store 99. Both asserted the
same Navigator, one final route, an idle native owner and removal of the old
sheet. The affected permanent sheet predictive and drag-dismissal tests
passed **1/1 each**. Focused Android presenter and wire-decoder JVM suites
passed **45/45** and **29/29**. The full repository verifier passed all steps
in **62.86 seconds** after this production change. This is Android native
interaction evidence for W04/R07; iOS overlay replacement and URI arrival
during its native sheet dismissal remain unverified. The 39-row and 18-race
counts above are unchanged, and W04/R07 remain **PARTIALLY VERIFIED**.

### Redirected typed caller versus warm URI — 8 October 2026

The focused mounted native-ingress bridge test passed **1/1**. A typed
`pushPath<String>('/account')` redirected to committed Login and kept its
caller result pending. A warm admitted `/app/other` delivery then entered the
existing Router as `go`; URI acknowledgement alone neither changed the
committed Login nor completed the caller. After the linked native transaction
settled and released, Other committed, the caller completed with null, and
exactly one settlement acknowledgement was produced. Phase 14D's retained
failed/cancelled competing-navigation controls cover the other terminal
outcomes. This closes **P03 and R08** at their Dart ingress/Navigator/native
event boundary; it is not a separate physical OS-domain selection test.

The current 39-row matrix is **26 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 9 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED, 1
DEFERRED — OWNER APPROVED**. Remaining mandatory partial IDs: **W04;
I01–I03; L01–L03; V01; G03**. Races are **11 current, 7 partial** out of 18;
remaining partial IDs: **R07, R09–R10, R12–R15**. N02 alone remains deferred
under accepted ADR-0033. Phase 14E and Phase 14 remain **IN PROGRESS**.

### iOS committed-sheet replacement — 8 October 2026

The focused iPhone 17 Pro/iOS 26 simulator test
`testBrowsingActivityReplacesCommittedSheetWithPage` first failed **1/1**:
after a real browsing-activity callback committed the guarded Premium sheet,
a second warm callback for Home left the old native sheet visible until the
30-second assertion timed out. The iOS owner rejected incoming presentation
work whenever its committed top was an overlay, despite ADR-0023 allowing
one logical transaction to dismiss that overlay and stage a replacement.

The existing `NativelyPageNavigation` owner now admits a replacement only
when the old terminal overlay belongs to the removed suffix. UIKit dismisses
the old overlay before staging the incoming page or sheet; the existing
transaction still owns begin, settlement, revision advancement and release.
If preparation fails, rollback restores the previous page stack and terminal
overlay before publishing its failure. A removal-only overlay transaction
continues through its existing dismissal path. No URI-specific navigation
owner or ABI change was added.

After the repair, the focused warm sheet-to-Home test passed **1/1** (3.18 s)
and the affected guarded nested-page-plus-sheet test passed **1/1** on the
same booted simulator. A later combined run initially exposed a test-fixture
order dependency: the guarded test left Premium visible while the replacement
test assumed Home. The replacement test now establishes Home through the warm
URI ingress before its sheet scenario. Both affected tests then passed
**2/2** together on the booted iPhone 17 Pro/iOS 26 simulator, after the
page-settlement guard was restricted to Dart-owned replacement transactions.
The replacement test observes the old sheet detached and one Home page
visible; it is not proof of a URI arriving during an active iOS sheet
gesture. A proposed dismissal-overlap test did not establish its
precondition: one run timed out waiting for a UIKit transition coordinator
before delivering a link, and a retry stalled in Xcode test-session cleanup
without a usable result. It was removed from the runnable suite. W04/R07
remain **PARTIALLY VERIFIED** pending that narrower iOS overlap and terminal
event observation. The current 39-row and 18-race counts above are unchanged.

### Repeated identical Android URI deliveries — 8 October 2026

On the booted Android 16/API 36 emulator, the freshly built Debug Router
fixture started at Home. Two separate explicit `ACTION_VIEW` launches for the
identical `/app/store/42?tag=repeat` URL were delivered to the same running
`MainActivity`. The first showed Store 42 and `Tag: repeat`; the second kept
that destination visible. A temporary trace at the existing Dart FFI ingress
read/ack boundary recorded one nonzero host incarnation and session epoch 3
for both deliveries, with **sequence 1/read/ack followed by sequence
2/read/ack**. There was no extra read or acknowledgement for either ID.
The trace was removed after capture. The existing mounted bridge test proves
two same-URL envelopes each enter Router as `go`, each acknowledge once, and
the equivalent committed location creates no additional native preparation.

This closes **I01 and R09** at the Android Activity/native-store/Dart handoff
boundary. Explicit-component dispatch does not prove web-domain selection or
physical iOS association. **I02/R10** remain partial because replaying one
*identical envelope ID* through the Dart bridge is a different case. The
current 39-row matrix is **27 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 8 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED, 1
DEFERRED — OWNER APPROVED**. Remaining mandatory partial IDs: **W04; I02–I03;
L01–L03; V01; G03**. Races are **12 current, 6 partial** out of 18;
remaining partial IDs: **R07, R10, R12–R15**. N02 alone remains deferred
under accepted ADR-0033. Phase 14E and Phase 14 remain **IN PROGRESS**.

### Android Profile/AOT ingress traffic — 8 October 2026

The Android 16/API 36 emulator ran a freshly built Profile/AOT Router fixture
with temporary counters at the existing FFI mutation-consumer boundary. A
cold explicit `/app/store/42?tag=one` launch displayed Store 42, `Tag: one`
and its controls. The first warm delivery of the identical location was read
and acknowledged as sequence 2 and emitted **zero nonempty native mutation
batches** over the following 2.5 seconds. A warm query-only delivery of
`tag=two` was read and acknowledged as sequence 3, updated the visible tag,
and emitted **three batches, five mutations total, zero node creates, zero
node deletes**. No further batch appeared during the next 2.5 seconds.
The trace was removed and a clean Profile APK rebuilt and reinstalled.

This closes **L03** at the representative Profile/AOT native traffic boundary:
the no-op does not replay the tree or send per-frame mutations, and the query
update preserves the native node set. **V01 remains PARTIALLY VERIFIED**:
the content appeared and the traffic bound is recorded, but the Activity's
`am start -W` wait of 880 ms is not a content-ready measurement. No precise
end-to-end content-ready latency was captured, so no startup-speed claim is
made. The current 39-row matrix is **28 VERIFIED — CURRENT EVIDENCE, 3
VERIFIED — RETAINED EVIDENCE, 7 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0
BLOCKED, 1 DEFERRED — OWNER APPROVED**. Remaining mandatory partial IDs:
**W04; I02–I03; L01–L02; V01; G03**. Races remain **12 current, 6 partial**
out of 18; partial IDs: **R07, R10, R12–R15**. Phase 14E and Phase 14 remain
**IN PROGRESS**.

### Android URI-origin editor and IME — 8 October 2026

The booted Android 16/API 36 emulator ran the focused mounted Router editor
test **1/1 passed** against newly built Debug app and instrumentation APKs.
After cold `/app/editor?tag=one`, Android's native editor owned visible IME,
focus, selection at offset 6 and composition span 0–4. A warm explicit
`/app/editor?tag=two` updated the query label while retaining the same
native editor and page presenter, unchanged text, focus, selection and
composition. The first Android Back hid the IME without popping the route.
The test then delivered a link to Store 42, observed the old editor released
and unfocused, and linked back to a fresh editor with default text, no focus
and no composing span. The extended test passed **1/1** on the same emulator.

The iPhone 17 Pro/iOS 26 simulator ran the focused Router scene-callback
test **1/1 passed**, then **1/1 passed** again with an explicit selection
assertion. A warm query link retained the same genuine UIKit editor, page
controller, first responder, text, marked-text range and selection. A link
away detached that editor; a link back mounted a fresh unfocused editor with
no marked text. Together with Android's native IME-first Back assertion,
this closes **L01 as VERIFIED — CURRENT EVIDENCE** at its stated
framework/platform boundary. Simulator callback proof does not claim
physical production-domain Universal Link selection, which is deferred
only for N02 under ADR-0033.

The current 39-row matrix is **29 current, 3 retained, 6 partial, 0 not
verified, 0 blocked, 1 owner-approved deferred**. Remaining mandatory
partial IDs: **W04; I02–I03; L02; V01; G03**. Races remain **12 current,
6 partial** out of 18; partial IDs: **R07, R10, R12–R15**. Phase 14E and
Phase 14 remain **IN PROGRESS**.

### Android Profile/AOT content-ready frame observation — 8 October 2026

The API 36 emulator ran the focused `profileIngressContentReadyFrameBounds`
test against the Profile/AOT Router APK and passed **1/1**. A first attempt
failed in test instrumentation because it referenced a Debug-only Kotlin
member unavailable in the Profile build; the test-only reference was removed
before the passing run. The emulator remained online.

The observed interval from explicit cold `ACTION_VIEW` dispatch to a
Choreographer frame after Store 42 and `Tag: one` mounted was **1,015 ms**.
The corresponding warm `tag=two` interval was **359 ms**. Instrumentation,
polling and an additional frame are included, making these upper bounds for
this sample rather than exact first-pixel latency. The preceding Profile
traffic observation found zero nonempty mutation batches for an identical
warm location and three batches/five mutations with no native node churn for
the query-only change. These bounded observations close **V01 as VERIFIED —
CURRENT EVIDENCE** at its representative Android Profile/AOT boundary; they
do not support a general startup-speed claim.

The current 39-row matrix is **30 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 5 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED**. Mandatory partial IDs: **W04; I02–I03;
L02; G03**. Races remain **12 current, 6 partial** out of 18; partial
IDs: **R07, R10, R12–R15**. N02 alone is deferred under accepted ADR-0033.
Phase 14E and Phase 14 remain **IN PROGRESS**.

### Duplicate envelope resolution — 8 October 2026

An injected replay of one warm `(host-incarnation, sequence)` ID initially
reached `RouterDriver.resolve` twice. The existing session-owned
`_AppLinkIngress` now remembers the greatest accepted sequence for each
native host incarnation. It acknowledges a replay again without mapping or
resolving it. This uses the ingress identity and native store's ordered-read
contract; it adds no route state, navigation ID or second router. A cold
envelope is remembered after its first acknowledgement, so a warm
re-forwarding after compatible reassembly is also inert.

The focused replay test passed **1/1** after this repair. A distinct second
opening of the identical URL still reached Router and was acknowledged
independently (**1/1**). The extended cold-replay/reassembly control passed
**1/1**; focused newer-guard and compatible-parent controls passed **2/2**,
and the test-session restart control passed **1/1**. Analysis of the changed
Dart files reported no issues. The accepted iOS and Android native-store
tests already establish idempotent acknowledgement and unconsumed rebind;
these new mounted tests close the missing Dart duplicate-resolution seam.
They inject records at the bridge binding and do not claim another OS
selection run. **I02 and R10 are VERIFIED — CURRENT EVIDENCE** at their
stated boundaries.

The current 39-row matrix is **31 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 4 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED**. Mandatory partial IDs: **W04, I03, L02,
G03**. Races are **13 current, 5 partial** out of 18; partial IDs:
**R07, R12–R15**. N02 alone remains deferred under ADR-0033. Phase 14E
and Phase 14 remain **IN PROGRESS**.

### Live runtime reload/restart and iOS link-selection limit — 8 October 2026

The Android 16/API 36 emulator was running while the Debug Router sample was
built, installed and attached through `natively run`. An explicit warm
`ACTION_VIEW` for `/app/store/42?tag=reload` reached the mounted Store route.
The attached Flutter runtime reported a hot reload with reassembly; a new
warm `tag=after-reload` delivery updated the visible route. The reload
compiled zero changed libraries, so this observes the lifecycle hook and
subsequent ingress, while the focused mounted reassembly test establishes
retained route and ingress identity deterministically.

The same attached process then reported a hot restart. Its UI returned to
Home without replaying the old link. A fresh explicit `ACTION_VIEW` for
`/app/store/99?tag=after-restart` reached Store 99. This adds live Android
same-isolate runtime and native-bridge rebind evidence for **I03/L02 and
R12–R14**; the injected old-envelope test separately verifies stale callback
rejection. Neither the UI observation nor the test alone proves all native
object identities across reload.

The Debug Router sample also built and launched on the booted iPhone 17 Pro
iOS 26 simulator. `simctl openurl` with the temporary tunnel URL selected
Safari and displayed a DNS failure; it did not invoke the app's scene callback.
The temporary domain was unavailable for that OS selection attempt. Existing
focused XCTest calls through `SceneDelegate.scene(_:continue:)` establish iOS
framework ingress, but this live attempt supplies no iOS reload/restart
callback evidence. **I03/L02 and R12–R14 remain PARTIALLY VERIFIED**. The
39-row and 18-race counts above do not change; Phase 14E remains
**IN PROGRESS**.

### URI policy completion after root retirement — 8 October 2026

The focused mounted ingress test
`retired ingress root ignores late guarded URI result` passed **1/1**. It
delivered and acknowledged a warm `/slow` envelope while the Router guard
remained pending, then retired that app root through the existing restart
lifecycle and mounted a new Home root on the incremented native epoch. After
the old guard completed, the old epoch issued no additional preparation or
commit, and the new Router neither resolved `/slow` nor left Home. The first
test attempt counted both epochs in the shared mock host and failed its own
assertion; filtering by the captured old epoch corrected the test. No
production code change was needed. Accepted Router retirement tests
separately cover late policy results and errors in a disposed scope.

This closes **R15 as VERIFIED — CURRENT EVIDENCE** for URI-origin late policy
completion after root retirement. The 39 requirement rows remain **31 current,
3 retained, 4 partial, 1 deferred**. The 18 race rows become **14 current,
4 partial**; remaining partial races are **R07, R12–R14**. Mandatory partial
requirements remain **W04, I03, L02, G03**. Phase 14E and Phase 14 remain
**IN PROGRESS**.

### Public API and documentation status audit — 8 October 2026

The pinned Flutter 3.47.2 / Dart 3.13.2 inventory in the
[Phase 14 API audit](phase_14_api_audit.md#phase-14e-ingress-and-configuration-only-transaction-audit--8-october-2026)
was rechecked against ingress and ADR-0034. Neither adds a Flutter-like
public member; the experimental NativeApp/Router/Navigator subset and its
intentional deviations remain as classified. `SUPPORTED_SURFACE.md` still
withholds Phase 14E platform URI ingress, and `ROADMAP.md` plus this task keep
Phase 14E IN PROGRESS. ADR-0033 defers only physical production-domain iOS
association and normal OS selection. **G03 remains PARTIALLY VERIFIED** until
the remaining mandatory evidence and project-owner completion review permit
final public-surface reconciliation. Counts are unchanged from the R15 record.

### One final Phase 14E acceptance reconciliation — 8 October 2026

This record supersedes the remaining partial classifications above without
reopening other rows. The affected iOS simulator suite passed **4 executed,
4 passed, 0 failed, 0 skipped** after a test invariant was corrected to count
normal application windows rather than UIKit's `UITextEffectsWindow`. Three
diagnostic four-test runs each had one assertion failure in that invariant; the final
suite is green. The repository verifier passed every stage, including strict
analysis, hygiene, root/conformance tests and all 11 package test groups.

| Remaining ID | Final classification | Evidence boundary |
| --- | --- | --- |
| W04 / R07 | VERIFIED — CURRENT EVIDENCE | Actual UIKit sheet dismissal was active when a warm scene callback arrived. The existing transaction owner waited; native began/settled/released events occurred once for dismissal and once for queued Home. Old sheet detached; retained Home could open a fresh sheet. This chosen programmatic dismissal has no distinct cancellation outcome; accepted interactive cancellation evidence remains separate. |
| I03 / R13–R14 | VERIFIED — CURRENT EVIDENCE | Actual iOS runtime hot restart returned Home without replaying consumed ingress, then accepted a fresh scene callback for Store 99. Mounted old-epoch envelope tests assert no mutation of the new root; native store tests establish incarnation/sequence acknowledgement. An obsolete Dart callback pointer was not called in the live process. |
| L02 / R12 | VERIFIED — CURRENT EVIDENCE | Actual iOS runtime hot reload reassembled the Store 42 app and admitted a new scene callback with a changed query; the consumed prior URI did not replay. Mounted reassembly tests assert retained Navigator/native presentation identity, which screenshots alone cannot prove. |
| G03 | VERIFIED — CURRENT EVIDENCE | The pinned Flutter 3.47.2 / Dart 3.13.2 audit, external public RouterDriver consumer, supported-surface status, ADRs and roadmap were reconciled. No new Flutter-like public member was introduced; navigation remains experimental pending owner acceptance. |

Final requirement matrix: **35 VERIFIED — CURRENT EVIDENCE, 3 VERIFIED —
RETAINED EVIDENCE, 0 PARTIALLY VERIFIED, 0 NOT VERIFIED, 0 BLOCKED,
1 DEFERRED — OWNER APPROVED** out of 39. Final race matrix: **18 VERIFIED,
0 PARTIALLY VERIFIED** out of 18. **N02 alone** retains ADR-0033's approved
deferral for physical production-domain iOS Universal Link association and
normal OS selection. Controlled scene callbacks prove framework ingress, not
that OS selection. No mandatory correctness blocker remains in this fixed
acceptance scope.

The Counter runner now attaches its `NativelyViewController` root before
starting the one Dart engine, matching the runtime lifecycle contract. No new
navigation owner or public abstraction was introduced. The existing Router
maps URI intent, Navigator owns configuration and queue/revalidation, the
native host owns transaction settlement and revision, and UIKit owns its
active dismissal. The iOS startup and window tests cover this correction.

The earlier Android mounted gate **10/10** and iOS application smoke **5/5**
remain valid; the new affected iOS gate is **4/4**. External RouterDriver and
Counter Router fixture analysis passed. The required untracked ADR-0034,
Android Release JNI keep rule, Counter ingress fixtures and external driver
package were inspected and must be included in the eventual PR; the source
distribution's `natively create` inventory includes untracked non-ignored
files and its test verifies the generated ProGuard rule. The known staged
trailing whitespace in `example/counter/lib/navigation_policy_main.dart:165`
is preserved for owner review. No files were staged, committed or pushed.

### Project-owner completion acceptance — 8 October 2026

The project owner formally approved **Phase 14E COMPLETE** and **Phase 14
COMPLETE** after reviewing the final reconciliation: **35 current, 3 retained,
1 owner-approved deferred** requirements of 39 and **18 verified** races of
18. The sole deferred row is **N02**, limited by accepted ADR-0033 to normal
physical-device iOS Universal Link association and OS selection on the future
production sample application's domain. The approval does not reclassify N02
as verified or relax any framework ingress or navigation requirement.
Navigation remains experimental and Phase 15 has not begun.
