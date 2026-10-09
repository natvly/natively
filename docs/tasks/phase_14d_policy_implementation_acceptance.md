# Phase 14D routing-policy implementation and acceptance

**Status (2026-10-07): COMPLETE — project-owner completion approval.**
ADR-0031 was accepted by explicit project-owner approval on 2026-10-06; the
owner approved deferred typed-result binding to the original routed destination
on 2026-10-07. The reconciled
Phase 14D technical matrix, affected iOS and Android evidence, resolved
same-process sheet-test ordering issue and mandatory verification gate are
accepted at their recorded scope. The project-owner-reported unannotated
`NativeRoute` typed-result failure has a focused correction with fresh iOS and
Android real-host evidence recorded below. Phase 14E is NOT STARTED; Phase 14
overall is IN PROGRESS.
The later nested-child path and incoming page-plus-sheet failures have separate
repairs and runtime evidence below. Their previously open iOS post-hot-restart
tap-through and UIKit package unit checks passed in the focused closeout below.
The dated in-progress and failed-gate statements below record earlier checkpoints;
this opening status and the final approval section state the current gate status.

## Ownership and implementation

Existing abstractions inspected:

- `RouterDriver`, `Router`, `NativeRoute`, `NativeRouteState`, `RouterIntent`,
  `RouterConfiguration` and `RouterSnapshot` already own location resolution.
- `NavigatorState`, `NavigationTransactions`, `Route.popped` and the existing
  private redirected-intent record already own scoped request identity,
  committed route lifetimes, revisions, native transactions, release and
  results.
- Foundation `Listenable` and `ChangeNotifier` already provide notification;
  `ChangeNotifier` is now exported through the canonical `package:natively`
  barrel. No second notification type was created.

Reason a new abstraction is necessary: the existing private redirected-intent
record retains the original canonical URI, operation kind and committed route
lifetime provenance after a redirect commits. Its private typed caller-result
request has no Route to bind to until the intended leaf commits. It then
forwards that leaf's ordinary `Route.popped` result exactly once; no protected
Route or second result owner is created before admission. The redirect route
keeps its own separate result. `RouterPolicyException` identifies
framework-defined redirect failures; guard callback errors retain their own
error and stack. No public continuation abstraction is admitted.

Ownership analysis:

- Dart Router resolves policy and produces a final configuration before native
  preparation; application state owns the supplied `Listenable` and its disposal.
- Natively's mounted Navigator owns the listener subscription, request
  generation, stale-work validation, original redirected intent, unbound caller
  completion, logical stack and result binding. After final admission, the real
  intended route lifetime owns its normal result.
- UIKit and Android remain the owners of native presentation and Back.

Platform requirement being satisfied: native Back must remain usable while
asynchronous policy awaits, and a final accepted configuration must enter the
existing native transaction path without a provisional route. Existing native
ownership is sufficient; the routing-policy implementation did not require
native policy code or a navigation ABI change. The later incoming-presentation
repair changed the existing iOS and Android native navigation adapters.

The built-in Router now accepts `Listenable? refreshListenable`. Each mounted
Navigator subscribes to its current Router/source pair and removes the listener
on replacement, retirement, disposal or session teardown. Synchronous signals
coalesce in a microtask; evaluation reads current application state. Manual
`reevaluateRoutes()` and reactive refresh call the same evaluator. They retry a
valid original redirected intent before considering the current redirect route;
otherwise they reevaluate the current routed location. A later
notification or explicit navigation supersedes an awaiting refresh through the
existing Navigator request generation. Startup notifications likewise restart
resolution of the canonical default location before first presentation. An
unchanged reevaluation retains route, State, native presentation, result Future
and any still-valid original intent. A committed redirect away through explicit
navigation invalidates that intent through the normal route-lifetime rules;
an intermediate redirect reached by retry retains it. Unawaited refresh
errors use the captured application Zone once; manual errors complete the
returned Future.

The preserved Phase 14D implementation also includes nullable-string guards,
root-to-leaf evaluation, redirect rematching/cycle/depth validation, asynchronous
RouterDriver resolution, request staleness, redirected push/go/replace semantics,
typed-result checks, operation-preserving internal retry, deferred typed-result
binding and asynchronous initial
resolution. The accepted public guard remains
`FutureOr<String?> Function(NativeRouteState)`; no `RoutePolicyContext`, native
policy mechanism or new navigation queue was added.

## Requirement-to-evidence closeout — 7 October 2026

Evidence levels in this table are **D** (deterministic Dart matcher/transaction
test), **M** (mounted Navigator with injected native protocol events), **R**
(production application runtime on simulator/emulator), **G** (genuine external
gesture), and **P** (physical device). A mounted injected Back event is not a
physical swipe. A platform controller pop is not an external finger gesture.
PASS means the named evidence meets the requirement at the stated level; it
does not claim every level was rerun for every case.

