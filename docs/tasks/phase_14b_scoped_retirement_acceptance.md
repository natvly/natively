# Phase 14B — ADR-0025 scoped Navigator retirement acceptance

**Status: COMPLETE. Project-owner sign-off granted: 2026-10-05.**
The technical gates passed on the accepted worktree. This is the ADR-0025 gate
and Phase 14B technical exit audit. Phase 14C has not started.
The current Android page-forward blank-traversal and sheet black-backdrop
correctness findings are **PASS** at the production mounted and example-app
levels recorded in the final section below. The wider Android page-motion
policy remains open but is not a Phase 14B exit blocker. The final stale-event
matrix below supersedes historical OPEN notes for its three temporal rows.

The implementation originally extended the ABI 4 navigation command/event stream
with `retireNavigator` (action 6) and `navigatorReleased` (event 8). Dart removes
the Navigator from the committed Element tree immediately and retains its
native-owned route branch until exact terminal release proof. Android now uses
one owner Fragment and child FragmentManager per Navigator; iOS continues to
use the existing contained navigation controller. Retirement is a lifecycle
request, not a route transaction and does not advance the route revision.
The current matched Dart, iOS and Android hosts use ABI v5; the ABI 4 account
below is historical implementation evidence for this lifecycle command.

Physical-device acceptance runs launch the example with
`--natively-acceptance-keep-awake`, which makes the app disable its iOS idle
timer while that test process is active. The project owner is not expected to
keep unlocking the device during a running test. The flag is opt-in and does
not change ordinary application power behavior.

## Evidence obtained

This is the authoritative ADR-0025 gate matrix. `PASS` means the named
evidence exercised the stated behavior; a nearby `OPEN` row is not closed by
that pass. Historical results below remain valid for their stated scope but
are not substitutes for active native interaction evidence.

| ADR-0025 requirement | Status | Platform and evidence |
| --- | --- | --- |
| Immediate logical removal, disabled old actions, never-committed failure, committed null results, exact release set, release-before-disposal, duplicate/fault handling | PASS | Dart unit: `packages/natively_widgets/test/navigation_transaction_test.dart` and `navigation_retirement_lease_test.dart`. On 3 October `dart test test/navigation_retirement_lease_test.dart` from `packages/natively_widgets` passed five tests. The nested-route case now counts child and parent `Route.dispose()` calls and disposal of a focused route `TextField` State: zero while their native branches are leased, one after each exact release, and still one after duplicate terminal events. This proves Dart ordering against delivered terminal evidence; the real native terminal paths are recorded separately below. |
| Pre-native local retirement and descendant-first Element lease ordering | PASS | Dart unit: same focused tests (prior run). Native descendant-first parent release remains separately open below. |
| Committed page retirement | PASS | iOS production Swift adapter on iOS 26.0 iPhone 17 Pro Max; Android API 36 Robolectric adapter (prior targeted runs). |
| Idle committed modal and sheet retirement | PASS | iOS 26.0 iPhone 17 Pro, debug, scene-backed `RunnerTests.testScopedRetirementDismissesCommittedModalInScene` and `testScopedRetirementDismissesCommittedSheetInScene`, one test each, zero failures; Android Robolectric adapter (prior runs). |
| iOS retirement during active programmatic page push/pop | PASS | iOS 26.0 iPhone 17 Pro simulator, debug, scene-backed `RunnerTests.testScopedRetirementWaitsForProgrammaticPagePushInScene` and `testScopedRetirementWaitsForProgrammaticPagePopInScene`, each passed. Both observed a non-nil UIKit transition coordinator, rejected retirement while the accepted transaction was active, observed one native settlement, acknowledged it, and then observed one `navigatorReleased` with container and roots detached. The mounted runtime `RunnerTests.testMountedProgrammaticPageRetirementDisposesEachRouteOnce` then passed with `navigation_retirement_main.dart`: `Push A then retire` yielded `A result: null` and exactly one root/detail State disposal; a new A pushed detail, `Pop A then retire` yielded `done` and raised each disposal count to exactly two; B remained mounted. Result bundle: `Test-Runner-2026.10.03_09-23-39-+0100.xcresult` (one passed, zero failed). |
| iOS retirement during held interactive page cancel/commit | PASS | On 3 October, the existing iOS 26.0 iPhone 17 Pro simulator ran both opt-in `RunnerTests.testScopedRetirementWaitsForInteractivePageCancellationInScene` and `testScopedRetirementWaitsForInteractivePageCommitInScene` with externally delivered Maestro swipes; each targeted run passed. They observed UIKit's interactive coordinator, rejection of retirement while native Back remained active, one cancel or commit outcome, one native settlement, acknowledgement, one `navigatorReleased`, and owner/root detachment. On the physical iPhone 14 Pro Max running iOS 27.0.1, signed `ControlTests.testNativelyPhysicalHeldScopedRetirementCancelAndCommit` passed against mounted `navigation_retirement_main.dart` using the corrected production no-chrome fallback. XCUITest began each edge drag about 1.5 seconds after scheduling retirement and held it for 20 seconds across the fixture's 16-second timer. For both cancellation and completion, it asserted zero mounted A route State disposals while the native branch was leased, exactly one root and detail State disposal after terminal release, A's `null` result, B's continued operation, and a subsequent B push/pop result of `done`. The app's acceptance-only launch flag disabled its idle timer throughout the test. Result bundle: `/tmp/natively-adr25-ios27-held-retire-materializer-fix.xcresult` (one passed, zero failed). A prior disposal-instrumented run exposed an incremental materialization exception on the detached leased branch; the focused red/green `navigation_retirement_lease_test.dart` regression and production fix now freeze that branch's frame/property/event snapshot until release. The earlier physical runs are superseded by this instrumented pass. |
| iOS retirement during active modal/sheet dismissal | PASS for programmatic UIKit dismissal and mounted held sheet cancel/commit, including sibling and disposal assertions | The existing iOS 26.0 iPhone 17 Pro scene-backed modal/sheet tests each passed. On 4 October the same simulator ran `ControlTests.testNativelyHeldSheetDismissalCancellationDuringScopedRetirement` and `...CommitDuringScopedRetirement` against the mounted `navigation_sheet_retirement_main.dart` app; each passed (1 test, 0 failures). A 20-second held drag crossed the fixture’s 16-second scope-removal timer. Temporary opt-in native callback observation showed `presentationControllerWillDismiss` before retirement; cancellation settled with outcome 1 and the sheet still presented, whereas commit called `presentationControllerDidDismiss` and settled with outcome 0. On 5 October, `testNativelyHeldSheetCancellationRetainsSiblingAndDisposesOnce` and `testNativelyHeldSheetCommitRetainsSiblingAndDisposesOnce` each passed separately (one test, zero failures) against `navigation_sheet_retirement_sibling_main.dart`. The independent B host mounted after A's initial route committed. In each held-dismissal case, removal began during UIKit's interaction, neither A route State disposed in the 200 ms lease observation, and terminal completion produced one scoped release, exactly two route-release callbacks, one disposal of each A route State, and `Sheet result: null`. B then pushed and popped detail to `done` without changing A's release count. The earlier callback trace establishes UIKit terminal ordering; the mounted tests establish the exact runtime result, disposal and sibling behavior. |
| Android retirement during active page push/pop and predictive cancel/commit | PASS | API 36 `emulator-5554`, debug, production nested runtime via `MountedNavigationRuntimeTest#scopedRetirementAfterPredictivePageCancellation` and `#scopedRetirementAfterPredictivePageCommit`, each one executed and passed with an external `adb shell input` gesture. FragmentManager emitted start and progress before child removal, then cancel or commit. Cancellation retained its native detail and uncommitted back stack at the terminal callback; retirement then removed the stack once. Commit settled once. Each path produced one `child:null`, released the child owner, and then parent push/pop yielded `parent:done`. On the mounted sibling fixture, `#scopedRetirementAfterProgrammaticPagePush` and `#scopedRetirementAfterProgrammaticPagePop` each passed (one test, zero failures): a public AndroidX `Slide` transition listener recorded start before A's logical removal and no end at that moment. The native A owner subsequently released exactly once; A settled `null` after push or `done` after pop; B retained its native owner and completed a subsequent push/pop with `done`. See the predictive input method below. |
| Android retirement during active full-screen modal and Material drag/outside/accessibility/predictive dismissal | PASS for the exercised paths | API 36 Pixel 9 Pro emulator, debug, production `MountedNavigationRuntimeTest#scopedRetirementDuringFullScreenModalPush` and `#scopedRetirementDuringFullScreenModalPop` each passed separately (one executed, zero failed, zero skipped) with `lib/navigation_modal_retirement_main.dart`. A listener on the public AndroidX Fragment `Slide` transition triggered unrelated logical scope removal at transition start. In both runs the Element tree removed the Navigator before transition end; its native owner and one `navigatorReleased` followed only after terminal end. Push settled the unresolved result to `null`; pop settled the accepted result to `done`; the application root stayed identical. Material `#scopedRetirementWaitsForMaterialSheetDrag`, `#scopedRetirementWaitsForMaterialOutsideTap`, `#scopedRetirementWaitsForMaterialAccessibilityDismissal`, `#scopedRetirementWaitsForMaterialPredictiveCommit` and `#scopedRetirementWaitsForMaterialPredictiveCancellation` passed separately (one executed, zero failed or skipped each) with `lib/navigation_sheet_retirement_main.dart`. Drag used real external touchscreen input to enter public Material `STATE_DRAGGING`; outside injected real touch input into the native scrim; accessibility invoked public `ACTION_DISMISS`; predictive commit and cancel used external system-back gestures. The fresh 5 October cancellation check observed Material's cancellation callback while the same sheet wrapper and both roots remained attached, with no early release. Retirement then converged on `STATE_HIDDEN`, one release and a `null` result. The commit path was rerun after the shared test refactor and again passed. No transform/pixel inference is used. |
| `FragmentManager.isStateSaved` legal deferral | PASS | Android Robolectric `NativelyPageNavigationTest` saved-state regression (prior run); no later Android adapter change invalidates this path. |
| Application-facing sibling removal and result isolation | PASS | Android API 36 emulator, profile, `natively run -d emulator-5554 -t lib/navigation_retirement_main.dart --profile` on 2 October: UI-tree-confirmed A/B detail pushes, Remove A -> `A result: null` with B still on detail, one Pop B -> `B result: done`, Recreate A -> `Push A detail`. iOS 26.0 iPhone 17 Pro, debug, `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/navigation_retirement_main.dart` on 2 October: Simulator accessibility tree confirmed A/B detail pushes, Remove A -> `A result: null` with B detail retained, one Pop B -> `B result: done`. |
| Sibling focus/editing/native-instance isolation | PASS | Android API 36 emulator, profile `natively run` fixture: B detail editor retained text `B retainedXYZ`, `focused=true` and identical bounds before and after timed A retirement. iOS 26.0 iPhone 17 Pro simulator, debug `natively run`: B detail remained focused and editable after A retired, then one Pop B completed `B result: done`. Scene-backed debug `RunnerTests.testMountedSiblingRetirementKeepsNativeEditorAndOwner` passed on the same simulator (one test, zero failures): B's exact UIKit controller and `NativelyTextField` instances, editor native ID, first-responder status, text and application root remained identical through A's single native release; B then popped to `done`. The leased snapshot regression asserts A/B order and no `MoveChild` for B. A focused Robolectric adapter test retains B's native editor instance and focus. |
| Nested runtime child-only retirement | PASS | Android API 36 emulator, profile, `natively run -d emulator-5554 -t lib/navigation_nested_retirement_main.dart --profile`; iOS 26.0 iPhone 17 Pro simulator, debug, `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/navigation_nested_retirement_main.dart`. On each platform, pushing child detail then removing the child settled its result to `null`; the parent then pushed and popped detail, settling `done`. |
| Parent-subtree retirement with pending child and parent results | PASS | On both mounted runtimes, child and parent details were pending when the parent subtree was removed. Both results settled once to `null` and the visible settlement order was `child:null, parent:null`; recreating the parent succeeded. Android API 36 emulator debug `MountedNavigationRuntimeTest#nestedParentRetirementReleasesChildBeforeParentThroughRuntime` passed (one executed): an observer on the production event dispatcher recorded exactly two `navigatorReleased` events, child Navigator ID then parent Navigator ID, after their owners detached; both new owners mounted on recreation. iOS 26.0 iPhone 17 Pro simulator debug `RunnerTests.testMountedNestedParentRetiresChildNativeOwnerFirst` passed (one executed, zero failures) with `FLUTTER_TARGET` set to `lib/navigation_nested_retirement_main.dart`, exact simulator UDID, and `-parallel-testing-enabled NO`: a forwarding observer on the production runtime event stream recorded exactly child then parent `navigatorReleased`; both controllers detached, and fresh owners mounted under the identical application root. |
| Recreate before old terminal completion and wrong ID/epoch/duplicate replay | PASS for mounted Android and iOS old/new overlap, Dart lease identity and the final native temporal rows | On 4 October the iOS 26.0 iPhone 17 Pro scene-backed `RunnerTests.testMountedRetirementRecreatesAWhileOldOwnerIsHeld` passed (1 test, 0 failures). It observed the old A owner still in a live UIKit push with no release event, created replacement A before old release, and held three distinct native owners (old A, new A, B) concurrently. Old A alone released once; its root/detail State each disposed once and its result became `null`. Replacement A and B kept distinct owners and each pushed/popped detail to `done`. Prior Android API 36 mounted overlap and Dart wrong-ID/epoch/duplicate lease checks remain valid. The final focus/input, sheet terminal and Back terminal proofs are recorded in the 5 October closeout below. |
| Stale tap/focus/route/overlay/back events cannot regain retired authority | PASS for the recorded native and Dart cases | The 3 October leased-child press test accepts only the pre-retirement press. Dart lease/transaction regressions reject retired focus gain, edit, submit, metrics and route authority while permitting native terminal cleanup. The final 5 October overlap section records real UIKit editor input, sheet terminal and interactive Back terminal after A2 mounted with B live. Each old owner releases once; A2/B retain independent authority. |
| Focused editor terminal cleanup and sibling focus preservation | PASS for Dart editor disposal-once, mounted iOS and Android native ownership release, and sibling usability | Android and iOS sibling focus preservation passed in the profile/debug runtimes as above. In the iOS 26.0 iPhone 17 Pro debug `natively run` fixture, A detail's editor was focused and accepted `FOCUS`; after timed A removal, the A field and keyboard disappeared, the A result became `null`, and a recreated A plus B detail remained usable. The scene-backed `RunnerTests.testMountedFocusedRetiredEditorReleasesNativeOwnership` passed on that simulator: after one terminal `navigatorReleased` and owner detachment, A's exact editor was absent from the host registry, detached from its superview and window, no longer first responder, and had no node ID or host binding; B remained usable. An isolated UIKit control showed that even a plain focused/resigned/removed `UITextField` can remain ARC-retained on this simulator, so raw object deallocation is not used as a native ownership assertion. On Android API 36 Pixel 9 Pro emulator, `MountedNavigationRuntimeTest#retiringFocusedEditorReleasesExactNativeOwnership` passed on 5 October (one executed, zero failed or skipped). A real tap focused the exact mounted A `NativelyEditText`; after one A `navigatorReleased`, its registry entry and event binding were absent, its node ID and host binding were cleared, it was detached and unfocused, and a stale event was rejected. B retained its exact owner and could push, edit and pop detail to `done`. The earlier profile `natively run` observation also showed A's field removed and IME ownership cleared. The focused Dart lease test counted its State disposal: zero during the retained branch, exactly one after child terminal release, still one after duplicate release. |
| Hot reload keeps mounted Navigator lifetime and results | PASS | On the iOS 26.0 iPhone 17 Pro debug `natively run` session above, `r` reported `Reloaded 0 libraries` and the Simulator tree retained B root and `A result: null; B result: done`. On Android API 36 emulator, debug `natively run -d emulator-5554 -t lib/navigation_nested_retirement_main.dart`, a child detail was pushed, its button label was edited in the fixture, and `r` reported `Reloaded 1 of 183 libraries`; the visible detail label changed without returning to the root. Restoring the label and reloading retained detail; one Pop yielded `child:done`. The temporary edit was reverted. On 3 October, focused Dart `navigation_retirement_lease_test.dart` (five passed) additionally ran bootstrap's exact Element reassembly walk on two mounted, committed Navigators: both `NavigatorState` instances stayed identical, their native Navigator IDs stayed unchanged, and no `retireNavigator` command was emitted. The runtime run proves reload works through the CLI; the unit assertion isolates State/command identity. |
| Hot restart, old epoch invalidation, host destruction/reset supremacy | PASS for the Android pending-lease CLI restart and the earlier Dart, Android destruction, and iOS reset controls | With B detail mounted, the iOS debug session `R` reported restart success and the Simulator tree showed fresh `Remove A`, `Push A detail`, `Push B detail`, both results pending. On Android API 36 emulator, debug `natively run -d emulator-5554 -t lib/navigation_nested_retirement_main.dart`, `R` reported `Restarted application in 117ms`; after a previously completed `child:done`, the UI showed fresh `Parent: pending; child: pending` and a fresh child root, which could push detail again. On 3 October, `dart test test/bootstrap_test.dart --plain-name 'hot restart supersedes a pending scoped Navigator release'` passed from `packages/natively`: the old logical Navigator was gone but its native branch remained leased, whole-session restart disposed its old route once, an old `navigatorReleased` could not affect a fresh epoch, and the fresh initial route then committed. This exposed and fixed a Dart cleanup gap: root teardown now disposes routes still awaiting scoped release, while ordinary scoped retirement continues to wait for native proof. Android debug Robolectric `NativelyPageNavigationTest.hostDestructionSupersedesPendingScopedRetirement` passed (one test, zero failures): retirement was deferred while both FragmentManagers had saved state, then host destruction cleared the owner without a stray scoped terminal event. iOS 26.0 iPhone 17 Pro scene-backed debug `RunnerTests.testSessionResetSupersedesActiveScopedPageTransitionInScene` passed with the production adapter (one executed, zero failures): a live UIKit pop coordinator existed when `host.reset()` closed and detached the owner and both roots, and no late scoped release was emitted. Command: `xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:RunnerTests/RunnerTests/testSessionResetSupersedesActiveScopedPageTransitionInScene test` from `example/counter`. The historical Android CLI failure and passing rerun are recorded below. |
| No global reset/replay/root or sibling recreation, and no polling/per-frame traffic | PASS for scoped sibling mutation/identity and timed iOS normal-runtime idle traffic | Android B's focused editor and unchanged bounds survive A retirement. The focused Dart `navigation_retirement_lease_test.dart` compares the entire native tree snapshot before and during A's retained-branch removal: the root and B keep identical native IDs, and `NativeDiffer.diff` emits **no mutations at all**, including no `MoveChild` or full hierarchy replay. Its mutation consumer receives no new batches over 20 explicit idle engine flushes while a child scope is leased or over 20 more after final release. The API 36 mounted nested-parent test retains the identical application `rootView` before retirement, after both native owner releases, and after new parent/child owners mount. iOS scene-backed sibling retirement retains the identical B controller, editor and application root. On the iOS 26.0 iPhone 17 Pro simulator, `ControlTests.testNativelyTimedIdleRuntimeTraffic` passed against the normal mounted runtime: with A and B mounted, a 6002 ms interval recorded zero FFI commits and zero delivered non-diagnostic native events; after A's exact terminal release, a 6018 ms interval also recorded zero and zero. These intervals observe actual wall-clock runtime traffic without explicit flushes or production polling; they do not count native-only drawing or claim Android/physical-device idle coverage. |
| Shared layout/reconciliation regressions | PASS for the scoped shared native materialization matrix; the final old-native temporal callbacks also pass below | On 3 October, full `dart test` passed in `packages/natively_framework` (53 tests), `packages/natively_layout` (281), and `packages/natively_widgets` (433), including ordinary keyed reconciliation, layout and lease ordering. The final closeout matrix below reconciles mounted Android and iOS root, sibling, nested, editor, publication and geometry evidence. It does not substitute for a real old-A callback after A2 mounts. |
| ABI v4 mixed-host compatibility | PASS | The authoritative `docs/FFI_ABI.md` defines action 6/event 8 as an additive same-v4 capability. New Dart requires `natively_<platform>_supports_scoped_retirement() == 1` before host reset/mount. A missing capability fails the focused bootstrap unit test before reset or mutation (41 passed); native decoders reject unknown navigation tags deterministically. Android debug APK `:app:assembleDebug` built and exports the symbol for arm64; iOS debug `xcodebuild ... -destination id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -parallel-testing-enabled NO build` built and exports it. Matching Android profile and iOS debug `natively run` sessions launched. Older Dart/newer host uses unchanged v4 tags; event 8 is emitted only in response to action 6. An actual older binary/new Dart pairing was not run and is an evidence limit, not an additional accepted-ADR requirement. |
| No unintended public retirement API | PASS for current source and pinned-baseline audit | `Navigator.retire`, `releaseNative`, and `disposeNative` are absent; removal is framework Element lifecycle. `docs/tasks/phase_14_api_audit.md` now records ADMITTED/DEFERRED/NOT ADMITTED classifications for the affected Flutter 3.47.2 surface without admitting unrelated Navigator operations. Scoped-subtree disposal-once evidence remains open in its own row. |
| Phase 14A logical/native regressions | PASS for current public FormScreen page push/native pop and corrected iOS 27 gesture admission; OPEN overall | iOS 26.0 iPhone 17 Pro simulator, debug, `xcodebuild -workspace example/counter/ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testPublicNavigationApplicationRuntime test`: one scene-backed runtime test passed, zero failures. It pushed the actual FormScreen through the public Navigator, checked the native page stack and gesture admission, performed UIKit-origin pop, observed Home restoration and detail release, then pushed again. The separately selected manual-input swipe test skipped by design without real gesture input. After the no-chrome fallback selector correction, the public `natively run` FormScreen XCUITest passed on both the iOS 26.0 simulator and iOS 27.0.1 physical iPhone; physical iOS 27 FormScreen scroll, nested horizontal/vertical scroll, control and editor/selection priority checks also passed. See `phase_14a_ios_interactive_fallback_acceptance.md` for the exact tests and limits. Historical visual acceptance is unaffected and need not be repeated. |

