# Rapid navigation and remaining menu acceptance — 4 November 2026

**T1/R2 are accepted bounded baseline fixes. The complete menu slice and Phase15 remain open. N1 remains pending at the owner's explicit request and is not implemented.** This follow-up changes documentation/evidence only; it preserves the current native implementation, ordinary null-callback disabled semantics and all prior fitting/background/contrast corrections.

## Findings

The unchanged Counter application passes its exercised push/Back/repeated-navigation and menu-selection flow on the authorized iOS26.4 and27.0 simulators. A separate generated application also passes distinct overlapping pushes, repeated A→B→A navigation, native Back, cancelled/committed interactive Back, retained State/scroll/current callbacks and menu-origin navigation. The supplied recording was inspected; it is not presented as proof of a navigation failure.

There is a **confirmed separate destination-preparation defect** with automatic AppBarSearch in the task fixture on27.0. It reproduces with menus closed and a single push, so it is not diagnosed as rapid input failure. Content attachment changes actual top padding170→116; an admitted BEGIN then fails the existing post-attachment readiness check and the route rolls back. The [N1 decision](readiness-decision.md) records the exact current-generation/attachment sequence and proposed boundary. The owner kept it pending. No navigation guard, publication rule, handshake or native configuration was changed to bypass it.

An independent public UIKit-only reference on26.4 did **not** reproduce the geometry change: before/after were116/86. Its failed expectation is retained. This is an unmatched reference, not evidence that UIKit forces N1. A native configuration/timing alternative remains unresolved. The passing independent fixture explicitly selects the existing icon search entry, and therefore does not establish that automatic-search preparation is corrected.

Three-contact bursts are recorded separately from application requests. On27.0 the first push contact produces Dart intent at1793831648.479860. A second contact reaches the old native bar-item handler at.534058, but no second Dart callback is delivered. Existing sender/current registration/publication gates protect the retiring projection; this diagnostic does not identify the particular guard returning for that contact. The third contact ends at.595548 with no retained recipient. One push commits at1793831649.071576. During the Back burst, UIKit accepts one Back at1793831652.532901; the third contact reaches A's leading button during transition, without an application menu opening. A later fresh avatar activation and generation1 callback succeed once. These are not three promised navigation requests, and the second contact is not mislabelled native interception.

## Fresh acceptance

Application input uses actual native controls through XCTest. It is neither a property-only host test nor a custom presentation path. Diagnostic variants only add logging to an external SDK copy. A final generated build uses unchanged production SDK sources; results are recorded in [evidence/checks.log](evidence/checks.log).

| Check | Fresh result and boundary |
| --- | --- |
| Actual unchanged Counter26.4/27.0 | One executed flow passes on each: three-contact leading pushes, camera navigation, native Back, short/cancel and full/commit edge gestures, fresh push and Account→Profile Info selection. Source copied byte-for-byte; protected repository source untouched. |
| Closed-menu fixture26.4/27.0 | Two distinct requests from one callback reach B then B2, unwind through B to A; repeated round trips; cancelled Back followed by C push; committed Back; retained A State/generation and independently compared visible scroll-row position within1pt. |
| Rapid pointer bursts26.4/27.0 | Three push contacts, Back, fresh push and three Back contacts return to usable retained A; generation1 avatar callback fires once. Touch and callback logs establish which contacts became intent. |
| Menu/navigation26.4/27.0 | Leading submenu selection pushes B; current avatar callbacks before/after replacement; body-menu close+pushC; native checked state and disabled rows; outside dismissal; return to retained A; navigation from onOpen; subsequent menu and callback remain usable. |
| Navigation during menu dismissal27.0 | B body selection pushes C; C didShow1793831165.678672 precedes old B-body menu completion1793831166.407064. No stranded menu or stale callback observed. |
| B menu before A dismissal completion | **Not freshly established.** XCTest quiescence delayed B's menu request: A completion1793831180.024384, B request1793831181.290992. Reuse R2's independent same-page cross-owner input and held-completion tests only for their recorded scope. |
| Explicit icon search26.4/27.0 | Actual query `alpha` produces results; native close; nested avatar menu selection once; whole leading/avatar/body triggers disabled and re-enabled; description/trait accessibility audits pass. Automatic search failure remains separate. |
| Actual resident reload27.0 | Open nested body menu survives a source hot reload; select uses current generation1 callback/count2; State1 retained; avatar count3 and reopening work. CLI reports1/203 libraries,71ms. Native object pointer identity was not measured in this application run. |
| Actual resident restart27.0 | Restart resets generation/count, removes prior open presentation and permits a fresh avatar selection once. CLI reports96ms. Attached XCTest cases do not relaunch the app across reload/restart. These timings are tool-operation timings, not startup benchmarks. |
| Focused Dart |81 tests pass across navigation transaction/commit/queue and native-menu widgets. Task fixture analysis passes. No public API or production Dart change. |
| Final production-host application27.0 |4 executed cases pass in144.462s: closed-menu retention, menu-origin navigation, rapid contacts and search/audit. SDK Swift/Dart sources match the current repository byte-for-byte; diagnostic host/callback hooks removed from the external copy before build. |
| Fresh native26.4 |52 tests pass:21 configured fitting and31 navigation/menu lifecycle tests, including existing preparation rollback/commit, R1/R2 completion authority and Back guards. No source/test changes. |