| Accepted requirement | Required level | Exact evidence | Status | Remaining observation |
| --- | --- | --- | --- | --- |
| Unguarded, synchronous/asynchronous allow; root-to-leaf order, short circuit, sibling isolation | D | `router_policy_test.dart`: `unguarded route resolves synchronously`, `sync and async null guards allow the same candidate`, `child-only guard does not require a parent guard`, `parent and child guards run root to leaf, redirect rematches root`, `parent redirect skips child and unrelated sibling guards` | PASS | None. |
| Guard policy is independent of page/modal/sheet presentation, with a page presenter | D plus retained native presentation paths | `router_policy_test.dart: policy admits page, modal and sheet under a valid page presenter`; `router_location_test.dart: overlay cannot be a default base or a parent presenter`; retained Phase 14B native overlay acceptance on iOS and Android | PASS | The 14D test proves admission and hierarchy; it does not itself launch three native overlays. |
| Rematch from root, multi-hop redirects, canonical cycle key, ordered repeated query values, independent depth limit, malformed/unmatched targets | D | `router_policy_test.dart`: `parent and child guards run root to leaf, redirect rematches root`, `async redirects retain repeated query values in their order`, `canonical query permutations detect a redirect cycle`, `self, two-route, and longer redirect cycles fail independently`, `changing query reaches independent redirect limit`, `malformed and unmatched redirect have distinct reasons` | PASS | None. |
| Policy errors, including synchronous guard failure, reach the operation Future once after policy starts; pre-policy validation remains synchronous | D/M | `router_policy_test.dart: guard failures preserve their original error and stack`; `router_refresh_test.dart: policy failures error the operation Future before native work`, `initial typed policy failure errors caller without preparing`; `router_location_test.dart: definition and location errors fail before a transaction` | PASS | None. |
| No protected route/native preparation while asynchronous policy awaits; later intent supersedes stale work | M | `router_refresh_test.dart: async initial allow prepares only after policy resolves`, `later refresh and explicit navigation supersede awaited policy`, `superseded in-flight redirect still owns its pending caller result`; `router_mounted_test.dart: alternative public RouterDriver uses the mounted Navigator queue` | PASS | None. |
| Native Back during pending policy, and policy completion during an active Back interaction, serialize through the existing transaction | M for overlap; R for ordinary native Back | `router_refresh_test.dart: native Back cancellation during async refresh`, `native Back commit during async refresh`, `refresh resolved during active native Back cancellation`, `refresh resolved during active native Back commit`; Android `publicRouterPolicyUsesNativePagesAndRefresh` uses KEYCODE_BACK after Login commits; iOS `testPublicRouterPolicyApplicationRuntime` uses UIKit `popViewController` after Login commits | PASS | The four temporal overlap tests inject terminal events; neither runtime test claims an external held gesture during policy evaluation. The accepted 14D matrix requires native Back availability, not a fresh physical held-gesture run. |
| Async startup allow/redirect, notification supersession, current error once, stale completion/error, retirement/session isolation | M | `router_refresh_test.dart: async initial allow prepares only after policy resolves`, `async initial redirect retains its original intent after commit`, `startup redirect resumes the original route on auth refresh`, `startup notification supersedes stale async first route`, `startup policy error reaches the application Zone once`, `superseded startup consumes a late policy error`, `retired Navigator consumes a late policy result/error`, `new session ignores an old session late policy result/error` | PASS | None. |
| Original push/go/replace retry preserves accepted hierarchy and intent; no-op same redirect, changed intermediate redirect, direct Login remains direct | M | `router_redirected_intent_test.dart: redirected original go retries automatically after auth notification`; `router_refresh_test.dart: redirected push resumes beneath a retained Product ancestor`, `refresh replaces redirect ancestry with nested original destination`, `changed intermediate redirect keeps the original go until allowed`, `refresh retries original account before the intermediate login guard`, `direct Login reevaluates its own guard without an original intent` | PASS | These cover the distinct source/redirect shapes; no presentation/result-type cross-product is required. |
| Pending intent cannot revive an invalid retained anchor or redirect target before retry admission | M | `router_refresh_test.dart: native Back commit invalidates a pending redirected intent` commits removal then calls reevaluation without preparing the protected target; `router replacement invalidates its pending redirected intent`; `retirement and a new session reject an old redirected intent` | PASS | Normal committed changes increment revision and/or replace lifetimes before an anchor-only mismatch can be reached. |
| Pending async retry cannot act after a committed native Back or newer operation; cancellation retains it | M | `router_refresh_test.dart: redirected retry awaiting native Back cancellation`, `redirected retry awaiting native Back commit`; `later refresh and explicit navigation supersede awaited policy` | PASS | Back commit completes the unbound caller with null once; cancellation permits final admission. No stale protected prepare occurs. |
| Resolved retry queued behind active native Back revalidates at transaction head | M | `router_refresh_test.dart: redirected retry queued behind native Back cancellation`, `redirected retry queued behind native Back commit` | PASS | No competing prepare before terminal release. Cancel permits one Account prepare/binding; commit rejects the queued retry and abandons once. |
| Typed redirected push/replace remains unbound through Login/MFA; final intended leaf binds after commit; direct Login owns only its own result | M/R | `router_refresh_test.dart: redirected push/replace keeps the typed caller result unbound at Login`, `redirected push/replace binds caller result only after Account commits`, `one typed request survives Login, MFA, and final Account admission`, `direct Login push owns its own typed route result`; 7 October Android/iOS public policy runtime tests deliver `Account result: approved` | PASS | Neither Login nor MFA declares Account's result type. |
| Redirected replacement settles the displaced top on its first successful redirect transaction without reviving it | M | `router_refresh_test.dart: redirected replacement settles the displaced top on first commit`, `redirected replace binds caller result only after Account commits` | PASS | None. |
| Abandonment waits for successful departure; native Back commit abandons, cancellation and failed competing navigation retain request | M/R | `router_refresh_test.dart: redirected push/replace native Back cancel retains caller result`, `redirected push/replace native Back commit abandons caller result`, `failed explicit navigation retains typed request; committed departure abandons it`, `permanent redirect dismissal abandons only the original request`; 7 October Android/iOS runtime tests deliver `Account result: none` after native Login removal | PASS | Android uses platform KEYCODE_BACK; iOS uses a public UIKit controller pop. |
| Retry policy error after redirect commit preserves Login and caller; later success may bind; final type mismatch fails before native preparation | M | `router_refresh_test.dart: retry policy error leaves typed request pending for a later refresh`, `retry policy failure retains Login and the original intent`, `redirected push/replace final type mismatch rejects before prepare`, `initial typed policy failure errors caller without preparing` | PASS | None. |
| Result binding precedes reentrant committed-route pop; duplicate/stale/late terminal paths cannot settle twice | M | `router_refresh_test.dart: typed request binds before reentrant committed-route pop`, `retirement abandons a typed request and late retry cannot bind`, `same-isolate session teardown abandons an unbound typed result`; `navigation_retirement_lease_test.dart: child Navigator retires before its parent native owner` | PASS | After binding, the intended real Route's ordinary `popped` Future remains the only result owner. |
| Refresh no-op identity, coalescing, source replacement, isolated scopes, explicit navigation supersession, and Zone reporting | M | `router_refresh_test.dart: null source and unchanged refresh retain route, State, result and native owner`, `later refresh and explicit navigation supersede awaited policy`, `source replacement transfers listener and retirement removes it`, `session replacement leaves only the new Navigator subscribed`, `independent Navigator scopes do not supersede each other`, `listener policy error reports once and retains committed route` | PASS | No real-host assertion is inferred from an injected-event test. |
| Third-party public RouterDriver participates in async resolution, staleness, redirect provenance, reevaluation and deferred typed result without private policy APIs | M plus public-package compile check | `router_mounted_test.dart: alternative public RouterDriver uses the mounted Navigator queue`; `router_refresh_test.dart: alternative RouterDriver binds the original typed result`; `router_redirected_intent_test.dart: redirected original go retries automatically after auth notification`; 53 `packages/natively` tests including public export/removed-continuation checks | PASS | No dedicated third-party-driver native launch is required by the accepted driver contract. |
| Production runtime presents real policy routes and typed results on both hosts, with native Back and reactive refresh | R | Android 16 API 36 emulator: `MountedNavigationRuntimeTest.publicRouterPolicyUsesNativePagesAndRefresh` 1/1 passed 7 October; iPhone 17 Pro iOS 26.0 simulator: `RunnerTests.testPublicRouterPolicyApplicationRuntime` 1/1 passed 7 October. Both use `navigation_policy_main.dart`, actual mounted host and real native pages. | PASS | These are runtime tests, not physical-device or held-swipe tests. |
| Direct nested destination admits an incoming page and terminal sheet under a guarded parent, with no provisional protected content | D/M/R | `router_policy_test.dart` and mounted transaction coverage; Android `publicRouterPolicyUsesNativePagesAndRefresh` and iOS `testPublicRouterPolicyApplicationRuntime` on `navigation_policy_main.dart`; UIKit `NavigationPageTests` 12/12. | PASS | The native adapters changed to accept this existing transaction shape; ABI did not change. |
| Retained Premium presenter remains interactive after Buy dismissal, including a same-session iOS hot restart while Buy is open | R | Android mounted policy runtime and CLI hot-restart tap-through below; iPhone 17 Pro iOS 26.0 `natively run` same-session tap-through: direct Home request, parent approval, sheet, hot restart, repeated request, sheet dismissal, retained `Open buy from premium` tap and reopened sheet. | PASS | iOS CLI reported `Restarted application in 64ms`; this is simulator runtime input, not a physical-device claim. |
| Genuine external gesture and physical-device proof | G/P, only where separately required | Retained Phase 14A iOS gesture/physical acceptance and Phase 14B native presentation acceptance remain their own evidence. ADR-0031 does not add an independent physical-device policy gesture requirement. | PASS (scope) | No new Phase 14D external held-gesture or physical-device claim is made. |