On 3 October, an additional Android API 36 debug CLI run used
`natively run -d emulator-5554 -t lib/navigation_retirement_main.dart`.
Immediately after the fixture's `Push A then retire` action, `R` reported
`Restarted application in 324ms`; the fresh root showed both result labels as
pending, then a new B detail push/pop settled `B result: done`. The CLI remained
attached until explicitly quit. This proves fresh-session navigation after that
restart, but the run did not observe whether A's old native retirement lease was
still pending at the restart instant. It therefore does not close the pending
lease overlap row above.

The new capability is a same-ABI-v4 feature gate, not a version bump. Without
it, new Dart could pass the outer version check against an older v4 host and
receive a generic invalid-navigation error only when action 6 was sent. The
old host cannot emit event 8 spontaneously; old Dart on a new host remains
compatible because the old tags and layouts are unchanged. Both decoders
reject unknown action/event tags deterministically. New Dart now rejects a
missing or false capability before creating runtime native state, with a
specific rebuild error. This follows the existing same-version capability
pattern in ADR-0010 and does not change the accepted retirement ownership.

`natively run` startup is evidence that the matching host and Dart agree on
the handshake; it is not evidence for native retirement interactions. The iOS
simulator does not support profile mode: the profile launch attempt exited
before build, so the successful iOS runtime launch used debug mode.

| Check | Evidence |
| --- | --- |
| Dart retirement ordering, results, wrong release set and status replay | Focused `navigation_transaction_test.dart` and `navigation_retirement_lease_test.dart` passed. The native-root lease test covers descendant-first parent removal and sibling retention. |
| Android page/modal/sheet adapter retirement | `NativelyPageNavigationTest` and `NativelyAndroidHostTest` passed under Robolectric. A saved-state regression confirms no terminal proof while `FragmentManager.isStateSaved`, followed by release after resume. The focused `retiringOneNativeOwnerLeavesSiblingAbleToCommitAPage` test also passed: A's terminal proof is emitted once, and B's retained child FragmentManager commits a new page without replaying A's proof. |
| Android production child-manager predictive page Back | `MountedNavigationRuntimeTest#pagePredictiveCancellationAndCommitThroughRuntime` passed on the API 36 emulator with one executed, zero skipped instrumentation test. |
| Android production sheet and modal navigation | Targeted mounted sheet predictive and overlay push/pop instrumentation runs passed on the API 36 emulator. The sheet uses Material's approved back owner, not child-FragmentManager predictive callbacks. |
| iOS adapter page release | An isolated Swift package containing production iOS sources and `NavigationPageTests.swift` ran 11 earlier tests successfully. A new targeted test on the already-booted iOS 26.0 iPhone 17 Pro Max simulator passed with a committed page: the container and content root detached before one `navigatorReleased` proof, and a duplicate request replayed that proof. The empty-owner sibling test also covers native owner isolation. |
| iOS scene-backed modal and sheet retirement | Two new `RunnerTests` exercise the production adapter in a real `UIWindowScene`: each commits a page and an overlay, retires the Navigator, observes one terminal `navigatorReleased` after UIKit dismissal, and verifies container and both content roots detach. Both tests passed individually on the already-booted iOS 26.0 iPhone 17 Pro with `-parallel-testing-enabled NO`, one test and zero failures per run. |
| Application-facing subtree removal | `natively run -d emulator-5554 -t lib/navigation_retirement_main.dart --profile` exercised Navigator A detail, removal and null result, continued B push/pop, and recreation of A. |
| Android focused sibling preservation after A retirement | The same profile fixture was extended with a B detail `TextField` and timed A removal. `adb` UI tree before removal: `B retainedXYZ`, `focused=true`, `[265,2273][1015,2453]`; after removal: identical text, focus and bounds. Before the materializer correction, B was moved by `MoveChild` and focus became false; the earlier failure is superseded. `navigation_retirement_lease_test.dart` now proves leased A remains before B and the diff emits no B move. |
| iOS focused sibling preservation after A retirement | `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/navigation_retirement_main.dart` in debug mode on the already-booted iOS 26.0 iPhone 17 Pro. CUA/Simulator AX showed B detail `Editor focus: true` and `B retainedXYZ` before A's eight-second timed removal. After `Recreate A`/`A retired` appeared, B still showed focus true, accepted `Q` (`B retainedXYZQ`), and one Pop B settled `B result: done`. This is application runtime evidence for first-responder/editing usability, not proof of the exact UIKit view pointer. |
| iOS exact native sibling identity | `xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:RunnerTests/RunnerTests/testMountedSiblingRetirementKeepsNativeEditorAndOwner FLUTTER_TARGET=<absolute navigation_retirement_main.dart> test` from `example/counter`: iOS 26.0 iPhone 17 Pro, debug, one scene-backed mounted runtime test passed with zero failures. It observed one production `navigatorReleased` for A while B retained the exact same controller, native editor view and registry ID, first-responder status, entered text and application root. B then popped and settled `done`. |
| iOS pending-release recreation attempts (OPEN) | A scene-backed test attempted `Push A then retire` followed by immediate `Recreate A` on the same iOS 26.0 iPhone 17 Pro. The old owner had already emitted release before the UI exposed the replacement action, so the test did not exercise simultaneous old/new lifetimes. A second attempt pushed A and waited for a non-nil UIKit transition coordinator before removing it, but that mounted fixture did not expose one within 30 seconds. Neither attempt established the required overlap; both temporary tests were removed. These are fixture timing/observability limitations, not evidence of a production failure or a passing overlap. Dart lease identity and Android mounted overlap remain the evidence for this case until an iOS overlap can be driven. |
| iOS sibling after retirement | On the already-booted iOS 26.0 iPhone 17 Pro simulator, `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/navigation_retirement_main.dart` reproduced the no-reload failure: after A and B detail were pushed and A retired, UIKit called B's `willShow` with B's page stack unchanged. The iOS adapter incorrectly faulted B, so B's next pop preparation returned `-20`. After classifying the unchanged-stack callback as reappearance, the same runtime sequence completed: `A result: null`, then `B result: done` after one Pop B, with no native rejection. Hot reload then succeeded; after recreating A and repeating the A/B retirement path, B again popped to its root screen. A focused `NavigationPageTests` regression asserts that an unchanged `willShow` still admits the next pop preparation. The Swift package test command could not execute because the existing `NativelyIosTests.swift` test target has unrelated compile errors in text/scroll test helpers; the production host compiled and launched through `natively run`. |
| iOS active programmatic page transitions | `xcodebuild -workspace example/counter/ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testScopedRetirementWaitsForProgrammaticPagePushInScene -only-testing:RunnerTests/RunnerTests/testScopedRetirementWaitsForProgrammaticPagePopInScene test`: 2 scene-backed production-adapter tests passed, 0 failed. Each observed UIKit's live transition coordinator before settlement and no early retirement proof. After exactly one settlement and acknowledgement, retirement emitted exactly one terminal release; the controller and roots detached. In the iOS debug `natively run` fixture, `Push A then retire` yielded `A result: null` after the accepted push, and `Pop A then retire` yielded `A result: done` after the accepted pop. The temporary leased A content appeared during the UIKit transition and disappeared after release. |
| iOS interactive page transition overlap | On 3 October, `xcodebuild` targeted each of `RunnerTests.testScopedRetirementWaitsForInteractivePageCancellationInScene` and `testScopedRetirementWaitsForInteractivePageCommitInScene` separately on the existing iOS 26.0 iPhone 17 Pro simulator, with `-parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1`; each passed with zero failures. A checksum-verified Maestro 2.11.0 CLI delivered the external edge gesture to that exact simulator ID: cancellation from `4%, 50%` to `24%, 50%` over 1200 ms, commit from `4%, 50%` to `80%, 50%` over 600 ms. The cancellation test's first attempted swipe at `1%, 50%` produced no qualifying interaction; the passing second swipe began at 4%. The test asserts the active UIKit coordinator before retirement admission, the matching terminal outcome and single native release after acknowledgement. The temporary opt-in Simulator default was reset to false after both runs. |
| iOS active UIKit overlay dismissals | `xcodebuild -workspace example/counter/ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testScopedRetirementWaitsForModalDismissalInScene -only-testing:RunnerTests/RunnerTests/testScopedRetirementWaitsForSheetDismissalInScene test`: 2 scene-backed production-adapter tests passed, 0 failed. The modal and sheet dismissals both had a UIKit transition coordinator and refused retirement before terminal settlement/acknowledgement; each released its native scope once afterward. This test uses UIKit programmatic dismissals, not a held interactive sheet gesture. |
| Mounted nested Navigator containment | The first iOS `natively run` launch of the nested fixture exposed `UIViewControllerHierarchyInconsistency`: the child navigation controller was attached to the application root although its view was inside a route controller. The production adapter now selects the nearest controller in the container responder chain. The same iOS runtime then launched and completed child-only and parent-subtree flows without a containment crash. Scene-backed `RunnerTests.testNestedNavigatorUsesItsRouteAsUIKitContainmentParent` passed on the existing iOS 26.0 iPhone 17 Pro with `-parallel-testing-enabled NO` (1 test, 0 failures), asserting the nested controller's actual parent and container. The first version of this test entered child containment before the parent route appeared and failed with a UIKit appearance-transition error; waiting for the visible route corrected the harness. |
| Current public iOS page regression | The prior `testPublicNavigationApplicationRuntime` expected the removed `Pop details` button, while the current `navigation_public_main.dart` pushes `FormScreen`; its initial 30-second failure was a stale harness expectation, not a native push failure. The test now checks the visible FormScreen `Submit` control, native page count and gesture admission, UIKit-origin pop, Home retention, native release, and another push. The corrected `xcodebuild ... -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testPublicNavigationApplicationRuntime test` passed on the existing iPhone 17 Pro iOS 26.0 simulator in debug mode: 1 executed, 0 failed. The opt-in manual swipe test remained skipped because it had no real gesture input; it is not counted as a pass. |
| Android predictive input-harness limitation (superseded) | In-process `UiAutomation.injectInputEvent` rejected the first edge `ACTION_DOWN` in both the new nested test and the existing single-Navigator control. External `adb shell input` delivered real predictive callbacks and superseded that harness failure for the nested overlap tests. The test logs `READY predictive-<outcome> y=1428 width=1280`; during its 25-second observation window, the driver sends `adb shell input touchscreen swipe 1 1428 1000 1428 3000` for commit, or one shell sequence of `input touchscreen motionevent DOWN 1 1428`, MOVE to 300 and 700, MOVE back to 300 and 1, then UP at 1 for cancel. The exact Gradle target is `:app:connectedDebugAndroidTest --offline -Ptarget=<absolute navigation_nested_retirement_main.dart> -Pandroid.testInstrumentationRunnerArguments.class=com.natively.android.MountedNavigationRuntimeTest#<test-name> -Pandroid.testInstrumentationRunnerArguments.mountedRetirementPredictive=true`. The observed callbacks and passing tests, not the input command alone, establish the result. |
| Android real Material dismissal overlap | From `example/counter/android`, the targeted `./gradlew :app:connectedDebugAndroidTest --offline -Ptarget=<absolute navigation_sheet_retirement_main.dart> -Pandroid.testInstrumentationRunnerArguments.class=com.natively.android.MountedNavigationRuntimeTest#<test-name>` ran each test with its opt-in argument: `mountedSheetRetirementDrag=true` for drag, `mountedSheetRetirementDismissal=true` for outside/accessibility, or `mountedSheetRetirementPredictive=true` for predictive commit. All four passed separately on the API 36 emulator in debug mode (one executed, zero failed and zero skipped per run). For drag, a logcat watcher sent `adb shell input touchscreen swipe 640 752 640 2844 8000` as soon as the test logged `READY sheet-retirement-drag`; instrumentation observed public Material `STATE_DRAGGING`, then an unrelated app-state change removed the Navigator during the held drag. Outside used actual touch input above the sheet into the native scrim; accessibility invoked public `ACTION_DISMISS`. Both saw `STATE_SETTLING`, triggered logical removal there, and proved the sheet was still native-owned with no release before `STATE_HIDDEN`. For predictive commit, an external `adb shell input touchscreen swipe 1 1400 1000 1400 3000` drove system Back; the native sheet's interaction-start callback removed the Navigator before terminal hidden. Every path delivered one scoped release after `STATE_HIDDEN` and settled `null`. The first drag harness removed a raw mounted host without a component-owned lease and produced `-9`; a second put that lease under a layout-only parent and correctly failed its precondition. Wrapping the test-only host in a component made it match production Navigator ownership; the passing runs supersede both harness failures. Temporary mutation-batch diagnostics were removed. |
| Android full-screen modal transition overlap | From `example/counter/android`, `./gradlew :app:connectedDebugAndroidTest --offline -Ptarget=<absolute navigation_modal_retirement_main.dart> -Pandroid.testInstrumentationRunnerArguments.class=com.natively.android.MountedNavigationRuntimeTest#<test-name> -Pandroid.testInstrumentationRunnerArguments.mountedModalRetirement=true` passed for `scopedRetirementDuringFullScreenModalPush` and `scopedRetirementDuringFullScreenModalPop` separately on the API 36 emulator (one executed, zero failed, zero skipped each). The initial pop harness tapped before `committedFragmentBackRoot` became available and saw no transition; waiting for native commitment corrected that fixture. The initial push harness removed the scope after observing transition start but too late to overlap; moving removal into the public transition-start callback corrected that timing. Both failures are superseded by the passing native-overlap tests. |

## Android navigation presentation corrections (3 October 2026)

These are separate presentation findings in the current Phase 14B worktree; they
do not close the ADR-0025 retirement gate or change page, modal, or Material
sheet ownership.

| Finding | Status and evidence |
| --- | --- |
| `ANDROID-INITIAL-PRESENTATION` | **PASS on the current Android worktree (4 October 2026).** The initial route has no ordinary forward `Slide` (focused native test passed). The real `natively run` recreated-A recording changes directly from visible `A retired` to new A, with zero captured blank frames; the mounted production-path test found no eligible pre-draw traversal without either old or new A. The 3 October blank-frame observation below is superseded by the ADR-0027 PUBLISH proof recorded at the end of this document. |
| `ANDROID-MODAL-PRESENTER-CONTINUITY` | **PASS for the exercised production paths.** Full-screen Fragment modal preparation keeps its exact presenter Fragment, viewport, and route root attached and visible underneath; it blocks covered-presenter focus/accessibility and prevents outside touches from reaching that page. `modalRetainsAttachedPresenterUntilDismissal`, `modalOverDetailRevealsTheSameDetailThenReturnsToRoot`, the existing modal predictive-cancellation and settlement tests, and the complete 36-test `NativelyPageNavigationTest` suite passed. The corrected `navigation_modal_retirement_main.dart` fixture now actually pushes `.modal`, not `.sheet`; mounted `scopedRetirementDuringFullScreenModalPush` and `...Pop` each passed separately. In a real profile `natively run` session, entering and exiting modal frames showed the same home page behind the modal instead of a black replacement surface; system Back settled its result to `null` and revealed `Home committed`. The modal remains a Fragment presentation with its existing bottom-origin `Slide`; Material sheets remain separate. |

The 3 October real-runtime recreation capture
[`phase_14b_evidence/android_recreated_a_blank_20261003.mp4`](phase_14b_evidence/android_recreated_a_blank_20261003.mp4)
confirms the open first-frame finding. The parent changes to `Remove A` while
B remains visible, then at least two captured frames show A's allocated region
empty before `Push A detail` appears. A trial that kept only the new Navigator
container unpainted until its existing content-ready command succeeded still
showed those empty frames, so the trial was removed. The parent replaces the
real `A retired` branch and allocates A's new slot in its ordinary snapshot
before A's measured initial route is ready. Hiding the child view alone cannot
keep the prior parent content in that slot or prevent the resulting visible
hole. The current retirement native-branch lease is specifically for a
native-owned Navigator awaiting terminal release; it is not a publication
lease for replaced parent content. No new retention or layout policy has been
adopted from this failed trial.

[ADR-0026](../adr/0026-coherent-native-replacement-publication.md) records the
separate coherent-replacement publication boundary and its implementation proof
gates. Its architectural decision was accepted by explicit project-owner
approval on 2026-10-03; implementation under that decision has not started.
Its native-host/ABI feasibility gate then **failed**: the current contract cannot
stage a distinct candidate at real prospective geometry, retain the old visible
projection inertly, prove current-generation native drawability separately from
`contentReady` and route settlement, or atomically publish/abort through the
canonical mutation path. [ADR-0027](../adr/0027-native-staging-and-publication-abi.md)
defines the versioned scope-local host/ABI amendment and was accepted by
explicit project-owner approval on 2026-10-03. Its four final clarifications
cover published-generation advancement after handoff, preservation of already
accepted native interactions, bounded resolution after abort/supersession, and
ownership of nested staged requests. The proposed ABI v5 wire layout is
unchanged. The Android narrow proof has begun with a focused reconciliation
ordering test and publication commit seams in the existing engine; native staging and
publication are not yet implemented. This is not a passing
Android or iOS runtime proof and does not close ADR-0026's implementation gate.
`ANDROID-INITIAL-PRESENTATION` remains **PARTIAL / OPEN** until the actual
runtime recreation has no blank first frame and the required negative controls
pass. The failed parent/child ordering evidence above remains authoritative.

### ADR-0027 scheduler boundary correction (3 October 2026)