The driver and fixture are in [sources](sources/). Full named result bundles, logs and append-only traces remain under `/Users/binemmanuel/.codex/tmp/natively-menu-navigation-20261104/`; [artifact-manifest.json](evidence/artifact-manifest.json) records paths and hashes. Sliced trace excerpts retain timestamps and raw-file provenance. Test assertions do not infer transition cancellation solely from a settled screenshot: native outcome1 is checked in the diagnostic trace. View/frame equality is not used as proof of painted button shape; prior matched T1 pixel evidence remains the appearance baseline.

## Inspected visuals and transitions

![Actual rapid push/Back transition samples](evidence/rapid-transition-sheet.png)

The samples show A→B, native transition composition and B→A, with usable retained controls afterward. The launch splash in the longer recording is not a blank navigation page. [Actual motion](evidence/rapid27-compact.mp4) accompanies the sampled frames; it is not an independent animation benchmark.

[Search/query/return motion26.4](evidence/search26-compact.mp4), retained scroll before/after, resident reload/restart and native checked/disabled-menu screenshots are recorded in the evidence manifest. Earlier fixture avatars used a square decorative badge despite a circle decoration request; those frames establish navigation and State only, not circle-avatar visual acceptance. The final fixture uses explicit supported ClipOval composition. The independent matched UIKit fitting/background references and painted bounds remain in the accepted [T1/R2 report](../rapid-tonal-2026-11-04/README.md); no ordinary-button mapping was changed here.

![Final unchanged-host application: retained scroll, checked/disabled native menu and active search](evidence/retention-menu-search-27.png)

Left to right: A's retained scroll before/after navigation; C's native checked/disabled avatar menu; explicit search results. These final screenshots use the circular live-content fixture. They establish these actual application states, not a new independent painted-bound comparison.

## Failures preserved, with classification

| Failure | Classification / disposition |
| --- | --- |
| Automatic-search destination refuses BEGIN | Confirmed framework preparation failure; failing actual application fixture and traces retained; N1 pending, no correction claimed. |
| UIKit-only attachment assertion26.4 | Independent probe failed to reproduce top-padding change; cannot substantiate N1's proposed platform necessity. |
| Initially identical unnamed B/B2 routes | Fixture omitted distinct RouteSettings and exercised existing same-slot normalization. Corrected to explicit B/B2 names, then both requests verified. Not a removed navigation assertion. |
| Initial callback logger exception | External diagnostic logger used absent HOME. Fixed task-only logger to systemTemp with logging-only error containment; rerun actual callback flows. No production change. |
| Initial search Cancel lookup | Driver used a label not supplied by this native configuration. Preserved failed result; corrected to observed native `close`, then both runtimes pass. |
| First final uninstrumented repeat | Wrong build entry point launched copied Counter while driver expected PageA. Preserve failed result as fixture/build selection error; rerun with explicit navigation fixture target. |
| Zero-selected and diagnostic compile attempts | Not acceptance. Full logs retained, corrected task-only build/selection and actual executed results reported. |

No valid semantic assertion was deleted to make production behavior pass. The pending defect is not hidden by selecting icon search in the independent fixture.

## Ownership and scope

Owning modules: `natively_widgets` navigation intent/commit and MenuAnchor association; existing iOS page/navigation transaction host and menu presenter; runtime adapter ordinary frame handoff. No runtime implementation changed in this follow-up.

Existing abstractions inspected:
- `NavigationTransactionCommit`, transaction preparation/commit/current-generation and failure paths.
- `NativelyPageNavigation`, `NativelyRouteViewController`, transaction contentReady/contentLaidOut/canBegin, appearance and native Back guards.
- Native publication hold/staged event filtering and native event dispatch.
- Existing MenuAnchor/controller current-callback authority, UIButton menu observation/completion and reset/removal paths.
- Existing search placement/content-scroll association and contextual toolbar fitting/background owners.

Reason a new abstraction is necessary: **none**. No new coordinator, replay queue, timer, retry or input-forwarding path was introduced.