The provenance checks deliberately validate in order: mounted scope, exact
`NavigationTransactions` owner, retirement/session epoch, committed revision and
top lifetime/request generation, then the exact retained-anchor plus
redirect-suffix lifetime sequence. Legitimate Back, replacement and retirement
changes therefore usually fail an earlier authority check or terminate the
pending token before an isolated anchor-only branch is reachable. The
`NavigationTransactions._schedule` request validator repeats the check at
dequeue, before building a desired route or emitting native preparation. No
artificial public hook or second identity was introduced.

For active native Back, the exact ordering proved by the four new mounted tests
is: policy pending → FragmentManager/UIKit interaction active → policy may
resolve but cannot prepare a competing route → terminal cancel/commit and
release → request/anchor revalidation → cancellation may admit Account; commit
rejects stale work. These tests prove Dart/transaction ordering through injected
native events. The separate runtime tests prove actual host navigation and native
Back after a committed redirect; they do not prove a held external gesture
overlapping policy resolution.

## Fresh verification and retained native evidence

On this worktree, `packages/natively_widgets` has **552 real tests passed, zero
failed**, including 70 in `router_refresh_test.dart`, 12 in
`router_policy_test.dart`, one in `router_redirected_intent_test.dart` and
two in `router_mounted_test.dart`. The canonical `packages/natively` suite
has **53 real tests passed, zero failed**. JSON test-runner loading events are
excluded from these counts. The focused tests are subsets of the 552, not
additional tests. Changed-scope `dart analyze --fatal-infos
packages/natively_widgets` and `packages/natively` passed.
`dart run tool/verify_architecture.dart` passed all 12 packages;
`dart run tool/verify_hygiene.dart` passed all five suites.
The complete `./tool/verify.sh` repository gate also passed on 7 October
after the unannotated-route correction.

The production runtime tests above were run after the 7 October deferred-result
implementation and are **retained fresh implementation evidence**. The broader
permanent gate's 6 October result is historical; affected native adapter paths
were reassessed and rerun in the focused 7 October closeout below.
The shared Dart changes since that gate add policy-only request validation to
reconcile/replaceTail and restructure `_insert`; ordinary imperative
`push`/`replace` still use null policy validation and the same build/settlement
path. At that earlier policy-only closeout, native page/presenter, modal, sheet,
gesture and ABI code had not changed. The later incoming page-plus-sheet repair
changed the existing iOS and Android native adapters, but not the ABI.
The affected routed page preparation, native Back, reactive retry and typed
result paths were rerun in the 7 October Android/iOS policy runtime tests.
The retained sheet/modal/gesture assertions do not enter the new policy
validator or deferred result request. The newly added closeout tests change
only Dart test files, so they do not invalidate those real-host results.
No further native production code or ABI change was made during the focused
verification closeout.

## Repository-wide required gate