The earlier scheduler stop assumed that `setState` replaced the logical
Element inside the originating native callback and that `Timer.run` therefore
delayed `OPEN` after replacement. A focused `packages/natively` bootstrap test
traced the actual recreated-child path. The native callback synchronously
updates State, marks its Element dirty, and schedules a runtime flush; it then
returns with the old Element still mounted and current. The scheduled callback
enters `NativelyEngine.flush`; `ComponentElement.performRebuild` reaches the
incompatible `Element.updateChild` branch, deactivates the old child, mounts
the new child, then materializes and commits native mutations before that
flush yields. A second flush request made during deactivation is deferred and
does not interrupt the active flush. The old Dart application subtree loses
authority at deactivation, not at the earlier State-field write.

`Timer.run` therefore occurs **before** logical Element replacement. The
accepted ADR-0027 sentence about invalidating old event authority at logical
replacement and submitting `OPEN` without yielding already describes this
reconciliation boundary; the ADR decision needs no amendment. The existing
materializer-to-engine mutation path can carry an admission recorded during
reconciliation in the same synchronous commit. Its new pre-commit slot orders
such a record before ordinary diff and queued mutations; the focused engine
test verifies this ordering. The same materialization result can enclose the
canonical diff in a commit batch while withholding snapshot promotion through
a successful staged commit. A second focused engine test proves that the
later explicitly promoted commit still diffs from the old published snapshot
and promotes the candidate only after its successful commit. Neither engine test
nor the current ABI v4
host proves old-pixel retention, actual staged geometry, drawability, or
atomic publication. Those remain the Android recreated-A proof gate, and
`ANDROID-INITIAL-PRESENTATION` remains **PARTIAL / OPEN**. No synchronous
`setState` flush or direct FFI call from reconciliation was introduced.

The ordering is independent of Button: a synchronous `onPressed` and an async
callback before its first `await` only dirty State until a later flush; an
async continuation that calls `setState` after its `await` begins the same
sequence at that later turn. Programmatic State updates use the same dirty
queue. Native scroll work may enter the pending flush through the separate
post-callback platform-frame event rather than `Timer.run`, but that event
still invokes one synchronous `engine.flush` after the originating input
callback. Environment ingress updates constraints and schedules work; it
does not replace child Elements before reconciliation. None of these paths
requires an immediate full flush inside native input ingress.

For the recreated-A path, the root already carries `navigationSessionEpoch`
and an immutable last-published native snapshot. The old root and retained
boundary can be derived from that published snapshot; the newly mounted
candidate receives a native node ID before materialization finishes. The
accepted per-boundary publication ID and published-generation tracking are
still to be implemented. The candidate ID may therefore be filled in later
in the **same** flush, before the ordered `OPEN` record is encoded, without
retaining the old Element. The exact smallest coupled boundary must be
computed and checked against native parent edges in the Android proof; the
external application root is allowed only when no smaller boundary preserves
the coupled geometry. Current v4 host validation cannot yet consume that
record. The engine has a hold/promotion seam for its published snapshot, but
the application materializer has not connected it to `OPEN`/`STAGE` or
`PUBLISHED` acknowledgement. The pre-commit slot and engine tests alone do
not claim native publication capability.

The focused verification passed: `dart test test/bootstrap_test.dart` in
`packages/natively` (43 tests), `dart test test/engine_flush_test.dart` in
`packages/natively_engine` (19 tests), and `dart analyze` on the changed engine
files (no issues). The test trace has no temporary logging left in production.

ABI sequencing was checked before changing any version constant. Dart's wire
encoder and bootstrap both use one global version (`4` today), while the
Android and iOS hosts each report their own version (`4` today); bootstrap
requires exact equality. During an Android-only v5 proof, Android can report
v5 after implementing publication while iOS remains honestly at v4 and
fails bootstrap early against the v5 Dart runtime. ADR-0027 explicitly
requires that mismatch to fail before reset or mutation. This preserves the
approved Android-first, iOS-second proof sequence without falsely advertising
iOS publication, a temporary capability flag or a special bypass. It also
means iOS applications cannot boot from that unmatched development source
until the iOS proof lands; no global ABI constant has changed in this slice.

The focused Android adapter suite ran with
`./gradlew :app:testDebugUnitTest --offline --tests com.natively.android.NativelyPageNavigationTest --console=plain -q`
from `example/counter/android` (36 passed). A separate mounted Material sheet
`overlayRoutePushPop` regression passed with `navigation_sheet_main.dart`; the
previously recorded Material `STATE_HIDDEN` and predictive ownership evidence
remains scoped to its stated runs. The Android normal page transition is a
Natively-selected AndroidX `Slide` policy, not a universal Android default.
In a current-worktree debug `natively run` modal fixture, CLI `r` completed
while the modal was visible and retained both `Home committed` and `Pop modal`;
CLI `R` then restarted in 148 ms and showed a fresh initial Home with the modal
result pending. This ordinary restart does not supersede the saved-state,
pending-lease restart failure recorded below.
The mounted `nestedParentRetirementReleasesChildBeforeParentThroughRuntime`
regression also passed again with `navigation_nested_retirement_main.dart` on
the same API 36 emulator; initial-presentation handling did not redirect the
child's owner or reorder its native release.

## Android post-shared-materializer-fix sweep (3 October 2026)

**Historical sweep status: FAIL on the pre-lifecycle-fix worktree.** Earlier
Android passes above remain evidence for their stated builds. The shared
leased-branch materializer correction required this rerun. Its mounted
geometry and native interaction paths passed, but the two lifecycle failures
recorded below prevented closure at that point. Their fixed reruns follow.

| Current-worktree control | Result and evidence |
| --- | --- |
| Leased branch during geometry invalidation | **PASS.** API 36 Pixel 9 Pro emulator, production mounted adapter, `MountedNavigationRuntimeTest#scopedRetirementSurvivesGeometryChangeDuringPagePush`: A left the Element tree after AndroidX push began and before it ended. The test changed the actual root height by 80 pixels and asserted changed route environment metrics while A was native-owned. No detached-leaf layout exception occurred. A then emitted one `navigatorReleased`, detached its owner, settled `null`; B retained its exact native owner and pushed/popped to `done`. |
| Ordinary detached content | **PASS.** New `navigation_retirement_lease_test.dart` control `ordinary detached native content is not retained by geometry invalidation` proves an ordinarily removed ID does not gain a lease. The focused file passed **6/6**. Its leased-node test freezes the old native snapshot during incremental materialization, retains root/B IDs and B's snapshot, and emits no unrelated diff mutation. |
| Pages, recreation and real predictive overlap | **PASS.** API 36 mounted production adapter: programmatic page push/pop retirement, recreation before old release, and page predictive cancel/commit retirement all passed. The two predictive tests used external `adb shell input` gestures and observed child FragmentManager start/progress/terminal callbacks; cancellation left the page/back stack intact at its callback, then retirement drained it. Commit accepted one pop. Each path released once and kept the parent/B navigable. |
| Full-screen modal and Material ownership | **PASS for exercised paths.** Two mounted modal transition-retirement tests and five Material dismissal-retirement paths (drag, outside, accessibility, predictive commit and cancellation) passed. Drag and both predictive paths used external real touchscreen/system input; outside used the native scrim; accessibility used public `ACTION_DISMISS`. Material release followed `STATE_HIDDEN` for the committed dismissal paths. The fresh cancellation run retained the identical sheet wrapper and both owned roots at its native cancellation callback with no early release; subsequent scoped retirement reached `STATE_HIDDEN` and released once. Modal and sheet ordinary Back returned Home in separate real `natively run` sessions. |
| Saved state, nested order, sibling editing, destruction | **PASS at stated levels.** Current Robolectric `NativelyPageNavigationTest` covers `isStateSaved` retirement deferral and host destruction. The mounted nested-parent test observed child release before parent and new native owners on recreation. In a real `natively run -d emulator-5554 -t lib/navigation_retirement_main.dart` debug session, B kept editor text `B retainedXYZ` and focus through A retirement, then popped to `done`. The native host sibling-editor test retained its exact editor/focus. The mounted retiring-editor test now also verifies exact A registry/binding cleanup after one terminal release and subsequent B push/pop. |
| Ordinary page navigation and Back | **PASS in gesture mode.** A real debug `natively run -d emulator-5554 -t lib/navigation_runtime_main.dart` session pushed detail, returned Home through `KEYCODE_BACK`, pushed again, then used button Pop and displayed `Push again (done)`. Separate modal and sheet runtime Back checks returned to `Push details`. These do not cover the three-button failure below. |
| Hot reload | **PASS.** Real Android `natively run` retained B's focused editor/text across CLI `r`, then Pop B returned `done`. A second reload kept A detail mounted; one Pop A returned `done`. The CLI stayed attached. |
| Hot restart with proven pending lease | **FAIL.** In the real Android CLI retirement fixture, A was removed while the Activity was backgrounded and FragmentManager state saved. Temporary diagnostics showed zero A disposals 200 ms after removal, proving the lease remained pending when CLI `R` ran. Flutter reported `Restarted application in 183ms`, but new Dart boot threw `Bad state: Native reset did not publish a fresh navigation epoch` at `packages/natively/lib/src/bootstrap.dart:352`. Host reset sets epoch 0 before closing owners; `NativelyPageNavigation.close()` rejects a live saved-state manager, so reset does not publish a fresh epoch. The passing Dart pending-lease reset and ordinary idle CLI restart do not supersede this failure. |
| Three-button mode / Activity restoration | **FAIL.** Switching the same emulator from gestural to system three-button navigation while the mounted page runtime was active relaunched the Activity and crashed with `IllegalStateException: Navigator owners require a live Natively session` at `NativelyNavigatorOwnerFragment.onCreateView`. Three-button Back could not be checked. The emulator's original gestural overlay was restored. This is a current-worktree restoration failure; attribution to the shared materializer correction is unproven. |
| Suite counts | **PASS for executed suites.** Before the new detached-content control, full Dart `dart test` passed: `natively_widgets` 433, `natively_layout` 281, `natively_framework` 53, `natively_native_model` 48; focused `packages/natively` bootstrap/measurement 45. After adding the control, the focused lease file passed 6/6. Current Android Robolectric page 33 and host 66 passed with zero failures/skips. Twelve targeted mounted production-adapter executions passed on API 36: page push, pop, geometry, recreation, predictive cancel/commit, modal push/pop, and Material drag/outside/accessibility/predictive commit. |

The leased snapshot and mounted native identity checks found no global reset,
B recreation, or full-tree replay during ordinary A retirement. Dart's
explicit idle-flush no-batch control remains valid; timed native per-frame
traffic remains open. Temporary pending-lease diagnostic prints were removed.
This sweep introduced no new Back owner, animator, logical route stack or
`commitAllowingStateLoss` path.

### Android lifecycle blocker reruns (3 October 2026)

These rows supersede the two historical failures above. Device: Pixel 9 Pro
`emulator-5554`, Android 16/API 36. Native tests used the production Android
adapter; CLI checks used the real `natively run` runtime.

| Acceptance row | Precondition, result, and scope of proof |
| --- | --- |
| `ANDROID-PENDING-LEASE-HOT-RESTART` — **PASS** | Debug `natively run -d emulator-5554 -t lib/navigation_retirement_main.dart`: A was logically removed after the fixture's 16-second delay while the Activity was backgrounded and FragmentManager state saved. The temporary check observed `disposed=0, showA=false` after the timer, so A's native lease was genuinely pending. CLI `R` reported `Restarted application in 144ms` without the prior fresh-epoch exception. Foregrounding the Activity showed fresh A/B roots and pending results; a new B detail push/pop settled `B result: done`. CLI `r` stayed attached and reloaded without clearing that result. The check print was then removed. The focused Robolectric `savedStateResetInvalidatesOldSessionAndPublishesFreshEpoch` verifies the old owner remains physically present while state is saved, emits no event, is removed after resume, and a same-node-ID new owner carries the new epoch. The Dart pending-release restart test rejects the old release identity after the new epoch. This proves session reset can supersede the pending lease without an unsafe Fragment transaction; it does not claim every stale native event class has separate mounted coverage. |
| `ANDROID-RESTORED-NAVIGATOR-OWNER` — **PASS** | Robolectric `restoredOwnersRemainInertUntilNewSessionRemovesThem` saves an Activity with two owner Fragments, restores both **before** constructing the new Natively host, and verifies their saved `(epoch, navigator)` identities. Neither restored instance becomes registered or primary for the new host. Once FragmentManager is writable, the host removes them and mounts only new-epoch owners, including reuse of numeric Navigator IDs 9 and 11. Restored route/sheet wrappers also stay session-inert until removed. This proves restoration does not grant Dart routing, event, or Back authority by Fragment existence, tag, or container. |
| `ANDROID-ACTIVITY-RECREATION` — **PASS** | Direct mounted `MountedNavigationRuntimeTest#activityRestorationRebuildsOnlyCurrentNavigatorOwners` passed (one executed, zero failed): two production Navigator scopes mounted, `Activity.recreate()` restored native owner Fragments before the new runtime session, then the Activity reached RESUMED with exactly two current-epoch owners and idle committed initial roots. B subsequently pushed detail and system Back returned to its root with `B result: null`. In a separate real `natively run` retirement fixture, changing navigation mode recreated the Activity; logcat recorded removal of restored owners `(5,6)` and `(5,7)`, the CLI remained attached, and fresh A/B scopes were usable. |
| `ANDROID-THREE-BUTTON-BACK` — **PASS** | The real CLI fixture survived the gestural-to-three-button mode change, a B detail push, and system `KEYCODE_BACK`; B returned to root once with `B result: null` while A remained mounted. In three-button mode, targeted production mounted `overlayRoutePushPop` passed separately for a full-screen modal and Material sheet (one executed, zero failed in each): system Back returned each to Home. The emulator was then restored to its original gestural overlay. Back ownership remained with the existing FragmentManager/Material paths. |

Dependent regressions also passed: the same real CLI session committed gesture-mode
predictive Back after restoring gestural navigation; the focused 38-test
`NativelyPageNavigationTest` suite passed with zero failures/skips, including
ordinary saved-state retirement deferral, host destruction, stale restored
owner quarantine, same-number/different-epoch isolation, and sibling owner
operation. A real CLI hot reload kept the new session's B result and stayed
attached. `git diff --check` passed. No `commitAllowingStateLoss` or temporary
pending-lease diagnostic remains in the Android navigation source/fixture.

The two Android lifecycle blockers are closed on this worktree. Exact Android
retiring-editor native binding cleanup and fresh external Material predictive
cancellation remain open evidence. Non-Android ADR-0025 gaps in the matrix
above include held iOS sheet dismissal, iOS old/new lifetime overlap, and the
broader stale-event class matrix. The separate initial-page first-visible-frame
finding remains open. Broader Phase 14B and Phase 14C were not started.

## Still required for this gate

- The iOS adapter interactive page cancel/commit overlap passes on the existing
  iPhone 17 Pro simulator, and the mounted retirement fixture passes both held
  outcomes with disposal-once instrumentation on the physical iOS 27 device.
  Held interactive sheet dismissal remains open.
- Android full-screen modal transition/dismissal and Material drag, outside-tap,
  accessibility and predictive-commit retirement overlaps now pass. A targeted
  Android host-destruction regression now passes; nested runtime child and parent result and native
  descendant-before-parent release order now pass on Android and iOS.
- Hot reload passes in the real Android CLI session plus exact mounted
  State/command identity test. Pending-retirement hot restart now passes in
  the real Android CLI with a proven saved-state lease, and stale-epoch
  rejection passes at the Dart runtime boundary. iOS host reset during
  a live UIKit page pop and Android host destruction pass. Android
  recreated-lifetime completion and
  both-platform sibling focus/editing continuity pass; iOS pending-release
  recreation remains open.
- The no-global-work check still needs timed native-runtime traffic evidence.
  The leased Dart snapshot emits zero unrelated native mutations and 40 idle
  flushes send no batches; mounted iOS and Android evidence retains sibling
  and application root identities.
- Final support-surface update after the scoped native gate passes. The current
  Android Phase 14A page/modal/sheet gesture-mode controls passed, and the
  three-button restoration trigger and page/modal/sheet Back now pass above.

The accepted ADR-0025 ownership and ABI model have not been broadened. No
Phase 14B completion or Phase 14C work is implied by this record.

The isolated Swift package test runner has no connected `UIWindowScene`. UIKit
attaches a test modal controller to the presenter but does not put its view in a
window, so `viewIsAppearing` cannot produce route metrics. The modal/sheet checks
therefore use the scene-backed app test target, with parallel simulator testing
disabled, rather than treating the isolated runner's overlay attempts as evidence.

## ADR-0027 ANDROID OPEN / OLD-PROJECTION-INERTNESS PROOF (3 October 2026)

**OPEN-only gate: PASS on the current worktree.** This was the Android ABI-v5
development proof of admission and a native visual/input hold; the separate
`STAGE`/`DRAWABLE` proof is recorded below. Neither gate implements final
`PUBLISH` or coherent first-frame replacement. The iOS host remains ABI v4
and intentionally fails exact-version bootstrap against this v5 Dart build.
`ANDROID-INITIAL-PRESENTATION` remains
**PARTIAL / OPEN**.

The existing `Element.updateChild` incompatible-replacement seam records an
admission intent without FFI or retention of the old Element. The same flush
materializes the new Navigator and fills in its native candidate ID. For the
actual `navigation_retirement_main.dart` A slot, the smallest stable published
native boundary is the immediate Android `ViewGroup` parent shared by the old
`A retired` native root and the new Navigator container: the native Column
projection containing the A slot, B, and the fixture controls. `Expanded` and
`Center` do not provide a smaller stable native parent for this replacement.
The code
requires the old and candidate roots to have that identical parent, index,
boundary frame, and retained sibling order in the last published snapshot;
Android validates the old root's actual View parent and index before accepting
`OPEN`. The externally owned application root (node 0) is not used. A focused
same-flush widget test observed the boundary ID from the last published
snapshot, old root ID from that boundary's child order, and a distinct
candidate ID in the desired snapshot before encoding. The admission test
confirmed the replaced old native Element was unmounted; the real fixture
reported `A disposed: root=1` while the native text remained on screen.

Publication identity uses the root's navigation session epoch but its own
positive, per-boundary increasing publication ID. For this OPEN-only gate the
last successfully published generation is zero; the host validates it and no
publication advances it. `OPEN` carries epoch, boundary, publication ID,
expected generation, candidate root, old root, and scope kind in the accepted
ABI-v5 `PUBLICATION` record (`0x0D`, action `1`, 49-byte body). The literal
71-byte Dart fixture decoded by Android matched all fields; both decoders
rejected every truncated prefix. The engine test verified `OPEN` precedes a
destructive ordinary diff and `committedSnapshot` remains the old object after
the commit. The application materializer suppresses the destructive A diff on
the OPEN commit, then continues using a native-held old projection while B can
change. Exact duplicate OPEN is idempotent; conflicting identity/payload and
stale epoch are rejected before mutation. The host also rejects commands into
the held old branch and frame changes to its boundary.

The focused Android host test kept the **same** old View attached, visible, in
the same child order and published frame after `OPEN`; no screenshot, recreated
View, hiding, or global root freeze was used. It suppressed a newly attempted
old button click and accessibility click, old synthetic Dart event, new touch
stream into the old button, drag/scroll stream into the old ScrollView, focus
request, and editing property mutation. The local parent consumes blocked
touches so they do not fall through. A touch stream accepted by the old View
*before* OPEN received its terminal UP after OPEN; no synthetic cancellation
was sent. The B button remained clickable and received touch. The old
`A retired` Text itself has no Back owner or editor; the production Back-owner
selection excludes held old descendants, and a real B detail system-Back
returned B to its root while the old A text stayed visible. The host test
does not claim a separate mounted accessibility traversal or active IME
transition test for this text-only old projection.

