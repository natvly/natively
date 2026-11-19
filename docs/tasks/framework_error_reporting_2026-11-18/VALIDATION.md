# Framework diagnostic validation

Verified on 18 November 2026 in the shared checkout. The native tests and
Flutter oracle independently exercise the relevant owners. The failure sets
below distinguish the diagnostic changes from concurrent Chat work. This
evidence is ready for independent review.

## Focused results

| Check | Observed result |
| --- | --- |
| Dart foundation, framework, layout, engine, runtime, FFI, measurement-service, observer, and navigation transaction/router tests | 847 passed. |
| Bootstrap error and recovery cases | 13 passed, including first Text measurement, initial and repeated app build, admission cleanup, recovery from commit and attachment faults, coalesced and reentrant app submission, first-frame environment and reassembly, pre-frame restart, and matched navigation rollback with and without failing metadata inspection. |
| Flutter host oracle | Five passed for build, layout, gesture, first app submission and repeated app submission from a Timer. Installed Flutter 3.47.6 ran the tests. The selected widget, rendering, gesture, and test-binding sources matched pinned Flutter 3.47.2. |
| iPhone 17 Pro Max simulator, iOS 26.4 (23E244) | `AdaptiveIconTests.testStandaloneSymbolWireMeasuresNaturalBoundsAndRejectsInvalidRequests`, `NavigationPageTests.testManagedChromePreparationRejectsProvisionalAndDuplicateOwnership`, `testFailedVisibleBarPushRestoresVisibleBar`, and `testMissingContentReadinessRestoresBeforeBeginAndReleasesAfterAcknowledgement` passed. The measurement case checks legacy bytes, UIKit's reason, short-buffer handling, and success. These cases preceded the Dart bootstrap timing amendment. |
| macOS Swift native fallback | 77 selected tests passed. |
| Android host and native build | 23 Robolectric `NativelyMeasurementHostTest` cases passed. Android NDK arm64 API 24 linked both measurement exports. |
| Android emulator-5556, arm64 API 37 | The real Dart, C, JNI, and Kotlin boundary carried framed button and negative progress exchange causes, with healthy fitting before and after. A fresh replay after the bootstrap amendment covered first and repeated `runApp`. |
| Scoped Dart analysis, architecture and hygiene | Changed diagnostic sources and focused tests passed scoped analysis. All 12 package boundaries and six hygiene suites passed. |

The complete `dart run tool/verify.dart` command stopped at formatting.
The same five paths failed at HEAD and in the current checkout

- `packages/natively_ffi/test/native_button_typography_test.dart`
- `packages/natively_widgets/test/list_view_shrink_wrap_test.dart`
- `packages/natively_widgets/test/navigation_presentation_root_test.dart`
- `packages/natively_widgets/test/unopened_same_slot_replacement_test.dart`
- `tool/src/ios_acceptance_selection.dart`

Other strict-analysis diagnostics outside the scoped source and tests remain.
The separate test sweep below continued past the repository formatting gate.

## Native evidence

On iOS, the new C entry point returned the same NATR bytes and status
as the legacy entry point. The rejected symbol record had status `-105`,
index `0`, kind `2`, and a bounded reason reading
“UIKit could not resolve the requested SF Symbol.” Short diagnostic storage
left the original measurement response intact. A successful symbol
measurement left the diagnostic length zero. These tests exercise a real
UIKit rejection. They do not reproduce the original toolbar attachment defect.

On Android, the disposable app used scheduled builds for two distinct
requests against a deliberately stale context. A healthy button fitted
`215.7948717948718 × 48.0` before and after the following reports.

| Preserved primary status | Native reason |
| --- | --- |
| `-104`, configured-button fitting, NATR v5 record 1 of 1 | Android button fitting uses a different measurement context than this request. |
| `-104`, progress indicator exchange, NATM v20, record 1 | Android progress fitting uses a different measurement context than this request. |