`tool/verify.dart` defines the complete local verification pipeline and
`tool/verify.sh` invokes it. The CI validation job separately requires formatting,
fatal-info analysis, architecture/hygiene and tests. The
[Definition of Done](../DEFINITION_OF_DONE.md) requires applicable tests and
accurate supported-surface/architecture claims. A red mandatory formatting or
analysis step prevents a green repository-wide gate and therefore Phase 14D
completion, even when the policy-specific acceptance rows above pass.

Before the separately authorized 7 October verification repair,
`dart run tool/format.dart --check` exited 1 for exactly:

- `packages/natively_ffi/test/publication_recovery_wire_test.dart`
- `packages/natively_native_model/lib/src/navigation.dart`

The earlier `dart analyze --fatal-infos` exited 2 with exactly six diagnostics:

- warning `tool/flutter_navigation_oracle/test/navigator_test.dart:70:21`,
  `invalid_use_of_protected_member`;
- info `example/counter/lib/navigation_public_main.dart:36:17`,
  `avoid_print`;
- info `packages/natively_ffi/lib/natively_ffi.dart:37:1`,
  `directives_ordering`;
- info `packages/natively_ffi/test/publication_publish_wire_test.dart:87:13`,
  `prefer_const_constructors`;
- the same info at `91:17`;
- the same info at `93:30`.

At that point, `git diff --exit-code HEAD --` those six diagnostic files and the two
formatter files returned 0 on this checkout: their contents were unchanged from
`HEAD` under the same installed Dart 3.13.5 toolchain. This is direct
pre-existing-baseline evidence, without resetting or overwriting the owner's
worktree. The formatter also warns that the isolated Flutter oracle cannot
resolve `package:lints/recommended.yaml` from its analysis options; that
warning is distinct from the two formatting failures.

The separately authorized repair formatted those two files without changing
tokens, wire values, validation or assertions. In the four diagnostic files,
the Flutter oracle now reads its protected route property from its test route
subclass; the public example preserves its opt-in terminal benchmark marker
through `stdout.writeln`; the FFI barrel only reorders exports; and the wire
fixture uses constant construction without changing its bytes or assertions.
No navigation production code, ADR semantics, dependency pins or ABI changed.

Verification used the installed repository Dart 3.13.5 and the pinned Flutter
oracle 3.47.2 / Dart 3.13.2 (framework `d3b14c8769`). The oracle's normal
`flutter pub get --enforce-lockfile` passed without a lockfile change, but the
isolated package still cannot resolve the root `package:lints/recommended.yaml`
include during root formatting; its `pubspec.yaml` does not declare `lints`.
This warning is separate from the mandatory failure and was not suppressed or
addressed by changing dependencies.

The affected Flutter oracle test passed **2/2**; the two publication wire
fixtures passed **6/6**. `dart run tool/format.dart --check` passed, formatting
337 files with zero changes. `dart run tool/verify_architecture.dart` passed
12 packages, and `dart run tool/verify_hygiene.dart` passed all five suites.
The acceptance document's local link resolves and `git diff --check` passed.

The first complete `bash tool/verify.sh` run passed dependency resolution and
formatting, then stopped at strict static analysis (exit 1) on one further
`avoid_print` info in the untracked Phase 14D example
`example/counter/lib/navigation_policy_main.dart:20:13`. A separate
`dart analyze --fatal-infos` returned the same sole diagnostic. The project
owner then removed that print statement.

The complete pipeline was rerun on 7 October after that correction. Dependency
resolution, formatting, strict static analysis, module-boundary validation and
repository hygiene all **PASSED**. Root architecture tests then failed (exit 1)
for two independent reasons:

- All six `test/abi/cross_language_abi_test.dart` golden batches expect ABI
  version 3 (`4e41545603000000`), while the current encoder emits version 5
  (`4e41545605000000`). The remaining bytes shown by the focused test are
  unchanged. These fixtures were not updated under the narrow verification
  repair authorization.
- `test/native_integration/ios_vertical_slice_integration_test.dart` cannot
  construct `NativelyFfiBindings` because its loaded
  `native/ios/.build/arm64-apple-macosx/debug/libNativelyIos.dylib` lacks
  `natively_ios_navigation_epoch`. That library is dated 26 September, whereas
  the current host source defining the symbol is dated 5 October. The native
  test artifact was not rebuilt under this narrow repair.

The focused root test command reproduced these seven reported failures. The
pipeline stopped at root tests and did not run its conformance or package-test
stages. Retained Phase 14D native evidence above is unchanged. At that earlier
rerun, the gate was blocked by six ABI-v3 golden fixtures and one stale iOS
native test library. Phase 14D remains IN PROGRESS; Phase 14E remains NOT
STARTED.

### Narrow ABI-fixture and native test-build repair — 7 October 2026