In the existing API-36 emulator, `natively run -d emulator-5554 -t
lib/navigation_retirement_main.dart --profile` remained attached. After
`Remove A`, the UI tree showed `A retired`, `Recreate A`, B's live button, and
`A disposed: root=1`. After `Recreate A`, the control changed to `Remove A`
while the **same old A-retired text stayed visible at [561,1116][720,1167]**;
`Push A detail` did not appear. A screenshot confirmed that visible hold. A
tap in the old A region did not change application state. B pushed and popped
through its button (`B result: done`), then pushed and returned through system
Back (`B result: null`). B's editor became focused (`focused=true`) while the
old A projection remained. This is the bounded mounted production-adapter and
real runtime proof; the candidate is intentionally not published, so the app
does not yet complete A recreation. No timer or temporary logging was added
to production code.

Focused checks: Dart FFI OPEN codec **3 passed**; widget admission **1 passed**;
engine flush suite **20 passed**; Android host and decoder targeted tests passed
with zero failures, including the literal cross-language fixture, duplicate /
stale rejection, visible hold, old input barrier, accepted-touch continuation,
and B input. The current Android host/decoder targeted suites had **92 passed**.
No ordinary page, modal, sheet, or
predictive animation policy was changed. This proof does not close the wider
ADR-0025 matrix or begin Phase 14C.

## ADR-0027 ANDROID STAGE / DRAWABLE PROOF (3 October 2026)

**Narrow stage/readiness gate: PASS on the current Android worktree.** The
existing recreated-A fixture keeps the immediate native `ViewGroup` parent of
the A slot as its local publication boundary. Its `OPEN` identity carries the
current navigation epoch, positive boundary/publication/candidate IDs, and
published generation zero. The old `A retired` View stays in that parent's
published child order and frame, visible and natively inert. No old Dart A
Element or State is retained. The new Navigator and content root use distinct
real IDs in the **same** host registry, marked staged under that boundary; no
second registry or renderer was introduced.

The ABI-v5 `STAGE` record carries the accepted identity, consecutive stage
revision, sorted required-presentation manifest, and unheaded canonical nested
mutation records. The Dart literal 170-byte fixture matches Android's decoder;
both sides reject malformed or truncated records. The host validates the
complete nested stream, reserves the candidate's real IDs, and attaches a
local invisible staging compartment after the old child. Canonical Dart frame
mutations give the candidate positive prospective A-slot bounds inside the
unchanged boundary; the host's pre-draw proof requires its measured/layout
frame to equal that staged frame. It never uses a zero-size/offscreen proxy.
AndroidX FragmentManager attaches the real Navigator owner and route Fragment
inside that candidate. The route emits its own current-generation environment
metrics, real content materializes into its viewport, and the existing
`contentReady` handshake succeeds. Candidate-scoped `OnPreDrawListener` then
checks attachment, layout, manifest identity, metrics generation, content root,
readiness, and lack of input authority before the host records and emits
current-revision `DRAWABLE` on the existing `publication` event channel. The
listener returns `true` and is removed after proof; it never vetoes the window.

The mounted production-adapter instrumentation test launched
`navigation_retirement_main.dart` on the API-36 emulator, retired A, recreated
A, and observed this event. It matched event candidate ID to the one registry
entry, confirmed a real attached owner Fragment and content root, real bounded
geometry, a matching route-metrics generation, and content-ready native route
state. At `DRAWABLE`, `A retired` was still the visible old native object;
staged A's compartment was invisible, focus-blocked, accessibility-hidden, and
excluded from primary navigation/Back ownership. Its staged button could not
receive focus or dispatch an application tap. B pushed to detail, became the
primary Back owner, and its editor received focus while A remained unpublished.
The earlier live `natively run -d emulator-5554 -t
lib/navigation_retirement_main.dart --profile` check likewise showed the old
text after Recreate A and a working B push, without a visible new A. Neither
run sent `PUBLISH` or advanced the published generation.

The same mounted test deliberately changed the required metrics generation in
the next stage revision. B still pushed and no new `DRAWABLE` appeared for that
unready revision; restoring the matching requirement in the following revision
produced a fresh `DRAWABLE` for the **same** candidate native object. The host
test rejected conflicting duplicate revisions, skipped revisions, wrong
publication/boundary/candidate/generation/epoch, and ordinary mutations into
staged IDs. Exact duplicate `STAGE` was idempotent. The Dart admission test
also confirmed that a late `DRAWABLE` for revision 1 cannot restore readiness
after revision 2 has been accepted. After
`FragmentManager.isStateSaved`, a further stage returned explicit
platform-unavailable without half-staging; the old view and B stayed present.
Host reset clears stage listeners, ownership, holds, and session identity.
The engine's staged-commit test confirms its published `committedSnapshot`
remains the old baseline; independent B commits are not frozen by A's hold.

Focused validation: Dart STAGE wire tests **2 passed**; Android STAGE decoder
and host-state tests **2 passed**; mounted production-adapter STAGE/DRAWABLE
instrumentation **1 passed**; Dart publication admission **1 passed**; engine
flush tests **20 passed**. This is readiness evidence, not final coherent
replacement. Final `PUBLISH`/handoff, iOS v5, and the blank-first-frame closeout
remain outside this gate. `ANDROID-INITIAL-PRESENTATION` stays **PARTIAL / OPEN**
and `ANDROID-PAGE-FORWARD-TRANSITION` stays **OPEN**.

| Separate finding | Status and scope |
| --- | --- |
| `ANDROID-INITIAL-PRESENTATION` | **PARTIAL / OPEN.** The prior blank-first-frame reproduction is not closed until a coherent candidate is staged, drawable, and published without exposing an empty slot. |
| `ANDROID-PAGE-FORWARD-TRANSITION` | **OPEN / requires native-platform motion investigation.** Natively's later-page right-edge AndroidX `Slide` is an explicit presentation policy; a Google Messages reference recording shows visibly different motion. The exact reference implementation cannot be inferred from video alone. Investigate this as navigation/presentation motion, not merely colour, shape, or typography theming. It is independent of ADR-0027 publication coherence; no animation duration or transition was changed for this proof. |

## ADR-0027 ANDROID PUBLISH / COHERENT HANDOFF ACCEPTANCE (4 October 2026)

**Android PUBLISH narrow proof: PASS on the current worktree.** This section
supersedes the earlier `ANDROID-INITIAL-PRESENTATION` and PUBLISH-open statements
above; those passages preserve the historical 3 October failure and the separate
OPEN/STAGE/DRAWABLE results. It does not close the overall ADR-0025, ADR-0026,
ADR-0027, or Phase 14B gates. iOS publication remains unimplemented.

The split `navigation_retirement_main.dart` fixture retains A's generation-keyed
Navigator, B's stable key, typed A/B results, the same remove/recreate actions,
and the `A retired` placeholder in A's page slot after logical removal. The
accepted transition starts only when **Recreate A** is activated. The focused
STAGE atomicity test again rejected invalid candidate parentage and geometry
before any staged node or partial child was installed; B and the old A stayed
untouched. The current OPEN/STAGE/DRAWABLE mounted evidence above remains the
prerequisite for this PUBLISH proof.

The production Android host accepts PUBLISH only for the exact session epoch,
boundary node, publication ID, expected published generation, candidate root,
and current stage revision. The mounted test compared all six fields byte for
byte between the 60-byte DRAWABLE and PUBLISHED events, including the revision;
PUBLISHED had the terminal phase. The host rechecks FragmentManager state,
attachment, frame, content/readiness and registry identity on the UI thread,
validates the canonical nested mutation stream before side effects, then applies
it through the existing mutation executor. There is no second differ or
imperative replacement authority. The native published generation and completed
request are recorded only after that successful UI-thread handoff, immediately
before PUBLISHED emission. Dart retains the old `engine.committedSnapshot` and
generation after command submission; the engine flush and publication-admission
tests show that only the exact accepted PUBLISHED event promotes the candidate
snapshot and generation, once. A stale stage revision or wrong publication ID
cannot promote; a duplicate accepted event does not promote or notify twice.
The host's completed-request branch re-emits evidence for an exact duplicate
PUBLISH without reapplying mutations and rejects a mismatching replay. This
native duplicate branch was code-audited, not separately injected in the
mounted run.

The mounted production-path test
`MountedNavigationRuntimeTest#recreatedNavigatorPublishesStagedObjectsWithoutEmptyTraversal`
passed on the API-36 emulator after the final accessibility assertion. The
focused mounted Activity-restoration test also passed with the current host.
At DRAWABLE it captured the candidate root node ID and View, route content-root
node ID and View, button, Navigator owner Fragment, and route Fragment. After
PUBLISHED, all were the **same objects**, with the candidate at the published A
slot, visible and alpha 1; the old `A retired` View was detached. B retained
the same owner Fragment.
Before PUBLISH, the staged compartment blocked focus/accessibility and was not
Back owner; after publication, the new button was shown and its root was no
longer accessibility-hidden. The old branch did not regain input or event
authority. The test's observation-only window pre-draw listener always returned
`true`: every eligible traversal had either old or new A visible, never an
empty A slot. The listener is test-only and was removed afterward.

For the mounted negative control, the test moved the drawable candidate one
pixel after DRAWABLE and submitted the exact identity/revision with an empty
canonical payload. The host returned `PUBLICATION_NOT_DRAWABLE` **before**
payload validation, with old A still visible and the candidate unpublished.
The subsequent successful PUBLISH with the original expected generation also
shows the rejected request did not advance that native baseline. Restoring the
measured frame let the existing normal PUBLISH path complete for
the same staged View and Fragments. The same sequence succeeded for a second A
retirement/recreation, using a new candidate ID while B kept its owner. In the
focused host saved-state control, FragmentManager was state-saved and both a
further STAGE and a PUBLISH returned `PUBLICATION_PLATFORM_UNAVAILABLE`; old A,
B, and the staged candidate remained intact. The reset implementation removes
candidate listeners/compartments and clears holds, completed requests and
session epoch. The host control replayed the pre-reset PUBLISH after reset and
received `PUBLICATION_STALE_EPOCH`. The Dart admission test also rejected
old-epoch PUBLISHED identity while publication was pending; a full late-event
delivery after creating a new runtime session was not separately run.

The real profile runtime recording
[`android_recreated_a_publish_20261004.mp4`](phase_14b_evidence/android_recreated_a_publish_20261004.mp4)
and its [six-frame contact sheet](phase_14b_evidence/android_recreated_a_publish_frames_20261004.png)
show five encoded old-`A retired` frames and then new A with `Push A detail`,
while B remains present. **Zero captured blank intermediate frames** were
observed. The video alone is sampled output; the mounted pre-draw assertion
provides the independent eligible-traversal check. The focused native
`firstPageHasNoPushTransitionButLaterPageDoes` test passed, so the recreated
initial page does not use ordinary forward page motion.

After PUBLISHED, the mounted test pushed/popped A detail and B detail, then
recreated A again; all committed through the existing Navigator transaction
path. In the profile runtime, A detail popped to `A result: done`; B's editor
retained typed text and focus, system Back first hid the IME, and the next Back
popped B to `B result: null`. The focused Android page tests passed ordinary
Back, predictive cancellation, predictive commit, modal presentation/settlement,
and Material sheet outside/programmatic settlement. A debug CLI hot reload was
accepted both on the root and with A detail visible; it reported `Reloaded 0
libraries`, so this verifies reassembly/connection, not a changed-library
rebuild. Previously passing mounted modal/sheet retirement evidence above was
not repeated because this slice did not change those presenters.

Ownership remains Android/AndroidX-led: the staged initial route avoids
postponing its entrance, so AndroidX owns Fragment lifecycle and ordinary
transitions; Natively only releases its own staging restriction at PUBLISH.
The DRAWABLE listener is candidate-scoped, returns `true`, and removes itself
after proof; there is no window-wide draw veto or timer/frame/pixel gate.
PUBLISHED only releases publication authority and resumes the existing
ADR-0023 route transaction; it is not a second navigation commit. The host
does not manually animate alpha, advance Fragment lifecycle, run a custom
transition engine, or infer readiness from pixels. The temporary host log from
the investigation was removed.

Focused checks for this closeout: mounted PUBLISH **1 passed**, mounted Activity
restoration **1 passed**; STAGE/saved-state
host **1 passed**; Android initial-page, system Back, modal and sheet unit
regressions **5 passed**; predictive cancel/commit **2 passed**; Dart engine
flush **21 passed**, publication admission **2 passed**, and PUBLISH wire
**2 passed**. The current scoped-retirement suite's earlier platform evidence
remains as recorded above. `ANDROID-INITIAL-PRESENTATION` is now **PASS** for
the exercised Android configuration. `ANDROID-PAGE-FORWARD-TRANSITION` remains
**OPEN** and page-motion policy was untouched. The full future publication
protocol, iOS proof, broader Phase 14B, and Phase 14C were not started here.

## iOS pre-publication native-sequence coherence probe (4 October 2026)

**Result B — a concrete A-slot gap. THIS IS NOT A HISTORICAL BASELINE.** No
committed historical revision combines the current scoped-retirement fixture,
pre-publication iOS, and compatible Dart/iOS ABI versions. This test instead
derives the current fixture's *ordinary* mutations with
`packages/natively_widgets/test/ios_prepublication_sequence_test.dart`, then
replays only those ABI-v4-compatible records through the current real iOS
decoder and host in `RunnerTests.testIosPrepublicationNativeSequenceCoherenceInExistingScene`.
It does not boot Dart ABI v5 against iOS ABI v4 or bypass version negotiation.

The fixture replaces the `Center(Text('A retired'))` branch with a fresh
`Navigator(key: ValueKey('A-1'))`; B retains its `ValueKey('B')` Navigator.
The sequence was traced through `Element.updateChild`, `NativeControlRoot`'s
incremental materialization and pending navigation mutations, `NativeDiffer`,
`NativelyEngine.flush`, and the Navigator metrics/`contentReady` handshake.
The ordinary mutation opcodes and navigation actions used here retain their
ABI-v4 shape and meaning; the v5 additions are publication records. The iOS
decoder still reports ABI **4**.

| Boundary | Ordinary native sequence and observation |
| --- | --- |
| Initial published state | Nodes 0/1 are the application and local parent; node 2 is the `A retired` `UILabel` at `(50,190,100,20)`; node 3 is B's `UIView` Navigator container. B's page root 4 is prepared; actual native metrics generation 1 precedes the later content batch (label 5, `B live`, then `contentReady` and `begin`). B settles and is acknowledged before A changes. |
| **First replacement batch** | `REMOVE_CHILD(1,2)`, `DELETE_NODE(2)`, `CREATE_NODE(6,UIView)`, `SET_FRAME(6,0,0,200,400)`, `REGISTER_EVENT(6,navigation)`, `INSERT_CHILD(1,6,0)`. The exact Dart capture asserts this ordered batch. UIKit detaches the same old label object immediately. Node 6 is attached to the same parent and window but has no route/content subviews, and no new A controller exists yet. |
| Later framework flush / native preparation | Node 7 is created and A's ordinary page `prepare` is sent for Navigator 6, transaction 1, revision 0, lifetime/presentation 1. The route controller enters valid UIKit containment. Its real `viewIsAppearing` metrics event reports generation 1; the runtime-frame callback then sends label 8 (`A fresh`), `contentReady(1,1)`, and `begin`. Settlement is acknowledged at revision 1. No synthetic metrics or nested commit on the replacement mutation stack was used. |

The scene-backed test reused the **existing key `UIWindow` and application root**
on the iOS 26.0 iPhone 17 Pro simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`. It did not create a second window.
The old A `UILabel` had no controller of its own; its exact object, superview,
index, frame, and window attachment were checked before replacement. After the
first batch that object was detached, while the fresh container was a distinct
object attached to the same local parent/window and still empty. The later
fresh `UINavigationController` was parented to the application root, its route
controller was parented to that navigation controller, and its content root
reached the window. B's exact navigation controller, route-content label, and
window attachment remained unchanged in the registry throughout; this probe
did not establish B's continued visual actionability or editor/IME ownership.

An observation-only `CADisplayLink` recorded two display callbacks after the
first replacement batch and before A's later content batch. UIKit
`drawHierarchy(afterScreenUpdates: false)` captures show `A retired` and
`B live` at the established baseline. The immediate post-batch capture and
first display callback still show old A pixels despite the old `UILabel`
already being detached. At the **second pre-content display callback**, A's
slot is blank while B remains visible; `A fresh` appears only after readiness.
Thus one of the two sampled pre-content display callbacks exposes the gap.
B's native identities and attachments were retained throughout, although
this does not establish B's interaction behavior during the gap. The retained
evidence is
[old A](phase_14b_evidence/ios_prepublication_old_a_20261004.png),
[display 1](phase_14b_evidence/ios_prepublication_gap_display_1_20261004.png),
[display 2](phase_14b_evidence/ios_prepublication_gap_display_2_20261004.png),
and [fresh A](phase_14b_evidence/ios_prepublication_fresh_a_20261004.png).
The Xcode result bundle is
`/tmp/natively-prepublication-ios-final-20261004-c.xcresult` (one selected
scene-backed test passed, zero failures); the Dart sequence test also passed.

Fresh A reached native settlement and a window-attached content root. The
probe stopped at the conclusive early gap, so a subsequent A detail push/pop,
B interaction, B first-responder/IME continuity, accessibility traversal, and
ADR-0024 interactive Back were **not exercised** by this probe. Earlier
acceptance evidence for those distinct behaviors remains as recorded above.
The experimental iOS `OPEN` edits in the current worktree were preserved but
were dormant: no publication record was sent or decoded, no publication hold
or hit shield was installed, and no staged candidate or snapshot was retained.
No `STAGE`, `DRAWABLE`, or `PUBLISH` mechanism was exercised. The ordinary
replacement already exposes the same **old removed before new ready** shape
that motivated Android's publication work, but this result does not choose
Android's mechanism for UIKit. Experimental iOS `OPEN` is **potentially
necessary**, not accepted. The next architectural question is the minimum
UIKit-native coordination that keeps old A coherent until a measured, usable
fresh A can take its local slot without disturbing B or UIKit interactions.

This finding does **not** mark iOS ADR-0027 implementation PASS. It does not
change Android status: `ANDROID-INITIAL-PRESENTATION` remains **PASS** and
`ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Broader Phase 14B and
Phase 14C were not resumed.

## ADR-0027 iOS OPEN / visible-but-inert proof (4 October 2026)

**Gate A: PASS on the current worktree, for the scene-backed iOS 26.0 iPhone 17 Pro Simulator.** This is an internal native `OPEN` proof, not an end-to-end publication claim. The iOS host still advertises ABI v4; the current Dart-v5 application intentionally fails exact ABI negotiation. No production `STAGE`, `DRAWABLE`, `PUBLISH`, or `PUBLISHED` path was added.

The publication boundary is the old A view's immediate native `UIView` parent: the smallest stable parent that owns A's published child index and the replacement slot. A clear, non-modal sibling shield is inserted directly above the **same** old A `UIView`. Its bounds follow that parent through native autoresizing, while hit admission is calculated against A's current bounds. It blocks only new hits in A's region; B's sibling region stays outside the shield. The old view retains its object identity, parent, child index, published frame, visibility, and UIKit-owned active interactions. The incompatible old Dart `Element` is unmounted by the shared admission path (`publication_open_admission_test.dart`, 2 passed), and native dispatch refuses old-branch callbacks even if an accepted native interaction later terminates.

The focused existing-scene test verified validation before installation, exact duplicate idempotency, wrong epoch/boundary/old root/scope/generation and conflicting candidate rejection without native side effects, stale mutation rejection, first-responder preservation and later no-refocus, B editor focus and event delivery, old accessibility descendants hidden while B remains accessible, and reset removing the shield and invalidating the old epoch. Invoking old A's native accessibility activation after `OPEN` did not dispatch its logical callback. A real boundary resize from 300 to 360 points retained the old view and stretched the shield to its new bounds; a hit in the newly covered A region selected the shield while a hit in B still selected B. No window-wide barrier, root disable, extra `UIWindow`, snapshot, timer, or new gesture owner is involved.