Each produced one framework diagnostic and one observer notification.
The deliberate app title was absent from output. The initial explicit
pre-amendment `runApp` control showed that the framework's synchronous rebuild
threw from the Timer callback into the VM's uncaught channel.

After the scheduling amendment, a fresh disposable app used real native
bindings to replay both `runApp` cases.

| Point | Observer notifications so far | Native registry views |
| --- | ---: | ---: |
| First `runApp` returned | 0 | 0 |
| First scheduled app build failed | 1 | 0 |
| Corrected app projected | 1 | 2 |
| Repeated `runApp` returned from the app Timer | 1 | 2 at the preceding sample |
| Repeated app hit Android's configured-button rejection | 2 | 2 |
| Corrected app projected again | 2 | 2 |

The first observer notification received the injected application exception
by identity. The second received `-104` and the native button-context reason.
Both reports had widget ancestry, and neither reached the VM uncaught logger.
Registry counts show that the existing native projection remained present.
The Dart fixture verifies exact native IDs, retained root, and retained
compatible State. The Android C debug view-pointer entry point does not expose
native Java object addresses, so the device replay makes no pointer-identity
claim.

Both disposable Android packages were uninstalled. The iOS result bundles,
derived build and Android test build products were removed after extraction.
No native validation process remained on either released device. The owner's
iOS 27 debug simulator was untouched. The amended Dart app lifecycle was
replayed on Android. The earlier UIKit checks independently validate the
measurement and navigation portions on iOS.

## Exception breakpoints

The VM Service was set to pause on `Unhandled` exceptions. The Flutter host
test for repeated `runApp` paused once at `BrokenBuild.build`, line 13, and
recovered. The active Natively code paused first at the rejected leaf's
original `createElement` call site. It subsequently stopped at propagation
in Element inflation and the dirty queue before the engine reported once.
Ordinary widget build stopped first in the widget's `build`; nested layout
stopped first in the leaf's `performLayout`. A transport failure stopped in
the engine's commit rethrow and its observer stack retained the transport
source.

| Scratch change | Result |
| --- | --- |
| Removed the inflation pragma | Lost the rejected leaf's original stop. |
| Removed the rebuild pragma | Lost the ordinary widget build's original stop. |
| Removed the engine flush pragma | Reduced repeat stops but lost the transport failure's only stop. |
| Replaced rethrows with `Error.throwWithStackTrace` | Preserved the first source in the rejected-leaf case and still stopped four times. |

Production keeps those boundaries. Flutter's reporting widget can consume
a failure and attach ErrorWidget in the catch. Natively's current abort
path must unwind incomplete reconciliation or layout and prevent native
projection. The scratch changes did not establish a way to remove repeated
pauses across this path while preserving all first-source stops. Android
logcat also truncated long stack output. The observer retains the complete
original stack object.

## Review disposition

The later ordinary publication rejection, retry correlation and SDK
source-attribution probe are recorded in
[Ordinary publication refill diagnostics](PROJECTION_DIAGNOSTICS.md).

- Finding 4 was fixed in the runtime contract, FFI contract and task report.
  Applications that collected managed errors through Dart Zone hooks must
  migrate that collection to the framework observer.
- Finding 5 was fixed in the mounted navigation owner. Failure association
  runs before optional description. The fixture with a throwing route name
  retains the original cause, skips repeated content preparation, rejects
  one acknowledgement deliberately, then verifies release and the next push.
- The unawaited test Future in finding 8 was fixed and the changed error
  sources pass scoped analysis. Other items in finding 8 belong to the
  concurrent Chat and Back controls work.
- Findings 1 and 6 were reconciled with the coordinating reviewer's actual
  delegated approvals. The proposals and ADR amendments name the approving
  role precisely. The owner did not review these drafts directly in this
  session. The rollback tests check only the bounded acknowledged recovery.
- Findings 2, 3 and 7 concern separate Chat, subtree and text composition
  work. This task did not change those components. The final shared test
  comparison includes the effects of changes by their owners.

## Diagnostic task files

### Preparation and deferred reveal follow-up