The current mutation wire contract is ABI v5 in
[FFI_ABI.md](../FFI_ABI.md#abi-version) and accepted
[ADR-0027](../adr/0027-native-staging-and-publication-abi.md). Dart's
`nativelyWireAbiVersion`, the Swift wire decoder and the Android wire decoder
all require version 5. The six `test/abi/fixtures/golden_batches.json` entries
are current-version golden batches, not old-version rejection fixtures. Their
literal packet header, count, payload length, opcode, field order and payload
bytes were checked independently. In each case **only byte offset 4** changed
from `03` to `05`; offsets 0–3 and 5 onward are unchanged. The fixture metadata
and the directly related Swift current-version literals were updated to v5.
The Swift version-99 rejection literal and Dart unsupported-version and
malformed-packet checks remain intact. No production encoder, decoder, wire
layout or ABI contract changed.

`dart test test/abi/cross_language_abi_test.dart
packages/natively_ffi/test/wire_encoder_decoder_test.dart` passed **27/27**
with the pinned Dart 3.13.2 toolchain; this includes all six golden cases and
the existing Dart version-rejection check. The Swift negative tests could not
run because the native package does not currently compile for macOS.

The prior root test selected the hard-coded
`native/ios/.build/arm64-apple-macosx/debug/libNativelyIos.dylib`, an arm64
macOS binary dated 26 September. It lacks the exported
`natively_ios_navigation_epoch` symbol, so `NativelyFfiBindings` cannot load
it. The current source declares that symbol with `@_cdecl` in
`NativelyIosHost.swift`, but `swift build --package-path native/ios` exits 1
before linking. The macOS compile encounters unguarded UIKit-only
`UIViewController` at lines 2400/2402 and `UITraitCollection` at lines
2617/2620. `swift build --package-path native/ios --show-bin-path` resolves to
`native/ios/.build/out/Products/Debug` with the installed Xcode toolchain;
there is no newly built dylib there. This is a source/target compilation
blocker, not merely a stale timestamp or missing export declaration. No stub,
optional symbol fallback, production host edit or skipped assertion was added.

The repository verifier now runs the normal Swift package build immediately
before root tests on macOS, obtains the build system's actual product directory,
and supplies its dylib path to the integration test. The test requires this
explicit path and cannot silently load the old artifact. No generated product
is tracked. Because the build fails, the rebuilt library's symbol, FFI binding
load and the native vertical-slice test remain **NOT VERIFIED**. This macOS
stub-host test is not UIKit Simulator or physical-device acceptance.

The complete prescribed command, `PATH=/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin:$PATH
bash tool/verify.sh`, exited **1**. Stage results:

| Stage | Result | Evidence |
| --- | --- | --- |
| Dependency resolution | PASS | `dart pub get` exit 0 |
| Formatting | PASS | `tool/format.dart --check` exit 0 |
| Fatal-info analysis | PASS | `dart analyze --fatal-infos` exit 0 |
| Module boundaries | PASS | validator exit 0 |
| Repository hygiene | PASS | validator exit 0 |
| macOS native test-library build | FAIL | `swift build --package-path native/ios` exit 1 on the four UIKit type errors above |
| Root architecture tests | NOT RUN in complete pipeline | native prerequisite failed |
| Conformance harness | NOT RUN in complete pipeline | native prerequisite failed |
| Package tests | NOT RUN in complete pipeline | native prerequisite failed |

Independent non-mutating checks found: all **18 other root test files passed
141/141**; conformance passed **103/103**; ten package suites passed from the
repository root (1,196 tests). The FFI package suite failed **69 passed / 3
failed** from the repository root because `publication_open_wire_test.dart`
reads `test/fixtures/publication_open_v5.hex` relative to its current working
directory. Running the same FFI package suite from `packages/natively_ffi`
passed **72/72**. The current verifier's package stage also invokes package
tests from the repository root, so this is a second known later-stage runner
failure once the native build is repaired. It was not changed under this narrow
authorization. Before the loader-path correction, the isolated native
integration test reproduced the old dylib's missing epoch symbol. The now-required
environment path prevents that artifact from being used in subsequent normal
verification.

Changed source files for this repair are the JSON goldens, Swift test literals,
the root native integration test's library selection and `tool/verify.dart`.
No production source, navigation semantics or ABI changed. No generated
artifact was refreshed because the build did not complete. Phase 14D remains
**IN PROGRESS**; Phase 14E remains **NOT STARTED**; Phase 14 overall remains
**IN PROGRESS**. Current repository-wide gate status: **BLOCKED — macOS Swift
test-library build fails on unguarded UIKit types; FFI package tests also fail
under the verifier's repository-root working directory**.

### Verification boundary repair and complete rerun — 7 October 2026

This section supersedes the two repository-verification blockers recorded above;
those earlier results remain as chronological evidence. It does **not** close
Phase 14D application acceptance.

The existing non-UIKit host remains responsible for the macOS FFI test library,
while the real iOS host retains its UIKit implementation. In
`native/ios/Sources/NativelyIos/NativelyIosHost.swift`, the
`UIViewController` presentation declaration/setter, `UITraitCollection`
drawable-evidence fields and their UIKit-only helpers are now enclosed by the
existing `canImport(UIKit)` boundary. Two UIKit-only cleanup references are
likewise conditional; shared publication-stage release remains in place. A
conditional CoreText import supplies the macOS text attribute declaration.
The non-UIKit publication capability result was not changed. This **is a native
source change**, but it changes target compilation rather than iOS navigation,
presentation, editing, lifecycle or transaction semantics. No fake UIKit types,
optional FFI symbol or ABI change was introduced.

The Swift test-only legacy fixture serializer now handles the publication
command cases exhaustively by rejecting their use as legacy fixtures. A separate
current-version navigation wire literal was corrected from v4 to the accepted
v5 header. The existing prior-version rejection test remains and passes. These
are test-source corrections; the production wire encoder and decoder are
unchanged.

`swift build --package-path native/ios` **PASSED**. The actual product path
returned by `swift build --package-path native/ios --show-bin-path` is
`native/ios/.build/out/Products/Debug`; its `libNativelyIos.dylib` is an
arm64 Mach-O dynamic library. `nm -gU` confirmed the exported
`_natively_ios_navigation_epoch` symbol. With
`NATIVELY_IOS_TEST_LIBRARY` set to that exact rebuilt dylib,
`NativelyFfiBindings` loaded and
`dart test test/native_integration/ios_vertical_slice_integration_test.dart`
**PASSED 5/5**. `swift test --package-path native/ios` **PASSED 74/74**,
including prior-version wire rejection. This is macOS host/FFI evidence.

The real UIKit target also compiled with `xcodebuild -scheme NativelyIos
-destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B'
build CODE_SIGNING_ALLOWED=NO` from `native/ios`: **BUILD SUCCEEDED** on the
existing iPhone 17 Pro simulator destination. This is a UIKit build check,
not an iOS runtime interaction test; no new runtime result is claimed here.

The package-test runner in `tool/verify.dart` now starts each package's
`dart test` subprocess with that package as its working directory. Root
architecture and conformance suites keep their repository-root working
directory. The runner retains the existing environment, toolchain, exit-code
and failure handling. The complete FFI suite passed **72/72** from
`packages/natively_ffi`, including the three fixture-reading cases that had
failed from the repository root.

The full prescribed command
`PATH=/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin:$PATH bash
tool/verify.sh` exited **0** in **56.83 seconds** and reported **ALL NATIVELY
CHECKS PASSED**. Every stage executed:

| Stage | Command selected by verifier | Result and count |
| --- | --- | --- |
| Dependency resolution | `dart pub get` | PASS; one resolution stage |
| Formatting | `dart run tool/format.dart --check` | PASS; one repository check |
| Strict static analysis | `dart analyze --fatal-infos` | PASS; one repository check |
| Module boundaries | `dart run tool/verify_architecture.dart` | PASS; one validation stage |
| Repository hygiene | `dart run tool/verify_hygiene.dart` | PASS; one validation stage |
| macOS native test library | `swift build --package-path native/ios` | PASS; one library build |
| Root architecture tests | `dart test` from the repository root with the rebuilt library path | PASS; per-test count not emitted by the successful verifier |
| Conformance harness | `dart test tool/conformance` | PASS; per-test count not emitted by the successful verifier |
| Package tests | `dart test` in each package directory | PASS; 11 of 11 package suites; per-suite counts not emitted by the successful verifier |

The separately run targeted suites give exact observed counts: native
vertical-slice **5/5**, Swift **74/74**, and FFI **72/72**. The successful
verifier reports stage results rather than per-test counts for its suppressed
successful suites; the earlier independent counts above are retained as earlier
evidence, not relabelled as counts from this complete run. Build products under
`.build` are generated, ignored artifacts; no generated library was added to
the tracked source changes.

### Unannotated `NativeRoute` typed-result correction — 7 October 2026

The project owner separately reported a failure when a route declaration
omits its generic type argument:

```dart
NativeRoute(
  path: '/account',
  guard: (state) => auth.signedIn ? null : '/login',
  builder: (context, state) => const _AccountPage(),
)

final result = await Navigator.of(context)
    .pushPath<_AccountResult>('/account');

Navigator.of(context).pop(_AccountResult.approved);
```

The declaration and resulting `NavigationPage` infer `Object?` in both inline
and separately declared authoring forms. Before the correction the focused
test failed at `NavigatorState._checkRequestedResultType` with "Requested
result type does not match route definition." The same check was reached by
the automatic redirected-intent retry. Both initial and retry admission now
accept a broad declaration with a typed caller; a concrete declared result
type retains its pre-native constraint. When a broad route's real result
settles, the existing private typed caller request forwards `null` or a value
compatible with the caller's `T`; an incompatible value errors the caller's
Future. The final redirected destination still binds only after its native
transaction commits. The public policy example uses the exact unannotated
Account declaration, typed `pushPath<_AccountResult>`, auth-only sign-in and
`pop(_AccountResult.approved)`.

Focused `router_refresh_test.dart` coverage now includes direct and automatic
redirected results, inline and separate declaration inference, named push,
path/name replacement, native Back null settlement before and after protected
admission, explicit broad `dynamic`/`Object?` versus concrete `void`, value
compatibility and independent typed occurrences with a no-op
refresh. The automatic retry test observed one Account guard call for initial
redirect and one for the refresh retry. The earlier duplicate error log could
represent the same mismatch delivered to both the pending caller Future and
the refresh Zone: `_retryResolved` failed the former and returned an error to
the latter. It did not establish two retry attempts by itself.

Fresh real-host result-path evidence: Android 16 API 36 `Pixel_9_Pro` emulator,
`./gradlew :app:connectedDebugAndroidTest -Ptarget=lib/navigation_policy_main.dart
-Pandroid.testInstrumentationRunnerArguments.class=com.natively.android.MountedNavigationRuntimeTest#publicRouterPolicyUsesNativePagesAndRefresh
-Pandroid.testInstrumentationRunnerArguments.publicRouterPolicy=true --console=plain`:
1 executed, 1 passed,
0 failed, 0 skipped. iPhone 17 Pro iOS 26.0 simulator,
`xcodebuild test -parallel-testing-enabled NO` targeting
`RunnerTests/RunnerTests/testPublicRouterPolicyApplicationRuntime`: 1 executed, 1 passed,
0 failed, 0 skipped. Both tests built the current unannotated example and
exercised Login native Back abandonment, auth-only sign-in, automatic Account
admission and approved typed result delivery. Xcode's first parallel runner
attempt failed before executing tests because CoreSimulator could not clone the
device; the same test passed against the already booted simulator with parallel
testing disabled. Phase 14D remains **IN PROGRESS** pending project-owner
completion approval.

### Nested child path and incoming native sheet — 7 October 2026

The owner reported two independent failures in the public policy example.
First, `NativeRoute(path: '/buy')` under `/premium` threw `Invalid route path`
while the Router compiled declarations. The child-path parser previously
required relative spelling. It now accepts either `buy` or `/buy` as the same
child segments and canonical `/premium/buy` route, retaining the parent path,
parameters, identity, policy chain, and ambiguity checks. A root declaration
still requires its leading slash, and invalid segments remain invalid. This
narrow public-authoring amendment is recorded in accepted ADR-0030.

Second, after spelling the child as `buy`, direct
`Navigator.of(context).pushPath('/premium/buy')` produced native `-20` on iOS
and Android. Policy correctly resolved the full `Home → Premium(page) →
Buy(sheet)` hierarchy, and the existing command carried the complete desired
configuration, presentation kinds, roots, and Buy's Premium presenter identity.
The failing command was native `prepare`: each platform's reconciliation
projection admitted incoming pages or a single overlay, but rejected an
incoming page followed by its sheet in one transaction. The relevant rejection
was iOS `ordinaryPush || incoming.isEmpty || incoming.allSatisfy(page)` and
Android `push || pop || incoming.all(page)`. The protocol did not lack data.

Both native adapters now admit a page-only incoming prefix with at most one
terminal overlay. Android stages the real incoming page and Material sheet,
then publishes them through the existing transaction; iOS pushes the real
presenter page and presents the sheet from that incoming controller. Neither
platform publishes an intermediate Dart stack or creates a second route owner.
The retained-presenter path keeps the already committed Premium presentation,
and sheet dismissal leaves its original controls active. The same projection
path has focused page-plus-modal and nested-page controls. Native source changed
on both platforms; the navigation ABI did not change.

The public example uses the exact child declaration `path: '/buy'` with
`presentation: .sheet`, a guarded `/premium` parent, and direct
`pushPath('/premium/buy')` from Home. The parent guard's unresolved Future
prevents preparation of either protected route; resolving it to `null` admits
the page and sheet. A redirect control confirms the nested destination does
not appear when the parent redirects. Unit coverage also checks relative and
slash-prefixed child equivalence, named generation, inherited parameters,
ambiguous siblings, invalid paths, incoming/retained presenter identity,
native dismissal, and preserved committed state on rejection/cancellation.

The cleaned Android production-runtime test on the existing Android 16 emulator
passed **1 executed, 1 passed, 0 failed, 0 skipped**. It exercised direct
incoming page-plus-sheet navigation, programmatic dismissal, a real Premium
button to reopen the sheet, native dismissal, and the existing Account policy
result path. A separate `natively run -t lib/navigation_policy_main.dart
-d emulator-5554` session freshly launched the same example: direct Home
request showed the real Buy sheet after approval; Dismiss buy revealed Premium;
its Open buy button reopened the sheet. Hot restart completed in 186 ms from
the open sheet, reset to Home, and the same direct request, native Back
dismissal, and retained Premium button worked again. Android UI hierarchy dumps
showed the expected sheet controls while open and the Premium controls after
dismissal.

On the existing iPhone 17 Pro iOS 26.0 simulator, the cleaned
`RunnerTests.testPublicRouterPolicyApplicationRuntime` fresh-launch test passed
**1 executed, 1 passed, 0 failed, 0 skipped**. It built the current public
example and exercised direct incoming sheet presentation, dismissal, retained
Premium input/reopening, and the Account policy result path. A separate
`natively run -t lib/navigation_policy_main.dart` session launched the same
source and its hot restart reported `Restarted application in 83ms`; a
post-restart screenshot showed Policy home. Simulator input tooling did not
permit a post-restart automated tap-through in that attached CLI session, so
the iOS post-restart nested-sheet interaction is **not claimed** from that run.
The fresh-launch UI test and native projection regressions are the interaction
evidence for iOS.

The complete prescribed `tool/verify.sh` gate passed all stages in 60.26 s,
including strict analysis, formatting, architecture, hygiene, root and
conformance tests, native macOS build, and all 11 package suites. Phase 14D
remains **IN PROGRESS**; Phase 14E remains **NOT STARTED**.

The Android JVM native-navigation suite passed **44 tests, 0 failures, 0
skipped** (`NativelyPageNavigationTest`). The UIKit production source compiled
and the real iOS application test above passed. A separate attempt to run the
Swift package's UIKit `NavigationPageTests` directly with `xcodebuild test`
could not execute any tests because unrelated legacy cases in
`NativelyIosTests.swift` fail to compile for iOS (assignments to read-only
UIKit properties and references to unavailable text/scroll test helpers).
`swift test --filter NavigationPageTests` on macOS also selected zero tests
because that file is UIKit-only. Neither attempt is counted as a passing UIKit
unit suite; the direct UIKit projection case remained covered by the passing
real application test at the time. The subsequent test-only fixture repair and
successful UIKit unit run supersede this limitation below.

### Focused nested-child and incoming-presentation verification closeout — 7 October 2026

The same `natively run -t lib/navigation_policy_main.dart` iPhone 17 Pro
iOS 26.0 simulator session completed the previously missing post-restart input
sequence. From Home, a direct `/premium/buy` request waited on the parent
guard; approval presented Premium and its native Buy sheet. With the sheet
open, CLI hot restart acknowledged `Restarted application in 64ms` and
returned to Policy home. In that restarted app, the direct request and approval
again presented the sheet. Tapping `Dismiss buy` revealed Premium; tapping its
retained `Open buy from premium` control reopened the sheet; dismissal and
`Pop premium` returned Home. These were real simulator UI taps in the attached
production CLI session, not direct Dart callback invocation.

The UIKit-only fixture errors in `NativelyIosTests.swift` were repaired without
changing production code: UIKit safe-area values now use a fixture view, text
editing helpers call the native editing/delegate APIs, and macOS-only stub
assertions remain conditional. On the existing iPhone 17 Pro simulator,
`NavigationPageTests` executed **12 tests, 0 failures, 0 skips**. The macOS
Swift package suite executed **74 tests, 0 failures, 0 skips**; its stub tests
remain active there. Android `NativelyPageNavigationTest` executed **44 tests,
0 failures, 0 skips**.

The permanent Phase 14 native gate was reassessed against both changed native
adapters. On the Android 16 API 36 Pixel_9_Pro emulator, mounted first-route
push/pop ran **1/1**, page drawability and predictive cancellation/commit
**2/2**, Material sheet presenter, drag dismissal and predictive
cancellation/commit **3/3**, full-screen modal presentation **1/1**, modal
push/pop retirement **2/2**, and nested child-before-parent retirement
**1/1**. Each run used its matching application fixture; the initial
`firstRoutePushPop` attempt against `navigation_public_main.dart` did not match
that test's expected `Pop details` control, and the corrected
`navigation_runtime_main.dart` run passed. All counted Android runs reported
zero failures and zero skips. The mounted public policy test above separately
proves the newly admitted incoming page-plus-sheet path and retained presenter
interaction in the current public example.

On iOS, the existing iPhone 17 Pro simulator ran the public page runtime,
native modal runtime, native sheet runtime, sheet detent resize, nested
containment parent, and mounted nested retirement tests: **6 individually
executed tests, 0 failures, 0 skips**. The modal and sheet overlay tests were
run against their respective fixtures. The original combined sheet
overlay-plus-detent XCTest process passed the overlay test but timed out finding
its initial Home control in the second test. That failed run remains historical
evidence; the same-fixture lifecycle correction and passing both-order run are
recorded below. The UIKit `NavigationPageTests` above independently
exercise incoming page-with-terminal-sheet projection alongside page
replacement, invalid batch, native pop, and cancellation/failure cleanup.

The Android and iOS page/presenter, overlay, nested release, and ordinary
native Back paths were rerun because the native projection/presentation
adapters changed. Phase 14A's external held-gesture visual acceptance is
retained: the repair did not change the interactive gesture recognizer,
animator, or ownership boundary. These mounted and application-runtime tests
establish host behavior at their stated level; they do not claim a fresh
physical-device run. Phase 14D remains **IN PROGRESS** pending project-owner
completion approval; Phase 14E remains **NOT STARTED** and Phase 14 overall
remains **IN PROGRESS**.

The full `tool/verify.sh` repository pipeline passed again on this worktree in
**57.15 seconds**, including formatting, strict analysis, architecture,
hygiene, macOS native build, root and conformance tests, and all 11 package
suites. The acceptance record's relative Markdown links resolve, status
markers agree with the roadmap and Phase 14 task record, and
`git diff --check` passes. No commit or push was made.

### iOS sheet-test order correction — 7 October 2026

Both `testNativeOverlayApplicationRuntime` and
`testSheetContentTracksNativeDetentResize` use the same Debug Runner application
built with `FLUTTER_TARGET=lib/navigation_sheet_main.dart`, the same shared
`NativelyIosHost`, and the same scene/window and mounted Navigator. The overlay
test also supports `navigation_modal_main.dart`, but the detent test requires a
real sheet. They are valid together when built against the sheet fixture. The
failed combined invocation was not an incompatible-fixture run.

The exact failure was in test state assumptions. The overlay test dismissed its
sheet and returned to the retained Home route; the fixture's `_HomeState`
correctly changed the button from `Push details` to `Push again (done)` after
the route result settled. The detent test looked only for `Push details`, so it
timed out even though Home remained mounted. In the opposite order, the detent
test previously stopped after geometry assertions with its sheet still
presented, leaving the next test without a settled Home state. Neither test
created another Dart runtime or window, and the observed failure did not
establish a production navigation fault.

The test-only correction accepts either valid Home label while requiring one
native page and no presented overlay at each scenario's start. The detent
scenario now uses its existing `Pop details` control and waits for native sheet
dismissal, detail-node release, and the retained Home result before returning.
The overlay scenario already waited for those terminal conditions. Two
test-only sequence cases execute overlay then detent and detent then overlay in
the same XCTest process; each scenario presents and dismisses a sheet and the
second uses the retained Home control to push again. No production code,
navigation ABI, route ownership, or timeout changed; geometry and dismissal
assertions remain in place.

The supported combined invocation on the existing iPhone 17 Pro iOS 26.0
simulator is:

```sh
cd example/counter
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' \
  -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  '-only-testing:RunnerTests/RunnerTests/testNativeOverlayApplicationRuntime' \
  '-only-testing:RunnerTests/RunnerTests/testSheetContentTracksNativeDetentResize' \
  '-only-testing:RunnerTests/RunnerTests/testSheetSequenceDetentThenOverlay' \
  '-only-testing:RunnerTests/RunnerTests/testSheetSequenceOverlayThenDetent' \
  FLUTTER_TARGET=lib/navigation_sheet_main.dart CODE_SIGNING_ALLOWED=NO
```

Result: **4 tests executed, 4 passed, 0 failures, 0 skips** in one XCTest
process. The earlier combined invocation remains recorded as failed; it was
not relabelled. The overlay test also retained its modal-fixture coverage with:

```sh
cd example/counter
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' \
  -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  '-only-testing:RunnerTests/RunnerTests/testNativeOverlayApplicationRuntime' \
  FLUTTER_TARGET=lib/navigation_modal_main.dart CODE_SIGNING_ALLOWED=NO
```

Result: **1 executed, 1 passed, 0 failures, 0 skips**. After the test-source
change, the complete `tool/verify.sh` pipeline passed again in **56.97 seconds**.
The acceptance record's three relative links resolve, the Phase 14D/14E status
markers remain consistent, and `git diff --check` passes. The other Phase 14D
native and policy evidence above retains its recorded scope. No commit or push
was made. At that verification point, Phase 14D remained **IN PROGRESS** and
Phase 14E **NOT STARTED**.

### Project-owner completion approval — 7 October 2026

The project owner accepted the reconciled requirement-to-evidence matrix,
owner-requested API and behavior corrections, affected iOS and Android
verification, same-process iOS sheet-test ordering repair and passing complete
repository verification gate. Phase 14D is **COMPLETE**. Phase 14A, 14B and 14C
remain **COMPLETE**; Phase 14E is **NOT STARTED**; Phase 14 overall remains
**IN PROGRESS**. The admitted policy API remains **experimental**; this sign-off
adds no broader Flutter-equivalence or production-support claim.

The accepted contract retains nullable-string guards receiving
`NativeRouteState`, `Router.refreshListenable`, `reevaluateRoutes()`, automatic
original-intent retry and deferred typed-result binding. Unannotated
`NativeRoute` declarations admit typed path/name requests; nested child paths
accept equivalent `buy` and `/buy` spellings; a directly requested page may
include its terminal sheet or modal with a valid native presenter. Parent
guards, retained presenter input, native Back and lifecycle ownership remain
covered by the evidence matrix above.

The original failed combined XCTest invocation above remains historical failed
evidence. Its root cause was fixture state assumptions, corrected only in tests;
both valid execution orders passed in one XCTest process against the sheet
fixture, and the separate modal fixture passed. The earlier incoming
page-plus-overlay repair changed both native adapters; the final sheet-test
ordering repair changed only tests. The navigation ABI did not change. No
device or repository test was rerun for this documentation-only sign-off.