Automated scene input then proved an old-A `UIButton` touch accepted before `OPEN` reached UIKit's native touch-up terminal event without restoring its Dart callback. Subsequent taps and drags in A did not activate its control or scroll it, while a B tap reached Dart and B's native scroll moved. A separate native `UIScrollView` control proved a drag accepted before `OPEN` reached its pan terminal event with a changed native content offset. These tests used the existing scene/key window and automated Simulator gestures; they did not rely on synthetic event dispatch alone. The old editor remained first responder through `OPEN` with its keyboard ownership intact, could not reacquire focus after resigning, and B's editor could focus. The shield is not accessibility-modal; A's subtree is hidden from accessibility traversal while B's accessible action remains present. Live VoiceOver traversal was not independently automated in this gate.

Two scene-backed interactive page-Back controls admitted `OPEN` while the existing UIKit transition coordinator was interactive. The accepted ADR-0024 transition retained ownership through both cancellation and commit, with exactly one native terminal outcome in each test; the local A hold remained valid until host reset. `OPEN` did not change the gesture recognizer, progress, animator, controller stack, or B's navigation authority. This establishes that later publication must respect a still-active UIKit terminal boundary; Gate A does not implement that handoff.

Focused evidence: five selected `OPEN` scene tests passed (local hold/focus/geometry/identity, accepted touch plus new-input rejection, accepted native scroll, interactive Back cancellation, interactive Back commit), zero failures on their final simulator runs. The Dart old-Element admission test passed 2/2. Four directly affected ABI-v4-compatible native regressions passed for programmatic page push, programmatic page pop, session reset, and nested Navigator containment; the one-visible-window regression passed in isolation. An earlier scroll attempt timed out because no automation gesture was sent; the rerun with the actual gesture passed. A grouped one-window check also encountered a transient test keyboard window after the focus fixture; the isolated scene regression passed. A mounted Dart-v5 regression was attempted but cannot run against iOS ABI v4: the app fails exact ABI negotiation before its fixture mounts, so it is **not counted as a pass**. After the owner unlocked the physical iPhone 14 Pro Max running iOS 27.0.1, the focused scene-backed `testPublicationOpenKeepsRealOldViewInertAndSiblingLiveInScene` passed in Profile configuration (1 executed, 0 failures; result bundle `Test-Runner-2026.10.04_08-56-55-+0100.xcresult`). It checked retained A identity and geometry, first-responder continuity and subsequent A focus rejection, live B focus/actions, accessibility isolation, stale-mutation rejection, resize, and reset. The test disabled the app idle timer while it ran. The physical run did not inject touch, scroll, or interactive Back gestures, so those physical controls remain unverified; their simulator runs are the stated Gate A gesture evidence.

The earlier pre-publication blank-slot reproduction remains valid as the defect this work addresses; it was not rerun as a claim that publication is complete. Gate B staging is recorded below. Gates C–E, coherent publication, iOS ABI v5, matched Dart/iOS runtime acceptance, and the remaining ADR-0025 matrix are still open. Android was not changed. `ANDROID-INITIAL-PRESENTATION` remains **PASS**; `ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Broader Phase 14B and Phase 14C were not resumed.

## ADR-0027 iOS STAGE / real-candidate containment proof (4 October 2026)

**Gate B: PASS for the internal production host path on the current worktree.** The scene-backed iOS 26.0 iPhone 17 Pro Simulator test and a focused Profile run on the physical iPhone 14 Pro Max each passed. This proves real native staging and route preparation; it does **not** claim Dart-v5/iOS runtime compatibility, drawability, or coherent publication. iOS continues to advertise ABI v4 and to reject an external v5 packet.

The scope is old A's immediate native `UIView` parent, held by the passing `OPEN` gate. The accepted identity contains the current session epoch, boundary node 100, publication ID 1, published generation 0, and candidate root 104. Revision 1 stages the candidate; later revisions advance consecutively through route preparation, `contentReady`, and geometry/manifest updates. The stage uses the existing mutation validator, view factories, one native registry, and `NativelyPageNavigation` adapter. The real future objects remain stable: candidate root `UIView` 104, Navigator container `UIView` 105, its `UINavigationController`, initial route controller, and content-root `UIView` 106. A host-owned, scope-local, hidden `UIView` compartment is inserted beneath the same boundary, above the old A hit shield; it is neither another registry nor a second root/window. The candidate's Navigator controller is contained by the **nearest** enclosing `UIViewController`, not the application root, and its route/content views reach the existing scene window through that real hierarchy.

The candidate's prospective local frame was `(10, 15, 300, 200)`, distinct from old A's frame, within the boundary's actual clipping and RTL environment. The route controller received genuine metrics from its own staged viewport and window; the test independently decoded the emitted width, height, safe-area insets, and RTL direction and compared them with UIKit's current route view. The existing `viewIsAppearing` route-preparation lifecycle was left to UIKit, but its route-transaction begin is suppressed while the owner is staged. The canonical mutation stream created the real content root and editor/control/scroll descendants; `contentReady` for the exact emitted metrics generation was accepted through the existing navigation protocol. After the boundary changed width, stage revision 5 applied a `(10, 15, 280, 200)` candidate frame; a newer route metrics generation and matching 280-point viewport were observed without recreating the candidate root, Navigator, route controller, or content root. The new generation consumed matching `contentReady`; a stale-generation manifest rejected, and the matching navigator/presentation/content-root/generation manifest accepted at revision 7.

The pre-final Gate B audit compared ADR-0023's native *preparation lifecycle* with its distinct visible-transition/settlement stage, ADR-0027's explicit STAGE admission for `prepare`/`contentReady`, the accepted iOS UIKit containment design, and Android's action-1/2-only STAGE validator. The earlier iOS action-1-through-4 allowance was too broad: action 3 requested route begin, action 4 could acknowledge a terminal outcome, and `viewIsAppearing` could begin the staged transaction automatically. None is needed to keep the real controller attached or measured. iOS STAGE now rejects actions 3 and 4 before side effects; the staged appearance path records content layout but does not begin the route transaction. The scene-backed negative controls rejected both commands, found the candidate transaction still eligible for a future begin, and observed no began, settled, or released candidate-navigation event. UIKit still owns its internal appearance and initial containment. This does not give the candidate published visibility, input, Back, committed Navigator revision, or result authority. Route begin/settlement belongs to a later publication gate, which must prove its own ordering before iOS ABI v5 admission.

The compartment remained hidden, non-interactive, and inaccessible as application content even after `contentReady`. The candidate editor could not acquire first responder, its control callback was suppressed, a hit in its scroll region did not enter the staged subtree, and the candidate Navigator's Back gesture was disabled. No `accessibilityViewIsModal` was set. Old A stayed visible in its published slot, with its `OPEN` shield and accessibility exclusion intact. B remained a separate accessible sibling: its control callback fired, its editor retained first responder, and its existing native views and controller identities survived a real adapter-driven initial route, push, and pop while A staged. B's controller remained under the same nearest containing controller.

Validation occurred before native side effects for a bad candidate parent, skipped revision, wrong epoch/boundary/publication/generation/candidate ID, conflicting duplicate payload, invalid prospective geometry, and a premature or stale manifest. An exact duplicate stage reused the same candidate, compartment, and controller. Detaching the boundary from the scene made the next stage fail `PUBLICATION_PLATFORM_UNAVAILABLE` without replacing the candidate; reattachment allowed the same next revision. Reset removed the compartment and controller containment, cleared staged ownership, and rejected a late old-epoch stage. The literal Dart-v5 STAGE fixture decoded internally in Swift with its expected identity, revision, manifest, and nested mutations; truncated, overlong, and malformed bodies rejected. The normal external v5 bootstrap remained rejected by iOS ABI v4.

Focused validation: before the authority audit, the simulator STAGE/literal-fixture run executed **2 tests, 0 failures**; five directly affected simulator regressions passed for `OPEN`, programmatic page push/pop, session reset, and nested Navigator containment. After narrowing STAGE, the scene-backed authority test passed again on the iOS 26.0 iPhone 17 Pro Simulator (**1 test, 0 failures**) and the physical iPhone 14 Pro Max in Profile (**1 test, 0 failures**). The literal fixture and other regressions were unchanged by that narrow correction and were not repeated. The physical test disabled the app idle timer while it ran. An initial physical attempt lacked a test-target signing team; another Profile build lacked `@testable` support; a Debug launch hit Flutter's physical-device debug restriction. The passing Profile command supplied the repository's existing development team and enabled testability as build overrides, without changing the project. No unrelated gestures or full mounted Dart-v5 flow were claimed from the physical run.

Gate C is recorded separately below. Gate D must prove traversal-coherent `PUBLISH`/`PUBLISHED` handoff and exact staged-object adoption. Abort, supersession, status recovery, stale-event handling, dependent boundaries, the full ADR-0025 acceptance matrix, and eventual matched Dart-v5/iOS runtime integration remain open. The pre-publication blank-slot reproduction is still a defect until coherent publication passes. Android production code and its status were unchanged: `ANDROID-INITIAL-PRESENTATION` remains **PASS**, and `ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Broader Phase 14B and Phase 14C were not started.

## ADR-0027 iOS DRAWABLE / current-revision native readiness proof (4 October 2026)

**Gate C: PASS for the internal iOS host path on the current worktree.** The existing scene-backed Gate B candidate is checked in place after `STAGE`; no view, controller, content root, or Navigator is recreated. A nonempty accepted required-presentation manifest and the exact current publication identity/revision identify the candidate; the existing registry, stage owner and route owner establish which native objects are eligible. A different revision or identity cannot reuse the cached evidence. The standard 60-byte `publication` DRAWABLE event carries the exact five identity fields, revision, tag 1 and phase 2. An exact duplicate STAGE causes no second event. The shared Dart admission test confirms that an old revision event cannot restore current readiness after a newer stage is accepted.

The native condition set checks: (1) the same held old A and shield at the published boundary, plus the same hidden, input-disabled and accessibility-hidden candidate under that boundary; (2) the candidate root, Navigator container, `UINavigationController`, route controller and required content-root attachment in the real window/scene; (3) nonempty expected boundary-local frame and bounds, clipping, effective layout direction and resolved UIKit layout after `layoutIfNeeded()` on the attached hierarchy; (4) current safe area, traits, window and boundary geometry; and (5) every manifest entry's exact Navigator/presentation/content-root IDs, live route metrics generation, matching existing `contentReady` generation and current route environment sample. The host owns identity, manifest, staging and input exclusion; UIKit owns the actual containment, window, geometry and environment facts; the existing navigation owner owns route metrics and `contentReady`. Each condition prevents a specific stale or incomplete handoff: a changed stage, detached/wrong native object, empty or moved slot, changed environment, or unmaterialized route. Current UIKit properties and the existing route protocol can prove those facts without a pre-draw imitation, pixel check, timer, route begin or settlement.

The scene test starts with old A visible and B live, then uses the exact Gate B candidate and actual route metrics. No DRAWABLE appears before the current manifest and matching `contentReady`; after readiness it observes one exact event while old A stays attached and visible, candidate A stays hidden/inert/non-focusable, and B retains focus, input and independent page push/pop. The existing Gate A/B tests cover B accessibility continuity; Gate C does not claim a new accessibility traversal. A boundary resize and new route metrics invalidate the old evidence; an old manifest generation rejects, and a newer revision emits only after matching `contentReady`. A changed candidate frame invalidates readiness even when moved back until the next accepted stage. A wrong content-root manifest rejects without damaging the candidate. Boundary detachment invalidates readiness; reattachment plus a new stage can prove the same objects again. Reset clears the stage and rejects an old-epoch stage. Candidate navigation `begin`, settlement and release events remain absent, and the candidate owns neither Back nor a committed Navigator revision.

The iOS 26.0 iPhone 17 Pro scene-backed test passed **1 test, 0 failures**. The same focused scene-backed test passed on the physical iPhone 14 Pro Max running iOS 27.0.1 in Profile configuration, **1 test, 0 failures**; the test disabled the device idle timer while running. The shared Dart stale-event admission test passed **2 tests, 0 failures**. `git diff --check` passed. iOS still reports ABI v4; the normal Dart-v5/iOS-v4 bootstrap mismatch remains intentional. This internal gate does not implement `PUBLISH`, `PUBLISHED`, snapshot promotion, published-generation advance, or coherent first-frame replacement. Gate D and the ADR-0027 recovery/dependent-boundary protocol remain open, as do the remaining ADR-0025 acceptance items. Android was untouched; `ANDROID-INITIAL-PRESENTATION` remains **PASS**, `ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Broader Phase 14B and Phase 14C were not started.

## ADR-0027 iOS PUBLISH ownership stop (4 October 2026)

**Gate D: STOPPED for architecture review; PUBLISH/PUBLISHED is not implemented.** A scene-backed UIKit control on the existing iOS 26.0 iPhone 17 Pro Simulator removed an old `UIView` branch during a real, already-accepted `UIButton` drag. It reported `Touch cancelled` on both targeted runs, rather than the ordinary touch-up terminal. The temporary control code was removed after the run. Detaching old A immediately during an accepted touch therefore violates Gate D's requirement to let UIKit ownership reach its natural terminal boundary.

The host can inspect public tracking state for particular `UIControl` instances, but old A may contain arbitrary `UIView` responders. UIKit's public responder contract supplies touch begin/move/end/cancel callbacks to each receiver; it does not supply a general active-touch query for a `UIView` subtree. Deferring every unsafe removal would require a touch-lifecycle tracker or a narrower, explicitly accepted publication contract. The current Gate D forbids the tracker. No production Swift, wire ABI, Dart publication, or Android implementation was changed for this stopped gate. Gates A–C retain their previously reported PASS evidence; iOS still advertises ABI v4. The blank-slot defect remains open until a coherent handoff is approved and proved.

## ADR-0028 publication-interaction architecture resolution (4 October 2026)

The Gate D stop and its two UIKit `Touch cancelled` observations remain valid historical evidence. The completed ownership review found that requiring every arbitrary old-subtree touch to end before real removal would need a generic touch-lifecycle tracker, because UIKit has no general public active-touch query for a `UIView` subtree. Under the ADR governance rule, the project owner explicitly approved the new successor [ADR-0028](../adr/0028-platform-native-terminal-outcomes-during-publication.md) on 2026-10-04. It changes only that overbroad structural-publication terminal requirement: `OPEN` still preserves already accepted interactions without proactive cancellation, while successful exact-revision `PUBLISH` may let UIKit naturally cancel an ordinary touch whose owning view is genuinely removed. No old native terminal callback may regain logical or navigation authority, and Natively may not synthesize or force cancellation.

This decision does not broaden the current proof. View-local recognizer and `UIScrollView` cases need focused public-platform evidence before Gate D claims them. First-responder/editing/IME release remains a separate readiness requirement. Active page/Back, modal/sheet, FragmentManager, predictive, and Material lifecycles retain their own terminal boundaries under ADR-0024/0025. The next separate Gate D task must revalidate exact `DRAWABLE` evidence, adopt the staged object through the canonical diff, prove a synchronous coherent UIKit handoff with no blank eligible traversal, observe only UIKit-native terminal behavior for the held ordinary button touch, reject stale old callbacks, and emit `PUBLISHED` before Dart snapshot promotion or ADR-0023 route begin. It must stop on an unproven recognizer, scroll, focus/IME, or independent-transition ownership case rather than adding a generic tracker.

Gates A, B, and C remain **PASS**; Gate D `PUBLISH`/`PUBLISHED` is **NOT IMPLEMENTED**. The iOS host still advertises ABI v4, and the blank-slot defect remains open. Android production code and evidence are unchanged: `ANDROID-INITIAL-PRESENTATION` is **PASS** and `ANDROID-PAGE-FORWARD-TRANSITION` is **OPEN**. Phase 14B remains **IN PROGRESS**; Phase 14C has not started. This architecture-only update changes no ABI, public API, production source, or tests.

## ADR-0027 / ADR-0028 iOS PUBLISH / PUBLISHED coherent handoff proof (4 October 2026)

**Gate D remains IN PROGRESS.** The preceding architecture stop is historical: accepted ADR-0028 permits UIKit's natural terminal outcome when a successful structural publication removes an ordinary view-owned interaction. The internal production iOS host now decodes the shared v5 PUBLISH body and emits the exact PUBLISHED event while continuing to advertise external ABI v4. The normal external v5 packet and matched Dart-v5/iOS-v5 bootstrap remain Gate E work.

A scene-backed production-host test on the existing iOS 26.0 iPhone 17 Pro Simulator passed the internal PUBLISH path, including: old-A first-responder rejection without forced resignation; B-first-responder continuity; one-point candidate-frame invalidation and recovery only through a new STAGE revision; wrong identity, baseline, revision and malformed final-diff rejection before effects; adoption of the same candidate root, Navigator view, `UINavigationController`, route controller and content root; old-root, shield and staging-compartment removal; staged-owner cleanup; generation advancement; exact duplicate replay without reapplication; PUBLISHED before the existing navigation BEGAN/SETTLED path; normal A and B push/pop after publication; a second A publication with the previous generation as baseline; and reset rejection of an old-epoch request. A display-link observer in that scene saw eligible frames before and after the synchronous handoff and no blank eligible frame; it cannot inspect a traversal inside the main-thread mutation call. The shared Dart publication admission and engine flush tests passed separately. The literal shared v5 PUBLISH fixture test passed in isolation. No second renderer, registry, differ, touch tracker or publication animation was added.

A separate, disposable UIKit control passed one automated simulator UI test covering structural removal during a view-local pan, `UIScrollView` drag and deceleration. Its temporary source was removed afterward. That control exercises UIKit ownership, **not** the production PUBLISH path, so it cannot close the required production interaction rows. A subsequent scene-backed production-touch fixture displayed on the iPhone 17 Pro Simulator, but the simulator input bridge rejected every click and drag with `noWindowsAvailable` before UIKit received input. Those attempts establish neither a pass nor a production regression. The unfinished fixture and its temporary launch setting were removed. The existing OPEN real-input tests and interactive-back overlap tests remain their earlier Gate A evidence; a broader rerun was also stopped because its manual-touch gate waited for an input that was not delivered, and is not counted as a pass or failure.

Still **OPEN for Gate D**: real accepted UIButton touch crossing production PUBLISH, production-path view-local recognizer and scroll drag/deceleration outcomes, active ADR-0024 transition rejection at PUBLISH, post-publication accessibility traversal, and a focused physical-device confirmation if practical. Do not infer these from the structural control or the synchronous unit path. The application-facing blank-slot defect also remains open pending matched-runtime Gate E. ADR-0025's other open rows are unchanged. Android production was untouched; `ANDROID-INITIAL-PRESENTATION` remains **PASS** and `ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Gate E is **OPEN**, Phase 14B is **IN PROGRESS**, and Phase 14C has not started.

## ADR-0027 / ADR-0028 iOS Gate D production interaction and accessibility acceptance (4 October 2026)

**Gate D: PASS for the internal iOS production-host path on the current worktree.** This section supersedes the open Gate D interaction rows immediately above; the earlier UIKit-only control and `noWindowsAvailable` input-bridge failure remain historical evidence, not product regressions. The bridge could display the Simulator fixture but could not enumerate an input window, so it returned before UIKit received a touch. The replacement delivery path is XCUITest against an opt-in, scene-backed Runner fixture using the real `NativelyIosHost`, `OPEN`, `STAGE`, current-revision `DRAWABLE`, canonical `PUBLISH`, and `PUBLISHED`. The fixture bypasses Dart startup only under its explicit test launch argument; ordinary app launch is unchanged. No production publication or navigation code changed for this closeout.