- `text_field_test.dart` passed all 65 cases. The new deferred reveal
  regression first failed because an unsuccessful scroll-host call memoized
  its geometry. It now verifies one observer report with the identical error
  and stack, no uncaught Zone delivery, retained focus, a successful fresh
  same-geometry retry, and deduplication after success. This is a Dart
  scroll-host fixture. Keyboard geometry and interaction were outside the run.
- The live UIKit layout fixture threw while preparing the destination and
  then made its Element layout getter unavailable to the diagnostic walk.
  Before the change, the failing layout ran four times. It now runs once
  across extra frames and two metric generations. The report retains the
  same error and stack and identifies the exact route from its registered
  presentation layout boundary. A rejected rollback ACK leaves the old
  snapshot intact, retry sends only the ACK, and native RELEASE lets the
  next healthy push settle. An ordinary app layout failure still recovers
  with corrected configuration.
- Eight bootstrap pre-begin cases passed. Android and staged UIKit both
  recover build and layout failures on fresh changed metrics. UIKit waits
  for the exact DRAWABLE and PUBLISHED revision before BEGIN. In the
  persistent case, rejected ABORT and OPEN commits and stale or duplicate
  publication evidence retain A and the failed Route. Explicit keyed
  replacement rejects the Route result with the original stack. A matching
  accepted successor OPEN or session reset disposes the Route once. A new
  failure after successor OPEN keeps the old projection and independently
  recovers on fresh metrics. Android
  retains its old projection and queued push until explicit reset, then
  prepares a healthy route in a new epoch.
- On an existing iOS 26.4 simulator, both cases in
  `StagedInitialPageSupersessionTests.swift` passed with an app-hosted
  foreground UIScene. Supersession removed the unready page root,
  Navigator controller and candidate before accepting OPEN at the same
  published baseline. Plain ABORT deferred release, rejected successor
  OPEN and held the stage until reset. The unhosted Swift Package test
  runner skipped both for lack of a foreground scene. The hosted run
  used the retained fixture verbatim with a disposable scene host.
- The local Android Robolectric probe accepted a writable, named pre-begin
  tail push. QUERY reported phase 0, RETIRE was rejected, and a raw
  FragmentManager pop restored the same prior Fragment and content parent.
  The incoming Fragment's view detached, but Natively retained registry
  ownership of both roots and emitted only FAULT (tag 6). This establishes
  the native ownership gap without adding an Android disposal or wire path.
  The probe did not use an Android emulator. See the
  [reviewed scope](PRE_BEGIN_RECOVERY_PROPOSAL.md) for the missing contract.
- 16 focused bootstrap tests and 34 engine tests passed. The engine range
  regression verifies blocked scoped layout cannot publish and a detached
  failed node cannot block a later scoped batch. The selected widget suites
  passed 220 cases with one existing failure, `ordinary retired A to fresh
  Navigator A sequence`, recorded previously at HEAD and before the
  diagnostic amendment. Scoped analysis and format passed, as did the
  architecture and hygiene checks. The repository-wide format check still
  reports the same five unrelated files. The two SDK checkouts were compared on
  `widgets/editable_text.dart` and `scheduler/binding.dart` with no diff
  between Flutter 3.47.2 and installed 3.47.6. The oracle executions reported
  above used 3.47.6. The TextField deferred reveal comparison uses these
  framework sources.
- The disposable iOS test app, derived builds, raw result bundles and Android
  JVM build products were removed after saving the compact results. No new
  simulator or emulator was created. Dart mounted and native host evidence
  exercise their respective layers independently.

### Source locations

- Canonical package and tests. `packages/natively/lib/natively.dart`,
  `packages/natively/lib/src/bootstrap.dart`, and
  `packages/natively/test/{bootstrap,build_error_runtime,ffi_measurement_service}_test.dart`.