Ownership analysis:
- Dart owns: current application navigation/menu intent, callbacks, checked State and structural child layout.
- Natively owns: current association, correlation, publication authority, route-local metrics, generation validation and retained identity.
- Native platform owns: touch recipient/admission, search geometry, menu presentation/selection/dismissal, navigation transition/gesture/animation, focus and accessibility.
- Platform requirement being satisfied: distinguish actual delivered application intent from transient native contacts, and honor actual route-local native geometry.
- Why existing ownership is insufficient: the automatic-search failure crosses content attachment between admission and readiness; its correction remains proposed rather than silently expanding the handshake.

Mechanism classification for this scoped follow-up: **keep** current native Back guards, release proof, publication event filtering, revision/identity and actual-begin generation validation. They protect observable authority/lifecycle requirements. **N1 pending** distinguishes admission from readiness at one attachment boundary; no classification here approves adding machinery. Existing tests alone are not the justification for retaining a mechanism.

Flutter API verified: reuse the complete [MenuAnchor/controller/row audit](../../api-compatibility-review-2026-11-04/menu-anchor-surface.md), [body/submenu audit](../../body-submenus-2026-11-04/api-audit.md) and accepted navigation contract; no parameter/property admitted or changed in this follow-up.

Flutter baseline:3.47.2 / Dart3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: existing native presentation/fitting, conditional native request acceptance and completion-based controller observation; native snapshot semantics and documented runtime boundaries. Ordinary `onPressed:null` remains disabled; no ordinary-button `nativeMenu` API/configuration is restored.

## Outstanding acceptance and readiness

| Item | Status / exact remaining evidence |
| --- | --- |
| N1 automatic-search destination preparation | Owner kept pending; no production implementation. Resolve matched native configuration/attachment behavior and approved handshake before correcting it. |
| Fresh Android nested-menu/system Back/application navigation | No connected adb target in this follow-up. No emulator started, created or reset. Prior flat-menu input/D-pad/Back/overflow/reload/restart evidence is reused only within its recorded scope. |
| iOS16–17.3 | No installed authorized target; modern simulator results do not establish older-runtime direct opening. Existing fallback conflict remains unresolved; no hidden minimum-version increase or essential-action no-op. |
| Full accessibility / hardware keyboard / focus restoration | Fresh XCTest description/trait audits are partial evidence, not VoiceOver. Prior Escape injection also fails the independent UIKit reference; no Natively-specific cause established. Full traversal/speech/activation/focus-restoration and Android TalkBack hierarchy remain open. |
| Cross-page B open before A completion | Quiescence prevented the required fresh narrow interval; retained per-configuration R2 regression remains valid but does not replace this application timing case. |
| Release/performance | No dependency or runtime implementation change here. Reuse actual flat integration APK+770,420 bytes(+3.65%,21,133,163→21,903,583);831,146 bytes remains probe-only. No new full body/submenu release-size/startup/memory claim. |
| Other acceptance | Reuse prior light/dark/RTL/larger-text, narrow fitting, association/style/clearing/native identity and owner-removal evidence with its original scope. Existing unrelated publication issue remains outside this follow-up. |

**Verdict:** accepted T1/R2 baseline preserved; available iOS navigation/menu/reload/search checks materially extended. The automatic-search defect is unresolved, Android and older-runtime execution are unavailable, and full interaction acceptance remains incomplete. The complete slice is **not commit-ready** and Phase15 stays open.

Exact repository change inventory for this follow-up: this task-owned report, decision, sources/evidence; ADR-0047 bounded acceptance provenance; ROADMAP follow-up link. No production source/test/build file changed by this follow-up. Counter's icon example changed concurrently from task-start SHA256 `02b9a38…` to `6b44c9f…`; it was not restored or overwritten. Counter execution remains frozen to its declared task-start source. Protected Form, Xcode project and RunnerTests hashes still match. Full observed hashes are in [protected-files.json](evidence/protected-files.json). Existing dirty/concurrent edits were not restored, staged or committed. No Python, new devices, physical operations or cross-chat messages.

## Reproduction

Use existing authorized26.4 `21D1D23A-4F67-45D6-8002-4522F9BC3403` or27.0 `394B2939-328F-412D-9199-74C45E9164E6`, with `-parallel-testing-enabled NO`; never allow automatic clones. The task workspace keeps its standalone `Control` XCTest driver, generated application and external SDK. Build with the pinned CLI using `build ios --simulator --target lib/navigation_acceptance.dart`, install its Runner.app, then run `test-without-building` from the driver with `-only-testing:ControlTests/ControlTests/<test name>` and a unique result bundle. All test names and exact composition are retained in source. For Counter's separate flow, build the protected source copy as lib/main.dart and select only `testUnchangedCounterNavigation`.

For resident reload/restart, use the existing CLI resident run with the explicit navigation target. Attach the three resident XCTest cases without calling app.launch between them. Change only Page→ReloadedPage in the external fixture; send ordinary reload then restart through the running CLI, verify with the corresponding attached cases, and detach normally. This is tooling-driven reassembly/reset, not production replay.