The button test held a real `UIButton` press after UIKit reported touch-down and `isTracking`; while it remained tracked, the fixture completed preparation and called production `PUBLISH`. UIKit synchronously delivered `.touchCancel` as its own terminal outcome during removal of the real old-A owning view. The observed order was `PUBLISH-start,UIKit-cancel,PUBLISHED,PUBLISH-return`. Natively neither invoked cancellation nor disabled the control. The old `onPressed` count remained zero, including after UIKit's synchronous callback; the old view and its accessibility controls disappeared. The same previously staged candidate button and root were adopted (`candidateRetained=true`), its native navigation began only after `PUBLISHED`, and both the candidate and independent B button were discoverable, hittable and activatable through XCUITest accessibility queries. Their host event counts each advanced once, while old A stayed at zero. The focused internal Gate D scene test already established removal of the staging compartment and accessibility exclusion flags; the application-facing query found no old button, pan target or scroll view and found the published candidate and B separately. B remained actionable, so the boundary did not become globally accessibility-modal. No candidate was rebuilt after publication.

The production-path pan test delivered a real drag until the old-A view-local `UIPanGestureRecognizer` reached its active state, then called `PUBLISH`. UIKit reported the recognizer's terminal state as **cancelled**; publication succeeded, old application authority remained absent, the candidate was retained, and B stayed hittable. The scroll-drag test entered native `UIScrollView.isDragging`, called production `PUBLISH` while dragging, and observed UIKit's **drag-ended** terminal callback; publication succeeded with the same candidate and live B. The separate deceleration test released a real fast drag, observed `isDecelerating == true` in `scrollViewWillBeginDecelerating`, and called production `PUBLISH` there. At entry UIKit reported a decelerating scroll; after structural removal `isDecelerating` was false and no stale old action ran. The test did not force a deceleration stop or infer this state from elapsed time. All three used the same real old publication boundary and current drawable candidate. No generic touch/recognizer tracker, swizzle, synthetic state, timer, or custom accessibility tree was added.

For ADR-0024 overlap, the fixture installed a real `NativelyPageNavigation` under old A and prepared two pages after the scene appeared. XCUITest delivered a left-edge gesture. At `transitionCoordinator?.isInteractive == true`, the fixture attempted production `PUBLISH` whose canonical removal would delete that navigation owner. The host returned `publicationPlatformUnavailable`: the owner remained identical, the candidate stayed unpublished, and there was no `PUBLISHED` or authority transfer. UIKit then supplied exactly one terminal settlement in each focused run: **cancelled** with two pages retained and **committed** with one page remaining. PUBLISH did not pop, cancel, animate, or take over the accepted gesture.

Focused simulator evidence on the iOS 26.0 iPhone 17 Pro: button, view-local pan, active scroll drag and scroll deceleration each passed as individual production-path XCUITests (four tests, zero failures in the selected run). The Back cancel and commit tests passed together after the test-only scene-appearance precondition was corrected (two tests, zero failures). The earlier combined run's Back-commit failure was a **TEST PRECONDITION FAILURE**: its test fixture tried to prepare its navigation owner before the root controller appeared; the same run's four ordinary interaction tests passed, and both Back outcomes passed after the fixture timing correction. The previous `noWindowsAvailable` attempts were **HARNESS / INPUT DELIVERY FAILURE**. No delivered production input exposed a product failure or architecture conflict.

The narrow physical confirmation used the iPhone 14 Pro Max on iOS 27.0.1. A Profile Runner with the same opt-in fixture was built, installed and launched foreground; the fixture disabled the idle timer while active. The signed XCUITest button case passed **one test, zero failures**: UIKit cancelled the tracked old button synchronously, `PUBLISHED` followed before PUBLISH returned, the staged candidate object survived, old A remained absent, and candidate and B actions each reached the host once. This physical run does not claim pan, scroll, or Back physical coverage. The simulator and physical Runner fixture builds succeeded. No Dart/shared tests were repeated because no Dart or production code changed; the previously passing core PUBLISH, wire, shared admission, scene and navigation regressions remain the Gate D core evidence recorded above. `git diff --check` passed. The test-only launch controller and fixture remain as focused acceptance regressions; temporary per-frame/debug probes were removed.

iOS still advertises **ABI v4**; external publication packets and a matched Dart-v5/iOS-v5 application are **Gate E OPEN**. Gate D's internal native acceptance is not application-facing proof that the pre-publication blank-slot reproduction is fixed. The broader ADR-0025 matrix remains open, **Phase 14B remains IN PROGRESS**, and **Phase 14C has not started**. Android production was untouched: `ANDROID-INITIAL-PRESENTATION` remains **PASS** and `ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**.

## ABI-v5 publication recovery protocol — historical checkpoint (4 October 2026)

**IN PROGRESS; not an ABI-v5 completion or iOS Gate-E claim.** The current Dart
transport encodes `ABORT` and `QUERY_STATUS` and decodes `ABORTED`, `STATUS`, and
`FAULT` with exact identity and revision. The Android v5 host and the iOS
internal production host hold terminal evidence for exact status/replay, reject
conflicting duplicates, and invalidate staged descendants when an ancestor
terminates. iOS external decoding still advertises v4 and rejects v5 packets.
Literal cross-language recovery packets, malformed-record checks, focused
host recovery tests, and a mounted Android lost-`PUBLISHED` replay regression
have passed; the latter used the retirement Dart entry point on the existing
API-36 emulator and observed one test with zero failures.

The single-request, no-slot, and internal iOS zero-candidate gaps recorded
above are superseded by the focused completion record below. The historical
recovery/status evidence remains valid. iOS external ABI v4 and matched-runtime
Gate E remain unchanged.

## ADR-0027 per-boundary publication admission and zero-root completion (4 October 2026)

**PASS for the current scoped protocol-completion task; Gate E NOT STARTED.**
The root now owns pending, open, and successor admissions by coherent native
boundary, with exact request identity for stage revisions, metrics, drawability,
status, and terminal evidence. Publication IDs and generations remain per
boundary. An unpublished candidate's nested admission remains subordinate;
ancestor failure invalidates it without blocking an independent sibling. The
published old-tree ancestry, boundary geometry, sibling order, and unexplained
sibling frame changes are checked before treating different boundary IDs as
independent. A sibling whose own native properties change may update its frame
outside that publication. Coupled or overlapping replacements reject rather
than merge arbitrary snapshots or introduce a global queue.

The engine retains one canonical published `NativeTreeSnapshot`. Bootstrap keeps
pending `PUBLISHED` projections by exact identity and promotes only the accepted
boundary into the **current** canonical tree. In focused tests, A then B yields
`A-new/B-old` then `A-new/B-new`; B then A yields `A-old/B-new` then
`A-new/B-new`. Lost-terminal recovery in either order, duplicate terminal
evidence, abort/fault on one sibling, same-boundary successor, dependent-child
invalidation, and per-boundary ID/generation isolation preserve the other
boundary. The mounted `runApp` bootstrap tests promote two pending no-slot
requests in either order without rewinding the first promotion.

ADR-0027 permits `candidateRootId=0` for a coherent no-slot/removal candidate
and `oldRootId=0` for insertion/first publication. Dart uses the same canonical
diff for each, with no fake native candidate or old node. Wire tests preserve
both zeros through OPEN, STAGE, and PUBLISH. Android host tests pass removal,
insertion, sibling independence and dependent invalidation. The internal iOS
production host passes a scene-backed no-slot removal followed by zero-old
insertion while retaining the unrelated sibling's identity and order. Its
external decoder still advertises ABI v4 and rejects v5 packets.

Focused checks on this worktree: Dart publication admission and retirement
**25 passed**, bootstrap **45 passed**, engine flush **21 passed**, publication
wire **13 passed**; changed Dart source/tests analyze cleanly. The targeted
Android host Gradle command passed, including four publication tests. The
mounted Android recreated-Navigator test also passed through exact native
`PUBLISHED` evidence and a committed new A route. Both hosts now wait for a
staged Navigator's route manifest before reporting `DRAWABLE`; the focused
iPhone 17 Pro Simulator STAGE/content-ready scene test passed after this
correction. The same simulator also passed the scene-backed no-slot/zero-old
insertion and recovery/status/abort-replay regressions (2 tests, 0 failures)
after the readiness change. Existing Gate D interaction and publication
evidence above is retained; navigation and native
interaction ownership were not changed in this slice. `git diff --check` passed.

The scoped ADR-0027 publication gaps are closed on the current worktree.
**Phase 14B remains IN PROGRESS.** Matched Dart-v5/iOS-v5 Gate E is ready to
resume but was not started, and no application-facing iOS-v5 claim is made.
`ANDROID-INITIAL-PRESENTATION` remains **PASS**;
`ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Phase 14C was not started.

## iOS Gate E matched ABI-v5 runtime — historical partial evidence (4 October 2026)

**IN PROGRESS.** The normal iOS external decoder now accepts the five ABI-v5
PUBLICATION actions and dispatches them to the existing production publication
handler. It advertises ABI v5, matching Dart and Android; the ordinary
`natively run -t lib/navigation_retirement_main.dart` startup connected on the
existing iOS 26.0 iPhone 17 Pro Simulator without the Gate-D launch fixture.
The scene-backed external packet test passed OPEN → STAGE → DRAWABLE → PUBLISH →
PUBLISHED and exact QUERY_STATUS replay through the normal host dispatcher.
Its focused external-path extension also passed malformed OPEN/STAGE/PUBLISH
rejection before native effects, a live successor QUERY_STATUS, external ABORT,
terminal STATUS/ABORTED replay, unknown-identity STATUS, and stale-epoch
QUERY_STATUS rejection after reset. The targeted scene test completed with
zero failures on the existing iPhone 17 Pro Simulator.
The focused zero-root scene test now sends both `candidateRootId == 0` removal
and `oldRootId == 0` insertion through the external ABI-v5 packet decoder. Each
reached DRAWABLE and PUBLISHED, and the unrelated sibling remained attached;
that targeted test also passed on the same Simulator.
The staged route/content-ready scene test also passed after STAGE validation was
narrowed to require the prepared route, exact content root, and measured
generation before content attachment; DRAWABLE still requires ready attached
content.

The real app exposed a Gate-E integration defect: after Remove A and Recreate A,
Push A detail was visible but did not navigate. UIKit had delivered the new
route's `viewIsAppearing` during staging before contentReady, and did not deliver
it again after PUBLISHED. The initial route therefore lacked the layout proof
needed for its later navigation BEGIN. The iOS host now retains that staging
appearance fact and confirms current route-local UIKit layout only after
PUBLISHED, when BEGIN is admitted. It does not begin or settle the unpublished
route during STAGE. In the connected normal runtime, Remove A → Recreate A →
Push A detail opened detail; Pop A detail returned with `A result: done`.
Push/Pop B detail likewise returned `B result: done`. A second recreation and
push succeeded in the focused live run. The affected scene tests passed and
the temporary diagnostics were removed.

For the first real A recreation, the normal `natively run` build was relaunched
with an observation-only `CADisplayLink` in the ordinary Runner scene (no
Gate-D launch argument or replacement rendering path). It observed the old
`A retired` view, then sampled 1,035 eligible display callbacks through the
handoff before three callbacks with the new `Push A detail` control. Zero
callbacks found both old and new A absent. The observer did not gate or delay
publication and was removed from the source after the capture. In the same
installed Dart-backed app, A detail opened and popped with `A result: done`, B
detail opened and popped with `B result: done`, and a second Remove A → Recreate
A → Push A detail succeeded. This is Simulator view-hierarchy/display-callback
evidence, not a physical-device or pixel-level claim.

The focused Dart boundary test (`publication_open_admission_test.dart`) passed
19 tests, including lost-terminal recovery and both independent-sibling event
orders. The four ABI-v5 Dart wire files passed 13 tests covering literal
fixtures and malformed publication bodies. These results complement the iOS
external decoder/status tests above; they do not alone constitute a single
matched-runtime lost-PUBLISHED test.

A later combined iOS run passed the three focused external handoff, zero-root,
and staged-content scene tests. Its two external-swipe overlap cases did not
receive an accepted Simulator gesture and therefore do not establish a Gate-E
interaction result. A cancellation-only retry had the same input limitation;
the tests timed out waiting for UIKit to begin the interaction. The previously
recorded Gate-A interaction evidence remains valid for its stated scope.

This proves the reported unresponsive-button path on that Simulator. It does
not by itself complete Gate E's remaining lost-terminal integration,
physical-device, or interaction/accessibility matrix. The sampled
application-facing blank-slot path passed on the iOS 26.0 Simulator, while the
full Gate-E completion claim remains open. Phase 14B remains **IN PROGRESS**;
Phase 14C has not started. Android production behavior was not changed;
`ANDROID-INITIAL-PRESENTATION` remains **PASS** and
`ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**.

## iOS Gate E matched-runtime final closeout (4 October 2026)

**PASS for the exercised iPhone 17 Pro iOS 26.0 Simulator configuration.** This
section is the current Gate-E status and supersedes earlier checkpoint wording
that calls Gate E open, in progress or not started. It does not remove the earlier
blank-slot, unresponsive-button, or undelivered-gesture evidence. The current
worktree retains the iOS external ABI-v5 decoder, the production publication
path, and the staged-route activation correction. The ordinary Runner starts
the real Dart-v5 app; it does not use the Gate-D native launch fixture. The
staged route receives real UIKit appearance and metrics, then contentReady, but
no navigation BEGIN or settlement before PUBLISHED. After PUBLISHED, BEGIN
checks current UIKit layout rather than manufacturing another appearance
callback. A stale staging layout fails that check. The ordinary non-publication
startup test remains green.

| Gate-E closeout item | Status and evidence |
| --- | --- |
| External iOS ABI v5, exact bootstrap version, OPEN/STAGE/DRAWABLE/PUBLISH/PUBLISHED, ABORT/QUERY_STATUS and terminal events | **PASS.** Normal external decoder, normal scene and real matched app path. Malformed records reject before effects. |
| Recreated A, actionable A detail/result, independent B detail/result, second A publication | **PASS.** Real `natively run` Simulator flow; A and B each returned `done`, and the second A recreation/push succeeded. The second request uses the prior publication identity/generation baseline. |
| Coherent first eligible display traversal | **PASS on Simulator.** The retained observation-only display-link capture sampled 1,035 eligible callbacks and found zero with both old and new A absent. The temporary observer was removed after capture; this is view-hierarchy evidence, not pixel or physical-device evidence. |
| Zero-root removal and zero-old insertion | **PASS.** Both external ABI-v5 scene cases reached DRAWABLE/PUBLISHED with the unrelated sibling retained. No repeat was needed because this closeout did not change that path. |
| Staged-route activation, ordinary startup, stale layout, reset/stale epoch | **PASS.** Focused scene tests passed: staged appearance/contentReady does not begin navigation, post-PUBLISHED current-layout admission begins and settles, stale layout is rejected, ordinary startup stays on its existing path, and old-epoch OPEN/STAGE/PUBLISH/ABORT/QUERY_STATUS cannot affect the reset host. |
| Lost first PUBLISHED and explicit one-shot recovery | **PASS.** A test-only forwarding hook withheld exactly the first production PUBLISHED packet after native PUBLISH had succeeded. The Dart committed snapshot still contained old A and no candidate A before recovery. One explicit QUERY_STATUS produced one STATUS and replayed the cached, byte-identical PUBLISHED. No timer, polling or second PUBLISH was used. |
| Promotion, duplicate terminal, route settlement | **PASS.** The recovered terminal changed the committed boundary from old A to candidate A once; A BEGIN and SETTLED each occurred once. Re-delivering the exact PUBLISHED left committed boundary nodes, native candidate identity and route counts unchanged; the existing Dart boundary test independently asserts unchanged snapshot identity on a duplicate. The acceptance harness observed one STATUS and no further query. |
| B identity and boundary-locality | **PASS.** The matched test retained the same B `NativelyPageNavigation` and native container objects through A publication and recovery. B remained actionable. Existing 19 passing Dart boundary tests cover both orders of independent A/B publication and ensure late A evidence cannot rewind B. This fixture did not mount a B editor, so it makes no B-editor identity claim. |
| Matched app accessibility | **PASS on Simulator.** Application-facing XCUITest found old `A retired` absent after publication, new `Push A detail` present/hittable/actionable, and B present/hittable/actionable. It pushed and popped both details and observed both `done` results. This used the real Dart app and its native accessibility hierarchy, with no semantic overlay. |
| Fresh matched interactive-Back overlap | **NOT REQUIRED BY CURRENT GATE.** Gate E changed external decoding/bootstrap and the post-publication initial-route layout check, not UIKit interactive ownership. ADR-0024/Gate-D production-host interaction checks remain authoritative; the affected external and staged-route core regressions were rerun. Earlier Simulator overlap attempts delivered no gesture to UIKit and remain recorded as a **harness/input-delivery limitation**, neither a product failure nor a pass. |
| Physical matched-runtime confirmation | **PASS as additional evidence; not required by the current gate.** The Gate-E specification calls for a narrow device run *if practical*. On the connected iPhone 14 Pro Max, the normal Dart-v5/iOS-v5 app completed Remove A → Recreate A → Push/Pop A and Push/Pop B; both results became `done` in one targeted application-facing UI test (1 test, 0 failures). An earlier unsigned test-runner install failed with `0xe8008018`; overriding the standalone test project's default disabled signing for this run resolved it. The normal `natively run` CLI also lost its service connection after launch, so this is a device UI-flow result, not proof of a persistent CLI attachment or physical display-callback continuity. |

The focused iOS Simulator closeout covered five distinct passing tests:
external handoff/stale epoch, staged-route readiness/stale layout, ordinary
startup, matched lost-PUBLISHED recovery, and the application-facing
accessibility flow (with the recovery regression rerun after its assertion was
corrected). The additional physical matched-app UI test passed. The previously
passing 19 Dart boundary tests and 13 ABI-wire tests remain applicable; no
production Dart semantics changed in this closeout.
Temporary display and log diagnostics were removed. The conditional snapshot
controls and packet-forwarding hook remain test-only regression fixtures and
have no production event-loss switch. No second renderer, registry, differ,
snapshot, readiness timer or UIKit lifecycle callback was added.