- Foundation, framework, layout and engine. `packages/natively_foundation/lib/src/errors.dart`,
  `packages/natively_framework/lib/{natively_framework.dart,src/element.dart,src/scheduler.dart}`,
  `packages/natively_layout/lib/src/{layout_node,layout_owner}.dart`,
  `packages/natively_engine/lib/{natively_engine.dart,src/engine.dart,src/dirty_queue.dart}`
  and `packages/natively_runtime/lib/src/runtime_adapter.dart`.
- FFI. `packages/natively_ffi/lib/natively_ffi.dart`,
  `packages/natively_ffi/lib/src/transport/{bindings,ffi_event_bridge,ffi_lazy_range_bridge,ffi_measurement_transport}.dart`,
  `packages/natively_ffi/lib/src/wire/{measurement_protocol,measurement_decoder,protocol}.dart`,
  and FFI fixtures in `packages/natively_ffi/test/`
  `configured_button_measurement_wire_test.dart`, `lazy_range_bridge_test.dart`,
  `measurement_failure_diagnostic_test.dart`, `measurement_wire_test.dart`,
  `search_results_event_bridge_test.dart`, `static_app_bar_measurement_test.dart`,
  `text_paragraph_options_wire_test.dart`, and `trailing_paragraph_wire_test.dart`.
- Widgets. `packages/natively_widgets/lib/{natively_widgets.dart,src/native_control.dart,src/image.dart}`,
  `packages/natively_widgets/lib/src/navigation/{activity,mounted_host,navigator,transaction,transaction_commit}.dart`,
  and `packages/natively_widgets/test/{navigation_transaction,router_refresh}_test.dart`.
- Native. `native/ios/include/natively_ios.h`,
  `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`,
  `native/ios/Tests/NativelyIosTests/AdaptiveIconTests.swift`,
  `native/android/include/natively_android.h`,
  `native/android/src/main/cpp/natively_android_jni.cpp`,
  `native/android/src/main/kotlin/com/natively/android/{NativelyAndroidBridge,NativelyMeasurementHost}.kt`,
  and `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyMeasurementHostTest.kt`.
- Example observer fixtures. `examples/counter/lib/navigation_cold_policy_error_main.dart`
  and `examples/counter/lib/navigation_imperative_ingress_main.dart`.
- Contracts and evidence. ADRs 0008, 0012 and 0035, `docs/FFI_ABI.md`,
  `docs/RUNTIME_LIFECYCLE.md`, `docs/SUPPORTED_SURFACE.md`, and this task folder.

The inventory lists the task's contributions in shared files. Other working
tree changes remain with their respective owners.

## Named failure comparison

The same Dart test selection ran in a disposable archive of
`9f350b51281cc9c653cc0cdccbe5786542a6c394`, the pre-amendment shared
checkout, and the final shared checkout. Load failures count once.
An absent test had a different name or was outside the completed test
list. A failing name in both runs establishes persistence by name.
Concurrent Chat changes affect the widgets and root selections.

| Selection | HEAD pass/fail | Before `runApp` amendment pass/fail | Final pass/fail |
| --- | ---: | ---: | ---: |
| `packages/natively/test` | 76/64 | 104/59 | 127/42 |
| `packages/natively_widgets/test` | 1295/82 | 1308/81 | 1310/81 |
| `test/unit` | 35/1 | 37/1 | 38/0 |
| `test/mutation` | 10/10 | 11/9 | 11/9 |

### Changes against HEAD
**Newly failing names**

None.

**Resolved or replaced failure names**

- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) event bridge closes even when lifecycle hook removal fails (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failed native reset retains old tree until retry before new app (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during bridge rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during commit rolls back and permits fresh bootstrap (final absent).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during mount rolls back and permits fresh bootstrap (final absent).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during schedule rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during start rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) hot restart clears session and resets host (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) initial bootstrap creates engine, commits initial batch, and mounts content root (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) initial build failure disposes state before runtime start (final absent).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) native reset precedes Element disposal on session close (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) queued warm URI revalidates after cancelled (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) queued warm URI revalidates after rolledBack (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) repeated runApp call updates root element without creating duplicate engine or session (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) reset requires fresh epoch before disposal (unavailable=false) (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) reset requires fresh epoch before disposal (unavailable=true) (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) session close releases injected clipboard platform service (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation dynamic environment event updates session metrics without app restart (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation malformed environment transport payload is safely ignored (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation runtime environment update rejects zero viewport before mutating session state (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation unchanged environment snapshot does not trigger redundant flush (final success).
- `packages/natively/test/ffi_measurement_service_test.dart` — loading packages/natively/test/ffi_measurement_service_test.dart (final absent).
- `packages/natively_widgets/test/selectable_text_test.dart` — SelectableText Widget and Reconciliation Tests Ordinary Text creates UILabel and remains distinct from SelectableText (final absent).
- `test/mutation/scroll_mutation_minimality_test.dart` — Scroll Mutation Minimality user-driven scroll offset event causes 0 Dart rebuilds, 0 layouts, and 0 SET_FRAME mutations (final success).
- `test/unit/chat_example_identity_test.dart` — narrow body changes allocation while retaining the editing instance (final success).

### Changes against the pre-amendment checkout
**Newly failing names**

None.

**Resolved or replaced failure names**

- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) event bridge closes even when lifecycle hook removal fails (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during bridge rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during commit rolls back and permits fresh bootstrap (final absent).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during mount rolls back and permits fresh bootstrap (final absent).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during schedule rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) failure during start rolls back and permits fresh bootstrap (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) hot restart clears session and resets host (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) initial bootstrap creates engine, commits initial batch, and mounts content root (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) native reset precedes Element disposal on session close (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) repeated runApp call updates root element without creating duplicate engine or session (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) reset requires fresh epoch before disposal (unavailable=false) (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) reset requires fresh epoch before disposal (unavailable=true) (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively canonical bootstrap (runApp) session close releases injected clipboard platform service (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation dynamic environment event updates session metrics without app restart (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation malformed environment transport payload is safely ignored (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation runtime environment update rejects zero viewport before mutating session state (final success).
- `packages/natively/test/bootstrap_test.dart` — Natively environment bootstrap and dynamic propagation unchanged environment snapshot does not trigger redundant flush (final success).
- `test/unit/chat_example_boundaries_test.dart` — Chat flat menu stays within the public native menu owner (final success).

### All remaining names
#### `packages/natively/test`
- `bootstrap_test.dart`
  - Natively canonical bootstrap (runApp) failed bootstrap releases injected clipboard platform service (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) hot reload (reassemble) triggers framework rebuild and flush (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) hot reload retains cold ingress state and accepts a new warm URI (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) hot restart rejects old ingress callback and accepts new delivery (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) identical warm URL openings acknowledge twice without replay (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) invalid warm URI reports once and retains the committed page (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) mounted navigation first route and push/pop use application runtime (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) newer warm URI supersedes a queued warm URI (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) newer warm URI supersedes an asynchronous guarded URI (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) public Navigator scope, committed queries and typed results (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) query-only warm URI retains route State and native presenter (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) replayed warm envelope ID resolves only once (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) retired ingress root ignores late guarded URI result (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) warm URI abandons redirected typed caller only after settlement (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) warm URI waits for an accepted page transition (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) warm links retain a compatible parent State and presenter (HEAD and pre-amendment)
  - Natively canonical bootstrap (runApp) warm native URI reaches a public driver as canonical go (HEAD and pre-amendment)
  - Natively environment bootstrap and dynamic propagation full end-to-end environment update: native event -> Dart MediaQuery/Directionality -> SafeArea/Stack layout -> native frame mutation -> retained identity (HEAD and pre-amendment)
  - Natively environment bootstrap and dynamic propagation initial environment snapshot synchronously configures viewport and MediaQuery (HEAD and pre-amendment)
  - Natively environment bootstrap and dynamic propagation viewport change updates root constraints and marks geometry changed without recreating native root (HEAD and pre-amendment)
  - bootstrap publishes asynchronous search loading removal and result insertion on platform 1 (HEAD and pre-amendment)
  - bootstrap publishes asynchronous search loading removal and result insertion on platform 2 (HEAD and pre-amendment)
  - bootstrap publishes ordinary asynchronous loading removal and result insertion (HEAD and pre-amendment)
  - bootstrap publishes retained result exits during coupled loading removal on platform 1 (HEAD and pre-amendment)
  - bootstrap publishes retained result exits during coupled loading removal on platform 2 (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives coalesced reopening on platform 1 (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives coalesced reopening on platform 2 (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup OPEN on platform 1 repeated=false (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup OPEN on platform 1 repeated=true (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup OPEN on platform 2 repeated=false (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup OPEN on platform 2 repeated=true (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup STAGE on platform 1 repeated=false (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup STAGE on platform 1 repeated=true (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup STAGE on platform 2 repeated=false (HEAD and pre-amendment)
  - bootstrap results completed-close boundary survives reopening after cleanup STAGE on platform 2 repeated=true (HEAD and pre-amendment)
  - bootstrap retained results cleanup rejects until native retirement release on platform 1 (HEAD and pre-amendment)
  - bootstrap retained results cleanup rejects until native retirement release on platform 2 (HEAD and pre-amendment)
  - bootstrap retains the published projection when loading restarts before removal publishes on platform 1 (HEAD and pre-amendment)
  - bootstrap retains the published projection when loading restarts before removal publishes on platform 2 (HEAD and pre-amendment)
  - configured button context bootstrap legacy capability supports ordinary Text and generic Button, rejects configured type (HEAD and pre-amendment)
  - query builder async fixture publishes loading and current results on platform 1 (HEAD and pre-amendment)
  - query builder async fixture publishes loading and current results on platform 2 (HEAD and pre-amendment)

#### `packages/natively_widgets/test`
- `adaptive_icon_test.dart`
  - recorded native symbol metrics flow through real Dart leaf frames (HEAD and pre-amendment)
- `app_bar_composition_test.dart`
  - actual example count 9/10/100/removal/return retains State, image, root and action (HEAD and pre-amendment)
  - composed title replacement restores the ordinary native title on iOS (HEAD and pre-amendment)
  - managed iOS primary viewport extends under native chrome (HEAD and pre-amendment)
  - status removal/return, current callback, disabled/selected, styling and hidden retention (HEAD and pre-amendment)
- `app_bar_envelope_test.dart`
  - Android large title builds an envelope with a native-owned bar (HEAD and pre-amendment)
  - a changed status-bar inset updates the envelope in place (HEAD and pre-amendment)
  - body identity survives standard/expanded transitions on 1 (HEAD and pre-amendment)
  - body identity survives standard/expanded transitions on 2 (HEAD and pre-amendment)
  - medium and large keep the same envelope and bar identity (HEAD and pre-amendment)
  - standard Android titles and iOS keep their existing layouts (HEAD and pre-amendment)
  - standard defaults query native height; explicit height and clearing retain identity (HEAD and pre-amendment)
  - static fitting fails explicitly if parent cannot contain native content (HEAD and pre-amendment)
  - static fitting honors extra parent height without adding another inset (HEAD and pre-amendment)
  - static fitting uses hosted effective constraints and allocates body with one inset (HEAD and pre-amendment)
  - the keyboard shrinks the envelope, never the collapsed-bar offset (HEAD and pre-amendment)
- `app_bar_search_test.dart`
  - builder observes text only in local context and preserves identity (HEAD and pre-amendment)
  - cancelled dismissal preserves results and reversed opening releases without public activity (HEAD and pre-amendment)
  - completed release survives close and reopen coalesced before one rebuild (HEAD and pre-amendment)
  - content source admission rejects both and neither with assertions disabled (HEAD and pre-amendment)
  - controller commands require attachment and activity follows completed native state (HEAD and pre-amendment)
  - controller replacement and hidden configuration updates do not remount results (HEAD and pre-amendment)
  - controller replacement keeps node and transfers completed activity without callback (HEAD and pre-amendment)
  - default disposal releases on UIKit close and remounts with its query (HEAD and pre-amendment)
  - deliberate AppBar remount permits a fresh entry owner (HEAD and pre-amendment)
  - direct results receive no query-only invalidation (HEAD and pre-amendment)
  - entry defaults stay omitted and all explicit entries project independently (HEAD and pre-amendment)
  - entry requires independent capability; iOS field with appBar placement is admitted with headings (HEAD and pre-amendment)
  - icon placement updates and clearing preserve the owner across native activity phases (HEAD and pre-amendment)
  - malformed events cannot change editing or completed activity (HEAD and pre-amendment)
  - placement is explicit, independently negotiated and clears on retained search (HEAD and pre-amendment)
  - queued activity from a replaced controller is retired (HEAD and pre-amendment)
  - results can mount a real scrollable subtree after its environment arrives (HEAD and pre-amendment)
  - results lifecycle accepts only the exact binary event contract (HEAD and pre-amendment)
  - results require native presentation and dispose before fresh identical-bounds reopen (HEAD and pre-amendment)
  - retained close coalescing and controller replacement keep current State (HEAD and pre-amendment)
  - retained results reopen with UIKit-cleared query and the same State (HEAD and pre-amendment)
  - retained results resize without traversing native-owned search geometry (HEAD and pre-amendment)
  - retention freezes delivered query, resumes and cannot cancel release (HEAD and pre-amendment)
  - search bars follow ambient direction across title transitions (HEAD and pre-amendment)
  - submission uses only the current callback and removal does not echo (HEAD and pre-amendment)
  - titleless search bars track ambient direction with one search owner (HEAD and pre-amendment)
  - unequal entry rejects before search widget, callbacks or release state change (HEAD and pre-amendment)
  - user edits update value before current callback, programmatic updates do not echo (HEAD and pre-amendment)
- `circular_progress_test.dart`
  - passive action has status and no callback, button properties or events (HEAD and pre-amendment)
  - shared AppBar numeric status never fabricates a UIKit percentage (HEAD and pre-amendment)
- `container_widget_test.dart`
  - Container Widget Composition and Sizing Container -> Padding -> Text Layout Regression Container with padding produces exact relative child frames (HEAD and pre-amendment)
- `flex_lifecycle_test.dart`
  - descendant replacement follows its keyed branch after reorder (HEAD and pre-amendment)
  - descendant replacement retains host membership, ownership and sibling horizontal=false (HEAD and pre-amendment)
  - descendant replacement retains host membership, ownership and sibling horizontal=true (HEAD and pre-amendment)
- `flex_widget_test.dart`
  - Flex, Row, Column Widgets Row and Column layout-only nodes are virtualized (0 NativeNodes) (HEAD and pre-amendment)
  - Flex, Row, Column Widgets reconciles and preserves keyed child identity across reordering in Row (HEAD and pre-amendment)
- `form_autofill_test.dart`
  - TextFormField and autofill TextFormField next and previous traverse eligible form editors (HEAD and pre-amendment)
  - TextFormField and autofill emits hints/group identity and retains native editor through validation (HEAD and pre-amendment)
- `icon_button_app_bar_test.dart`
  - failed AppBar recovers through measurement context (HEAD and pre-amendment)
  - failed AppBar recovers through subtree removal (HEAD and pre-amendment)
  - failed AppBar recovers through widget update (HEAD and pre-amendment)
  - failed AppBar reports once, withholds unrelated input and recovers (HEAD and pre-amendment)
  - iOS managed chrome leaves non-scroll media for explicit SafeArea (HEAD and pre-amendment)
  - large title rejects a nested scroll entering the lazy window (HEAD and pre-amendment)
  - lazy range shifts leave retained primary layout nodes clean (HEAD and pre-amendment)
  - review findings 2026-10-21 extracted AppBar uses the same managed-chrome ownership an extracted bar switching itself reclassifies the slot (HEAD and pre-amendment)
  - review findings 2026-10-21 extracted AppBar uses the same managed-chrome ownership chrome changes keep geometry and an extracted bar keeps its State (HEAD and pre-amendment)
  - review findings 2026-10-21 extracted AppBar uses the same managed-chrome ownership non-scroll body with explicit SafeArea, behind=false (HEAD and pre-amendment)
  - review findings 2026-10-21 extracted AppBar uses the same managed-chrome ownership non-scroll body with explicit SafeArea, behind=true (HEAD and pre-amendment)
- `ios_prepublication_sequence_test.dart`
  - ordinary retired A to fresh Navigator A sequence (HEAD and pre-amendment)
- `native_controls_test.dart`
  - measured text under unchanged tight geometry materializes only itself (HEAD and pre-amendment)
  - retained plain Text scale cycle in Column keeps measurement and frames aligned (HEAD and pre-amendment)
  - retained plain Text scale cycle in ListView keeps measurement and frames aligned (HEAD and pre-amendment)
  - retained rich Text scale cycle in Column keeps measurement and frames aligned (HEAD and pre-amendment)
  - retained rich Text scale cycle in ListView keeps measurement and frames aligned (HEAD and pre-amendment)
- `native_theme_test.dart`
  - builder colour deltas preserve identity, geometry and measurement; metrics remeasure (HEAD and pre-amendment)
- `scaffold_floating_action_test.dart`
  - floating typography remeasures and repositions; colour only does not (HEAD and pre-amendment)
- `scaffold_rejected_build_test.dart`
  - a rejected Scaffold body build keeps reporting its cause and recovers: 1 (HEAD and pre-amendment)
  - a rejected Scaffold body build keeps reporting its cause and recovers: 2 (HEAD and pre-amendment)
- `scaffold_test.dart`
  - Scaffold color updates do not measure text or emit frame changes (HEAD and pre-amendment)
  - bare Text and explicit SafeArea match pinned child-height oracle (HEAD and pre-amendment)
- `stack_lifecycle_test.dart`
  - Stack and Positioned Lifecycle & Reconciliation descendant rebuild inside Stack preserves host membership and updates parent data (HEAD and pre-amendment)
  - Stack and Positioned Lifecycle & Reconciliation reconciles and preserves keyed child identity across reordering in Stack (HEAD and pre-amendment)
- `stack_widget_test.dart`
  - Stack and Positioned Widgets Stack and Positioned are virtualized (0 NativeNodes for containers) (HEAD and pre-amendment)
- `text_input_formatting_sync_test.dart`
  - replacement editor never inherits observations from old native lifetime (HEAD and pre-amendment)

#### `test/unit`

#### `test/mutation`
- `flex_mutation_minimality_test.dart`
  - Flex Mutation Minimality changing MainAxisAlignment emits SetFrameMutation only; 0 create/delete (HEAD and pre-amendment)
  - Flex Mutation Minimality child geometry invalidation expands to Flex relayout boundary siblings (HEAD and pre-amendment)
- `rich_text_mutation_minimality_test.dart`
  - Rich Text Mutation Minimality Text.rich to plain Text replaces one text property in place (HEAD and pre-amendment)
  - Rich Text Mutation Minimality plain Text to Text.rich replaces one text property in place (HEAD and pre-amendment)
- `stack_mutation_minimality_test.dart`
  - Stack Mutation Minimality StackFit update relayouts affected children while preserving native identities (HEAD and pre-amendment)
  - Stack Mutation Minimality local positioned movement (left: 10 -> 20) emits 1 SetFrameMutation, 0 create/delete, preserves identity (HEAD and pre-amendment)
  - Stack Mutation Minimality positioned size update (width: 100 -> 120) emits SetFrameMutation only for affected child (HEAD and pre-amendment)
  - Stack Mutation Minimality render-only child property update (Text color) triggers 0 Stack relayout and 0 frame mutations (HEAD and pre-amendment)
  - Stack Mutation Minimality text metric update inside Stack triggers native measurement and relayouts Stack (HEAD and pre-amendment)