The recreated-A blank-slot and unresponsive post-publication A button defects
are **closed for the exercised iOS Simulator configuration**. The iOS external
ABI is v5. Phase 14B remains **IN PROGRESS** because unrelated ADR-0025 rows
remain open, including held iOS sheet dismissal, old/new retirement-lifetime
overlap, the broader stale-event matrix, timed idle traffic, Android retiring
editor cleanup and fresh Material predictive-cancel evidence. Android production
was unchanged; `ANDROID-INITIAL-PRESENTATION` remains **PASS** and
`ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN**. Phase 14C was not started.

## 4–5 October: sheet bottom edge and current Phase 14B audit

`IOS-SHEET-FAST-EXPANSION-BOTTOM-GAP` was visible in the owner's blue-sheet
recording during fast upward expansion: the painted Dart content briefly ended
above the native sheet's rounded lower edge. The blue view is the registered
route content root inside `NativelyRouteViewController`, not the sheet's own
background. Test-only frame sampling found the native route viewport could
advance up to 64 points ahead of that root during a detent resize; it also
confirmed that the route/content identities stayed stable. This is a Natively
layout-consumption delay, not evidence that UIKit selected the wrong detent.

The production correction dispatches the existing runtime-frame request from
`viewDidLayoutSubviews` only when a live sheet publishes a changed metrics
generation. Dart still performs the canonical child layout; UIKit retains the
sheet gesture, detents and transition. It adds no timer, polling loop, new
publication transaction or second sizing algorithm. The corrected targeted
XCUITest sampled 24 resize frames with **zero** content-root/viewport bottom
gap. A separate scene-backed `RunnerTests.testSheetContentTracksNativeDetentResize`
sampled 121 layout/display callbacks with a zero maximum bottom gap, a 34-point
safe-area bottom inset and stable route/content-root identities. The UI test
also expanded, contracted and reused the same sheet before ordinary result
settlement. These are iOS 26.0 iPhone 17 Pro **Simulator** results. On 5 October,
the physical iPhone 14 Pro Max running iOS 27.0.1 passed the same scene-backed
geometry test: 121 frame samples, zero maximum bottom gap, 34-point bottom
safe-area inset, one test passed and zero failed
(`/tmp/natively-sheet-physical-geometry.log`). The mounted XCUITest
`testNativelySheetFastExpansionGeometry` also passed on that phone (one test,
zero failures, `/tmp/natively-sheet-physical-touch.log`). It performed a fast
upward drag, slow downward drag, and slow upward drag, then confirmed the same
sheet stayed actionable and ordinary pop settled to `done`. That touch test
does not capture frame geometry or prove visual continuity at every point in
the held drag; project-owner after-fix visual sign-off is not recorded. No
independent stock-UIKit blue-child control was run for that earlier bottom-gap
investigation; the measured lag is between
Natively's own child root and UIKit's live route viewport. The owner recording
is before-fix visual evidence, and the zero-gap frame samples are after-fix
geometry evidence on both named configurations. The final native visual
comparison therefore remains OPEN.

### `IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP` — stock UIKit motion on tested configurations

The owner's `ScreenRecording_10-05-2026 06-23-22_1.MP4` shows a different
event during slow upward expansion: at approximately 3.815–3.832 seconds and
18.391–18.407 seconds, the blue top moves **down** about 30 recording pixels
while its bottom moves about 2 pixels. The owner also saw the reversal during
the real-touch automated drag, just as the sheet passed the underlying
“Present sheet” control. This is not the previously fixed bottom-edge gap.

A disposable stock-UIKit control used a plain blue `UIViewController`,
`.pageSheet`, medium and large detents, default grabber/edge/scroll/corner
settings, and no Natively content or layout. XCUITest drove three real-touch
upward drags at 100 pixels/second, each followed by a slow downward drag, on
each tested device. On
the physical iPhone 14 Pro Max with iOS 27.0.1, the stock sheet's **drawn
presentation layer** shrank 9.18 UIKit points at the same position in all
three expansions: 741.51 → 732.33 points. Its model route frame kept growing
731.27 → 733.40 points; the presentation container remained 0–932 points and
safe-area insets remained 0/34 points. On the iPhone 17 Pro iOS 26.0 Simulator,
stock UIKit repeated the same presentation-layer reversal three times,
8.49–8.85 points, while its model route frame continued growing. The
[stock-UIKit consecutive frames](phase_14b_evidence/ios_stock_sheet_slow_jump_20261005.png)
also show the blue top moving **down** by about 30 source-video pixels across
one 60 Hz frame, with its bottom nearly stationary. The stock control had no
Dart runtime frame request or native content-root frame commit.

The mounted Natively sheet on the same physical phone repeated the reversal
on three slow expansions. The route, content-root and blue-painted view model
rects continued growing through that point, with stable native identities,
container frame 0–932 points and safe-area insets 0/34 points. Their reported
drawn-layer height reverses by about 8.34 points at route top ≈ 196 points;
one presentation-layer conversion sample temporarily lacks a valid window
position, so the owner recording and the independently recorded stock UIKit
frames are the stronger *pixel* evidence. The blue view is distinct from the
content root but follows its geometry. The selected detent identifier was
`nil` during the drag. No route recreation was observed. The temporary trace
did not capture the numeric metrics generation or Dart-consumed revision; the
existing changed-generation `viewDidLayoutSubviews` runtime-frame path can run
during resizing, but it cannot cause the identical jump in the stock control.
The pre-bottom-gap-fix status was not established safely and is not needed for
this platform classification.

**Classification: PLATFORM-NATIVE for the tested iOS 26.0 Simulator and iOS
27.0.1 physical configuration.** The visible reversal occurs in UIKit's
interactive presentation layer, not as a Natively-only backward change to the
route/content model geometry. No production motion override was added; UIKit
continues to own the sheet gesture and detent motion, and Dart retains
structural content layout. The physical mounted slow-cycle test passed with
the same sheet actionable after each expansion and contraction. The existing
physical fast-expansion control passed after the bottom-gap correction,
including a one-tap Pop to `done`; the 121-sample physical scene-backed test
still records zero bottom gap. No production code changed in this
investigation, so those previously passing checks were not repeated. The
owner has **not** signed off that the visible jump is gone: they still see it,
correctly, and this finding explains why. Temporary frame-sampling code was
removed after the comparison. Gate E remains accepted; this finding neither
closes nor reopens the unrelated remaining Phase 14B acceptance rows.

The held-dismissal cancellation and commit results in the current matrix are
separate from detent resizing. Both accepted UIKit interactions reached their
own terminal callback before scoped retirement was admitted. On 5 October the
mounted sibling fixture passed the two targeted XCUITests, each with one test
and zero failures: A's exact owner and two route lifetimes released once after
the native hold, both route States disposed once with zero disposal during the
lease, the result settled to `null`, and independent B pushed and popped to
`done`. The first fixture iteration mounted both owners before A's initial
route committed and failed to present the sheet; sequencing B after that
commit fixed the test harness. The old/new iOS A-overlap row is PASS at its
stated level. Historical OPEN notes for these exercised paths are superseded by
this section and the current top matrix.

On 5 October, the fresh Android Material predictive-cancellation test passed
with one executed test and no failures or skips on the existing API 36 Pixel 9
Pro emulator. It used an externally delivered Back gesture and captured the
native cancellation callback while the identical sheet wrapper and both owned
roots remained attached. It observed no release at cancellation; later scoped
retirement reached Material `STATE_HIDDEN`, emitted one release and settled the
result to `null`. The existing predictive-commit test also passed after its
helper refactor. The mounted exact-editor test passed separately with a real
screen tap: A's native editor was focused before removal, then one A terminal
release cleared its registry, node and host bindings, event registration,
window attachment and focus. B retained its owner and subsequently pushed and
popped detail to `done`. Both targeted test logs are at
`/tmp/natively-material-cancel-fresh.log` and
`/tmp/natively-editor-cleanup-mount7.log`.

The six remaining ADR-0025 areas now stand as follows: held iOS sheet dismissal
is PASS for its sheet-specific B/disposal assertions; iOS old/new lifetime
overlap is PASS; stale press/focus/route/overlay/Back classes are PARTIAL;
timed normal-runtime idle traffic is PASS for the measured iOS configuration;
exact Android retiring-editor native cleanup is PASS; and fresh externally
delivered Material predictive cancellation is PASS. The idle observation ran
`ControlTests.testNativelyTimedIdleRuntimeTraffic` on the iOS 26.0 iPhone 17
Pro simulator with a fresh Xcode DerivedData directory: **one test passed,
zero failed** (`/tmp/natively-adr25-idle-traffic5.log`). Its two 6002/6018 ms
quiescent intervals, before and after A's exact release, each recorded zero
FFI commits and zero delivered non-diagnostic native events. Earlier attempts
used an outdated UI-test assertion from Xcode's reused test runner and are
superseded by the fresh-build pass. The earlier OPEN notes for the other
completed checks are superseded by the 5 October targeted runs.
`ANDROID-INITIAL-PRESENTATION` remains PASS and
`ANDROID-PAGE-FORWARD-TRANSITION` remains OPEN. The roadmap's Phase 14B exit
condition also requires the broader independent Navigator lifecycle/editing
contract, so these open rows prevent a Phase 14B completion claim. Gate E stays
accepted for its recorded scope; Phase 14C has not begun.

## 5 October: stale-event authority audit and Phase 14B exit

This section and the top matrix supersede older OPEN statements for the exact
cases now exercised. Historical ABI-v4 and Gate-E-open passages describe their
earlier checkpoints; matched iOS Gate E is accepted at ABI v5. No previously
passing platform test was rerun merely to increase a count.

The focused Dart regressions exposed two application-authority gaps. A leased
old `TextField` retained its event handler, so an injected native `edit` or
`submit` could still change its controller or call application callbacks after
logical removal; a focus-gain observation could likewise use the cached route
activity flag. The existing `NavigationActivity` check now gates input,
focus gain and focus requests at delivery time, while native focus loss remains
available for cleanup. The same check needed an empty-`before` guard at the
mounted initial-route transaction. Separately, late old-route metrics could
update the retired Navigator environment and request Dart layout after its
accepted transaction had settled. The transaction owner now rejects that
update, while a still-active accepted preparation may receive the metrics
needed to reach its terminal outcome. Exact `navigatorReleased` evidence still
releases the old lease. No new router, identity, ABI field or lifecycle owner
was introduced.

| Stale class | Current evidence and result | Remaining evidence |
| --- | --- | --- |
| Application press | **PASS — DART UNIT:** before, during leased retirement and after release; only the first callback runs. Mounted old/new owner overlap separately passes. | No further press test required for the recorded acceptance row. |
| Focus and input | **PARTIAL — DART UNIT:** injected old focus loss is allowed, old focus gain/edit/submit cannot change focus, controller, `onChanged` or `onSubmitted`; old editor disposes once after release. Existing mounted iOS/Android focused-editor cleanup and B focus/usability pass separately. | A real late native focus/edit/submit callback while old A is leased with A2/B live has not been delivered and observed in a matched runtime. Selection/composing travel in the edit payload, not a separate event class here. |
| Route callbacks and metrics | **PASS for the representative real metrics callback plus Dart authority regression:** old interaction start, began, settled, released, fault and status cannot mutate replacement A2 or B; late old metrics cannot update its retired Dart environment or schedule layout in the Dart regression. Mounted iOS and Android old-A/A2/B tests each observe an actual old-A route metrics event after A2 mounts, followed by exact old release while A2 and B keep independent native owners and results. | The platform tests prove native callback timing and identity; the separate Dart test proves layout rejection and other old route event authority. Neither mounted test directly counts Dart layout scheduling; this is an evidence boundary, not a second required metrics implementation. |
| Modal/sheet overlay callbacks | **PARTIAL — SCENE-BACKED NATIVE and MOUNTED MATCHED RUNTIME:** accepted UIKit/Material dismissals reach their terminal callback and scoped release once; held iOS sheet tests keep B usable and dispose A once. | No mounted old-overlay terminal callback has been observed *after* A2 takes the same logical location with assertions that it cannot settle/dismiss A2 or change B's Back owner. |
| Page/sheet Back callbacks | **PARTIAL — REAL EXTERNAL INPUT:** iOS held interactive cancel/commit and Android FragmentManager/Material predictive cancel/commit pass for old A terminal lifecycle, release-once and B usability. iOS old/new A coexistence passes separately. | The accepted old Back interaction has not been held across A2 creation with its late terminal callback checked against A2's route/result and current Back ownership. These independent passes cannot be combined into that missing temporal proof. |

The directly affected `packages/natively_widgets` transaction, retirement
lease and TextField suites passed together: **109 tests, zero failures**.
Static analysis of the five changed Dart files found no issues and
`git diff --check` passed. No native production source or ABI was changed by
this stale-event correction, so this audit did not perform a new native build
or claim a new iOS/Android native test count. Earlier scene-backed and mounted
test counts remain in the rows above at their original evidence level.

`ANDROID-PAGE-FORWARD-TRANSITION` remains an **OPEN presentation-policy
investigation**, separate from the `ANDROID-INITIAL-PRESENTATION` correctness
gate (PASS). The roadmap's Phase 14B exit condition names independent
Navigator semantics, lifecycle and editing hand-off; it does not require a
specific Android forward-motion visual. The existing later-page AndroidX
`Slide` differs visibly from a reference app, but the recorded evidence does
not establish a Navigator correctness failure or the reference's native
implementation. This motion question is therefore **not, by itself, a
mandatory Phase 14B exit blocker**. No Android motion implementation began.

The final Phase 14B gate remains **IN PROGRESS**: public Navigator semantics,
the accepted iOS Gate E publication path, Android initial presentation,
scoped-retirement terminal cleanup, focused-editor cleanup and the measured
idle traffic pass at their recorded levels. The full native stale focus/input,
overlay and Back overlap matrix above is still open, as is the top matrix's
full native shared-materialization regression row. Neither Dart injection nor
historical overlap tests alone closes those requirements. The fast iOS sheet
bottom-gap correction stays accepted; the slow height reversal remains
platform-native on the tested configurations. Phase 14C has not started.

## 5 October: Android page and Material-sheet presentation correctness

This closeout supersedes earlier OPEN or PASS interpretations only for the two
current application-facing findings below. It does not complete the wider
`ANDROID-PAGE-FORWARD-TRANSITION` motion-policy item, the full shared native
materialization matrix, or the ADR-0025 stale-event overlap matrix. Both
project-owner recordings were inspected: the page push recording from
09:04:56 and the later sheet recording from 10:28:26. The current debug
`navigation_public_main.dart` and `navigation_sheet_main.dart` applications
were reproduced on the existing API 36 Pixel 9 Pro emulator before correction.

`ANDROID-PAGE-FORWARD-BLANK-TRAVERSAL` is **PASS**. The outgoing and incoming
`NativelyRouteFragment`s belong to the same `NativelyNavigatorOwnerFragment`
child `FragmentManager` and `FragmentContainerView`. The ordinary page-push
transaction added the incoming fragment with the existing AndroidX `Slide`,
but also called `hide` on the outgoing fragment. The outgoing view became
non-drawable before the incoming postponed/entering view covered it, leaving
an empty traversal; the owner and route roots had not been replaced by an
ADR-0027 publication operation. The correction retains the real outgoing
fragment as a drawable, STARTED presenter during the native transition,
blocks only its new input/focus/accessibility admission, and restores the
top route's admission after a pop. FragmentManager still owns the transition
and predictive Back. No snapshot, substitute background, custom animator or
publication command was added.

The production-path `pageForwardKeepsPresenterDrawable` mounted test passed
(one executed, zero failed). Its observation-only `OnPreDrawListener` always
returns true and found no eligible traversal with both native pages absent;
the same outgoing view was still shown whenever an incoming view existed.
The real example accepted `Push details` to FormScreen, then one system Back
hid the IME and the next returned to the same Home presenter. The focused
`NativelyPageNavigationTest` Robolectric suite passed 38/38, including
initial presentation and programmatic navigation, and the mounted page
predictive cancellation/commit test passed 1/1. The first mounted predictive
run clicked before the initial route transaction committed; waiting for the
committed, idle route corrected that test precondition. Existing targeted
scoped-retirement and nested-owner evidence remains at its recorded scope;
this fix did not change their ownership or publication/root path.

`ANDROID-SHEET-PRESENTER-BLACK-BACKDROP` is **PASS**. The exact page presenter
fragment and root view remained attached to their original parent, visible
with alpha 1 and lifecycle STARTED even when the backdrop looked black.
The Natively scrim was the expected translucent black (`0x99000000`); the
black pixels came from the opaque `DialogFragment` window underneath that
scrim, which covered the Activity presenter. With the scrim temporarily at
alpha 0, the old window still showed dark gray instead of the white page.
The sheet now uses a public translucent Android dialog window theme, leaving
the same real presenter visible beneath Natively's native scrim. Material
`BottomSheetBehavior` continues to own sheet height, drag, hide and
predictive visuals; its terminal `STATE_HIDDEN` path was not changed.

The production-path `sheetPresenterRemainsAttachedBehindDialog` mounted test
passed 1/1. It asserted the same presenter fragment/root/parent and attached,
shown, alpha-1 view while the distinct sheet wrapper was visible; the backdrop
sample was dimmed white, and setting only the test scrim alpha to zero exposed
the actual white presenter. Programmatic dismissal revealed that same native
object. The real example showed the dimmed white Home above the sheet; an
external touchscreen drag dismissed it back to Home. Focused mounted sheet
predictive cancellation/commit and sheet drag/dismissal tests each passed
1/1. The full-screen modal mounted push/pop regression also passed 1/1;
its initial failure was a fixture click before commitment and is superseded
by the committed-route run. Prior Material outside/accessibility and held
retirement proofs remain valid at their stated level because this correction
changed the dialog window theme, not sheet motion or settlement ownership.

The two origins are independent: a recent Phase 14B page `hide` produced the
new blank traversal, while the sheet's opaque window style predated this
reproduction and older presenter tests checked a narrower path. The current
correction restores the tested page and sheet presentation contracts. The
changed native code has no new route renderer, scheduler, ABI or native
logical router. The changed sources and mounted tests built successfully;
`git diff --check` passed. The full native shared-materialization row and
stale focus/input, overlay and Back temporal-overlap rows remain open exactly
as before. iOS Gate E and the separate iOS sheet findings are unchanged.
Phase 14B remains **IN PROGRESS**; Phase 14C has not started.

## 5 October: permanent core smoke gate and current native closeout audit

The [Phase 14 core navigation smoke gate](phase_14_navigation.md#phase-14-core-navigation-smoke-gate)
is now the durable prerequisite for this and later Phase 14 native navigation
acceptance. Its selected tests use the mounted application runtime, the real
native presenter and the existing native transition owner. A failure in an
ordinary page, Back, sheet-presenter or modal-presenter row makes the gate red;
an advanced retirement or publication pass cannot override it. Skipped
external-input tests do not count as passes.

| Core smoke path | Current result and durable evidence |
| --- | --- |
| Android initial page and ordinary push/pop | **PASS:** prior mounted `firstRoutePushPop` and current `pageForwardKeepsPresenterDrawable`; the latter observes eligible pre-draw traversals and the same old presenter through forward push, then system Back to Home after IME priority. The current public example also completed push and Back. |
| Android page predictive Back | **PASS:** `pagePredictiveCancellationAndCommitThroughRuntime`, one executed, zero failed after the committed-initial-route precondition was fixed. FragmentManager keeps the cancelled page and commits one pop. |
| Android Material sheet, native drag and predictive Back | **PASS:** `sheetPresenterRemainsAttachedBehindDialog`, `scopedRetirementWaitsForMaterialSheetDrag` and `sheetPredictiveCancellationAndCommitThroughRuntime`, one passing mounted run each at their recorded fixture configurations. Presenter identity/attachment/show/alpha and the translucent window are asserted structurally; external drag and predictive input exercise Material. |
| Android full-screen modal and nested owner | **PASS:** `overlayRoutePushPop` in modal mode, the two full-screen-modal retirement transition cases, and `nestedParentRetirementReleasesChildBeforeParentThroughRuntime` have recorded mounted passes. |
| iOS initial page, public FormScreen, programmatic/native pop | **PASS:** `testPublicNavigationApplicationRuntime` on the existing iPhone 17 Pro iOS 26.0 simulator, one executed, zero failed; it verifies the real native controller stack, UIKit-origin pop, identical Home and another push. |
| iOS interactive Back | **PASS at the recorded configurations:** real external-input public FormScreen XCUITests on iOS 26.0 Simulator and physical iOS 27.0.1, plus the separately recorded iOS 18.7.9 edge cancel/commit regression. The opt-in `testPublicNativeSwipeCommitAndCancellation` without a delivered gesture remains skipped and is not counted. |
| iOS sheet, modal and nested owner | **PASS at the recorded configurations:** `testNativeOverlayApplicationRuntime` with each matching fixture, `testSheetContentTracksNativeDetentResize`, `testNestedNavigatorUsesItsRouteAsUIKitContainmentParent` and `testMountedNestedParentRetiresChildNativeOwnerFirst`. These retain the actual presenter/controller and route-owned child containment. |

The Android page and sheet changes above were already verified after their
production corrections; no later production correction has changed those paths.
The iOS native source was unchanged by this smoke-gate documentation. The
current iPhone 17 Pro iOS 26.0 simulator targeted rerun of
`testMountedRetirementRecreatesAWhileOldOwnerIsHeld` passed **one executed, zero
failed, zero skipped** in `Test-Runner-2026.10.05_11-46-25-+0100.xcresult`.
That test uses `navigation_retirement_main.dart` and a forwarding observer on
the actual native-to-Dart event dispatcher. After old A was logically removed,
its UIKit transition remained active; replacement A2 mounted with a distinct
Navigator ID while B retained its own owner. Changing old A's *real route
view bounds* made UIKit deliver one old-A metrics callback with its old
Navigator/transaction/presentation identity and a newer metrics generation.
The actual subsequent old-A settlement, presentation release and scoped
release arrived in that order. A2 and B retained their native owners and
bounds; old A root/detail each disposed once with a `null` result, then A2
and B independently pushed/popped to `done`. This closes the iOS native
**callback-timing and identity** part of the route/metrics stale row. The
separate Dart regression proves retired metrics cannot schedule its layout;
the mounted test does not directly count Dart layout requests. On the existing
Android API 36 emulator, the targeted mounted
`scopedRetirementDeliversOldRouteMetricsAfterReplacementMounts` test also
passed (one executed, zero failed or skipped) with
`navigation_retirement_main.dart`. During a real FragmentManager page-pop
transition, old A retired, A2 mounted with a distinct native owner and B stayed
live. A real size change to old A's route view triggered its production
`NativelyRouteFragment` metrics callback after A2 mounted; the observer saw all
three owners at callback time. Old A then released exactly once, and A2 and B
each independently pushed/popped detail and settled to `done`. Two preceding
attempts that failed before this callback were test-precondition failures in the
push-transition variant; the passing case uses the already established pop
transition path. Neither mounted test directly counts Dart layout requests;
the targeted Dart stale-metrics regression covers that semantic rejection.

The following is the scoped **shared native materialization matrix** for
Phase 14B. It covers the paths where the shared snapshot/differ/materializer
must preserve native route identity; it is not every native test in the
repository. `PASS` is limited to the stated evidence and does not close the
separate late-callback matrix.

| Shared requirement | Dart/shared evidence | Android native evidence | iOS native evidence | Result |
| --- | --- | --- | --- | --- |
| Ordinary root and page ownership | Full framework/layout/widgets suites and mounted transaction tests | `firstRoutePushPop`, `pageForwardKeepsPresenterDrawable` | `testPublicNavigationApplicationRuntime` | **PASS** |
| Forward page drawability and Back | Exact route revisions and cancellation tests | Pre-draw no-blank assertion; external page predictive cancel/commit | Public UIKit stack and real-input FormScreen cancel/commit | **PASS** |
| Sheet presenter and modal presenter continuity | Native route/overlay transaction tests | Same sheet presenter/root/parent through translucent dialog; modal mounted push/pop | Native overlay runtime with both fixtures and sheet detent geometry | **PASS** |
| Nested Navigator containment and release order | Child-before-parent lease/result/disposal test | Mounted child then parent native release under identical application root | Route-owned UIKit containment and mounted child then parent release | **PASS** |
| Leased branch, sibling identity, no full-root replay or `MoveChild` | `navigation_retirement_lease_test.dart` compares native snapshots and records no sibling mutation or idle batches | Mounted B remains an independent owner while A retires and A2 mounts | Mounted B keeps identical controller/editor/root while A retires and A2 mounts | **PASS for materialization identity** |
| Focused editor release and surviving sibling | Dart State disposal-once and stale delivery rejection | Mounted exact A editor unbinds on release; B retains focus/editor identity | Mounted exact A editor unbinds on release; B retains first responder and controller | **PASS for cleanup and sibling identity** |
| Coherent A replacement and publication snapshot | ADR-0027 admission/engine tests, current-revision manifest and no-slot sibling diff | Mounted real A2 STAGE/DRAWABLE/PUBLISH and pre-draw coherent handoff | Matched ABI-v5 Gate E scene and mounted publication/recovery tests | **PASS for accepted publication paths** |
| Geometry/environment invalidation | Layout/reconciliation suite and stale-metrics authority rejection | Leased A geometry change, route-local metrics tests and mounted real old-A metrics after A2 | Mounted real old-A metrics after A2; UIKit staged candidate readiness/geometry tests | **PASS for the scoped geometry paths; mounted tests do not directly count Dart layout requests** |
| Reset/epoch and current owner restoration | Bootstrap restart and old-epoch rejection tests | Activity restoration and host-destruction controls | Scene reset and Gate E stale-epoch controls | **PASS for accepted reset paths** |

This matrix reconciles the older top-row phrase “OPEN for full native matrix”:
the required *materialization paths* now have paired platform evidence at the
granularity above. The late route/metrics representative now has paired native
timing plus Dart rejection evidence. Separate proofs that a late native input,
overlay or Back callback from old A cannot regain authority after A2 mounts
remain OPEN; the materialization passes do not imply those temporal results. In particular,
the native focus cleanup tests finish before a new A2 is exercised, the held
sheet tests do not mount A2 before the old overlay terminal callback, and
the held Back tests do not keep the accepted old interaction alive across A2
creation. No event-byte replay can fill those timing gaps.

| Remaining mandatory Phase 14B row | Current result and exact gap |
| --- | --- |
| Core Android and iOS navigation smoke | **PASS** at the configurations and test fixtures above. |
| ADR-0023 route transactions, ADR-0024 iOS Back, ADR-0026/0027 publication, ADR-0028 native terminal ownership | **PASS** for their accepted current slices; Gate E remains accepted. No changed production path in this audit reopens them. |
| ADR-0025 scoped retirement and old/new lifetime overlap | **PARTIAL:** old A release/disposal once, A2/B identity and independent results pass; the remaining late-callback temporal rows below are not satisfied. |
| Android initial page, forward blank traversal and sheet presenter | **PASS** at current mounted/example evidence. Wider Android forward-motion policy is **OPEN but not a Phase 14B exit blocker**. |
| Nested owners, modal/sheet lifecycle, focus/editor cleanup, hot reload, restart/reset/epoch, timed idle traffic | **PASS** at the independently recorded configurations; late old-A callback authority is a separate row. |
| Stale native focus/input | **OPEN:** no real old-A focus/edit/submit callback has been delivered after A2 mounted with B live. Dart rejection and native cleanup are separate passing evidence. |
| Stale native route/metrics | **PASS for the required representative real metrics overlap plus Dart authority regression:** iOS and Android delivered old-A metrics after A2 mounted with B live, then released old A once without changing A2/B ownership or results. The separate Dart regressions reject retired layout scheduling and old route-event authority. The mounted native runs do not directly count Dart layout requests. |
| Stale native modal/sheet overlay | **OPEN:** old overlay terminal after A2 mounts with B live and unchanged Back ownership has not been observed. |
| Stale native Back | **OPEN:** an accepted old-A Back interaction has not reached its real terminal callback after A2 mounts with B live. |
| Shared native materialization and public Navigator/API audit | **PASS for the scoped matrix above and the recorded pinned-baseline API audit.** Temporal old-callback authority remains separately OPEN. |

An Android editor-input trial on the real page-pop lease failed its test
precondition: FragmentManager had detached the old detail editor by the time A2
mounted, although the old Navigator owner remained leased. No late attached
editor input could be delivered in that fixture. The trial was removed; it is
not a product failure or focus/input acceptance proof. A fixture with a native
editor that remains live through A2 creation is still required for that row.

No production bug, ABI/API change, lifecycle owner, native renderer or new test
runtime was introduced by this closeout audit. The worktree retains its prior
staged, unstaged and untracked changes. The accepted fast iOS sheet-bottom
correction and platform-native slow UIKit height-reversal finding are unchanged.
Phase 14B remains **IN PROGRESS** because the precise stale native temporal
rows above are mandatory; Phase 14C was not started.

## 5 October: final three native temporal overlaps and Phase 14B technical exit

This section supersedes the three OPEN temporal rows and the resulting
IN PROGRESS conclusion immediately above. The initial state for this task was:
core smoke, shared materialization and real stale route/metrics **PASS**;
real stale focus/input, overlay and Back **OPEN**. All three are now **PASS**
for their named production paths on the existing iOS 26.0 iPhone 17 Pro
Simulator. No Android page-motion work or Phase 14C work was started.

| Temporal row | Real native callback after A2 mounted with B live | Authority and terminal result |
| --- | --- | --- |
| Focus/input — **PASS** | `RunnerTests.testMountedRetiredEditorCanDeliverLateNativeInputAfterA2Mounts` used old A's attached `NativelyTextField` inside a UIKit page-pop lease. A2 mounted while the original editor and old `NativelyPageNavigation` remained attached; B retained its separate owner. Calling the real editor's `insertText("x")` produced its production `edit` event for the old editor node after all three distinct Navigator IDs were recorded by the forwarding event observer. The observer forwarded to the ordinary runtime dispatcher; it did not invoke a Dart event handler or inject encoded event bytes. | Old Dart text stayed `A retained` with `edits=0 submits=0`; retired focus/input authority did not reappear. UIKit focus cleanup remained possible. The old editor unbound, old root/detail State each disposed exactly once after the old owner released once, A2 pushed/popped independently, and B retained its editor state and pushed/popped independently. One mounted test passed, zero failures: `/tmp/natively-phase14b-final-editor-overlap.log`. The separate Dart lease test checks stale focus gain, edit and submit rejection and permits native focus loss. |
| UIKit sheet overlay — **PASS** | `RunnerTests.testMountedRetiredSheetTerminalAfterA2Mounts` presented old A's real `UISheetPresentationController` route, then retired A during UIKit's active dismissal coordinator. A2 mounted before the actual UIKit terminal/release event. The event observer recorded old `navigatorReleased` only while the replacement and independent B IDs were present, and asserted all three IDs differ. | The terminal settled old sheet result to `null`, released old A once, and disposed old home/detail State once after the lease. A2 retained its initial stack/result and then presented/popped its own sheet to `done`; B's stack/result stayed pending until its independent push/pop to `done`. Neither A2 nor B was dismissed by the old terminal. One mounted test passed, zero failures: `/tmp/natively-phase14b-final-sheet-overlap.log`. One representative committed dismissal is sufficient for this stale-authority row; prior cancel/commit and sheet-owner controls retain their recorded scope. |
| UIKit interactive page Back — **PASS** | `ControlTests.testNativelyHeldBackTerminalAfterA2Mounts` drove a real XCUITest edge press/drag/20-second hold on the production fallback. The host's opt-in gesture trace recorded accepted Back for old Navigator **9**, transaction **2**, with B **10** at 16:10:36.515. At the native `didShow` terminal at 16:10:57.899, its owner set was **[9, 10, 25]**: old A still retained, B still live and A2 **25** already mounted. The callback carried old transaction 2, `outcome=0` and `inputEnded=true`; the following A2 initial `didShow` had owner set **[10, 25]**. This is a real UIKit terminal, not a manually invoked delegate or replayed event. | Old A alone settled to `null` and its root/detail State each disposed once, with zero disposal during the lease. A2 result remained pending and its root/detail undisposed at old terminal, then its own push/pop produced `done`. B remained pending and subsequently pushed/popped to `done`; neither current stack was popped by old Back. The cleaned-build rerun passed one XCUITest, zero failures: `/tmp/natively-back-overlap-final-20261005.log` and `/tmp/natively-back-overlap-final-20261005.xcresult`. Native trace: `/tmp/natively-phase14b-final-back-native-trace.log`. |

The three fixtures use existing native lifetimes rather than test-only holds:
UIKit's active page-pop coordinator retains the old editor, UIKit's sheet
dismissal coordinator retains the old presenter, and UIKit owns the accepted
interactive Back until its terminal `didShow`. A2 creation was not postponed.
No requested overlap was found unreachable. Earlier Android old-editor trials
where the editor detached before A2 mounted remain precondition failures, not
counter-evidence. Early XCUITest attempts that failed before A2 appeared were
classified as fixture/order failures and then as product failures when the
publication hold rejected old Back acknowledgement and the canonical PUBLISH
diff rejected exact old-branch removal. The final tests retain the original
temporal and result assertions.

The production correction stays within existing owners. The Dart retirement
lease freezes old projection state, admits only the exact leased Navigator's
acknowledgement through OPEN before candidate publication, and waits for that
acknowledgement before PUBLISH. The iOS host permits only settlement
acknowledgement during the hold and removes the exact old published branch
through its ordinary canonical diff once UIKit no longer owns an active
transition. It keeps the old native Navigator for terminal event/release until
the existing retirement path disposes it. Unrelated navigation commands and
active-owner removal remain rejected. The initial staged iOS candidate also
ignores an unrelated ancestor transition coordinator; the already-published
owner's coordinator check is unchanged. No new ABI, public API, renderer,
native router, lifecycle owner or Back owner was introduced.

Existing abstractions inspected: `NavigationTransactions`,
`NativePublicationHold`, `NativelyPageNavigation`, the existing native
registry/materializer/`NativeTreeSnapshot`/`NativeDiffer`, and the scoped
retirement lease. Reason a new abstraction is necessary: **none**; the fix
extends their existing validation and ordering boundaries.

Ownership analysis: Dart owns logical retirement, route/result authority and
the current Element tree. Natively owns exact epoch/Navigator/transaction
admission, the leased old projection and canonical publication. UIKit owns the
accepted editor, sheet and interactive Back through their native terminal
callbacks. The platform requirement is to let an accepted UIKit interaction
finish after logical retirement without restoring old application authority.
The earlier publication validator was insufficient because it blocked the
old transaction's legitimate acknowledgement and its later exact old-branch
removal despite UIKit's terminal transition having completed.

Directly affected checks on this worktree: the Dart lease test passed **7/7**,
bootstrap tests **45/45**, Dart analysis passed, and targeted iOS publication
recovery plus programmatic-retirement regressions passed **2/2**
(`/tmp/natively-back-native-regression-1605.log`). The final iOS simulator
build of the Back fixture succeeded. After removing temporary diagnostics,
the real Back overlap passed again. The directly affected iOS core smoke rows
also passed: public FormScreen page push/native pop
(`/tmp/natively-phase14b-final-public-smoke.log`) and native sheet presenter
push/dismiss (`/tmp/natively-phase14b-final-overlay-smoke.log`), one test each,
zero failures. The existing core smoke, shared native materialization and
paired stale route/metrics results remain **PASS**; unaffected Android rows
were not rerun merely for count. `git diff --check` passes.

Final Phase 14B exit audit: ADR-0023's accepted transaction slice, ADR-0024
Back, ADR-0025 scoped retirement, ADR-0026/0027 publication, ADR-0028 native
terminal ownership, iOS Gate E, nested ownership, editor cleanup,
reload/restart/epoch and the pinned public/API audit are **PASS** at the
recorded configurations. Android initial presentation, blank forward
traversal and sheet presenter continuity remain **PASS**. The wider Android
forward-motion policy remains **OPEN but is not a Phase 14B exit blocker**.
The accepted iOS fast-sheet bottom-gap geometry correction and platform-native
slow-height-reversal finding are unchanged; the separate after-fix visual
comparison note above does not negate their measured acceptance. No additional
authoritative Phase 14B technical blocker remains. Phase 14B technical gates
are **PASS**; Phase 14B is **READY FOR PROJECT-OWNER SIGN-OFF**, not
self-approved as complete. Phase 14C was not started.

## 5 October: iOS Simulator Debug cold-start navigation admission regression

A fresh `natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t
lib/navigation_public_main.dart` Debug process on the existing iPhone 17 Pro
iOS 26.0 simulator displayed Home, but its first native `Push details`
`touchUpInside` action did not navigate. The action reached the FFI bridge and
the mounted control root, where Navigator eligibility rejected it: the first
route remained uncommitted with transaction 1 active. A hot restart in that
same process made the action work. This was a **product failure** in the iOS
initial-page host ordering, not a lost button event or a user-tap timing issue.

UIKit's nonanimated initial `didShow` could arrive during the route's
`viewIsAppearing` metrics/content handshake. The host remembered the early
show, but `control(begin)` cleared that marker even when the transaction's
`begin` returned no event because current-generation content layout had not
finished. A later successful `begin` therefore emitted `began` without a
matching native `settled`; the visible Home controls remained ineligible.
The correction clears the marker and settles the actual UIKit page only after
`begin` succeeds. It adds no timer, retry, ABI record, owner, or synthetic
UIKit lifecycle callback.

The existing native early-`didShow` test now asserts that the marker survives
the deferred `begin` interval and still verifies one settlement and a second
push. In an isolated iOS Swift package using the production sources, the
strengthened test failed against the pre-fix source and passed after the fix,
one executed and zero failures (`/tmp/natively-cold-start-prefix-assert.log`,
`/tmp/natively-cold-start-fixed-assert.log`). The normal package test target
still fails to compile unrelated older text/scroll test helpers; the isolated
package contains only `NavigationPageTests.swift` and does not change
production sources. The mounted `RunnerTests.testPublicNavigationApplicationRuntime`
passed on the same simulator in Debug, one executed and zero failures
(`/tmp/natively-cold-start-runner-smoke.log`). Its test-launch scheduling did
not reproduce the pre-fix race, so the red/green native ordering test and
direct CLI reproduction are both retained as evidence.

With diagnostic tracing removed, two fresh Debug CLI launches accepted their
first native Home button action without hot restart and displayed FormScreen
(`/tmp/natively-cold-start-clean-push.png`,
`/tmp/natively-cold-start-clean-push-repeat.png`). A subsequent hot restart completed
and the first action pushed FormScreen again. The direct mounted smoke also
verified native pop back to the same Home controller and another push. The
working Android Debug cold launch and physical iOS Profile cold launch remain
the previously recorded controls; shared Dart and Android code did not change,
so those passing configurations were not rerun. The final hot-reload attempt
in this debug session did not complete before the session was stopped; it is
not counted as a pass or as evidence of a product regression.

The affected core smoke row is restored to **PASS** for the named iOS Debug
configuration. Earlier Phase 14B architectural and temporal results remain
valid. Phase 14B technical gates are again **PASS**, awaiting project-owner
sign-off; Phase 14B is not self-approved as complete. Phase 14C was not started.

## 5 October: project-owner Phase 14B completion sign-off

The project owner explicitly approved Phase 14B — Navigator semantics and
lifecycle — as **COMPLETE** on 2026-10-05, accepting the technical exit audit
and the later iOS Simulator Debug cold-start settlement correction above. This
sign-off supersedes the earlier awaiting-approval status without changing its
technical history. The permanent [Phase 14 core navigation smoke gate](phase_14_navigation.md#phase-14-core-navigation-smoke-gate)
remains mandatory for later native-navigation changes. The iOS cold-start
ordering regression remains in that gate and in the native test.

`ANDROID-PAGE-FORWARD-TRANSITION` remains **OPEN** and is not a Phase 14B
completion blocker. The accepted iOS fast sheet bottom-gap correction and
platform-native slow expansion height-jump finding remain as recorded above.
Phase 14 overall remains **IN PROGRESS**; Phase 14C, 14D and 14E have not
started.

## 7 October 2026 follow-up — Android page-forward transition

The open forward-transition statement above records the Phase 14B sign-off
state. During Phase 14E, the page-specific `Slide(Gravity.END)` was removed.
Later page pushes now request AndroidX FragmentManager's standard
`TRANSIT_FRAGMENT_OPEN` transition; FragmentManager owns its reverse Back
transition and predictive progress. The first page remains unanimated. The
affected native and mounted checks, including predictive cancellation and
commit, passed on the existing Android 16 emulator. See the
[Phase 14E runtime evidence](phase_14e_temporary_link_runtime_evidence.md#final-android-page-transition-and-lifecycle-checks).
This closes the earlier **page-forward-motion policy** item at the tested
configuration without changing the completed Phase 14B gate or claiming
pixel parity with another Android app. Phase 14E remains **IN PROGRESS**.
